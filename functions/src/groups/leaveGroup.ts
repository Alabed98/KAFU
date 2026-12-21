import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import {
  cleanupDeletedGroupArtifacts,
  clearActiveGroupInTx,
} from '../utils/groupHelpers';
import { safeLogger } from '../utils/logger';
import { assertDocumentId, assertRecord, requireAuthUid } from '../utils/validation';

export interface LeaveGroupResponse {
  left: boolean;
  groupDeleted: boolean;
}

export const leaveGroup = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<LeaveGroupResponse> => {
    const uid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');

    const db = getDb();
    const groupRef = db.collection('groups').doc(groupId);
    const membersCol = groupRef.collection('groupMembers');
    const userRef = db.collection('users').doc(uid);

    const groupDeleted = await db.runTransaction(async (tx) => {
      const [groupSnap, membersSnap, userSnap] = await Promise.all([
        tx.get(groupRef),
        tx.get(membersCol),
        tx.get(userRef),
      ]);

      if (!groupSnap.exists) {
        throw new HttpsError('not-found', 'Gruppe nicht gefunden.');
      }

      const callerDoc = membersSnap.docs.find((doc) => doc.id === uid);
      if (!callerDoc) {
        throw new HttpsError('permission-denied', 'Du bist kein Mitglied dieser Gruppe.');
      }

      const now = Timestamp.now();
      const otherMembers = membersSnap.docs.filter((doc) => doc.id !== uid);

      if (otherMembers.length === 0) {
        tx.delete(callerDoc.ref);
        tx.delete(groupRef);
        clearActiveGroupInTx(tx, db, uid, userSnap.data(), groupId, now);
        return true;
      }

      if (callerDoc.data().role === 'admin') {
        const hasOtherAdmin = otherMembers.some((doc) => doc.data().role === 'admin');
        if (!hasOtherAdmin) {
          throw new HttpsError(
            'failed-precondition',
            'Als letzter Admin musst du zuerst einen Nachfolger ernennen, bevor du die Gruppe verlässt.',
          );
        }
      }

      tx.delete(callerDoc.ref);
      tx.update(groupRef, {
        memberCount: otherMembers.length,
        updatedAt: now,
      });
      clearActiveGroupInTx(tx, db, uid, userSnap.data(), groupId, now);
      return false;
    });

    if (groupDeleted) {
      await cleanupDeletedGroupArtifacts(db, groupId, 'leaveGroup');
    }

    safeLogger.info('Member left group', {
      action: 'leaveGroup',
      actorUid: uid,
      groupId,
      groupDeleted,
    });

    return { left: true, groupDeleted };
  },
);
