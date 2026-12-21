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
  setDoc,
  Timestamp,
  updateDoc,
} from 'firebase/firestore';
import { afterAll, beforeAll, beforeEach, describe, it } from 'vitest';

const PROJECT_ID = 'demo-kafu-local';
const FIRESTORE_RULES_PATH = resolve(__dirname, '../../firestore.rules');

describe('Firestore Security Rules (Phase 1)', () => {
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

      await setDoc(doc(db, 'users', 'admin-1'), {
        uid: 'admin-1',
        username: 'admin1',
        displayName: 'Admin Eins',
        photoUrl: null,
        birthday: null,
        activeGroupId: 'group-1',
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'users', 'admin-1', 'private', 'settings'), {
        email: 'admin1@example.com',
        fcmTokens: ['token-secret'],
        updatedAt: now,
      });

      await setDoc(doc(db, 'users', 'member-1'), {
        uid: 'member-1',
        username: 'member1',
        displayName: 'Mitglied Eins',
        photoUrl: null,
        birthday: null,
        activeGroupId: 'group-1',
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'users', 'outsider-1'), {
        uid: 'outsider-1',
        username: 'outsider1',
        displayName: 'Fremder',
        photoUrl: null,
        birthday: null,
        activeGroupId: null,
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1'), {
        id: 'group-1',
        name: 'KAFU Crew',
        photoUrl: null,
        createdBy: 'admin-1',
        memberCount: 2,
        createdAt: now,
        updatedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'groupMembers', 'admin-1'), {
        uid: 'admin-1',
        role: 'admin',
        displayName: 'Admin Eins',
        username: 'admin1',
        photoUrl: null,
        joinedAt: now,
      });

      await setDoc(doc(db, 'groups', 'group-1', 'groupMembers', 'member-1'), {
        uid: 'member-1',
        role: 'member',
        displayName: 'Mitglied Eins',
        username: 'member1',
        photoUrl: null,
        joinedAt: now,
      });

      await setDoc(doc(db, 'invitations', 'a'.repeat(64)), {
        groupId: 'group-1',
        createdBy: 'admin-1',
        createdAt: now,
        expiresAt: Timestamp.fromMillis(now.toMillis() + 7 * 24 * 60 * 60 * 1000),
        revoked: false,
      });
    });
  });

  describe('Default Deny & Unauthenticated Access', () => {
    it('denies unauthenticated reads and writes across all collections', async () => {
      const unauthDb = testEnv.unauthenticatedContext().firestore();

      await assertFails(getDoc(doc(unauthDb, 'users', 'admin-1')));
      await assertFails(getDoc(doc(unauthDb, 'groups', 'group-1')));
      await assertFails(getDoc(doc(unauthDb, 'groups', 'group-1', 'groupMembers', 'admin-1')));
      await assertFails(getDoc(doc(unauthDb, 'invitations', 'a'.repeat(64))));
      await assertFails(setDoc(doc(unauthDb, 'unknownCollection', 'doc1'), { foo: 'bar' }));
    });

    it('denies authenticated access to undeclared collections', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();

      await assertFails(getDoc(doc(adminDb, 'unknownCollection', 'doc1')));
      await assertFails(setDoc(doc(adminDb, 'unknownCollection', 'doc1'), { foo: 'bar' }));
    });
  });

  describe('Users & Private Settings', () => {
    it('allows owner to create, read, and update own profile, but forbids direct delete', async () => {
      const newUserDb = testEnv.authenticatedContext('new-user').firestore();
      const now = Timestamp.now();

      await assertSucceeds(
        setDoc(doc(newUserDb, 'users', 'new-user'), {
          uid: 'new-user',
          username: 'newuser',
          displayName: 'Neuer Nutzer',
          photoUrl: null,
          birthday: null,
          activeGroupId: null,
          createdAt: now,
          updatedAt: now,
        }),
      );

      await assertSucceeds(getDoc(doc(newUserDb, 'users', 'new-user')));
      await assertSucceeds(
        updateDoc(doc(newUserDb, 'users', 'new-user'), {
          displayName: 'Aktualisierter Nutzer',
          updatedAt: Timestamp.now(),
        }),
      );

      // Cannot spoof activeGroupId of a group the user is not a member of.
      await assertFails(
        updateDoc(doc(newUserDb, 'users', 'new-user'), {
          activeGroupId: 'group-1',
          updatedAt: Timestamp.now(),
        }),
      );

      // Cannot set invalid URL scheme on photoUrl.
      await assertFails(
        updateDoc(doc(newUserDb, 'users', 'new-user'), {
          photoUrl: 'javascript:alert(1)',
          updatedAt: Timestamp.now(),
        }),
      );

      // Cannot delete user document directly (must use deleteAccount Cloud Function).
      await assertFails(deleteDoc(doc(newUserDb, 'users', 'new-user')));
    });

    it('allows group co-member to read profile, blocks non-member and collection listing', async () => {
      const memberDb = testEnv.authenticatedContext('member-1').firestore();
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();

      await assertSucceeds(getDoc(doc(memberDb, 'users', 'admin-1')));
      await assertFails(getDoc(doc(outsiderDb, 'users', 'admin-1')));
      await assertFails(getDocs(collection(memberDb, 'users')));
      await assertFails(
        updateDoc(doc(memberDb, 'users', 'admin-1'), {
          displayName: 'Hacked',
          updatedAt: Timestamp.now(),
        }),
      );
    });

    it('restricts users/{uid}/private/* strictly to owner', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const memberDb = testEnv.authenticatedContext('member-1').firestore();
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();

      await assertSucceeds(getDoc(doc(adminDb, 'users', 'admin-1', 'private', 'settings')));
      await assertSucceeds(
        updateDoc(doc(adminDb, 'users', 'admin-1', 'private', 'settings'), {
          updatedAt: Timestamp.now(),
        }),
      );
      await assertFails(deleteDoc(doc(adminDb, 'users', 'admin-1', 'private', 'settings')));

      await assertFails(getDoc(doc(memberDb, 'users', 'admin-1', 'private', 'settings')));
      await assertFails(getDoc(doc(outsiderDb, 'users', 'admin-1', 'private', 'settings')));
      await assertFails(
        setDoc(doc(memberDb, 'users', 'admin-1', 'private', 'settings'), {
          email: 'spoof@example.com',
        }),
      );
    });
  });

  describe('Invitations (100% Server-Only)', () => {
    it('blocks all client reads and writes on invitations even for group admins', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();
      const memberDb = testEnv.authenticatedContext('member-1').firestore();
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();

      const inviteId = 'a'.repeat(64);
      for (const db of [adminDb, memberDb, outsiderDb]) {
        await assertFails(getDoc(doc(db, 'invitations', inviteId)));
        await assertFails(getDocs(collection(db, 'invitations')));
        await assertFails(
          setDoc(doc(db, 'invitations', 'b'.repeat(64)), {
            groupId: 'group-1',
            revoked: false,
          }),
        );
        await assertFails(updateDoc(doc(db, 'invitations', inviteId), { revoked: true }));
        await assertFails(deleteDoc(doc(db, 'invitations', inviteId)));
      }
    });
  });

  describe('Groups & GroupMembers', () => {
    it('blocks non-members from reading or modifying group and groupMembers', async () => {
      const outsiderDb = testEnv.authenticatedContext('outsider-1').firestore();

      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1')));
      await assertFails(getDocs(collection(outsiderDb, 'groups')));
      await assertFails(getDoc(doc(outsiderDb, 'groups', 'group-1', 'groupMembers', 'admin-1')));
      await assertFails(getDocs(collection(outsiderDb, 'groups', 'group-1', 'groupMembers')));
      await assertFails(
        setDoc(doc(outsiderDb, 'groups', 'group-1', 'groupMembers', 'outsider-1'), {
          uid: 'outsider-1',
          role: 'admin',
        }),
      );
    });

    it('allows member to read group and groupMembers, but blocks all writes', async () => {
      const memberDb = testEnv.authenticatedContext('member-1').firestore();

      await assertSucceeds(getDoc(doc(memberDb, 'groups', 'group-1')));
      await assertSucceeds(getDoc(doc(memberDb, 'groups', 'group-1', 'groupMembers', 'admin-1')));
      await assertSucceeds(getDocs(collection(memberDb, 'groups', 'group-1', 'groupMembers')));

      // Member cannot update group name, memberCount, or roles.
      await assertFails(
        updateDoc(doc(memberDb, 'groups', 'group-1'), {
          name: 'Hijacked',
          updatedAt: Timestamp.now(),
        }),
      );
      await assertFails(
        updateDoc(doc(memberDb, 'groups', 'group-1'), {
          memberCount: 1,
          updatedAt: Timestamp.now(),
        }),
      );
      await assertFails(
        updateDoc(doc(memberDb, 'groups', 'group-1', 'groupMembers', 'member-1'), {
          role: 'admin',
        }),
      );
      await assertFails(deleteDoc(doc(memberDb, 'groups', 'group-1', 'groupMembers', 'admin-1')));
    });

    it('allows admin to update ONLY name/photoUrl/updatedAt, blocks memberCount and groupMembers writes', async () => {
      const adminDb = testEnv.authenticatedContext('admin-1').firestore();

      // Allowed metadata update
      await assertSucceeds(
        updateDoc(doc(adminDb, 'groups', 'group-1'), {
          name: 'KAFU Legenden',
          photoUrl: 'https://example.com/group.png',
          updatedAt: Timestamp.now(),
        }),
      );

      // Forbidden: invalid photoUrl scheme
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1'), {
          photoUrl: 'javascript:alert(1)',
          updatedAt: Timestamp.now(),
        }),
      );

      // Forbidden: modifying memberCount
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1'), {
          memberCount: 99,
          updatedAt: Timestamp.now(),
        }),
      );

      // Forbidden: modifying createdBy or adding unexpected fields
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1'), {
          createdBy: 'member-1',
          updatedAt: Timestamp.now(),
        }),
      );
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1'), {
          injectedField: true,
          updatedAt: Timestamp.now(),
        }),
      );

      // Forbidden: direct create or delete of group
      await assertFails(
        setDoc(doc(adminDb, 'groups', 'group-direct'), {
          id: 'group-direct',
          name: 'Direct',
          memberCount: 1,
        }),
      );
      await assertFails(deleteDoc(doc(adminDb, 'groups', 'group-1')));

      // Forbidden: direct role/member writes (must go through Cloud Functions)
      await assertFails(
        updateDoc(doc(adminDb, 'groups', 'group-1', 'groupMembers', 'member-1'), {
          role: 'admin',
        }),
      );
      await assertFails(
        setDoc(doc(adminDb, 'groups', 'group-1', 'groupMembers', 'outsider-1'), {
          uid: 'outsider-1',
          role: 'member',
        }),
      );
      await assertFails(deleteDoc(doc(adminDb, 'groups', 'group-1', 'groupMembers', 'member-1')));
    });
  });
});
