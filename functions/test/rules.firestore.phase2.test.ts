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
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';

const PROJECT_ID = 'demo-kafu-local';
const FIRESTORE_RULES_PATH = resolve(__dirname, '../../firestore.rules');

function buildMessagePayload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  const now = Timestamp.now();
  return {
    chatId: 'group_main',
    groupId: 'group-1',
    senderId: 'member-1',
    senderDisplayName: 'Mitglied Eins',
    type: 'text',
    text: 'Hallo zusammen!',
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
    readBy: { 'member-1': now },
    isPinned: false,
    isEdited: false,
    isDeleted: false,
    isAnonymized: false,
    createdAt: now,
    updatedAt: now,
    ...overrides,
  };
}

describe('Firestore Security Rules (Phase 2)', () => {
  let testEnv: RulesTestEnvironment;

  beforeAll(async () => {
    testEnv = await initializeTestEnvironment({
      projectId: PROJECT_ID,
      firestore: {
        host: '127.0.0.1',
        port: 8080,
        rules: readFileSync(FIRESTORE_RULES_PATH, 'utf8'),
      },
    });
  });

  afterAll(async () => {
    await testEnv.cleanup();
  });

  beforeEach(async () => {
    await testEnv.clearFirestore();

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const now = Timestamp.now();
      const futureStart = Timestamp.fromMillis(now.toMillis() + 48 * 60 * 60 * 1000);

      await setDoc(doc(db, 'groups', 'group-1'), {
        id: 'group-1',
        name: 'KAFU Phase 2',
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
      }

      // Main group chat
      await setDoc(doc(db, 'groups', 'group-1', 'chats', 'group_main'), {
        id: 'group_main',
        groupId: 'group-1',
        type: 'group',
        participantIds: [],
        title: 'Gruppenchat',
        lastMessagePreview: null,
        lastMessageAt: null,
        lastMessageSenderId: null,
        pinnedMessageId: null,
        createdAt: now,
        updatedAt: now,
      });

      // Private chat between member-1 and member-2 (admin-1 is NOT a participant)
      await setDoc(doc(db, 'groups', 'group-1', 'chats', 'dm_member-1_member-2'), {
        id: 'dm_member-1_member-2',
        groupId: 'group-1',
        type: 'private',
        participantIds: ['member-1', 'member-2'],
        title: null,
        lastMessagePreview: null,
        lastMessageAt: null,
        lastMessageSenderId: null,
        pinnedMessageId: null,
        createdAt: now,
        updatedAt: now,
      });

      // Private chat between admin-1 and member-1 (admin-1 IS a participant)
      await setDoc(doc(db, 'groups', 'group-1', 'chats', 'dm_admin-1_member-1'), {
        id: 'dm_admin-1_member-1',
        groupId: 'group-1',
        type: 'private',
        participantIds: ['admin-1', 'member-1'],
        title: null,
        lastMessagePreview: null,
        lastMessageAt: null,
        lastMessageSenderId: null,
        pinnedMessageId: null,
        createdAt: now,
        updatedAt: now,
      });

      // Seeded messages
      await setDoc(
        doc(db, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1'),
        buildMessagePayload({
          id: 'msg-group-1',
          chatId: 'group_main',
          senderId: 'member-1',
          text: 'Erste Gruppen-Nachricht',
        }),
      );

      await setDoc(
        doc(db, 'groups', 'group-1', 'chats', 'dm_member-1_member-2', 'messages', 'msg-dm-1'),
        buildMessagePayload({
          id: 'msg-dm-1',
          chatId: 'dm_member-1_member-2',
          senderId: 'member-1',
          text: 'Geheime 1:1 Nachricht',
        }),
      );

      await setDoc(
        doc(db, 'groups', 'group-1', 'chats', 'dm_admin-1_member-1', 'messages', 'msg-adm-dm-1'),
        buildMessagePayload({
          id: 'msg-adm-dm-1',
          chatId: 'dm_admin-1_member-1',
          senderId: 'member-1',
          text: 'Nachricht von Member im Admin-DM',
        }),
      );

      // Seeded open and closed polls
      await setDoc(doc(db, 'groups', 'group-1', 'polls', 'poll-open'), {
        id: 'poll-open',
        groupId: 'group-1',
        chatId: 'group_main',
        question: 'Freitag Kino?',
        options: [
          { id: 'yes', label: 'Ja' },
          { id: 'no', label: 'Nein' },
        ],
        createdBy: 'member-1',
        isClosed: false,
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'polls', 'poll-closed'), {
        id: 'poll-closed',
        groupId: 'group-1',
        chatId: 'group_main',
        question: 'Geschlossene Umfrage',
        options: [
          { id: 'a', label: 'A' },
          { id: 'b', label: 'B' },
        ],
        createdBy: 'member-1',
        isClosed: true,
        createdAt: now,
        updatedAt: now,
      });

      // Seeded event + comment
      await setDoc(doc(db, 'groups', 'group-1', 'events', 'evt-1'), {
        id: 'evt-1',
        groupId: 'group-1',
        title: 'Stammtisch',
        description: 'Gemütlicher Abend',
        category: 'bar',
        startAt: futureStart,
        location: 'Brauhaus Mitte',
        budgetCents: 2500,
        createdBy: 'member-1',
        createdByName: 'Mitglied Eins',
        reminders: null,
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'events', 'evt-1', 'comments', 'cmt-1'), {
        id: 'cmt-1',
        eventId: 'evt-1',
        authorId: 'member-1',
        authorDisplayName: 'Mitglied Eins',
        text: 'Ich reserviere einen Tisch!',
        createdAt: now,
        updatedAt: now,
      });

      // Seeded server-only activity & eventReminder
      await setDoc(doc(db, 'groups', 'group-1', 'activities', 'act-1'), {
        id: 'act-1',
        groupId: 'group-1',
        type: 'event_created',
        actorId: 'member-1',
        actorDisplayName: 'Mitglied Eins',
        title: 'Mitglied Eins hat ein Event erstellt',
        subtitle: 'Stammtisch',
        targetId: 'evt-1',
        targetRoute: '/events/evt-1',
        createdAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'eventReminders', 'evt-1'), {
        eventId: 'evt-1',
        groupId: 'group-1',
        eventStartAt: futureStart,
        h24At: Timestamp.fromMillis(futureStart.toMillis() - 24 * 60 * 60 * 1000),
        h2At: Timestamp.fromMillis(futureStart.toMillis() - 2 * 60 * 60 * 1000),
        h24Status: 'scheduled',
        h2Status: 'scheduled',
        cancelled: false,
        updatedAt: now,
      });
    });
  });

  describe('Non-member Isolation', () => {
    it('blocks non-members from reading or writing all Phase 2 subcollections', async () => {
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();
      const now = Timestamp.now();

      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'chats', 'group_main')));
      await assertFails(
        getDoc(doc(outsiderDb, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1')),
      );
      await assertFails(
        setDoc(
          doc(outsiderDb, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-bad'),
          buildMessagePayload({ senderId: 'outsider-1', readBy: { 'outsider-1': now } }),
        ),
      );
      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'polls', 'poll-open')));
      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'events', 'evt-1')));
      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'activities', 'act-1')));
      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'eventReminders', 'evt-1')));
    });
  });

  describe('Chats & Private Chat Zero-Admin-Bypass', () => {
    it('blocks group admin from reading or writing a private chat they do not participate in', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const now = Timestamp.now();

      // Admin CANNOT read private chat doc or messages
      await assertFails(
        getDoc(doc(adminDb, 'groups', 'group-1', 'chats', 'dm_member-1_member-2')),
      );
      await assertFails(
        getDoc(
          doc(
            adminDb,
            'groups',
            'group-1',
            'chats',
            'dm_member-1_member-2',
            'messages',
            'msg-dm-1',
          ),
        ),
      );
      await assertFails(
        getDocs(
          collection(adminDb, 'groups', 'group-1', 'chats', 'dm_member-1_member-2', 'messages'),
        ),
      );

      // Admin CANNOT update private chat metadata or send messages
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'chats', 'dm_member-1_member-2'), {
          lastMessagePreview: 'Injected',
          updatedAt: now,
        }),
      );
      await assertFails(
        setDoc(
          doc(
            adminDb,
            'groups',
            'group-1',
            'chats',
            'dm_member-1_member-2',
            'messages',
            'msg-admin-spy',
          ),
          buildMessagePayload({
            chatId: 'dm_member-1_member-2',
            senderId: 'admin-1',
            readBy: { 'admin-1': now },
          }),
        ),
      );

      // Admin CANNOT soft-delete messages in a private chat (neither non-participant nor participant!)
      await assertFails(
        updateDoc(
          doc(
            adminDb,
            'groups',
            'group-1',
            'chats',
            'dm_member-1_member-2',
            'messages',
            'msg-dm-1',
          ),
          {
            isDeleted: true,
            text: '',
            updatedAt: now,
          },
        ),
      );
      await assertFails(
        updateDoc(
          doc(
            adminDb,
            'groups',
            'group-1',
            'chats',
            'dm_admin-1_member-1',
            'messages',
            'msg-adm-dm-1',
          ),
          {
            isDeleted: true,
            text: '',
            updatedAt: now,
          },
        ),
      );
    });

    it('allows private chat participants to read, send, react, readBy, pin, edit, and soft-delete own messages', async () => {
      const member1Db = testEnv.authenticatedContext('member-1').firestore();
      const member2Db = testEnv.authenticatedContext('member-2').firestore();
      const now = Timestamp.now();

      await assertSucceeds(
        getDoc(doc(member1Db, 'groups', 'group-1', 'chats', 'dm_member-1_member-2')),
      );
      await assertSucceeds(
        getDocs(
          query(
            collection(member2Db, 'groups', 'group-1', 'chats'),
            where('participantIds', 'array-contains', 'member-2'),
          ),
        ),
      );

      // Participant sends message
      await assertSucceeds(
        setDoc(
          doc(
            member2Db,
            'groups',
            'group-1',
            'chats',
            'dm_member-1_member-2',
            'messages',
            'msg-dm-2',
          ),
          buildMessagePayload({
            id: 'msg-dm-2',
            chatId: 'dm_member-1_member-2',
            senderId: 'member-2',
            senderDisplayName: 'Mitglied Zwei',
            text: 'Hey zurück!',
            readBy: { 'member-2': now },
          }),
        ),
      );

      // Participant updates chat preview metadata (cannot alter participantIds/type)
      await assertSucceeds(
        updateDoc(doc(member2Db, 'groups', 'group-1', 'chats', 'dm_member-1_member-2'), {
          lastMessagePreview: 'Hey zurück!',
          lastMessageAt: now,
          lastMessageSenderId: 'member-2',
          updatedAt: now,
        }),
      );
      await assertFails(
        updateDoc(doc(member2Db, 'groups', 'group-1', 'chats', 'dm_member-1_member-2'), {
          participantIds: ['member-1', 'member-2', 'outsider-1'],
          updatedAt: now,
        }),
      );

      // Member-2 CANNOT edit member-1's message, CAN react & mark readBy own uid
      await assertFails(
        updateDoc(
          doc(
            member2Db,
            'groups',
            'group-1',
            'chats',
            'dm_member-1_member-2',
            'messages',
            'msg-dm-1',
          ),
          {
            text: 'Manipuliert',
            isEdited: true,
            updatedAt: now,
          },
        ),
      );
      await assertSucceeds(
        updateDoc(
          doc(
            member2Db,
            'groups',
            'group-1',
            'chats',
            'dm_member-1_member-2',
            'messages',
            'msg-dm-1',
          ),
          {
            reactions: { '🔥': ['member-2'] },
            'readBy.member-2': now,
            updatedAt: now,
          },
        ),
      );

      // Author CAN soft-delete own private message
      await assertSucceeds(
        updateDoc(
          doc(
            member1Db,
            'groups',
            'group-1',
            'chats',
            'dm_member-1_member-2',
            'messages',
            'msg-dm-1',
          ),
          {
            isDeleted: true,
            text: '',
            mediaUrl: null,
            mediaStoragePath: null,
            mediaMimeType: null,
            mediaSizeBytes: null,
            audioDurationSeconds: null,
            updatedAt: now,
          },
        ),
      );
    });

    it('enforces group chat message validation, author-only edit, admin soft-delete, and no hard delete', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const member1Db = testEnv.authenticatedContext('member-1').firestore();
      const member2Db = testEnv.authenticatedContext('member-2').firestore();
      const now = Timestamp.now();

      // Direct chat create/delete blocked for clients
      await assertFails(
        setDoc(doc(adminDb, 'groups', 'group-1', 'chats', 'custom_chat'), {
          id: 'custom_chat',
          groupId: 'group-1',
          type: 'group',
          participantIds: [],
          createdAt: now,
          updatedAt: now,
        }),
      );
      await assertFails(deleteDoc(doc(adminDb, 'groups', 'group-1', 'chats', 'group_main')));

      // Rejects invalid mediaUrl scheme, oversized audio duration, and client isAnonymized:true
      await assertFails(
        setDoc(
          doc(member1Db, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'bad-url'),
          buildMessagePayload({
            id: 'bad-url',
            type: 'image',
            mediaUrl: 'javascript:alert(1)',
          }),
        ),
      );
      await assertFails(
        setDoc(
          doc(member1Db, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'bad-audio'),
          buildMessagePayload({
            id: 'bad-audio',
            type: 'audio',
            audioDurationSeconds: 301,
          }),
        ),
      );
      await assertFails(
        setDoc(
          doc(member1Db, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'bad-anon'),
          buildMessagePayload({
            id: 'bad-anon',
            isAnonymized: true,
          }),
        ),
      );

      // Author can edit own message; other member and admin CANNOT edit foreign message
      await assertSucceeds(
        updateDoc(
          doc(member1Db, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1'),
          {
            text: 'Bearbeitete Nachricht',
            isEdited: true,
            updatedAt: now,
          },
        ),
      );
      await assertFails(
        updateDoc(
          doc(member2Db, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1'),
          {
            text: 'Fremd-Edit',
            isEdited: true,
            updatedAt: now,
          },
        ),
      );
      await assertFails(
        updateDoc(
          doc(adminDb, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1'),
          {
            text: 'Admin-Edit verboten',
            isEdited: true,
            updatedAt: now,
          },
        ),
      );

      // Member-2 cannot spoof another user's readBy entry
      await assertFails(
        updateDoc(
          doc(member2Db, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1'),
          {
            'readBy.admin-1': now,
            updatedAt: now,
          },
        ),
      );

      // Member-2 CANNOT soft-delete member-1's message, but group admin CAN in group_main
      await assertFails(
        updateDoc(
          doc(member2Db, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1'),
          {
            isDeleted: true,
            text: '',
            updatedAt: now,
          },
        ),
      );
      await assertSucceeds(
        updateDoc(
          doc(adminDb, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1'),
          {
            isDeleted: true,
            text: '',
            mediaUrl: null,
            mediaStoragePath: null,
            mediaMimeType: null,
            mediaSizeBytes: null,
            audioDurationSeconds: null,
            isPinned: false,
            updatedAt: now,
          },
        ),
      );

      // Hard delete blocked for everyone
      await assertFails(
        deleteDoc(
          doc(adminDb, 'groups', 'group-1', 'chats', 'group_main', 'messages', 'msg-group-1'),
        ),
      );
    });
  });

  describe('Polls & Votes (CHAT-5)', () => {
    it('enforces poll creation, creator/admin closing, own-uid voting, and blocks votes on closed polls', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const member1Db = testEnv.authenticatedContext('member-1').firestore();
      const member2Db = testEnv.authenticatedContext('member-2').firestore();
      const now = Timestamp.now();

      // Member creates valid poll; rejects <2 options or spoofed createdBy
      await assertSucceeds(
        setDoc(doc(member2Db, 'groups', 'group-1', 'polls', 'poll-new'), {
          id: 'poll-new',
          groupId: 'group-1',
          chatId: 'group_main',
          question: 'Pizza oder Burger?',
          options: [
            { id: 'pizza', label: 'Pizza' },
            { id: 'burger', label: 'Burger' },
          ],
          createdBy: 'member-2',
          isClosed: false,
          createdAt: now,
          updatedAt: now,
        }),
      );
      await assertFails(
        setDoc(doc(member2Db, 'groups', 'group-1', 'polls', 'poll-1opt'), {
          id: 'poll-1opt',
          groupId: 'group-1',
          chatId: 'group_main',
          question: 'Nur eine Option',
          options: [{ id: 'only', label: 'Eins' }],
          createdBy: 'member-2',
          isClosed: false,
          createdAt: now,
          updatedAt: now,
        }),
      );

      // Member-2 can vote with own uid on open poll and switch vote; cannot vote as another uid
      await assertSucceeds(
        setDoc(doc(member2Db, 'groups', 'group-1', 'polls', 'poll-open', 'votes', 'member-2'), {
          uid: 'member-2',
          optionId: 'yes',
          updatedAt: now,
        }),
      );
      await assertSucceeds(
        updateDoc(doc(member2Db, 'groups', 'group-1', 'polls', 'poll-open', 'votes', 'member-2'), {
          optionId: 'no',
          updatedAt: now,
        }),
      );
      await assertFails(
        setDoc(doc(member2Db, 'groups', 'group-1', 'polls', 'poll-open', 'votes', 'member-1'), {
          uid: 'member-1',
          optionId: 'yes',
          updatedAt: now,
        }),
      );

      // Voting on closed poll is DENIED
      await assertFails(
        setDoc(doc(member2Db, 'groups', 'group-1', 'polls', 'poll-closed', 'votes', 'member-2'), {
          uid: 'member-2',
          optionId: 'a',
          updatedAt: now,
        }),
      );

      // Non-creator member cannot close poll; admin and creator can
      await assertFails(
        updateDoc(doc(member2Db, 'groups', 'group-1', 'polls', 'poll-open'), {
          isClosed: true,
          updatedAt: now,
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'polls', 'poll-open'), {
          isClosed: true,
          updatedAt: now,
        }),
      );
      await assertSucceeds(deleteDoc(doc(member1Db, 'groups', 'group-1', 'polls', 'poll-open')));
    });
  });

  describe('Events, Responses & Comments (EVT-1..6)', () => {
    it('enforces event creator/admin update & delete, reminders server-only, RSVP own uid, and comment rules', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const member1Db = testEnv.authenticatedContext('member-1').firestore();
      const member2Db = testEnv.authenticatedContext('member-2').firestore();
      const now = Timestamp.now();
      const startAt = Timestamp.fromMillis(now.toMillis() + 72 * 60 * 60 * 1000);

      // Member-2 creates valid event; rejects spoofing reminders or invalid category
      await assertSucceeds(
        setDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-2'), {
          id: 'evt-2',
          groupId: 'group-1',
          title: 'Champions League Abend',
          description: 'Bei mir auf dem Beamer',
          category: 'football',
          startAt,
          location: 'Wohnzimmer',
          budgetCents: 1500,
          createdBy: 'member-2',
          createdByName: 'Mitglied Zwei',
          reminders: null,
          createdAt: now,
          updatedAt: now,
        }),
      );
      await assertFails(
        setDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-spoof'), {
          id: 'evt-spoof',
          groupId: 'group-1',
          title: 'Spoofed Reminders',
          description: '',
          category: 'other',
          startAt,
          location: 'Hier',
          budgetCents: null,
          createdBy: 'member-2',
          createdByName: 'Mitglied Zwei',
          reminders: { h24Status: 'scheduled' },
          createdAt: now,
          updatedAt: now,
        }),
      );

      // Member-2 CANNOT update/delete member-1's event; creator and admin CAN
      await assertFails(
        updateDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-1'), {
          title: 'Hijacked',
          updatedAt: now,
        }),
      );
      await assertFails(deleteDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-1')));

      // Even admin CANNOT spoof reminders on update
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'events', 'evt-1'), {
          reminders: { h24Status: 'cancelled' },
          updatedAt: now,
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'events', 'evt-1'), {
          title: 'Stammtisch (Aktualisiert)',
          updatedAt: now,
        }),
      );

      // RSVP: own uid with valid status only
      await assertSucceeds(
        setDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-1', 'responses', 'member-2'), {
          uid: 'member-2',
          status: 'going',
          updatedAt: now,
        }),
      );
      await assertFails(
        setDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-1', 'responses', 'member-1'), {
          uid: 'member-1',
          status: 'going',
          updatedAt: now,
        }),
      );
      await assertFails(
        setDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-1', 'responses', 'member-2'), {
          uid: 'member-2',
          status: 'invalid_status',
          updatedAt: now,
        }),
      );

      // Comments: member-2 can create, cannot edit/delete member-1's comment; admin can delete
      await assertSucceeds(
        setDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-1', 'comments', 'cmt-2'), {
          id: 'cmt-2',
          eventId: 'evt-1',
          authorId: 'member-2',
          authorDisplayName: 'Mitglied Zwei',
          text: 'Bin dabei!',
          createdAt: now,
          updatedAt: now,
        }),
      );
      await assertFails(
        updateDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-1', 'comments', 'cmt-1'), {
          text: 'Geändert von Fremdem',
          updatedAt: now,
        }),
      );
      await assertFails(
        deleteDoc(doc(member2Db, 'groups', 'group-1', 'events', 'evt-1', 'comments', 'cmt-1')),
      );
      await assertSucceeds(
        deleteDoc(doc(adminDb, 'groups', 'group-1', 'events', 'evt-1', 'comments', 'cmt-1')),
      );

      // Creator can delete own event
      await assertSucceeds(deleteDoc(doc(member1Db, 'groups', 'group-1', 'events', 'evt-1')));
    });
  });

  describe('Activities & EventReminders (100% Server-Only Writes)', () => {
    it('allows group members to read, blocks all client writes even for admins', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const memberDb = testEnv.authenticatedContext('member-1').firestore();
      const now = Timestamp.now();

      await assertSucceeds(getDoc(doc(memberDb, 'groups', 'group-1', 'activities', 'act-1')));
      await assertSucceeds(getDoc(doc(memberDb, 'groups', 'group-1', 'eventReminders', 'evt-1')));

      for (const db of [adminDb, memberDb]) {
        await assertFails(
          setDoc(doc(db, 'groups', 'group-1', 'activities', 'act-spoof'), {
            groupId: 'group-1',
            type: 'event_created',
            actorId: 'admin-1',
            actorDisplayName: 'Admin',
            title: 'Fake',
            subtitle: null,
            targetId: null,
            targetRoute: null,
            createdAt: now,
          }),
        );
        await assertFails(
          updateDoc(doc(db, 'groups', 'group-1', 'activities', 'act-1'), { title: 'Edited' }),
        );
        await assertFails(deleteDoc(doc(db, 'groups', 'group-1', 'activities', 'act-1')));

        await assertFails(
          setDoc(doc(db, 'groups', 'group-1', 'eventReminders', 'evt-spoof'), {
            cancelled: true,
          }),
        );
        await assertFails(
          updateDoc(doc(db, 'groups', 'group-1', 'eventReminders', 'evt-1'), { cancelled: true }),
        );
        await assertFails(deleteDoc(doc(db, 'groups', 'group-1', 'eventReminders', 'evt-1')));
      }
    });
  });
});
