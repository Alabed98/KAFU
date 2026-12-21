import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import {
  assertCodeHash,
  assertDocumentId,
  assertRecord,
  requireAuthUid,
} from '../utils/validation';

export interface RevokeInvitationResponse {
  revoked: boolean;
}

export const revokeInvitation = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<RevokeInvitationResponse> => {
    const uid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');
    const codeHash = assertCodeHash(input.codeHash);

    const db = getDb();
    const memberSnap = await db
      .collection('groups')
      .doc(groupId)
      .collection('groupMembers')
      .doc(uid)
      .get();

    if (!memberSnap.exists || memberSnap.data()?.role !== 'admin') {
      throw new HttpsError(
        'permission-denied',
        'Nur Gruppen-Admins dürfen Einladungen widerrufen.',
      );
    }

    const inviteRef = db.collection('invitations').doc(codeHash);
    const inviteSnap = await inviteRef.get();
    if (!inviteSnap.exists || inviteSnap.data()?.groupId !== groupId) {
      throw new HttpsError('not-found', 'Einladung nicht gefunden.');
    }

    if (inviteSnap.data()?.revoked !== true) {
      await inviteRef.update({
        revoked: true,
        revokedAt: Timestamp.now(),
      });
    }

    safeLogger.info('Invitation revoked', {
      action: 'revokeInvitation',
      actorUid: uid,
      groupId,
      codeHashPrefix: codeHash.slice(0, 8),
    });

    return { revoked: true };
  },
);
