import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getAdminAuth, getDb } from '../utils/firebase';
import {
  cleanupDeletedGroupArtifacts,
  deleteStoragePrefixSafe,
} from '../utils/groupHelpers';
import { safeLogger } from '../utils/logger';
import { requireAuthUid } from '../utils/validation';
import { anonymizeUserChatsInGroup } from './anonymizeUserChats';

export interface DeleteAccountResponse {
  deleted: boolean;
}

const LAST_ADMIN_DELETE_ERROR =
  'Du bist noch letzter Admin in mindestens einer Gruppe mit weiteren Mitgliedern. Ernenne zuerst einen Nachfolger, bevor du dein Konto löschst.';

export const deleteAccount = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<DeleteAccountResponse> => {
    const uid = requireAuthUid(request);
    const db = getDb();

    // Find all group memberships for this user.
    const membershipsSnap = await db.collectionGroup('groupMembers').where('uid', '==', uid).get();
    const groupIds = new Set<string>();
    for (const memberDoc of membershipsSnap.docs) {
      const groupRef = memberDoc.ref.parent.parent;
      if (groupRef) {
        groupIds.add(groupRef.id);
      }
    }

    // Pre-check PRD §2 last-admin rule across ALL groups before making any destructive changes.
    for (const groupId of groupIds) {
      const membersSnap = await db
        .collection('groups')
        .doc(groupId)
        .collection('groupMembers')
        .get();
      const selfDoc = membersSnap.docs.find((doc) => doc.id === uid);
      if (!selfDoc) {
        continue;
      }
      const others = membersSnap.docs.filter((doc) => doc.id !== uid);
      if (others.length > 0 && selfDoc.data().role === 'admin') {
        const hasOtherAdmin = others.some((doc) => doc.data().role === 'admin');
        if (!hasOtherAdmin) {
          throw new HttpsError('failed-precondition', LAST_ADMIN_DELETE_ERROR);
        }
      }
    }

    // AUTH-3 Phase 2: Anonymize user's chat messages and delete uploaded chat media
    // across all their groups before removing memberships.
    const anonymizeNow = Timestamp.now();
    let totalAnonymizedMessages = 0;
    let totalDeletedMedia = 0;
    for (const groupId of groupIds) {
      const result = await anonymizeUserChatsInGroup(db, groupId, uid, anonymizeNow);
      totalAnonymizedMessages += result.anonymizedMessagesCount;
      totalDeletedMedia += result.deletedMediaCount;
    }

    // Atomically leave or delete each group (re-validating last-admin rule inside transaction).
    const deletedGroupIds: string[] = [];
    for (const groupId of groupIds) {
      const groupRef = db.collection('groups').doc(groupId);
      const membersCol = groupRef.collection('groupMembers');

      const groupDeleted = await db.runTransaction(async (tx) => {
        const [groupSnap, membersSnap] = await Promise.all([
          tx.get(groupRef),
          tx.get(membersCol),
        ]);

        if (!groupSnap.exists) {
          return false;
        }

        const selfDoc = membersSnap.docs.find((doc) => doc.id === uid);
        if (!selfDoc) {
          return false;
        }

        const others = membersSnap.docs.filter((doc) => doc.id !== uid);
        if (others.length === 0) {
          tx.delete(selfDoc.ref);
          tx.delete(groupRef);
          return true;
        }

        if (selfDoc.data().role === 'admin') {
          const hasOtherAdmin = others.some((doc) => doc.data().role === 'admin');
          if (!hasOtherAdmin) {
            throw new HttpsError('failed-precondition', LAST_ADMIN_DELETE_ERROR);
          }
        }

        tx.delete(selfDoc.ref);
        tx.update(groupRef, {
          memberCount: others.length,
          updatedAt: Timestamp.now(),
        });
        return false;
      });

      if (groupDeleted) {
        deletedGroupIds.push(groupId);
      }
    }

    for (const deletedGroupId of deletedGroupIds) {
      await cleanupDeletedGroupArtifacts(db, deletedGroupId, 'deleteAccount');
    }

    // Delete private subcollection docs and main user profile doc.
    const userRef = db.collection('users').doc(uid);
    const privateDocsSnap = await userRef.collection('private').get();
    const batch = db.batch();
    for (const privateDoc of privateDocsSnap.docs) {
      batch.delete(privateDoc.ref);
    }
    batch.delete(userRef);
    await batch.commit();

    // Best-effort cleanup of user avatar files in Cloud Storage.
    await deleteStoragePrefixSafe(`users/${uid}/avatar/`, 'deleteAccount');

    // Delete Firebase Auth account.
    await getAdminAuth().deleteUser(uid);

    safeLogger.info('User account deleted', {
      action: 'deleteAccount',
      actorUid: uid,
      deletedGroupsCount: deletedGroupIds.length,
      anonymizedMessagesCount: totalAnonymizedMessages,
      deletedMediaCount: totalDeletedMedia,
    });

    return { deleted: true };
  },
);
