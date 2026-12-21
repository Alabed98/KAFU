import { getApps as getAdminApps, initializeApp as initializeAdminApp } from 'firebase-admin/app';
import { getFirestore as getAdminFirestore, Timestamp as AdminTimestamp } from 'firebase-admin/firestore';
import { getStorage as getAdminStorage } from 'firebase-admin/storage';
import { deleteApp, initializeApp as initializeClientApp } from 'firebase/app';
import { connectAuthEmulator, getAuth as getClientAuth, signInWithEmailAndPassword } from 'firebase/auth';
import {
  collection,
  connectFirestoreEmulator,
  doc,
  getFirestore as getClientFirestore,
  onSnapshot,
  setDoc,
  Timestamp as ClientTimestamp,
} from 'firebase/firestore';
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';
import {
  computeEventReminders,
  REMINDER_24H_MS,
  REMINDER_2H_MS,
  remindersAlreadyMatch,
} from '../src/events/reminderLogic';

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

interface CallableErrorBody {
  error?: {
    status?: string;
    message?: string;
  };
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
      body: JSON.stringify({
        email,
        password: TEST_PASSWORD,
        returnSecureToken: true,
      }),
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
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
  };
  if (idToken) {
    headers.Authorization = `Bearer ${idToken}`;
  }

  const response = await fetch(`${FUNCTIONS_BASE_URL}/${functionName}`, {
    method: 'POST',
    headers,
    body: JSON.stringify({ data }),
  });

  const body = (await response.json()) as { result?: TResponse } & CallableErrorBody;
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
  timeoutMs = 10_000,
  intervalMs = 150,
): Promise<T> {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    const result = await check();
    if (result !== null && result !== undefined) {
      return result;
    }
    await new Promise((resolve) => setTimeout(resolve, intervalMs));
  }
  throw new Error(`Condition not met within ${timeoutMs}ms`);
}

describe('EVT-6 Pure Reminder Calculation (Unit)', () => {
  it('computes UTC -24h and -2h reminders with accurate scheduled/past status', () => {
    const now = new Date('2026-12-10T10:00:00.000Z');

    // Event 48h in the future -> both scheduled
    const future48h = new Date(now.getTime() + 48 * 60 * 60 * 1000);
    const resFuture = computeEventReminders(future48h, now);
    expect(resFuture.h24At.getTime()).toBe(future48h.getTime() - REMINDER_24H_MS);
    expect(resFuture.h2At.getTime()).toBe(future48h.getTime() - REMINDER_2H_MS);
    expect(resFuture.h24Status).toBe('scheduled');
    expect(resFuture.h2Status).toBe('scheduled');

    // Event 10h in the future -> 24h is past, 2h is scheduled
    const future10h = new Date(now.getTime() + 10 * 60 * 60 * 1000);
    const res10h = computeEventReminders(future10h, now);
    expect(res10h.h24Status).toBe('past');
    expect(res10h.h2Status).toBe('scheduled');

    // Event 1h in the future -> both past
    const future1h = new Date(now.getTime() + 1 * 60 * 60 * 1000);
    const res1h = computeEventReminders(future1h, now);
    expect(res1h.h24Status).toBe('past');
    expect(res1h.h2Status).toBe('past');

    // Exact boundary (now === h24At) -> past
    const exact24h = new Date(now.getTime() + REMINDER_24H_MS);
    expect(computeEventReminders(exact24h, now).h24Status).toBe('past');

    // Loop prevention equality check
    expect(
      remindersAlreadyMatch(
        {
          h24AtMillis: resFuture.h24At.getTime(),
          h2AtMillis: resFuture.h2At.getTime(),
          h24Status: resFuture.h24Status,
          h2Status: resFuture.h2Status,
        },
        resFuture,
      ),
    ).toBe(true);
    expect(remindersAlreadyMatch(null, resFuture)).toBe(false);
  });
});

describe('Phase 2 Cloud Functions, Triggers & Real-Time Two-Client Sync (europe-west3)', () => {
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

  it('initializes group_main on createGroup, ensures group_main, and creates canonical private chats', async () => {
    const alice = await createTestUser('alice');
    const bob = await createTestUser('bob');
    const outsider = await createTestUser('outsider');

    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'Phase2 Crew' },
      alice.idToken,
    );

    const db = getAdminFirestore();
    const initialGroupChat = await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .get();
    expect(initialGroupChat.exists).toBe(true);
    expect(initialGroupChat.data()?.type).toBe('group');

    // Delete group_main manually to prove ensureGroupChat recreates it safely for members
    await initialGroupChat.ref.delete();

    const ensured = await callFunction<{ chatId: string; type: string; groupId: string }>(
      'ensureGroupChat',
      { groupId },
      alice.idToken,
    );
    expect(ensured.chatId).toBe('group_main');
    expect(ensured.type).toBe('group');
    expect(ensured.groupId).toBe(groupId);

    // Non-member rejected on ensureGroupChat
    await expect(
      callFunction('ensureGroupChat', { groupId }, outsider.idToken),
    ).rejects.toMatchObject({ status: 'PERMISSION_DENIED' });

    // Invite Bob to the group
    const invite = await callFunction<{ code: string }>(
      'createInvitation',
      { groupId },
      alice.idToken,
    );
    await callFunction('joinGroupByInvite', { code: invite.code }, bob.idToken);

    // Self-chat rejected
    await expect(
      callFunction('createOrGetPrivateChat', { groupId, peerUid: alice.uid }, alice.idToken),
    ).rejects.toMatchObject({ status: 'INVALID_ARGUMENT' });

    // Private chat with non-member rejected
    await expect(
      callFunction('createOrGetPrivateChat', { groupId, peerUid: outsider.uid }, alice.idToken),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });

    // Non-member caller rejected
    await expect(
      callFunction('createOrGetPrivateChat', { groupId, peerUid: alice.uid }, outsider.idToken),
    ).rejects.toMatchObject({ status: 'PERMISSION_DENIED' });

    // Alice & Bob get the exact same canonical dm_<min>_<max> chatId
    const expectedOrder = [alice.uid, bob.uid].sort();
    const expectedChatId = `dm_${expectedOrder[0]}_${expectedOrder[1]}`;

    const fromAlice = await callFunction<{ chatId: string }>(
      'createOrGetPrivateChat',
      { groupId, peerUid: bob.uid },
      alice.idToken,
    );
    const fromBob = await callFunction<{ chatId: string }>(
      'createOrGetPrivateChat',
      { groupId, peerUid: alice.uid },
      bob.idToken,
    );

    expect(fromAlice.chatId).toBe(expectedChatId);
    expect(fromBob.chatId).toBe(expectedChatId);

    const dmDoc = await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc(expectedChatId)
      .get();
    expect(dmDoc.exists).toBe(true);
    expect(dmDoc.data()?.type).toBe('private');
    expect(dmDoc.data()?.participantIds).toEqual(expectedOrder);
  });

  it('runs EVT-6 reminder create/update/delete hooks and HOME-4 activity triggers without leaking private chats', async () => {
    const alice = await createTestUser('alice');
    const bob = await createTestUser('bob');

    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'Triggers Crew' },
      alice.idToken,
    );
    const invite = await callFunction<{ code: string }>(
      'createInvitation',
      { groupId },
      alice.idToken,
    );
    await callFunction('joinGroupByInvite', { code: invite.code }, bob.idToken);

    const { chatId: dmChatId } = await callFunction<{ chatId: string }>(
      'createOrGetPrivateChat',
      { groupId, peerUid: bob.uid },
      alice.idToken,
    );

    const db = getAdminFirestore();
    const now = AdminTimestamp.now();
    const start1 = AdminTimestamp.fromMillis(Date.now() + 72 * 60 * 60 * 1000);
    const start2 = AdminTimestamp.fromMillis(Date.now() + 120 * 60 * 60 * 1000);

    // 1. Create event -> triggers EVT-6 reminder schedule + HOME-4 event_created activity
    const eventRef = db.collection('groups').doc(groupId).collection('events').doc('evt-sync-1');
    await eventRef.set({
      id: 'evt-sync-1',
      groupId,
      title: 'KAFU Grillabend',
      description: 'Alle kommen vorbei',
      category: 'privateEvent',
      startAt: start1,
      location: 'Stadtpark',
      budgetCents: 2000,
      createdBy: alice.uid,
      createdByName: 'User alice',
      reminders: null,
      createdAt: now,
      updatedAt: now,
    });

    const reminderSnap1 = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('eventReminders')
        .doc('evt-sync-1')
        .get();
      return snap.exists ? snap : null;
    });

    expect(reminderSnap1.data()?.cancelled).toBe(false);
    expect(reminderSnap1.data()?.h24Status).toBe('scheduled');
    expect(reminderSnap1.data()?.h2Status).toBe('scheduled');
    expect(reminderSnap1.data()?.h24At.toMillis()).toBe(start1.toMillis() - REMINDER_24H_MS);
    expect(reminderSnap1.data()?.h2At.toMillis()).toBe(start1.toMillis() - REMINDER_2H_MS);

    // Event doc itself has mirrored reminders
    const updatedEventSnap = await waitForCondition(async () => {
      const snap = await eventRef.get();
      return snap.data()?.reminders ? snap : null;
    });
    expect(updatedEventSnap.data()?.reminders?.h24At.toMillis()).toBe(
      start1.toMillis() - REMINDER_24H_MS,
    );

    // 2. Update event startAt -> reminder schedule updates cleanly
    await eventRef.update({ startAt: start2, updatedAt: AdminTimestamp.now() });
    const reminderSnap2 = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('eventReminders')
        .doc('evt-sync-1')
        .get();
      return snap.data()?.h24At?.toMillis() === start2.toMillis() - REMINDER_24H_MS ? snap : null;
    });
    expect(reminderSnap2.data()?.h2At.toMillis()).toBe(start2.toMillis() - REMINDER_2H_MS);

    // 3. Event RSVP "going" creates activity; "maybe" does not
    await eventRef.collection('responses').doc(bob.uid).set({
      uid: bob.uid,
      status: 'maybe',
      updatedAt: AdminTimestamp.now(),
    });
    await eventRef.collection('responses').doc(bob.uid).set({
      uid: bob.uid,
      status: 'going',
      updatedAt: AdminTimestamp.now(),
    });

    // 4. Group poll + group chat text & image messages create activities
    await db.collection('groups').doc(groupId).collection('polls').doc('poll-1').set({
      id: 'poll-1',
      groupId,
      chatId: 'group_main',
      question: 'Wann starten wir?',
      options: [
        { id: 'o1', label: '18:00' },
        { id: 'o2', label: '19:00' },
      ],
      createdBy: alice.uid,
      isClosed: false,
      createdAt: now,
      updatedAt: now,
    });

    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('gmsg-1')
      .set({
        id: 'gmsg-1',
        chatId: 'group_main',
        groupId,
        senderId: alice.uid,
        senderDisplayName: 'User alice',
        type: 'text',
        text: 'Hallo Gruppe!',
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

    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('gmsg-2')
      .set({
        id: 'gmsg-2',
        chatId: 'group_main',
        groupId,
        senderId: bob.uid,
        senderDisplayName: 'User bob',
        type: 'image',
        text: '',
        mediaUrl: 'https://example.com/photo.jpg',
        mediaStoragePath: `groups/${groupId}/chats/group_main/gmsg-2/photo.jpg`,
        mediaMimeType: 'image/jpeg',
        mediaSizeBytes: 1234,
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

    // 5. Private chat messages (text + image) MUST NEVER create activities
    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc(dmChatId)
      .collection('messages')
      .doc('dm-secret-1')
      .set({
        id: 'dm-secret-1',
        chatId: dmChatId,
        groupId,
        senderId: alice.uid,
        senderDisplayName: 'User alice',
        type: 'text',
        text: 'STRENG GEHEIM PRIVAT',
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

    // Wait for all 5 expected group activities
    const activities = await waitForCondition(async () => {
      const snap = await db.collection('groups').doc(groupId).collection('activities').get();
      return snap.size >= 5 ? snap.docs.map((d) => d.data()) : null;
    });

    const activityTypes = activities.map((a) => a.type).sort();
    expect(activityTypes).toEqual([
      'chat_media',
      'chat_message',
      'event_created',
      'event_rsvp',
      'poll_created',
    ]);

    // Verify private chat content/target NEVER appeared in activities
    expect(JSON.stringify(activities)).not.toContain('STRENG GEHEIM');
    expect(JSON.stringify(activities)).not.toContain('dm-secret-1');
    expect(JSON.stringify(activities)).not.toContain(dmChatId);

    // 6. Delete event -> reminder schedule marked cancelled
    await eventRef.delete();
    const cancelledSnap = await waitForCondition(async () => {
      const snap = await db
        .collection('groups')
        .doc(groupId)
        .collection('eventReminders')
        .doc('evt-sync-1')
        .get();
      return snap.data()?.cancelled === true ? snap : null;
    });
    expect(cancelledSnap.data()?.h24Status).toBe('cancelled');
    expect(cancelledSnap.data()?.h2Status).toBe('cancelled');
  });

  it('anonymizes user chat messages and deletes uploaded chat media on AUTH-3 deleteAccount', async () => {
    const alice = await createTestUser('alice');
    const bob = await createTestUser('bob');

    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'AUTH3 Crew' },
      alice.idToken,
    );
    const invite = await callFunction<{ code: string }>(
      'createInvitation',
      { groupId },
      alice.idToken,
    );
    await callFunction('joinGroupByInvite', { code: invite.code }, bob.idToken);

    const { chatId: dmChatId } = await callFunction<{ chatId: string }>(
      'createOrGetPrivateChat',
      { groupId, peerUid: bob.uid },
      alice.idToken,
    );

    const db = getAdminFirestore();
    const now = AdminTimestamp.now();
    const mediaPath = `groups/${groupId}/chats/group_main/bob-img-1/pic.png`;

    // Upload real file into Storage emulator for Bob
    const bucket = getAdminStorage().bucket(`${PROJECT_ID}.appspot.com`);
    await bucket.file(mediaPath).save(Buffer.from([0x89, 0x50, 0x4e, 0x47]), {
      contentType: 'image/png',
      metadata: { metadata: { uploaderUid: bob.uid } },
    });
    const [existsBefore] = await bucket.file(mediaPath).exists();
    expect(existsBefore).toBe(true);

    // Seed Bob's text message, Bob's media-only message, Bob's DM message, and Alice's message
    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('bob-txt-1')
      .set({
        id: 'bob-txt-1',
        chatId: 'group_main',
        groupId,
        senderId: bob.uid,
        senderDisplayName: 'User bob',
        type: 'text',
        text: 'Bis bald Leute!',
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

    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('bob-img-1')
      .set({
        id: 'bob-img-1',
        chatId: 'group_main',
        groupId,
        senderId: bob.uid,
        senderDisplayName: 'User bob',
        type: 'image',
        text: '',
        mediaUrl: 'https://example.com/bob.png',
        mediaStoragePath: mediaPath,
        mediaMimeType: 'image/png',
        mediaSizeBytes: 4,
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

    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc(dmChatId)
      .collection('messages')
      .doc('bob-dm-1')
      .set({
        id: 'bob-dm-1',
        chatId: dmChatId,
        groupId,
        senderId: bob.uid,
        senderDisplayName: 'User bob',
        type: 'text',
        text: 'Private Nachricht von Bob',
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

    await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('alice-txt-1')
      .set({
        id: 'alice-txt-1',
        chatId: 'group_main',
        groupId,
        senderId: alice.uid,
        senderDisplayName: 'User alice',
        type: 'text',
        text: 'Alices Nachricht bleibt unberührt',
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

    // Alice (sole admin) attempting deleteAccount fails BEFORE touching her messages
    await expect(callFunction('deleteAccount', {}, alice.idToken)).rejects.toMatchObject({
      status: 'FAILED_PRECONDITION',
    });
    const aliceMsgStillIntact = await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('alice-txt-1')
      .get();
    expect(aliceMsgStillIntact.data()?.senderId).toBe(alice.uid);
    expect(aliceMsgStillIntact.data()?.isAnonymized).toBe(false);

    // Bob deletes his account
    const result = await callFunction<{ deleted: boolean }>('deleteAccount', {}, bob.idToken);
    expect(result).toEqual({ deleted: true });

    // Bob's text message is anonymized while preserving conversation text
    const bobTxtAfter = await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('bob-txt-1')
      .get();
    expect(bobTxtAfter.data()?.senderId).toBe('deleted_user');
    expect(bobTxtAfter.data()?.senderDisplayName).toBe('Gelöschtes Mitglied');
    expect(bobTxtAfter.data()?.isAnonymized).toBe(true);
    expect(bobTxtAfter.data()?.text).toBe('Bis bald Leute!');

    // Bob's media-only message is anonymized & media metadata cleared
    const bobImgAfter = await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('bob-img-1')
      .get();
    expect(bobImgAfter.data()?.senderId).toBe('deleted_user');
    expect(bobImgAfter.data()?.senderDisplayName).toBe('Gelöschtes Mitglied');
    expect(bobImgAfter.data()?.isAnonymized).toBe(true);
    expect(bobImgAfter.data()?.text).toBe('[Medien entfernt]');
    expect(bobImgAfter.data()?.mediaUrl).toBeNull();
    expect(bobImgAfter.data()?.mediaStoragePath).toBeNull();
    expect(bobImgAfter.data()?.mediaMimeType).toBeNull();
    expect(bobImgAfter.data()?.mediaSizeBytes).toBeNull();

    // Bob's DM message is also anonymized
    const bobDmAfter = await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc(dmChatId)
      .collection('messages')
      .doc('bob-dm-1')
      .get();
    expect(bobDmAfter.data()?.senderId).toBe('deleted_user');
    expect(bobDmAfter.data()?.isAnonymized).toBe(true);

    // Bob's uploaded chat media file is deleted from Storage emulator
    const [existsAfter] = await bucket.file(mediaPath).exists();
    expect(existsAfter).toBe(false);

    // Alice's message remains untouched
    const aliceMsgAfter = await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc('group_main')
      .collection('messages')
      .doc('alice-txt-1')
      .get();
    expect(aliceMsgAfter.data()?.senderId).toBe(alice.uid);
    expect(aliceMsgAfter.data()?.isAnonymized).toBe(false);
  });

  it('delivers real-time snapshots across two authenticated clients (chat message, event, RSVP, activity)', async () => {
    const alice = await createTestUser('sync_alice');
    const bob = await createTestUser('sync_bob');

    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'Realtime Crew' },
      alice.idToken,
    );
    const invite = await callFunction<{ code: string }>(
      'createInvitation',
      { groupId },
      alice.idToken,
    );
    await callFunction('joinGroupByInvite', { code: invite.code }, bob.idToken);

    const appAlice = initializeClientApp(
      { apiKey: 'fake-api-key', projectId: PROJECT_ID },
      `client-alice-${Date.now()}`,
    );
    const appBob = initializeClientApp(
      { apiKey: 'fake-api-key', projectId: PROJECT_ID },
      `client-bob-${Date.now()}`,
    );

    const unsubscribers: Array<() => void> = [];

    try {
      const authAlice = getClientAuth(appAlice);
      const authBob = getClientAuth(appBob);
      connectAuthEmulator(authAlice, AUTH_EMULATOR_URL, { disableWarnings: true });
      connectAuthEmulator(authBob, AUTH_EMULATOR_URL, { disableWarnings: true });

      const dbAlice = getClientFirestore(appAlice);
      const dbBob = getClientFirestore(appBob);
      connectFirestoreEmulator(dbAlice, '127.0.0.1', 8080);
      connectFirestoreEmulator(dbBob, '127.0.0.1', 8080);

      await Promise.all([
        signInWithEmailAndPassword(authAlice, alice.email, TEST_PASSWORD),
        signInWithEmailAndPassword(authBob, bob.email, TEST_PASSWORD),
      ]);

      // Set up real-time snapshot listeners on BOTH clients
      const bobReceivedMessages: string[] = [];
      const bobReceivedEvents: string[] = [];
      const bobReceivedActivities: string[] = [];
      const aliceReceivedRsvps: string[] = [];

      unsubscribers.push(
        onSnapshot(
          collection(dbBob, 'groups', groupId, 'chats', 'group_main', 'messages'),
          (snap) => {
            for (const d of snap.docs) {
              const text = String(d.data().text ?? '');
              if (text && !bobReceivedMessages.includes(text)) {
                bobReceivedMessages.push(text);
              }
            }
          },
        ),
      );

      unsubscribers.push(
        onSnapshot(collection(dbBob, 'groups', groupId, 'events'), (snap) => {
          for (const d of snap.docs) {
            const title = String(d.data().title ?? '');
            if (title && !bobReceivedEvents.includes(title)) {
              bobReceivedEvents.push(title);
            }
          }
        }),
      );

      unsubscribers.push(
        onSnapshot(collection(dbBob, 'groups', groupId, 'activities'), (snap) => {
          for (const d of snap.docs) {
            const type = String(d.data().type ?? '');
            if (type && !bobReceivedActivities.includes(type)) {
              bobReceivedActivities.push(type);
            }
          }
        }),
      );

      unsubscribers.push(
        onSnapshot(
          collection(dbAlice, 'groups', groupId, 'events', 'live-evt-1', 'responses'),
          (snap) => {
            for (const d of snap.docs) {
              const status = `${d.id}:${String(d.data().status ?? '')}`;
              if (!aliceReceivedRsvps.includes(status)) {
                aliceReceivedRsvps.push(status);
              }
            }
          },
        ),
      );

      const now = ClientTimestamp.now();

      // Client Alice writes a real chat message (passes Firestore security rules!)
      await setDoc(
        doc(dbAlice, 'groups', groupId, 'chats', 'group_main', 'messages', 'live-msg-1'),
        {
          id: 'live-msg-1',
          chatId: 'group_main',
          groupId,
          senderId: alice.uid,
          senderDisplayName: 'User sync_alice',
          type: 'text',
          text: 'Live Sync Nachricht!',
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
          readBy: { [alice.uid]: now },
          isPinned: false,
          isEdited: false,
          isDeleted: false,
          isAnonymized: false,
          createdAt: now,
          updatedAt: now,
        },
      );

      // Client Alice creates a real event (passes Firestore security rules!)
      await setDoc(doc(dbAlice, 'groups', groupId, 'events', 'live-evt-1'), {
        id: 'live-evt-1',
        groupId,
        title: 'Live Sync Treffen',
        description: 'Echtzeit-Test',
        category: 'downtown',
        startAt: ClientTimestamp.fromMillis(Date.now() + 48 * 60 * 60 * 1000),
        location: 'Marktplatz',
        budgetCents: null,
        createdBy: alice.uid,
        createdByName: 'User sync_alice',
        reminders: null,
        createdAt: now,
        updatedAt: now,
      });

      // Wait until Client Bob receives both live snapshots
      await waitForCondition(async () =>
        bobReceivedMessages.includes('Live Sync Nachricht!') &&
        bobReceivedEvents.includes('Live Sync Treffen')
          ? true
          : null,
      );

      // Client Bob responds "going" to Alice's event
      await setDoc(
        doc(dbBob, 'groups', groupId, 'events', 'live-evt-1', 'responses', bob.uid),
        {
          uid: bob.uid,
          status: 'going',
          updatedAt: ClientTimestamp.now(),
        },
      );

      // Wait until Client Alice receives Bob's RSVP live AND Client Bob receives server activities live
      await waitForCondition(async () =>
        aliceReceivedRsvps.includes(`${bob.uid}:going`) &&
        bobReceivedActivities.includes('chat_message') &&
        bobReceivedActivities.includes('event_created') &&
        bobReceivedActivities.includes('event_rsvp')
          ? true
          : null,
      );

      expect(bobReceivedMessages).toContain('Live Sync Nachricht!');
      expect(bobReceivedEvents).toContain('Live Sync Treffen');
      expect(aliceReceivedRsvps).toContain(`${bob.uid}:going`);
      expect(bobReceivedActivities).toEqual(
        expect.arrayContaining(['chat_message', 'event_created', 'event_rsvp']),
      );
    } finally {
      for (const unsub of unsubscribers) {
        unsub();
      }
      await Promise.all([deleteApp(appAlice), deleteApp(appBob)]);
    }
  });
});
