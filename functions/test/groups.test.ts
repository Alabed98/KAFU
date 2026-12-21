import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';

const PROJECT_ID = 'demo-kafu-local';
const REGION = 'europe-west3';
const AUTH_EMULATOR_URL = 'http://127.0.0.1:9099';
const FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
const FUNCTIONS_BASE_URL = `http://127.0.0.1:5001/${PROJECT_ID}/${REGION}`;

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
        password: 'TestPassword123!',
        returnSecureToken: true,
      }),
    },
  );

  if (!response.ok) {
    throw new Error(`Failed to create test user ${label}: ${response.status}`);
  }

  const json = (await response.json()) as { localId: string; idToken: string };
  const uid = json.localId;
  const db = getFirestore();
  const now = Timestamp.now();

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

describe('Phase 1 Cloud Functions (europe-west3)', () => {
  beforeAll(() => {
    process.env.FIRESTORE_EMULATOR_HOST = FIRESTORE_EMULATOR_HOST;
    process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
    process.env.FIREBASE_STORAGE_EMULATOR_HOST = '127.0.0.1:9199';

    if (getApps().length === 0) {
      initializeApp({ projectId: PROJECT_ID });
    }
  });

  beforeEach(async () => {
    await clearEmulators();
  });

  it('rejects unauthenticated requests', async () => {
    await expect(callFunction('createGroup', { name: 'Ohne Login' })).rejects.toMatchObject({
      status: 'UNAUTHENTICATED',
    });
  });

  it('creates a group atomically with creator as admin and memberCount 1', async () => {
    const alice = await createTestUser('alice');

    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: '  Freitagscrew  ' },
      alice.idToken,
    );

    expect(groupId).toBeTruthy();

    const db = getFirestore();
    const groupDoc = await db.collection('groups').doc(groupId).get();
    expect(groupDoc.exists).toBe(true);
    expect(groupDoc.data()?.name).toBe('Freitagscrew');
    expect(groupDoc.data()?.memberCount).toBe(1);
    expect(groupDoc.data()?.createdBy).toBe(alice.uid);

    const memberDoc = await db
      .collection('groups')
      .doc(groupId)
      .collection('groupMembers')
      .doc(alice.uid)
      .get();
    expect(memberDoc.exists).toBe(true);
    expect(memberDoc.data()?.role).toBe('admin');

    const userDoc = await db.collection('users').doc(alice.uid).get();
    expect(userDoc.data()?.activeGroupId).toBe(groupId);

    // Rejects invalid empty or oversized group name.
    await expect(callFunction('createGroup', { name: '   ' }, alice.idToken)).rejects.toMatchObject({
      status: 'INVALID_ARGUMENT',
    });
    await expect(
      callFunction('createGroup', { name: 'A'.repeat(61) }, alice.idToken),
    ).rejects.toMatchObject({
      status: 'INVALID_ARGUMENT',
    });
  });

  it('creates, lists, and revokes hashed invitations; enforces admin-only access', async () => {
    const alice = await createTestUser('alice');
    const bob = await createTestUser('bob');

    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'KAFU Squad' },
      alice.idToken,
    );

    const invite = await callFunction<{ code: string; codeHash: string; expiresAt: string }>(
      'createInvitation',
      { groupId },
      alice.idToken,
    );

    expect(invite.code.length).toBeGreaterThanOrEqual(12);
    expect(invite.codeHash).toMatch(/^[a-f0-9]{64}$/);
    expect(invite.code).not.toBe(invite.codeHash);

    // Verify raw invite code is NOT stored in Firestore.
    const db = getFirestore();
    const inviteDoc = await db.collection('invitations').doc(invite.codeHash).get();
    expect(inviteDoc.exists).toBe(true);
    expect(JSON.stringify(inviteDoc.data())).not.toContain(invite.code);

    // Bob joins via invite code.
    const joined = await callFunction<{ groupId: string }>(
      'joinGroupByInvite',
      { code: invite.code },
      bob.idToken,
    );
    expect(joined.groupId).toBe(groupId);

    // Duplicate join rejected.
    await expect(
      callFunction('joinGroupByInvite', { code: invite.code }, bob.idToken),
    ).rejects.toMatchObject({ status: 'ALREADY_EXISTS' });

    // Non-admin Bob cannot create, list, or revoke invitations.
    await expect(
      callFunction('createInvitation', { groupId }, bob.idToken),
    ).rejects.toMatchObject({ status: 'PERMISSION_DENIED' });
    await expect(
      callFunction('listInvitations', { groupId }, bob.idToken),
    ).rejects.toMatchObject({ status: 'PERMISSION_DENIED' });
    await expect(
      callFunction('revokeInvitation', { groupId, codeHash: invite.codeHash }, bob.idToken),
    ).rejects.toMatchObject({ status: 'PERMISSION_DENIED' });

    // Admin Alice lists and revokes invitation.
    const listed = await callFunction<{
      invitations: Array<{ codeHash: string; revoked: boolean }>;
    }>('listInvitations', { groupId }, alice.idToken);
    expect(listed.invitations).toHaveLength(1);
    expect(listed.invitations[0].codeHash).toBe(invite.codeHash);
    expect(listed.invitations[0].revoked).toBe(false);

    const revoked = await callFunction<{ revoked: boolean }>(
      'revokeInvitation',
      { groupId, codeHash: invite.codeHash },
      alice.idToken,
    );
    expect(revoked.revoked).toBe(true);

    // Revoked invitation cannot be used anymore.
    const charlie = await createTestUser('charlie');
    await expect(
      callFunction('joinGroupByInvite', { code: invite.code }, charlie.idToken),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });

    // Expired invitation cannot be used.
    const expiredInvite = await callFunction<{ code: string; codeHash: string }>(
      'createInvitation',
      { groupId },
      alice.idToken,
    );
    await db
      .collection('invitations')
      .doc(expiredInvite.codeHash)
      .update({ expiresAt: Timestamp.fromMillis(Date.now() - 60_000) });

    await expect(
      callFunction('joinGroupByInvite', { code: expiredInvite.code }, charlie.idToken),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });

    // Unknown code rejected.
    await expect(
      callFunction('joinGroupByInvite', { code: 'non-existent-code' }, charlie.idToken),
    ).rejects.toMatchObject({ status: 'NOT_FOUND' });
  });

  it('enforces the 10-member limit atomically under concurrent 10th and 11th joins', async () => {
    const admin = await createTestUser('admin');
    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'Max Ten' },
      admin.idToken,
    );

    const invite = await callFunction<{ code: string }>(
      'createInvitation',
      { groupId },
      admin.idToken,
    );

    // Join members 2..9 sequentially (total 9 members).
    for (let i = 2; i <= 9; i += 1) {
      const member = await createTestUser(`member${i}`);
      await callFunction('joinGroupByInvite', { code: invite.code }, member.idToken);
    }

    // Fire 10th and 11th member concurrently!
    const user10 = await createTestUser('member10');
    const user11 = await createTestUser('member11');

    const results = await Promise.allSettled([
      callFunction<{ groupId: string }>('joinGroupByInvite', { code: invite.code }, user10.idToken),
      callFunction<{ groupId: string }>('joinGroupByInvite', { code: invite.code }, user11.idToken),
    ]);

    const fulfilled = results.filter((r) => r.status === 'fulfilled');
    const rejected = results.filter((r) => r.status === 'rejected');

    expect(fulfilled).toHaveLength(1);
    expect(rejected).toHaveLength(1);
    expect((rejected[0] as PromiseRejectedResult).reason).toMatchObject({
      status: 'FAILED_PRECONDITION',
    });

    const db = getFirestore();
    const groupDoc = await db.collection('groups').doc(groupId).get();
    expect(groupDoc.data()?.memberCount).toBe(10);

    const membersSnap = await db.collection('groups').doc(groupId).collection('groupMembers').get();
    expect(membersSnap.size).toBe(10);

    // Additional sequential 12th attempt also rejected.
    const user12 = await createTestUser('member12');
    await expect(
      callFunction('joinGroupByInvite', { code: invite.code }, user12.idToken),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });

    // Corrupted memberCount fails closed instead of defaulting to 0.
    await db.collection('groups').doc(groupId).update({ memberCount: null });
    await expect(
      callFunction('joinGroupByInvite', { code: invite.code }, user12.idToken),
    ).rejects.toMatchObject({ status: 'INTERNAL' });
  });

  it('manages roles, last-admin protection, member removal, and leaving/deleting group', async () => {
    const alice = await createTestUser('alice');
    const bob = await createTestUser('bob');
    const charlie = await createTestUser('charlie');

    const { groupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'Admin Rules' },
      alice.idToken,
    );
    const invite = await callFunction<{ code: string }>(
      'createInvitation',
      { groupId },
      alice.idToken,
    );

    await callFunction('joinGroupByInvite', { code: invite.code }, bob.idToken);
    await callFunction('joinGroupByInvite', { code: invite.code }, charlie.idToken);

    // Last admin cannot demote herself.
    await expect(
      callFunction(
        'updateMemberRole',
        { groupId, targetUid: alice.uid, role: 'member' },
        alice.idToken,
      ),
    ).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });

    // Last admin cannot leave while other members remain.
    await expect(callFunction('leaveGroup', { groupId }, alice.idToken)).rejects.toMatchObject({
      status: 'FAILED_PRECONDITION',
    });

    // Non-admin cannot promote or remove.
    await expect(
      callFunction('updateMemberRole', { groupId, targetUid: bob.uid, role: 'admin' }, bob.idToken),
    ).rejects.toMatchObject({ status: 'PERMISSION_DENIED' });
    await expect(
      callFunction('removeMember', { groupId, targetUid: charlie.uid }, bob.idToken),
    ).rejects.toMatchObject({ status: 'PERMISSION_DENIED' });

    // Admin removes Charlie.
    const removed = await callFunction<{ removed: boolean }>(
      'removeMember',
      { groupId, targetUid: charlie.uid },
      alice.idToken,
    );
    expect(removed.removed).toBe(true);

    const db = getFirestore();
    const charlieUser = await db.collection('users').doc(charlie.uid).get();
    expect(charlieUser.data()?.activeGroupId).toBeNull();
    expect((await db.collection('groups').doc(groupId).get()).data()?.memberCount).toBe(2);

    // Admin cannot remove herself via removeMember.
    await expect(
      callFunction('removeMember', { groupId, targetUid: alice.uid }, alice.idToken),
    ).rejects.toMatchObject({ status: 'INVALID_ARGUMENT' });

    // Alice promotes Bob to admin, then Alice can leave.
    await callFunction(
      'updateMemberRole',
      { groupId, targetUid: bob.uid, role: 'admin' },
      alice.idToken,
    );

    const aliceLeft = await callFunction<{ left: boolean; groupDeleted: boolean }>(
      'leaveGroup',
      { groupId },
      alice.idToken,
    );
    expect(aliceLeft).toEqual({ left: true, groupDeleted: false });

    // Now Bob is the sole member; leaving deletes the group AND its invitations.
    const bobLeft = await callFunction<{ left: boolean; groupDeleted: boolean }>(
      'leaveGroup',
      { groupId },
      bob.idToken,
    );
    expect(bobLeft).toEqual({ left: true, groupDeleted: true });

    expect((await db.collection('groups').doc(groupId).get()).exists).toBe(false);
    const remainingInvites = await db
      .collection('invitations')
      .where('groupId', '==', groupId)
      .get();
    expect(remainingInvites.empty).toBe(true);
  });

  it('enforces last-admin rule on deleteAccount and cleans up user/sole-group/auth cleanly', async () => {
    const alice = await createTestUser('alice');
    const bob = await createTestUser('bob');

    // Alice creates group 1 and Bob joins -> Alice is sole admin with another member.
    const { groupId: sharedGroupId } = await callFunction<{ groupId: string }>(
      'createGroup',
      { name: 'Shared Group' },
      alice.idToken,
    );
    const invite = await callFunction<{ code: string }>(
      'createInvitation',
      { groupId: sharedGroupId },
      alice.idToken,
    );
    await callFunction('joinGroupByInvite', { code: invite.code }, bob.idToken);

    // Alice cannot delete account while sole admin in sharedGroupId.
    await expect(callFunction('deleteAccount', {}, alice.idToken)).rejects.toMatchObject({
      status: 'FAILED_PRECONDITION',
    });

    // Bob (normal member) deletes his account cleanly.
    const bobDeleted = await callFunction<{ deleted: boolean }>('deleteAccount', {}, bob.idToken);
    expect(bobDeleted).toEqual({ deleted: true });

    const db = getFirestore();
    expect((await db.collection('users').doc(bob.uid).get()).exists).toBe(false);
    expect(
      (await db.collection('users').doc(bob.uid).collection('private').doc('settings').get())
        .exists,
    ).toBe(false);
    expect((await db.collection('groups').doc(sharedGroupId).get()).data()?.memberCount).toBe(1);
    await expect(getAuth().getUser(bob.uid)).rejects.toThrow();

    // Now Alice is sole member of sharedGroupId -> deleteAccount deletes both group and account.
    const aliceDeleted = await callFunction<{ deleted: boolean }>(
      'deleteAccount',
      {},
      alice.idToken,
    );
    expect(aliceDeleted).toEqual({ deleted: true });

    expect((await db.collection('groups').doc(sharedGroupId).get()).exists).toBe(false);
    expect((await db.collection('users').doc(alice.uid).get()).exists).toBe(false);
    const remainingInvites = await db
      .collection('invitations')
      .where('groupId', '==', sharedGroupId)
      .get();
    expect(remainingInvites.empty).toBe(true);
    await expect(getAuth().getUser(alice.uid)).rejects.toThrow();
  });
});
