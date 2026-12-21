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
const SMALL_IMAGE = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const OVER_10_MB = new Uint8Array(10 * 1024 * 1024 + 1);

describe('Cloud Storage Security Rules (Phase 1)', () => {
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

      await setDoc(doc(db, 'users', 'member-1'), {
        uid: 'member-1',
        username: 'member1',
        displayName: 'Member',
        photoUrl: null,
        birthday: null,
        activeGroupId: 'group-1',
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1'), {
        id: 'group-1',
        name: 'KAFU Storage Crew',
        photoUrl: null,
        createdBy: 'admin-1',
        memberCount: 2,
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'groupMembers', 'admin-1'), {
        uid: 'admin-1',
        role: 'admin',
        displayName: 'Admin',
        username: 'admin1',
        photoUrl: null,
        joinedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'groupMembers', 'member-1'), {
        uid: 'member-1',
        role: 'member',
        displayName: 'Member',
        username: 'member1',
        photoUrl: null,
        joinedAt: now,
      });
    });
  });

  describe('Default Deny', () => {
    it('denies access to undeclared paths', async () => {
      const adminStorage = testEnv.authenticatedContext('admin-1').storage();
      const unauthStorage = testEnv.unauthenticatedContext().storage();

      await assertFails(
        uploadBytes(ref(adminStorage, 'other/path/pic.png'), SMALL_IMAGE, {
          contentType: 'image/png',
        }),
      );
      await assertFails(
        uploadBytes(ref(unauthStorage, 'users/admin-1/avatar/pic.png'), SMALL_IMAGE, {
          contentType: 'image/png',
        }),
      );
    });
  });

  describe('User Avatars (users/{uid}/avatar/{fileName})', () => {
    it('allows owner write and owner/co-member read, blocks outsider and unauthenticated access', async () => {
      const ownerStorage = testEnv.authenticatedContext('member-1').storage();
      const coMemberStorage = testEnv.authenticatedContext('admin-1').storage();
      const outsiderStorage = testEnv.authenticatedContext('outsider-1').storage();
      const unauthStorage = testEnv.unauthenticatedContext().storage();

      const avatarPath = 'users/member-1/avatar/profile.png';

      await assertSucceeds(
        uploadBytes(ref(ownerStorage, avatarPath), SMALL_IMAGE, {
          contentType: 'image/png',
        }),
      );

      // Owner and co-member read allowed; authenticated outsider and unauthenticated read denied.
      await assertSucceeds(getBytes(ref(ownerStorage, avatarPath)));
      await assertSucceeds(getBytes(ref(coMemberStorage, avatarPath)));
      await assertFails(getBytes(ref(outsiderStorage, avatarPath)));
      await assertFails(getBytes(ref(unauthStorage, avatarPath)));

      // Non-owner (even co-member admin or outsider) cannot overwrite or delete.
      await assertFails(
        uploadBytes(ref(coMemberStorage, avatarPath), SMALL_IMAGE, {
          contentType: 'image/png',
        }),
      );
      await assertFails(deleteObject(ref(coMemberStorage, avatarPath)));
      await assertFails(
        uploadBytes(ref(outsiderStorage, avatarPath), SMALL_IMAGE, {
          contentType: 'image/png',
        }),
      );
      await assertFails(deleteObject(ref(outsiderStorage, avatarPath)));

      // Owner can delete.
      await assertSucceeds(deleteObject(ref(ownerStorage, avatarPath)));
    });

    it('rejects non-image MIME types, SVG images, and files larger than 10 MB', async () => {
      const ownerStorage = testEnv.authenticatedContext('member-1').storage();

      await assertFails(
        uploadBytes(ref(ownerStorage, 'users/member-1/avatar/doc.pdf'), SMALL_IMAGE, {
          contentType: 'application/pdf',
        }),
      );

      await assertFails(
        uploadBytes(ref(ownerStorage, 'users/member-1/avatar/xss.svg'), SMALL_IMAGE, {
          contentType: 'image/svg+xml',
        }),
      );

      await assertFails(
        uploadBytes(ref(ownerStorage, 'users/member-1/avatar/huge.png'), OVER_10_MB, {
          contentType: 'image/png',
        }),
      );
    });
  });

  describe('Group Avatars (groups/{groupId}/avatar/{fileName})', () => {
    it('allows admin write, member read-only, and blocks non-member read/write', async () => {
      const adminStorage = testEnv.authenticatedContext('admin-1').storage();
      const memberStorage = testEnv.authenticatedContext('member-1').storage();
      const outsiderStorage = testEnv.authenticatedContext('outsider-1').storage();

      const groupAvatarPath = 'groups/group-1/avatar/logo.jpg';

      // Admin can upload valid image <= 10 MB.
      await assertSucceeds(
        uploadBytes(ref(adminStorage, groupAvatarPath), SMALL_IMAGE, {
          contentType: 'image/jpeg',
        }),
      );

      // Admin and member can read; non-member cannot read.
      await assertSucceeds(getBytes(ref(adminStorage, groupAvatarPath)));
      await assertSucceeds(getBytes(ref(memberStorage, groupAvatarPath)));
      await assertFails(getBytes(ref(outsiderStorage, groupAvatarPath)));

      // Member and non-member cannot overwrite or delete.
      await assertFails(
        uploadBytes(ref(memberStorage, groupAvatarPath), SMALL_IMAGE, {
          contentType: 'image/jpeg',
        }),
      );
      await assertFails(deleteObject(ref(memberStorage, groupAvatarPath)));
      await assertFails(
        uploadBytes(ref(outsiderStorage, groupAvatarPath), SMALL_IMAGE, {
          contentType: 'image/jpeg',
        }),
      );

      // Admin cannot upload non-image, SVG, or > 10 MB.
      await assertFails(
        uploadBytes(ref(adminStorage, 'groups/group-1/avatar/bad.pdf'), SMALL_IMAGE, {
          contentType: 'application/pdf',
        }),
      );
      await assertFails(
        uploadBytes(ref(adminStorage, 'groups/group-1/avatar/xss.svg'), SMALL_IMAGE, {
          contentType: 'image/svg+xml',
        }),
      );
      await assertFails(
        uploadBytes(ref(adminStorage, 'groups/group-1/avatar/huge.png'), OVER_10_MB, {
          contentType: 'image/png',
        }),
      );

      // Admin can delete.
      await assertSucceeds(deleteObject(ref(adminStorage, groupAvatarPath)));
    });
  });
});
