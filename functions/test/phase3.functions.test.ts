import { getApps as getAdminApps, initializeApp as initializeAdminApp } from 'firebase-admin/app';
import { getFirestore as getAdminFirestore, Timestamp as AdminTimestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FootballApiAdapter } from '../src/football/footballApiAdapter';
import { executeFootballSync } from '../src/football/syncFootballData';
import {
  dispatchGroupNotifications,
  type FcmMulticastSender,
  type MulticastSendPayload,
} from '../src/notifications/notificationDispatcher';
import {
  ALL_NOTIFICATION_CATEGORIES,
  shouldDeliverNotification,
} from '../src/notifications/notificationFilter';
import {
  processDueEventReminders,
  processDueKickoffReminders,
} from '../src/notifications/reminderSchedulers';

const PROJECT_ID = 'demo-kafu-local';
const REGION = 'europe-west3';
const AUTH_EMULATOR_URL = 'http://127.0.0.1:9099';
const FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
const STORAGE_EMULATOR_HOST = '127.0.0.1:9199';
const FUNCTIONS_BASE_URL = `http://127.0.0.1:5001/${PROJECT_ID}/${REGION}`;
const TEST_PASSWORD = 'TestPassword123!';

interface TestUser {
  uid: string;
  idToken: string;
  email: string;
}

class CallableCallError extends Error {
  constructor(
    public readonly status: string,
    message: string,
  ) {
    super(`${status}: ${message}`);
  }
}

async function clearEmulators(): Promise<void> {
  await Promise.all([
    fetch(
      `http://${FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`,
      { method: 'DELETE' },
    ),
    fetch(`${AUTH_EMULATOR_URL}/emulator/v1/projects/${PROJECT_ID}/accounts`, {
      method: 'DELETE',
    }),
  ]);
}

async function createTestUser(label: string): Promise<TestUser> {
  const email = `${label}_${Date.now()}_${Math.random().toString(36).slice(2, 7)}@kafu.test`;
  const response = await fetch(
    `${AUTH_EMULATOR_URL}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: TEST_PASSWORD, returnSecureToken: true }),
    },
  );
  if (!response.ok) {
    throw new Error(`Failed to create test user ${label}: ${response.status}`);
  }
  const json = (await response.json()) as { localId: string; idToken: string };
  const uid = json.localId;
  const db = getAdminFirestore();
  const now = AdminTimestamp.now();

  await db.collection('users').doc(uid).set({
    uid,
    username: label.toLowerCase(),
    displayName: `User ${label}`,
    photoUrl: null,
    birthday: null,
    activeGroupId: null,
    createdAt: now,
    updatedAt: now,
  });

  await db.collection('users').doc(uid).collection('private').doc('settings').set({
    email,
    notificationsEnabled: true,
    preferences: {},
    fcmTokens: [],
    updatedAt: now,
  });

  return { uid, idToken: json.idToken, email };
}

async function callFunction<TResponse>(
  functionName: string,
  data: Record<string, unknown>,
  idToken?: string,
): Promise<TResponse> {
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  if (idToken) headers.Authorization = `Bearer ${idToken}`;

  const response = await fetch(`${FUNCTIONS_BASE_URL}/${functionName}`, {
    method: 'POST',
    headers,
    body: JSON.stringify({ data }),
  });

  const body = (await response.json()) as {
    result?: TResponse;
    error?: { status?: string; message?: string };
  };
  if (!response.ok || body.error) {
    throw new CallableCallError(
      body.error?.status ?? `HTTP_${response.status}`,
      body.error?.message ?? 'Unknown callable error',
    );
  }
  return body.result as TResponse;
}

async function waitForCondition<T>(
  check: () => Promise<T | null | undefined>,
  timeoutMs = 12_000,
  intervalMs = 150,
): Promise<T> {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    const result = await check();
    if (result !== null && result !== undefined) return result;
    await new Promise((resolve) => setTimeout(resolve, intervalMs));
  }
  throw new Error(`Condition not met within ${timeoutMs}ms`);
}

describe('Notification Filter Pure Logic (PRD §4.9)', () => {
  it('enforces ZERO self-notify, master toggle, and all 7 per-category toggles', () => {
    for (const category of ALL_NOTIFICATION_CATEGORIES) {
      // ZERO self-notify
      expect(
        shouldDeliverNotification({
          recipientUid: 'u1',
          actorId: 'u1',
          category,
          settings: { notificationsEnabled: true, preferences: { [category]: true } },
        }),
      ).toBe(false);

      // Master toggle false blocks every category
      expect(
        shouldDeliverNotification({
          recipientUid: 'u2',
          actorId: 'u1',
          category,
          settings: { notificationsEnabled: false, preferences: { [category]: true } },
        }),
      ).toBe(false);

      // Category toggle false blocks only that category
      expect(
        shouldDeliverNotification({
          recipientUid: 'u2',
          actorId: 'u1',
          category,
          settings: { notificationsEnabled: true, preferences: { [category]: false } },
        }),
      ).toBe(false);

      // Missing settings or missing category defaults to true
      expect(
        shouldDeliverNotification({
          recipientUid: 'u2',
          actorId: 'u1',
          category,
          settings: undefined,
        }),
      ).toBe(true);
    }
  });
});

describe('Phase 3 Cloud Functions, Triggers, Notifications & EVT-6 Schedulers (europe-west3)', () => {
  beforeAll(() => {
    process.env.FIRESTORE_EMULATOR_HOST = FIRESTORE_EMULATOR_HOST;
    process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
    process.env.FIREBASE_STORAGE_EMULATOR_HOST = STORAGE_EMULATOR_HOST;

    if (getAdminApps().length === 0) {
      initializeAdminApp({
        projectId: PROJECT_ID,
        storageBucket: `${PROJECT_ID}.appspot.com`,
      });
    }
  });

  beforeEach(async () => {
    await clearEmulators();
  });

  async function setupTwoMemberGroup(): Promise<{
    groupId: string;
    alice: TestUser;
    bob: TestUser;
    charlie: TestUser;
  }> {
    const alice = await createTestUser('alice');
    const bob = await createTestUser('bob');
    const charlie = await createTestUser('charlie');
    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'Phase3 Crew' },
      alice.idToken,
    );
    const inv = await callFunction<{ code: string }>('createInvitation', { groupId }, alice.idToken);
    await callFunction('joinGroupByInvite', { code: inv.code }, bob.idToken);
    await callFunction('joinGroupByInvite', { code: inv.code }, charlie.idToken);
    return { groupId, alice, bob, charlie };
  }

  it('enforces submitFootballPrediction deadlines, triggers end-to-end scoring/corrections/postponed propagation, and is idempotent', async () => {
    const { groupId, alice, bob } = await setupTwoMemberGroup();
    const outsider = await createTestUser('outsider');
    const db = getAdminFirestore();
    const now = AdminTimestamp.now();
    const futureKickoff = AdminTimestamp.fromMillis(Date.now() + 2 * 60 * 60 * 1000);
    const pastKickoff = AdminTimestamp.fromMillis(Date.now() - 10 * 60 * 1000);

    // Seed future, past, and cancelled matches
    await db.collection('footballMatches').doc('m-future').set({
      id: 'm-future',
      competitionId: 'bundesliga',
      competitionName: 'Bundesliga',
      season: '2026',
      matchday: 12,
      homeTeam: 'Bayern',
      awayTeam: 'BVB',
      homeCrestUrl: null,
      awayCrestUrl: null,
      kickoffAt: futureKickoff,
      status: 'scheduled',
      homeGoals90: null,
      awayGoals90: null,
      source: 'api',
      updatedAt: now,
    });
    await db.collection('footballMatches').doc('m-past').set({
      id: 'm-past',
      competitionId: 'bundesliga',
      competitionName: 'Bundesliga',
      season: '2026',
      matchday: 12,
      homeTeam: 'HSV',
      awayTeam: 'Werder',
      homeCrestUrl: null,
      awayCrestUrl: null,
      kickoffAt: pastKickoff,
      status: 'scheduled',
      homeGoals90: null,
      awayGoals90: null,
      source: 'api',
      updatedAt: now,
    });
    await db.collection('footballMatches').doc('m-cancelled').set({
      id: 'm-cancelled',
      competitionId: 'bundesliga',
      competitionName: 'Bundesliga',
      season: '2026',
      matchday: 12,
      homeTeam: 'Mainz',
      awayTeam: 'Köln',
      homeCrestUrl: null,
      awayCrestUrl: null,
      kickoffAt: futureKickoff,
      status: 'cancelled',
      homeGoals90: null,
      awayGoals90: null,
      source: 'api',
      updatedAt: now,
    });
    await db.collection('footballMatches').doc('m-live').set({
      id: 'm-live',
      competitionId: 'bundesliga',
      competitionName: 'Bundesliga',
      season: '2026',
      matchday: 12,
      homeTeam: 'RBL',
      awayTeam: 'SGE',
      homeCrestUrl: null,
      awayCrestUrl: null,
      kickoffAt: futureKickoff,
      status: 'live',
      homeGoals90: 1,
      awayGoals90: 0,
      source: 'api',
      updatedAt: now,
    });
    await db.collection('footballMatches').doc('m-demo').set({
      id: 'm-demo',
      competitionId: 'bundesliga',
      competitionName: 'Bundesliga',
      season: '2026',
      matchday: 12,
      homeTeam: 'Demo A',
      awayTeam: 'Demo B',
      homeCrestUrl: null,
      awayCrestUrl: null,
      kickoffAt: futureKickoff,
      status: 'scheduled',
      homeGoals90: null,
      awayGoals90: null,
      source: 'demo',
      updatedAt: now,
    });

    // Rejections: non-member, after kickoff, cancelled, live, demo match, invalid goals
    await expect(
      callFunction(
        'submitFootballPrediction',
        { groupId, matchId: 'm-future', predictedHomeGoals: 2, predictedAwayGoals: 1 },
        outsider.idToken,
      ),
    ).rejects.toMatchObject({ status: 'PERMISSION_DENIED' });
    await expect(
      callFunction(
        'submitFootballPrediction',
        { groupId, matchId: 'm-past', predictedHomeGoals: 1, predictedAwayGoals: 0 },
        alice.idToken,
      ),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });
    await expect(
      callFunction(
        'submitFootballPrediction',
        { groupId, matchId: 'm-cancelled', predictedHomeGoals: 1, predictedAwayGoals: 0 },
        alice.idToken,
      ),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });
    await expect(
      callFunction(
        'submitFootballPrediction',
        { groupId, matchId: 'm-live', predictedHomeGoals: 1, predictedAwayGoals: 0 },
        alice.idToken,
      ),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });
    await expect(
      callFunction(
        'submitFootballPrediction',
        { groupId, matchId: 'm-demo', predictedHomeGoals: 1, predictedAwayGoals: 0 },
        alice.idToken,
      ),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });
    await expect(
      callFunction(
        'submitFootballPrediction',
        { groupId, matchId: 'm-future', predictedHomeGoals: 25, predictedAwayGoals: 0 },
        alice.idToken,
      ),
    ).rejects.toMatchObject({ status: 'INVALID_ARGUMENT' });

    // Valid submissions before kickoff (Alice submits 0:0 first, then updates to 2:1; Bob submits 1:1)
    const aliceSubmit = await callFunction<{ id: string; isUpdate: boolean }>(
      'submitFootballPrediction',
      { groupId, matchId: 'm-future', predictedHomeGoals: 0, predictedAwayGoals: 0 },
      alice.idToken,
    );
    expect(aliceSubmit.id).toBe(`m-future_${alice.uid}`);
    expect(aliceSubmit.isUpdate).toBe(false);

    const aliceUpdate = await callFunction<{ id: string; isUpdate: boolean }>(
      'submitFootballPrediction',
      { groupId, matchId: 'm-future', predictedHomeGoals: 2, predictedAwayGoals: 1 },
      alice.idToken,
    );
    expect(aliceUpdate.isUpdate).toBe(true);

    await callFunction(
      'submitFootballPrediction',
      { groupId, matchId: 'm-future', predictedHomeGoals: 1, predictedAwayGoals: 1 },
      bob.idToken,
    );

    // Activity recorded once per initial prediction (updates do not spam) WITHOUT leaking predicted score
    const actsSnap = await db
      .collection('groups')
      .doc(groupId)
      .collection('activities')
      .where('type', '==', 'prediction_submitted')
      .get();
    expect(actsSnap.size).toBe(2);
    expect(JSON.stringify(actsSnap.docs.map((d) => d.data()))).not.toContain('2:1');

    // Postponed match: updating kickoffAt propagates to predictions
    const newKickoff = AdminTimestamp.fromMillis(Date.now() + 24 * 60 * 60 * 1000);
    await db.collection('footballMatches').doc('m-future').update({
      status: 'postponed',
      kickoffAt: newKickoff,
      updatedAt: AdminTimestamp.now(),
    });

    await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('footballPredictions')
        .doc(`m-future_${alice.uid}`)
        .get();
      return snap.data()?.kickoffAt?.toMillis() === newKickoff.toMillis() ? snap : null;
    });

    // Match finishes 2:1 -> triggers automatic scoring, leaderboards, challenges & predictionResults notification
    await db.collection('footballMatches').doc('m-future').update({
      status: 'finished',
      homeGoals90: 2,
      awayGoals90: 1,
      updatedAt: AdminTimestamp.now(),
    });

    const lbAfterFinish = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('leaderboards')
        .doc('overall')
        .get();
      const aliceEntry = snap.data()?.entries?.find((e: { uid: string }) => e.uid === alice.uid);
      return aliceEntry?.points === 5 ? snap.data() : null;
    });

    expect(lbAfterFinish.entries.find((e: { uid: string }) => e.uid === bob.uid)?.points).toBe(0);

    // Repeated recompute callable is 100% idempotent (no double-counting!)
    await callFunction('recalculateGroupFootball', { groupId }, alice.idToken);
    const lbAfterRecompute = (
      await db.collection('groups').doc(groupId).collection('leaderboards').doc('overall').get()
    ).data();
    expect(lbAfterRecompute?.entries.find((e: { uid: string }) => e.uid === alice.uid)?.points).toBe(
      5,
    );

    // Result correction to 2:2 -> Alice drops to 0, Bob jumps to 3 (draw goal diff!)
    await db.collection('footballMatches').doc('m-future').update({
      homeGoals90: 2,
      awayGoals90: 2,
      updatedAt: AdminTimestamp.now(),
    });

    const lbAfterCorrection = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('leaderboards')
        .doc('overall')
        .get();
      const bobEntry = snap.data()?.entries?.find((e: { uid: string }) => e.uid === bob.uid);
      return bobEntry?.points === 3 ? snap.data() : null;
    });
    expect(lbAfterCorrection.entries.find((e: { uid: string }) => e.uid === alice.uid)?.points).toBe(
      0,
    );

    // predictionResults notifications dispatched
    const notifSnap = await db
      .collection('groups')
      .doc(groupId)
      .collection('notifications')
      .where('category', '==', 'predictionResults')
      .get();
    expect(notifSnap.size).toBeGreaterThanOrEqual(2);

    // Retracting finished match to cancelled clears prediction points and removes stale matchday leaderboard
    await db.collection('footballMatches').doc('m-future').update({
      status: 'cancelled',
      updatedAt: AdminTimestamp.now(),
    });

    await waitForCondition(async () => {
      const [predSnap, mdSnap] = await Promise.all([
        db
          .collection('groups')
          .doc(groupId)
          .collection('footballPredictions')
          .doc(`m-future_${bob.uid}`)
          .get(),
        db
          .collection('groups')
          .doc(groupId)
          .collection('leaderboards')
          .doc('matchday_bundesliga_12')
          .get(),
      ]);
      return predSnap.data()?.points === null && !mdSnap.exists ? true : null;
    });
  });

  it('returns honest demoMode: true from syncFootballData when FOOTBALL_API_KEY is unset and upserts cleanly when configured', async () => {
    const alice = await createTestUser('alice');
    const db = getAdminFirestore();

    const res = await callFunction<{
      demoMode: boolean;
      syncedMatches: number;
      message: string;
    }>('syncFootballData', {}, alice.idToken);

    expect(res.demoMode).toBe(true);
    expect(res.syncedMatches).toBe(0);
    expect(res.message).toBe('api_not_configured');

    // Confirm ZERO fake matches were written into real footballMatches collection
    const matchesSnap = await db.collection('footballMatches').get();
    expect(matchesSnap.empty).toBe(true);

    // Verify configured adapter path via injectable executeFootballSync
    const mockAdapter: FootballApiAdapter = {
      isConfigured: () => true,
      fetchCompetitionData: async (competitionId) => ({
        matches: [
          {
            id: `${competitionId}_1001`,
            competitionId,
            competitionName: 'Bundesliga',
            season: '2026',
            matchday: 1,
            homeTeam: 'FCB',
            awayTeam: 'BVB',
            homeCrestUrl: null,
            awayCrestUrl: null,
            kickoffAt: new Date(Date.now() + 3_600_000),
            status: 'scheduled',
            homeGoals90: null,
            awayGoals90: null,
            source: 'api',
          },
        ],
        standing: {
          competitionId,
          competitionName: 'Bundesliga',
          season: '2026',
          rows: [
            {
              position: 1,
              teamName: 'FCB',
              played: 1,
              won: 1,
              drawn: 0,
              lost: 0,
              goalsFor: 2,
              goalsAgainst: 0,
              goalDifference: 2,
              points: 3,
            },
          ],
        },
      }),
    };

    const syncResult = await executeFootballSync(db, mockAdapter, ['bundesliga']);
    expect(syncResult).toEqual({
      demoMode: false,
      syncedMatches: 1,
      syncedStandings: 1,
      message: 'synced',
    });
    expect((await db.collection('footballMatches').doc('bundesliga_1001').get()).exists).toBe(true);
    expect((await db.collection('footballStandings').doc('bundesliga').get()).exists).toBe(true);
  });

  it('isolates private chat notifications without text leak, prunes stale FCM tokens, and creates restaurant activities', async () => {
    const { groupId, alice, bob, charlie } = await setupTwoMemberGroup();
    expect(bob.uid).toBeTruthy();
    const db = getAdminFirestore();
    const now = AdminTimestamp.now();

    // Seed FCM tokens for Bob (1 valid + 1 stale) and opt Charlie out of chatMessage
    await db
      .collection('users')
      .doc(bob.uid)
      .collection('private')
      .doc('settings')
      .update({
        fcmTokens: ['valid-token-bob', 'stale-token-bob'],
        updatedAt: now,
      });
    await db
      .collection('users')
      .doc(charlie.uid)
      .collection('private')
      .doc('settings')
      .update({
        preferences: { chatMessage: false },
        fcmTokens: ['charlie-token'],
        updatedAt: now,
      });

    // Test dispatcher directly with injectable FCM sender for stale token pruning + opt-out + zero self-notify
    const sentPayloads: MulticastSendPayload[] = [];
    const fakeSender: FcmMulticastSender = {
      sendMulticast: async (payload) => {
        sentPayloads.push(payload);
        return {
          responses: payload.tokens.map((t) =>
            t === 'stale-token-bob'
              ? { success: false, errorCode: 'messaging/registration-token-not-registered' }
              : { success: true },
          ),
        };
      },
    };

    const dispatchRes = await dispatchGroupNotifications(
      db,
      {
        groupId,
        recipientUids: [alice.uid, bob.uid, charlie.uid],
        actorId: alice.uid,
        category: 'chatMessage',
        title: 'Test',
        body: 'Test Body',
        targetRoute: '/chat/group_main',
      },
      fakeSender,
    );

    // Alice skipped (self-notify), Charlie skipped (category opted out), Bob notified (1 valid, 1 stale pruned)
    expect(dispatchRes.createdCount).toBe(1);
    expect(dispatchRes.skippedCount).toBe(2);
    expect(dispatchRes.sentTokenCount).toBe(1);
    expect(dispatchRes.prunedTokensCount).toBe(1);
    expect(sentPayloads[0]?.tokens).toEqual(['valid-token-bob', 'stale-token-bob']);

    const bobSettingsAfter = await db
      .collection('users')
      .doc(bob.uid)
      .collection('private')
      .doc('settings')
      .get();
    expect(bobSettingsAfter.data()?.fcmTokens).toEqual(['valid-token-bob']);

    // Private chat trigger test: Alice -> Bob DM MUST notify ONLY Bob (NOT Alice, NOT Charlie) and NEVER leak text!
    const { chatId: dmChatId } = await callFunction<{ chatId: string }>(
      'createOrGetPrivateChat',
      { groupId, peerUid: bob.uid },
      alice.idToken,
    );
    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc(dmChatId)
      .collection('messages')
      .doc('dm-msg-secret')
      .set({
        id: 'dm-msg-secret',
        chatId: dmChatId,
        groupId,
        senderId: alice.uid,
        senderDisplayName: 'User alice',
        type: 'text',
        text: 'TOP_SECRET_DM_TEXT_999',
        mediaUrl: null,
        mediaStoragePath: null,
        mediaMimeType: null,
        mediaSizeBytes: null,
        audioDurationSeconds: null,
        pollId: null,
        replyToMessageId: null,
        replyToPreview: null,
        replyToSenderName: null,
        reactions: {},
        readBy: {},
        isPinned: false,
        isEdited: false,
        isDeleted: false,
        isAnonymized: false,
        createdAt: now,
        updatedAt: now,
      });

    const dmNotifs = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('notifications')
        .where('targetRoute', '==', `/chat/${dmChatId}`)
        .get();
      return snap.size >= 1 ? snap.docs.map((d) => d.data()) : null;
    });

    expect(dmNotifs).toHaveLength(1);
    expect(dmNotifs[0]?.recipientUid).toBe(bob.uid);
    expect(JSON.stringify(dmNotifs)).not.toContain('TOP_SECRET_DM_TEXT_999');

    // Restaurant proposed & round created triggers produce HOME-4 activities
    await db.collection('groups').doc(groupId).collection('restaurants').doc('r1').set({
      id: 'r1',
      groupId,
      name: 'Osteria KAFU',
      address: 'Ring 10',
      priceLevel: 2,
      notes: '',
      imageUrls: [],
      imageStoragePaths: [],
      createdBy: alice.uid,
      createdByName: 'User alice',
      createdAt: now,
      updatedAt: now,
    });
    await db.collection('groups').doc(groupId).collection('restaurantRounds').doc('round-1').set({
      id: 'round-1',
      groupId,
      title: 'Samstag Dinner',
      restaurantIds: ['r1', 'r2'],
      closesAt: AdminTimestamp.fromMillis(Date.now() + 3_600_000),
      isClosed: false,
      createdBy: bob.uid,
      createdByName: 'User bob',
      createdAt: now,
      updatedAt: now,
    });

    const restActivities = await waitForCondition(async () => {
      const snap = await db.collection('groups').doc(groupId).collection('activities').get();
      const types = snap.docs.map((d) => d.data().type);
      return types.includes('restaurant_proposed') && types.includes('restaurant_round_created')
        ? types
        : null;
    });
    expect(restActivities).toContain('restaurant_proposed');
    expect(restActivities).toContain('restaurant_round_created');
  });

  it('dispatches due EVT-6 24h/2h event reminders, resets sent flags on startAt change, skips deleted events, and dispatches kickoff reminders', async () => {
    const { groupId, alice, bob, charlie } = await setupTwoMemberGroup();
    expect(bob.uid).toBeTruthy();
    const db = getAdminFirestore();
    const now = AdminTimestamp.now();
    const start1 = AdminTimestamp.fromMillis(Date.now() + 48 * 60 * 60 * 1000);

    // Create future event -> trigger builds eventReminders with h24Sent: false, h2Sent: false
    const eventRef = db.collection('groups').doc(groupId).collection('events').doc('evt-rem-1');
    await eventRef.set({
      id: 'evt-rem-1',
      groupId,
      title: 'KAFU Bowling',
      description: 'Strike!',
      category: 'other',
      startAt: start1,
      location: 'Bowling Center',
      budgetCents: null,
      createdBy: alice.uid,
      createdByName: 'User alice',
      reminders: null,
      createdAt: now,
      updatedAt: now,
    });

    // Charlie declines the event -> should NOT receive eventReminder
    await eventRef.collection('responses').doc(charlie.uid).set({
      uid: charlie.uid,
      status: 'declined',
      updatedAt: now,
    });

    const reminderRef = db
      .collection('groups')
      .doc(groupId)
      .collection('eventReminders')
      .doc('evt-rem-1');

    const initialRem = await waitForCondition(async () => {
      const snap = await reminderRef.get();
      return snap.exists && snap.data()?.h24Sent === false ? snap.data() : null;
    });
    expect(initialRem.h2Sent).toBe(false);

    // Simulate time advancing past h24At (23h before start1)
    const at23hBefore = AdminTimestamp.fromMillis(start1.toMillis() - 23 * 60 * 60 * 1000);
    const runH24 = await processDueEventReminders(db, at23hBefore);
    expect(runH24.processedH24).toBe(1);
    expect(runH24.processedH2).toBe(0);
    expect(runH24.notificationsCreated).toBe(2); // Alice & Bob (Charlie declined!)

    // Editing a non-time field (location) MUST preserve h24Sent: true and h24Status: 'sent'
    await eventRef.update({ location: 'Bowling Arena Neu', updatedAt: AdminTimestamp.now() });
    await new Promise((resolve) => setTimeout(resolve, 600));
    const remAfterLocationEdit = (await reminderRef.get()).data();
    expect(remAfterLocationEdit?.h24Sent).toBe(true);
    expect(remAfterLocationEdit?.h24Status).toBe('sent');
    expect(remAfterLocationEdit?.h2Sent).toBe(false);

    // Repeated run at same time -> 0 duplicates (idempotent!)
    const runH24Again = await processDueEventReminders(db, at23hBefore);
    expect(runH24Again.processedH24).toBe(0);
    expect(runH24Again.notificationsCreated).toBe(0);

    // Simulate time advancing past h2At (1h before start1) -> h2 fires!
    const at1hBefore = AdminTimestamp.fromMillis(start1.toMillis() - 1 * 60 * 60 * 1000);
    const runH2 = await processDueEventReminders(db, at1hBefore);
    expect(runH2.processedH2).toBe(1);
    expect(runH2.notificationsCreated).toBe(2);

    // Update event startAt far into the future -> onEventWritten MUST reset h24Sent & h2Sent to false!
    const start2 = AdminTimestamp.fromMillis(Date.now() + 120 * 60 * 60 * 1000);
    await eventRef.update({ startAt: start2, updatedAt: AdminTimestamp.now() });

    const resetRem = await waitForCondition(async () => {
      const snap = await reminderRef.get();
      return snap.data()?.h24Sent === false && snap.data()?.h2Sent === false ? snap.data() : null;
    });
    expect(resetRem.h24Status).toBe('scheduled');
    expect(resetRem.h2Status).toBe('scheduled');

    // Delete event -> cancelled: true -> processDueEventReminders skips it completely
    await eventRef.delete();
    await waitForCondition(async () => {
      const snap = await reminderRef.get();
      return snap.data()?.cancelled === true ? snap.data() : null;
    });

    const atStart2Minus1h = AdminTimestamp.fromMillis(start2.toMillis() - 60 * 60 * 1000);
    const runAfterDelete = await processDueEventReminders(db, atStart2Minus1h);
    expect(runAfterDelete.processedH24).toBe(0);
    expect(runAfterDelete.processedH2).toBe(0);
    expect(runAfterDelete.notificationsCreated).toBe(0);

    // Match kickoff reminder within 30 minutes
    const soonKickoff = AdminTimestamp.fromMillis(Date.now() + 15 * 60 * 1000);
    await db.collection('footballMatches').doc('m-soon').set({
      id: 'm-soon',
      competitionId: 'champions_league',
      competitionName: 'Champions League',
      season: '2026',
      matchday: 4,
      homeTeam: 'Real',
      awayTeam: 'Bayern',
      homeCrestUrl: null,
      awayCrestUrl: null,
      kickoffAt: soonKickoff,
      status: 'scheduled',
      homeGoals90: null,
      awayGoals90: null,
      source: 'api',
      updatedAt: now,
    });

    const kickoffRun1 = await processDueKickoffReminders(db, AdminTimestamp.now());
    expect(kickoffRun1.processedMatches).toBe(1);
    expect(kickoffRun1.notificationsCreated).toBe(3); // Alice, Bob, Charlie

    // Second run is idempotent -> 0 duplicates
    const kickoffRun2 = await processDueKickoffReminders(db, AdminTimestamp.now());
    expect(kickoffRun2.processedMatches).toBe(0);
    expect(kickoffRun2.notificationsCreated).toBe(0);
  });

  it('dispatches invitation, eventChange, pollCreated (group & private isolation), and group chatMessage notifications without self-notify or secret leaks', async () => {
    const { groupId, alice, bob, charlie } = await setupTwoMemberGroup();
    const db = getAdminFirestore();
    const now = AdminTimestamp.now();

    // 1. Invitation notification: Alice creates a new invite -> Bob & Charlie notified, NOT Alice; code NEVER leaked!
    const createdInv = await callFunction<{ code: string; codeHash: string }>(
      'createInvitation',
      { groupId },
      alice.idToken,
    );
    const invNotifs = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('notifications')
        .where('category', '==', 'invitation')
        .get();
      // Setup already created 1 invitation before Bob/Charlie joined; new invite adds 2 notifications (Bob & Charlie)
      return snap.size >= 2 ? snap.docs.map((d) => d.data()) : null;
    });
    expect(invNotifs.map((n) => n.recipientUid).sort()).toEqual([bob.uid, charlie.uid].sort());
    expect(invNotifs.every((n) => n.targetRoute === '/kafu/group-management')).toBe(true);
    expect(JSON.stringify(invNotifs)).not.toContain(createdInv.code);
    expect(JSON.stringify(invNotifs)).not.toContain(createdInv.codeHash);

    // 2. Group chatMessage notification: Alice sends message -> Bob & Charlie notified, NOT Alice, raw text NOT leaked!
    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('grp-msg-1')
      .set({
        id: 'grp-msg-1',
        chatId: 'group_main',
        groupId,
        senderId: alice.uid,
        senderDisplayName: 'User alice',
        type: 'text',
        text: 'PRIVATE_GROUP_TEXT_DO_NOT_LEAK_777',
        mediaUrl: null,
        mediaStoragePath: null,
        mediaMimeType: null,
        mediaSizeBytes: null,
        audioDurationSeconds: null,
        pollId: null,
        replyToMessageId: null,
        replyToPreview: null,
        replyToSenderName: null,
        reactions: {},
        readBy: {},
        isPinned: false,
        isEdited: false,
        isDeleted: false,
        isAnonymized: false,
        createdAt: now,
        updatedAt: now,
      });

    const grpChatNotifs = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('notifications')
        .where('category', '==', 'chatMessage')
        .where('targetRoute', '==', '/chat/group_main')
        .get();
      return snap.size === 2 ? snap.docs.map((d) => d.data()) : null;
    });
    expect(grpChatNotifs.map((n) => n.recipientUid).sort()).toEqual([bob.uid, charlie.uid].sort());
    expect(JSON.stringify(grpChatNotifs)).not.toContain('PRIVATE_GROUP_TEXT_DO_NOT_LEAK_777');

    // 3. pollCreated: group poll notifies Bob & Charlie; private chat poll notifies ONLY Bob (never Charlie!)
    await db.collection('groups').doc(groupId).collection('polls').doc('poll-grp').set({
      id: 'poll-grp',
      groupId,
      chatId: 'group_main',
      question: 'Pizza oder Burger?',
      options: [
        { id: 'opt1', label: 'Pizza' },
        { id: 'opt2', label: 'Burger' },
      ],
      createdBy: alice.uid,
      isClosed: false,
      createdAt: now,
      updatedAt: now,
    });

    const grpPollNotifs = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('notifications')
        .where('category', '==', 'pollCreated')
        .where('targetRoute', '==', '/chat/group_main')
        .get();
      return snap.size === 2 ? snap.docs.map((d) => d.data()) : null;
    });
    expect(grpPollNotifs.map((n) => n.recipientUid).sort()).toEqual([bob.uid, charlie.uid].sort());

    const { chatId: dmChatId } = await callFunction<{ chatId: string }>(
      'createOrGetPrivateChat',
      { groupId, peerUid: bob.uid },
      alice.idToken,
    );
    await db.collection('groups').doc(groupId).collection('polls').doc('poll-dm').set({
      id: 'poll-dm',
      groupId,
      chatId: dmChatId,
      question: 'SECRET_DM_POLL_QUESTION_42',
      options: [
        { id: 'opt1', label: 'Ja' },
        { id: 'opt2', label: 'Nein' },
      ],
      createdBy: alice.uid,
      isClosed: false,
      createdAt: now,
      updatedAt: now,
    });

    const dmPollNotifs = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('notifications')
        .where('category', '==', 'pollCreated')
        .where('targetRoute', '==', `/chat/${dmChatId}`)
        .get();
      return snap.size >= 1 ? snap.docs.map((d) => d.data()) : null;
    });
    expect(dmPollNotifs).toHaveLength(1);
    expect(dmPollNotifs[0]?.recipientUid).toBe(bob.uid);
    expect(JSON.stringify(dmPollNotifs)).not.toContain('SECRET_DM_POLL_QUESTION_42');

    // 4. eventChange: create -> Bob & Charlie notified ONCE (zero duplicate from reminders mirror write); delete -> /events
    const eventRef = db.collection('groups').doc(groupId).collection('events').doc('evt-notif-1');
    await eventRef.set({
      id: 'evt-notif-1',
      groupId,
      title: 'KAFU Kino',
      description: 'Filmabend',
      category: 'other',
      startAt: AdminTimestamp.fromMillis(Date.now() + 72 * 60 * 60 * 1000),
      location: 'Kino Mitte',
      budgetCents: null,
      createdBy: alice.uid,
      createdByName: 'User alice',
      reminders: null,
      createdAt: now,
      updatedAt: now,
    });

    // Wait for reminders mirror write to settle as well
    await waitForCondition(async () => {
      const snap = await eventRef.get();
      return snap.data()?.reminders != null ? true : null;
    });
    await new Promise((resolve) => setTimeout(resolve, 400));

    const eventCreateNotifs = (
      await db
        .collection('groups')
        .doc(groupId)
        .collection('notifications')
        .where('category', '==', 'eventChange')
        .where('targetRoute', '==', '/events/evt-notif-1')
        .get()
    ).docs.map((d) => d.data());
    expect(eventCreateNotifs).toHaveLength(2);
    expect(eventCreateNotifs.map((n) => n.recipientUid).sort()).toEqual(
      [bob.uid, charlie.uid].sort(),
    );

    await eventRef.delete();
    const eventDeleteNotifs = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('notifications')
        .where('category', '==', 'eventChange')
        .where('targetRoute', '==', '/events')
        .get();
      return snap.size === 2 ? snap.docs.map((d) => d.data()) : null;
    });
    expect(eventDeleteNotifs.map((n) => n.recipientUid).sort()).toEqual(
      [bob.uid, charlie.uid].sort(),
    );
  });
});
