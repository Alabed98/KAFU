import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import { doc, setDoc, Timestamp } from 'firebase/firestore';
import { deleteObject, getBytes, ref, uploadBytes } from 'firebase/storage';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';

const PROJECT_ID = 'demo-kafu-local';
const FIRESTORE_RULES_PATH = resolve(__dirname, '../../firestore.rules');
const STORAGE_RULES_PATH = resolve(__dirname, '../../storage.rules');
const SMALL_BYTES = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const OVER_10_MB = new Uint8Array(10 * 1024 * 1024 + 1);
const OVER_15_MB = new Uint8Array(15 * 1024 * 1024 + 1);

describe('Cloud Storage Security Rules (Phase 2 Chat Media)', () => {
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

      await setDoc(doc(db, 'groups', 'group-1'), {
        id: 'group-1',
        name: 'KAFU Media Crew',
        photoUrl: null,
        createdBy: 'admin-1',
        memberCount: 3,
        createdAt: now,
        updatedAt: now,
      });

      for (const [uid, role] of [
        ['admin-1', 'admin'],
        ['member-1', 'member'],
        ['member-2', 'member'],
      ] as const) {
        await setDoc(doc(db, 'groups', 'group-1', 'groupMembers', uid), {
          uid,
          role,
          displayName: uid,
          username: uid.replace('-', ''),
          photoUrl: null,
          joinedAt: now,
        });
      }

      await setDoc(doc(db, 'groups', 'group-1', 'chats', 'group_main'), {
        id: 'group_main',
        groupId: 'group-1',
        type: 'group',
        participantIds: [],
        title: 'Gruppenchat',
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'chats', 'dm_member-1_member-2'), {
        id: 'dm_member-1_member-2',
        groupId: 'group-1',
        type: 'private',
        participantIds: ['member-1', 'member-2'],
        title: null,
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'chats', 'dm_admin-1_member-1'), {
        id: 'dm_admin-1_member-1',
        groupId: 'group-1',
        type: 'private',
        participantIds: ['admin-1', 'member-1'],
        title: null,
        createdAt: now,
        updatedAt: now,
      });
    });
  });

  it('allows group members to upload/read valid image, video, and audio in group_main; enforces MIME, size, and metadata', async () => {
    const member1Storage = testEnv.authenticatedContext('member-1').storage();
    const member2Storage = testEnv.authenticatedContext('member-2').storage();
    const adminStorage = testEnv.authenticatedContext('admin-1').storage();
    const outsiderStorage = testEnv.authenticatedContext('outsider-1').storage();

    const imgPath = 'groups/group-1/chats/group_main/msg-1/photo.jpg';
    const vidPath = 'groups/group-1/chats/group_main/msg-2/clip.mp4';
    const audPath = 'groups/group-1/chats/group_main/msg-3/voice.m4a';

    // Valid uploads with matching uploaderUid metadata
    await assertSucceeds(
      uploadBytes(ref(member1Storage, imgPath), SMALL_BYTES, {
        contentType: 'image/jpeg',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );
    await assertSucceeds(
      uploadBytes(ref(member1Storage, vidPath), SMALL_BYTES, {
        contentType: 'video/mp4',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );
    await assertSucceeds(
      uploadBytes(ref(member1Storage, audPath), SMALL_BYTES, {
        contentType: 'audio/mp4',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );

    // Co-member can read; outsider CANNOT read or upload
    await assertSucceeds(getBytes(ref(member2Storage, imgPath)));
    await assertFails(getBytes(ref(outsiderStorage, imgPath)));
    await assertFails(
      uploadBytes(ref(outsiderStorage, 'groups/group-1/chats/group_main/msg-out/pic.png'), SMALL_BYTES, {
        contentType: 'image/png',
        customMetadata: { uploaderUid: 'outsider-1' },
      }),
    );

    // Rejects missing or spoofed uploaderUid metadata
    await assertFails(
      uploadBytes(ref(member1Storage, 'groups/group-1/chats/group_main/msg-no-meta/pic.png'), SMALL_BYTES, {
        contentType: 'image/png',
      }),
    );
    await assertFails(
      uploadBytes(ref(member1Storage, 'groups/group-1/chats/group_main/msg-spoof/pic.png'), SMALL_BYTES, {
        contentType: 'image/png',
        customMetadata: { uploaderUid: 'member-2' },
      }),
    );

    // Rejects >10 MB image, SVG, disallowed MIME, and >15 MB audio
    await assertFails(
      uploadBytes(ref(member1Storage, 'groups/group-1/chats/group_main/msg-big/big.png'), OVER_10_MB, {
        contentType: 'image/png',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );
    await assertFails(
      uploadBytes(ref(member1Storage, 'groups/group-1/chats/group_main/msg-svg/xss.svg'), SMALL_BYTES, {
        contentType: 'image/svg+xml',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );
    await assertFails(
      uploadBytes(ref(member1Storage, 'groups/group-1/chats/group_main/msg-pdf/doc.pdf'), SMALL_BYTES, {
        contentType: 'application/pdf',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );
    await assertFails(
      uploadBytes(ref(member1Storage, 'groups/group-1/chats/group_main/msg-bigaud/big.mp3'), OVER_15_MB, {
        contentType: 'audio/mpeg',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );

    // Delete in group_main: other normal member DENIED, admin ALLOWED, uploader ALLOWED
    await assertFails(deleteObject(ref(member2Storage, imgPath)));
    await assertSucceeds(deleteObject(ref(adminStorage, imgPath)));
    await assertSucceeds(deleteObject(ref(member1Storage, vidPath)));
  });

  it('strictly isolates private chat media to participants with ZERO admin bypass', async () => {
    const member1Storage = testEnv.authenticatedContext('member-1').storage();
    const member2Storage = testEnv.authenticatedContext('member-2').storage();
    const adminStorage = testEnv.authenticatedContext('admin-1').storage();
    const outsiderStorage = testEnv.authenticatedContext('outsider-1').storage();

    const dmMediaPath = 'groups/group-1/chats/dm_member-1_member-2/msg-dm-1/secret.png';
    const adminDmMediaPath = 'groups/group-1/chats/dm_admin-1_member-1/msg-dm-2/member_photo.png';

    // Participant uploads to private chat
    await assertSucceeds(
      uploadBytes(ref(member1Storage, dmMediaPath), SMALL_BYTES, {
        contentType: 'image/png',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );

    // Both participants can read
    await assertSucceeds(getBytes(ref(member1Storage, dmMediaPath)));
    await assertSucceeds(getBytes(ref(member2Storage, dmMediaPath)));

    // Non-participant group admin and outsider are DENIED read, upload, and delete
    await assertFails(getBytes(ref(adminStorage, dmMediaPath)));
    await assertFails(getBytes(ref(outsiderStorage, dmMediaPath)));
    await assertFails(
      uploadBytes(ref(adminStorage, 'groups/group-1/chats/dm_member-1_member-2/msg-spy/pic.png'), SMALL_BYTES, {
        contentType: 'image/png',
        customMetadata: { uploaderUid: 'admin-1' },
      }),
    );
    await assertFails(deleteObject(ref(adminStorage, dmMediaPath)));

    // Even when admin IS a participant in a private chat, admin CANNOT delete the other participant's file
    await assertSucceeds(
      uploadBytes(ref(member1Storage, adminDmMediaPath), SMALL_BYTES, {
        contentType: 'image/png',
        customMetadata: { uploaderUid: 'member-1' },
      }),
    );
    await assertSucceeds(getBytes(ref(adminStorage, adminDmMediaPath)));
    await assertFails(deleteObject(ref(adminStorage, adminDmMediaPath)));

    // Uploader can delete own private chat file
    await assertSucceeds(deleteObject(ref(member1Storage, dmMediaPath)));
    await assertSucceeds(deleteObject(ref(member1Storage, adminDmMediaPath)));
  });
});
