import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { clearActiveGroupInTx } from '../utils/groupHelpers';
import { safeLogger } from '../utils/logger';
import { assertDocumentId, assertRecord, requireAuthUid } from '../utils/validation';

export interface RemoveMemberResponse {
  removed: boolean;
}

export const removeMember = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<RemoveMemberResponse> => {
    const callerUid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');
    const targetUid = assertDocumentId(input.targetUid, 'targetUid');

    if (targetUid === callerUid) {
      throw new HttpsError(
        'invalid-argument',
        'Du kannst dich nicht selbst entfernen. Nutze stattdessen Gruppe verlassen.',
      );
    }

    const db = getDb();
    const groupRef = db.collection('groups').doc(groupId);
    const membersCol = groupRef.collection('groupMembers');
    const callerMemberRef = membersCol.doc(callerUid);
    const targetMemberRef = membersCol.doc(targetUid);
    const targetUserRef = db.collection('users').doc(targetUid);

    await db.runTransaction(async (tx) => {
      const [groupSnap, callerSnap, targetSnap, targetUserSnap] = await Promise.all([
        tx.get(groupRef),
        tx.get(callerMemberRef),
        tx.get(targetMemberRef),
        tx.get(targetUserRef),
      ]);

      if (!callerSnap.exists || callerSnap.data()?.role !== 'admin') {
        throw new HttpsError(
          'permission-denied',
          'Nur Gruppen-Admins dürfen Mitglieder entfernen.',
        );
      }

      if (!groupSnap.exists) {
        throw new HttpsError('not-found', 'Gruppe nicht gefunden.');
      }

      if (!targetSnap.exists) {
        throw new HttpsError('not-found', 'Mitglied in dieser Gruppe nicht gefunden.');
      }

      const now = Timestamp.now();
      const currentCount =
        typeof groupSnap.data()?.memberCount === 'number' ? groupSnap.data()?.memberCount : 1;

      tx.delete(targetMemberRef);
      tx.update(groupRef, {
        memberCount: Math.max(0, currentCount - 1),
        updatedAt: now,
      });

      clearActiveGroupInTx(tx, db, targetUid, targetUserSnap.data(), groupId, now);
    });

    safeLogger.info('Member removed from group', {
      action: 'removeMember',
      actorUid: callerUid,
      targetUid,
      groupId,
    });

    return { removed: true };
  },
);
