import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  setDoc,
  Timestamp,
  updateDoc,
  where,
} from 'firebase/firestore';
import { deleteObject, getBytes, ref, uploadBytes } from 'firebase/storage';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';

const PROJECT_ID = 'demo-kafu-local';
const FIRESTORE_RULES_PATH = resolve(__dirname, '../../firestore.rules');
const STORAGE_RULES_PATH = resolve(__dirname, '../../storage.rules');
const SMALL_PNG = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const OVER_10_MB = new Uint8Array(10 * 1024 * 1024 + 1);

describe('Phase 3 Firestore & Cloud Storage Security Rules', () => {
  let testEnv: RulesTestEnvironment;

  beforeAll(async () => {
    testEnv = await initializeTestEnvironment({
      projectId: PROJECT_ID,
      firestore: {
        host: '127.0.0.1',
        port: 8080,
        rules: readFileSync(FIRESTORE_RULES_PATH, 'utf8'),
      },
      storage: {
        host: '127.0.0.1',
        port: 9199,
        rules: readFileSync(STORAGE_RULES_PATH, 'utf8'),
      },
    });
  });

  afterAll(async () => {
    await testEnv.cleanup();
  });

  beforeEach(async () => {
    await testEnv.clearFirestore();
    await testEnv.clearStorage();

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const now = Timestamp.now();
      const futureKickoff = Timestamp.fromMillis(now.toMillis() + 3 * 60 * 60 * 1000);
      const pastKickoff = Timestamp.fromMillis(now.toMillis() - 3 * 60 * 60 * 1000);
      const futureClose = Timestamp.fromMillis(now.toMillis() + 2 * 60 * 60 * 1000);
      const pastClose = Timestamp.fromMillis(now.toMillis() - 60 * 60 * 1000);

      await setDoc(doc(db, 'groups', 'group-1'), {
        id: 'group-1',
        name: 'KAFU Phase 3',
        photoUrl: null,
        createdBy: 'admin-1',
        memberCount: 3,
        createdAt: now,
        updatedAt: now,
      });

      for (const [uid, role, name] of [
        ['admin-1', 'admin', 'Admin Eins'],
        ['member-1', 'member', 'Mitglied Eins'],
        ['member-2', 'member', 'Mitglied Zwei'],
      ] as const) {
        await setDoc(doc(db, 'groups', 'group-1', 'groupMembers', uid), {
          uid,
          role,
          displayName: name,
          username: uid.replace('-', ''),
          photoUrl: null,
          joinedAt: now,
        });
        await setDoc(doc(db, 'users', uid, 'private', 'settings'), {
          email: `${uid}@kafu.test`,
          notificationsEnabled: true,
          preferences: { chatMessage: true },
          fcmTokens: [],
          updatedAt: now,
        });
      }

      // Seed global football match & standings
      await setDoc(doc(db, 'footballMatches', 'match-future'), {
        id: 'match-future',
        competitionId: 'bundesliga',
        competitionName: 'Bundesliga',
        season: '2026',
        matchday: 10,
        homeTeam: 'FCB',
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

      await setDoc(doc(db, 'footballStandings', 'bundesliga'), {
        competitionId: 'bundesliga',
        competitionName: 'Bundesliga',
        season: '2026',
        rows: [],
        updatedAt: now,
      });

      // Seed predictions: future kickoff (hidden from others) & past kickoff (visible to members)
      await setDoc(doc(db, 'groups', 'group-1', 'footballPredictions', 'match-future_member-1'), {
        id: 'match-future_member-1',
        groupId: 'group-1',
        matchId: 'match-future',
        uid: 'member-1',
        competitionId: 'bundesliga',
        matchday: 10,
        kickoffAt: futureKickoff,
        predictedHomeGoals: 2,
        predictedAwayGoals: 1,
        points: null,
        isExact: null,
        isCorrect: null,
        scoredAt: null,
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'footballPredictions', 'match-past_member-1'), {
        id: 'match-past_member-1',
        groupId: 'group-1',
        matchId: 'match-past',
        uid: 'member-1',
        competitionId: 'bundesliga',
        matchday: 9,
        kickoffAt: pastKickoff,
        predictedHomeGoals: 3,
        predictedAwayGoals: 1,
        points: 5,
        isExact: true,
        isCorrect: true,
        scoredAt: now,
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'leaderboards', 'overall'), {
        scopeId: 'overall',
        groupId: 'group-1',
        scopeType: 'overall',
        competitionId: null,
        matchday: null,
        entries: [],
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'challenges', 'best_matchday'), {
        id: 'best_matchday',
        groupId: 'group-1',
        type: 'best_matchday',
        leaderUid: null,
        leaderDisplayName: null,
        leaderPhotoUrl: null,
        value: 0,
        achievedAt: null,
        meta: {},
        updatedAt: now,
      });

      // Seed restaurants & rounds (open, expired, closed)
      await setDoc(doc(db, 'groups', 'group-1', 'restaurants', 'rest-1'), {
        id: 'rest-1',
        groupId: 'group-1',
        name: 'Trattoria Roma',
        address: 'Hauptstraße 1',
        priceLevel: 2,
        notes: 'Beste Pasta',
        imageUrls: ['https://example.com/pasta.jpg'],
        imageStoragePaths: ['groups/group-1/restaurants/rest-1/pasta.jpg'],
        createdBy: 'member-1',
        createdByName: 'Mitglied Eins',
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'restaurantRounds', 'round-open'), {
        id: 'round-open',
        groupId: 'group-1',
        title: 'Freitag Abendessen',
        restaurantIds: ['rest-1', 'rest-2'],
        closesAt: futureClose,
        isClosed: false,
        createdBy: 'member-1',
        createdByName: 'Mitglied Eins',
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'restaurantRounds', 'round-expired'), {
        id: 'round-expired',
        groupId: 'group-1',
        title: 'Abgelaufene Runde',
        restaurantIds: ['rest-1', 'rest-2'],
        closesAt: pastClose,
        isClosed: false,
        createdBy: 'member-1',
        createdByName: 'Mitglied Eins',
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'restaurantRounds', 'round-closed'), {
        id: 'round-closed',
        groupId: 'group-1',
        title: 'Geschlossene Runde',
        restaurantIds: ['rest-1', 'rest-2'],
        closesAt: futureClose,
        isClosed: true,
        createdBy: 'member-1',
        createdByName: 'Mitglied Eins',
        createdAt: now,
        updatedAt: now,
      });

      // Seed notifications for member-1 and a removed/outsider uid
      await setDoc(doc(db, 'groups', 'group-1', 'notifications', 'notif-m1'), {
        id: 'notif-m1',
        groupId: 'group-1',
        recipientUid: 'member-1',
        actorId: 'member-2',
        category: 'chatMessage',
        title: 'Neue Nachricht',
        body: 'Öffne den Chat.',
        targetRoute: '/chat/dm_member-1_member-2',
        isRead: false,
        createdAt: now,
        updatedAt: now,
      });
      await setDoc(doc(db, 'groups', 'group-1', 'notifications', 'notif-outsider'), {
        id: 'notif-outsider',
        groupId: 'group-1',
        recipientUid: 'outsider-1',
        actorId: 'member-1',
        category: 'eventChange',
        title: 'Altes Event',
        body: 'Details geändert.',
        targetRoute: '/events/e1',
        isRead: false,
        createdAt: now,
        updatedAt: now,
      });
    });
  });

  describe('Football Predictions, Leaderboards, Challenges & Global Data (FB-1..7)', () => {
    it('strictly hides foreign predictions before kickoff and reveals them after kickoff', async () => {
      const member1Db = testEnv.authenticatedContext('member-1').firestore();
      const member2Db = testEnv.authenticatedContext('member-2').firestore();
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();

      // Own prediction before kickoff -> ALLOWED (both existing doc & own query)
      await assertSucceeds(
        getDoc(doc(member1Db, 'groups', 'group-1', 'footballPredictions', 'match-future_member-1')),
      );
      await assertSucceeds(
        getDoc(doc(member2Db, 'groups', 'group-1', 'footballPredictions', 'match-future_member-2')),
      );
      await assertSucceeds(
        getDocs(
          query(
            collection(member1Db, 'groups', 'group-1', 'footballPredictions'),
            where('uid', '==', 'member-1'),
          ),
        ),
      );

      // Foreign prediction BEFORE kickoff -> STRICTLY DENIED (even for group admin & non-existent foreign doc probe!)
      await assertFails(
        getDoc(doc(member2Db, 'groups', 'group-1', 'footballPredictions', 'match-future_member-1')),
      );
      await assertFails(
        getDoc(doc(member2Db, 'groups', 'group-1', 'footballPredictions', 'match-other_member-1')),
      );
      await assertFails(
        getDoc(doc(adminDb, 'groups', 'group-1', 'footballPredictions', 'match-future_member-1')),
      );
      await assertFails(
        getDocs(collection(member2Db, 'groups', 'group-1', 'footballPredictions')),
      );

      // Foreign prediction AFTER kickoff -> ALLOWED for group members, still DENIED for outsider
      await assertSucceeds(
        getDoc(doc(member2Db, 'groups', 'group-1', 'footballPredictions', 'match-past_member-1')),
      );
      await assertSucceeds(
        getDoc(doc(adminDb, 'groups', 'group-1', 'footballPredictions', 'match-past_member-1')),
      );
      await assertSucceeds(
        getDocs(
          query(
            collection(member2Db, 'groups', 'group-1', 'footballPredictions'),
            where('matchId', '==', 'match-past'),
            where('kickoffAt', '<=', Timestamp.fromMillis(Date.now() - 5000)),
          ),
        ),
      );
      await assertFails(
        getDoc(doc(outsiderDb, 'groups', 'group-1', 'footballPredictions', 'match-past_member-1')),
      );
    });

    it('blocks ALL client writes and tampering on predictions, leaderboards, challenges, matches, and standings', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const member1Db = testEnv.authenticatedContext('member-1').firestore();
      const unauthDb = testEnv.unauthenticatedContext().firestore();
      const now = Timestamp.now();

      // Signed-in can read global football docs; unauth cannot; nobody can write
      await assertSucceeds(getDoc(doc(member1Db, 'footballMatches', 'match-future')));
      await assertSucceeds(getDoc(doc(member1Db, 'footballStandings', 'bundesliga')));
      await assertFails(getDoc(doc(unauthDb, 'footballMatches', 'match-future')));
      await assertFails(
        updateDoc(doc(adminDb, 'footballMatches', 'match-future'), { status: 'finished' }),
      );
      await assertFails(
        setDoc(doc(adminDb, 'footballStandings', 'bundesliga'), { rows: [] }),
      );

      // Client prediction write / point tampering denied (even for own uid or admin)
      await assertFails(
        setDoc(doc(member1Db, 'groups', 'group-1', 'footballPredictions', 'match-future_member-1'), {
          points: 999,
          updatedAt: now,
        }),
      );
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'footballPredictions', 'match-past_member-1'), {
          points: 999,
        }),
      );

      // Leaderboards & challenges readable by members, denied for outsiders, 100% server-only writes
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();
      await assertSucceeds(getDoc(doc(member1Db, 'groups', 'group-1', 'leaderboards', 'overall')));
      await assertSucceeds(getDoc(doc(member1Db, 'groups', 'group-1', 'challenges', 'best_matchday')));
      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'leaderboards', 'overall')));
      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'challenges', 'best_matchday')));
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'leaderboards', 'overall'), { entries: [] }),
      );
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'challenges', 'best_matchday'), { value: 999 }),
      );
    });
  });

  describe('Restaurant-Voting Rules (RES-1..3)', () => {
    it('enforces restaurant/round CRUD and strict open-round voting with server closesAt check', async () => {
      const member1Db = testEnv.authenticatedContext('member-1').firestore();
      const member2Db = testEnv.authenticatedContext('member-2').firestore();
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();
      const now = Timestamp.now();

      // Non-member blocked
      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'restaurants', 'rest-1')));
      await assertFails(
        getDoc(doc(outsiderDb, 'groups', 'group-1', 'restaurantRounds', 'round-open')),
      );

      // Member-2 can propose valid restaurant; rejects javascript: URL or invalid priceLevel
      await assertSucceeds(
        setDoc(doc(member2Db, 'groups', 'group-1', 'restaurants', 'rest-2'), {
          id: 'rest-2',
          groupId: 'group-1',
          name: 'Burgerwerk',
          address: 'Marktplatz 5',
          priceLevel: 2,
          notes: 'Gute Pommes',
          imageUrls: [],
          imageStoragePaths: [],
          createdBy: 'member-2',
          createdByName: 'Mitglied Zwei',
          createdAt: now,
          updatedAt: now,
        }),
      );
      await assertFails(
        setDoc(doc(member2Db, 'groups', 'group-1', 'restaurants', 'rest-xss'), {
          id: 'rest-xss',
          groupId: 'group-1',
          name: 'Bad URL',
          address: 'X',
          priceLevel: 2,
          notes: '',
          imageUrls: ['javascript:alert(1)'],
          imageStoragePaths: [],
          createdBy: 'member-2',
          createdByName: 'Mitglied Zwei',
          createdAt: now,
          updatedAt: now,
        }),
      );
      await assertFails(
        setDoc(doc(member2Db, 'groups', 'group-1', 'restaurants', 'rest-price'), {
          id: 'rest-price',
          groupId: 'group-1',
          name: 'Bad Price',
          address: 'X',
          priceLevel: 5,
          notes: '',
          imageUrls: [],
          imageStoragePaths: [],
          createdBy: 'member-2',
          createdByName: 'Mitglied Zwei',
          createdAt: now,
          updatedAt: now,
        }),
      );

      // Member-2 cannot edit member-1's restaurant; admin CAN
      await assertFails(
        updateDoc(doc(member2Db, 'groups', 'group-1', 'restaurants', 'rest-1'), {
          name: 'Hijacked',
          updatedAt: now,
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'restaurants', 'rest-1'), {
          name: 'Trattoria Roma (Neu)',
          updatedAt: now,
        }),
      );

      // Vote allowed & changeable before closesAt on open round
      const voteRef = doc(
        member2Db,
        'groups',
        'group-1',
        'restaurantRounds',
        'round-open',
        'restaurantVotes',
        'member-2',
      );
      await assertSucceeds(
        setDoc(voteRef, { uid: 'member-2', restaurantId: 'rest-1', updatedAt: now }),
      );
      await assertSucceeds(
        updateDoc(voteRef, { restaurantId: 'rest-2', updatedAt: Timestamp.now() }),
      );

      // Invalid restaurantId not in round.restaurantIds -> DENIED
      await assertFails(
        updateDoc(voteRef, { restaurantId: 'rest-unknown', updatedAt: Timestamp.now() }),
      );

      // Voting for another uid -> DENIED
      await assertFails(
        setDoc(
          doc(
            member2Db,
            'groups',
            'group-1',
            'restaurantRounds',
            'round-open',
            'restaurantVotes',
            'member-1',
          ),
          { uid: 'member-1', restaurantId: 'rest-1', updatedAt: now },
        ),
      );

      // Voting AFTER closesAt (round-expired) -> DENIED
      await assertFails(
        setDoc(
          doc(
            member2Db,
            'groups',
            'group-1',
            'restaurantRounds',
            'round-expired',
            'restaurantVotes',
            'member-2',
          ),
          { uid: 'member-2', restaurantId: 'rest-1', updatedAt: now },
        ),
      );

      // Voting on closed round (round-closed) -> DENIED
      await assertFails(
        setDoc(
          doc(
            member2Db,
            'groups',
            'group-1',
            'restaurantRounds',
            'round-closed',
            'restaurantVotes',
            'member-2',
          ),
          { uid: 'member-2', restaurantId: 'rest-1', updatedAt: now },
        ),
      );

      // Delete own vote while open -> ALLOWED; creator can close round
      await assertSucceeds(deleteDoc(voteRef));
      await assertSucceeds(
        updateDoc(doc(member1Db, 'groups', 'group-1', 'restaurantRounds', 'round-open'), {
          isClosed: true,
          updatedAt: Timestamp.now(),
        }),
      );
    });
  });

  describe('Notifications & Private Settings Rules (PRD §4.9)', () => {
    it('enforces strict recipient-only reads, isRead-only updates, and validated private settings', async () => {
      const member1Db = testEnv.authenticatedContext('member-1').firestore();
      const member2Db = testEnv.authenticatedContext('member-2').firestore();
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const now = Timestamp.now();

      // Recipient reads own notification (doc & query) and marks isRead
      await assertSucceeds(
        getDoc(doc(member1Db, 'groups', 'group-1', 'notifications', 'notif-m1')),
      );
      await assertSucceeds(
        getDocs(
          query(
            collection(member1Db, 'groups', 'group-1', 'notifications'),
            where('recipientUid', '==', 'member-1'),
          ),
        ),
      );
      await assertSucceeds(
        updateDoc(doc(member1Db, 'groups', 'group-1', 'notifications', 'notif-m1'), {
          isRead: true,
          updatedAt: now,
        }),
      );

      // Recipient CANNOT tamper with title/body/recipientUid or create/delete notifications
      await assertFails(
        updateDoc(doc(member1Db, 'groups', 'group-1', 'notifications', 'notif-m1'), {
          title: 'Tampered',
          updatedAt: now,
        }),
      );
      await assertFails(
        deleteDoc(doc(member1Db, 'groups', 'group-1', 'notifications', 'notif-m1')),
      );
      await assertFails(
        setDoc(doc(adminDb, 'groups', 'group-1', 'notifications', 'notif-client'), {
          id: 'notif-client',
          groupId: 'group-1',
          recipientUid: 'member-1',
          actorId: 'admin-1',
          category: 'chatMessage',
          title: 'Fake',
          body: 'Fake',
          targetRoute: '/home',
          isRead: false,
          createdAt: now,
          updatedAt: now,
        }),
      );

      // Foreign notification read/list/update DENIED — even for group admin!
      await assertFails(
        getDoc(doc(member2Db, 'groups', 'group-1', 'notifications', 'notif-m1')),
      );
      await assertFails(
        getDoc(doc(adminDb, 'groups', 'group-1', 'notifications', 'notif-m1')),
      );
      await assertFails(getDocs(collection(member2Db, 'groups', 'group-1', 'notifications')));
      await assertFails(getDocs(collection(adminDb, 'groups', 'group-1', 'notifications')));
      await assertFails(
        updateDoc(doc(member2Db, 'groups', 'group-1', 'notifications', 'notif-m1'), {
          isRead: true,
          updatedAt: now,
        }),
      );

      // Non-member DENIED even if recipientUid matches their uid (e.g., removed member)
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();
      await assertFails(
        getDoc(doc(outsiderDb, 'groups', 'group-1', 'notifications', 'notif-outsider')),
      );
      await assertFails(
        getDocs(
          query(
            collection(outsiderDb, 'groups', 'group-1', 'notifications'),
            where('recipientUid', '==', 'outsider-1'),
          ),
        ),
      );

      // Owner can update preferences & <=10 fcmTokens in private/settings; >10 tokens & unknown keys denied
      await assertSucceeds(
        updateDoc(doc(member1Db, 'users', 'member-1', 'private', 'settings'), {
          notificationsEnabled: true,
          preferences: { chatMessage: false, eventReminder: true },
          fcmTokens: ['tok-1', 'tok-2'],
          updatedAt: now,
        }),
      );
      await assertFails(
        updateDoc(doc(member1Db, 'users', 'member-1', 'private', 'settings'), {
          fcmTokens: Array.from({ length: 11 }, (_, i) => `tok-${i}`),
          updatedAt: now,
        }),
      );
      await assertFails(
        updateDoc(doc(member1Db, 'users', 'member-1', 'private', 'settings'), {
          injectedRole: 'admin',
          updatedAt: now,
        }),
      );
    });
  });

  describe('Cloud Storage Rules for Restaurant Images (RES-1)', () => {
    it('allows <=10MB raster images with uploaderUid, rejects >10MB/SVG/outsiders, enforces delete rights', async () => {
      const member1Storage = testEnv.authenticatedContext('member-1').storage();
      const member2Storage = testEnv.authenticatedContext('member-2').storage();
      const adminStorage = testEnv.authenticatedContext('admin-1').storage();
      const outsiderStorage = testEnv.authenticatedContext('outsider-1').storage();

      const validPath = 'groups/group-1/restaurants/rest-1/dish.png';
      await assertSucceeds(
        uploadBytes(ref(member1Storage, validPath), SMALL_PNG, {
          contentType: 'image/png',
          customMetadata: { uploaderUid: 'member-1' },
        }),
      );

      // Co-member can read; outsider blocked from read & upload
      await assertSucceeds(getBytes(ref(member2Storage, validPath)));
      await assertFails(getBytes(ref(outsiderStorage, validPath)));
      await assertFails(
        uploadBytes(ref(outsiderStorage, 'groups/group-1/restaurants/rest-1/out.jpg'), SMALL_PNG, {
          contentType: 'image/jpeg',
          customMetadata: { uploaderUid: 'outsider-1' },
        }),
      );

      // Reject >10MB, SVG, and spoofed uploaderUid
      await assertFails(
        uploadBytes(ref(member1Storage, 'groups/group-1/restaurants/rest-1/huge.png'), OVER_10_MB, {
          contentType: 'image/png',
          customMetadata: { uploaderUid: 'member-1' },
        }),
      );
      await assertFails(
        uploadBytes(ref(member1Storage, 'groups/group-1/restaurants/rest-1/xss.svg'), SMALL_PNG, {
          contentType: 'image/svg+xml',
          customMetadata: { uploaderUid: 'member-1' },
        }),
      );
      await assertFails(
        uploadBytes(ref(member1Storage, 'groups/group-1/restaurants/rest-1/spoof.png'), SMALL_PNG, {
          contentType: 'image/png',
          customMetadata: { uploaderUid: 'member-2' },
        }),
      );

      // Delete: other normal member denied, group admin allowed, uploader allowed
      await assertFails(deleteObject(ref(member2Storage, validPath)));
      await assertSucceeds(deleteObject(ref(adminStorage, validPath)));

      const ownPath = 'groups/group-1/restaurants/rest-1/own.webp';
      await assertSucceeds(
        uploadBytes(ref(member1Storage, ownPath), SMALL_PNG, {
          contentType: 'image/webp',
          customMetadata: { uploaderUid: 'member-1' },
        }),
      );
      await assertSucceeds(deleteObject(ref(member1Storage, ownPath)));
    });
  });
});
