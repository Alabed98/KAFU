import {
  Timestamp,
  type DocumentData,
  type Firestore,
  type Transaction,
} from 'firebase-admin/firestore';
import { getAdminStorage, getDefaultBucketName } from './firebase';
import { safeLogger } from './logger';

export interface MemberProfileSnapshot {
  displayName: string;
  username: string;
  photoUrl: string | null;
}

/**
 * Extracts normalized member profile fields from a user document snapshot.
 */
export function extractMemberProfile(
  uid: string,
  userData: DocumentData | undefined,
): MemberProfileSnapshot {
  const displayName =
    typeof userData?.displayName === 'string' && userData.displayName.trim().length > 0
      ? userData.displayName.trim()
      : 'Mitglied';
  const username =
    typeof userData?.username === 'string' && userData.username.trim().length > 0
      ? userData.username.trim()
      : `user_${uid.slice(0, 8)}`;
  const photoUrl =
    typeof userData?.photoUrl === 'string' && userData.photoUrl.trim().length > 0
      ? userData.photoUrl.trim()
      : null;

  return { displayName, username, photoUrl };
}

/**
 * Updates a user's activeGroupId to null inside a transaction if it currently matches groupId.
 */
export function clearActiveGroupInTx(
  tx: Transaction,
  db: Firestore,
  uid: string,
  userData: DocumentData | undefined,
  groupId: string,
  now: Timestamp,
): void {
  if (userData && userData.activeGroupId === groupId) {
    tx.update(db.collection('users').doc(uid), {
      activeGroupId: null,
      updatedAt: now,
    });
  }
}

/**
 * Deletes all invitation documents belonging to a deleted group.
 */
export async function deleteGroupInvitations(db: Firestore, groupId: string): Promise<void> {
  const inviteSnap = await db.collection('invitations').where('groupId', '==', groupId).get();
  if (inviteSnap.empty) {
    return;
  }

  const batch = db.batch();
  for (const doc of inviteSnap.docs) {
    batch.delete(doc.ref);
  }
  await batch.commit();
}

/**
 * Best-effort deletion of a single file in Cloud Storage.
 */
export async function deleteStorageFileSafe(filePath: string, action: string): Promise<boolean> {
  try {
    const bucket = getAdminStorage().bucket(getDefaultBucketName());
    await bucket.file(filePath).delete({ ignoreNotFound: true });
    return true;
  } catch (error) {
    const errorCode =
      error && typeof error === 'object' && 'code' in error
        ? String((error as { code: unknown }).code)
        : 'storage_cleanup_skipped';
    safeLogger.warn('Storage file cleanup skipped or partially unavailable', {
      action,
      errorCode,
    });
    return false;
  }
}

/**
 * Best-effort deletion of all files under a Cloud Storage prefix.
 * Gracefully handles missing default buckets or missing files in local emulators.
 */
export async function deleteStoragePrefixSafe(prefix: string, action: string): Promise<void> {
  try {
    const bucket = getAdminStorage().bucket(getDefaultBucketName());
    await bucket.deleteFiles({ prefix });
  } catch (error) {
    const errorCode =
      error && typeof error === 'object' && 'code' in error
        ? String((error as { code: unknown }).code)
        : 'storage_cleanup_skipped';
    safeLogger.warn('Storage prefix cleanup skipped or partially unavailable', {
      action,
      errorCode,
    });
  }
}

/**
 * Deletes residual invitations and Storage media for a group whose main doc was deleted.
 */
export async function cleanupDeletedGroupArtifacts(
  db: Firestore,
  groupId: string,
  action: string,
): Promise<void> {
  await deleteGroupInvitations(db, groupId);
  await deleteStoragePrefixSafe(`groups/${groupId}/`, action);
}
