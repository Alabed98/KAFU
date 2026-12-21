import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { INVITATION_TTL_DAYS, KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import {
  assertDocumentId,
  assertRecord,
  generateInviteCode,
  hashInviteCode,
  requireAuthUid,
} from '../utils/validation';

export interface CreateInvitationResponse {
  code: string;
  codeHash: string;
  expiresAt: string;
}

const MS_PER_DAY = 24 * 60 * 60 * 1000;

export const createInvitation = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<CreateInvitationResponse> => {
    const uid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');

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
        'Nur Gruppen-Admins dürfen Einladungen erstellen.',
      );
    }

    const groupSnap = await db.collection('groups').doc(groupId).get();
    if (!groupSnap.exists) {
      throw new HttpsError('not-found', 'Gruppe nicht gefunden.');
    }

    const code = generateInviteCode();
    const codeHash = hashInviteCode(code);
    const now = Timestamp.now();
    const expiresAt = Timestamp.fromMillis(now.toMillis() + INVITATION_TTL_DAYS * MS_PER_DAY);

    await db.collection('invitations').doc(codeHash).set({
      groupId,
      createdBy: uid,
      createdAt: now,
      expiresAt,
      revoked: false,
    });

    safeLogger.info('Invitation created', {
      action: 'createInvitation',
      actorUid: uid,
      groupId,
      codeHashPrefix: codeHash.slice(0, 8),
    });

    return {
      code,
      codeHash,
      expiresAt: expiresAt.toDate().toISOString(),
    };
  },
);
