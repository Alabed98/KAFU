import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import {
  assertDocumentId,
  assertRecord,
  assertRole,
  requireAuthUid,
} from '../utils/validation';

export interface UpdateMemberRoleResponse {
  updated: boolean;
}

export const updateMemberRole = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<UpdateMemberRoleResponse> => {
    const callerUid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');
    const targetUid = assertDocumentId(input.targetUid, 'targetUid');
    const role = assertRole(input.role);

    const db = getDb();
    const groupRef = db.collection('groups').doc(groupId);
    const membersCol = groupRef.collection('groupMembers');
    const callerMemberRef = membersCol.doc(callerUid);
    const targetMemberRef = membersCol.doc(targetUid);

    await db.runTransaction(async (tx) => {
      const [callerSnap, targetSnap] = await Promise.all([
        tx.get(callerMemberRef),
        tx.get(targetMemberRef),
      ]);

      if (!callerSnap.exists || callerSnap.data()?.role !== 'admin') {
        throw new HttpsError(
          'permission-denied',
          'Nur Gruppen-Admins dürfen Rollen ändern.',
        );
      }

      if (!targetSnap.exists) {
        throw new HttpsError('not-found', 'Mitglied in dieser Gruppe nicht gefunden.');
      }

      const currentRole = targetSnap.data()?.role;
      if (currentRole === role) {
        return;
      }

      if (currentRole === 'admin' && role === 'member') {
        const adminsSnap = await tx.get(membersCol.where('role', '==', 'admin'));
        const otherAdmins = adminsSnap.docs.filter((doc) => doc.id !== targetUid);
        if (otherAdmins.length === 0) {
          throw new HttpsError(
            'failed-precondition',
            'Der letzte Admin kann nicht herabgestuft werden. Ernenne zuerst einen weiteren Admin.',
          );
        }
      }

      const now = Timestamp.now();
      tx.update(targetMemberRef, { role });
      tx.update(groupRef, { updatedAt: now });
    });

    safeLogger.info('Member role updated', {
      action: 'updateMemberRole',
      actorUid: callerUid,
      targetUid,
      groupId,
      role,
    });

    return { updated: true };
  },
);
