import type { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import { assertDocumentId, assertRecord, requireAuthUid } from '../utils/validation';

export interface InvitationSummary {
  codeHash: string;
  createdAt: string;
  expiresAt: string;
  revoked: boolean;
  revokedAt?: string;
}

export interface ListInvitationsResponse {
  invitations: InvitationSummary[];
}

function toIsoString(value: unknown): string {
  if (value && typeof value === 'object' && 'toDate' in value) {
    return (value as Timestamp).toDate().toISOString();
  }
  return new Date(0).toISOString();
}

export const listInvitations = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<ListInvitationsResponse> => {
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
        'Nur Gruppen-Admins dürfen Einladungen einsehen.',
      );
    }

    const invitesSnap = await db
      .collection('invitations')
      .where('groupId', '==', groupId)
      .orderBy('createdAt', 'desc')
      .limit(50)
      .get();

    const invitations: InvitationSummary[] = invitesSnap.docs.map((doc) => {
      const data = doc.data();
      const summary: InvitationSummary = {
        codeHash: doc.id,
        createdAt: toIsoString(data.createdAt),
        expiresAt: toIsoString(data.expiresAt),
        revoked: data.revoked === true,
      };
      if (data.revokedAt) {
        summary.revokedAt = toIsoString(data.revokedAt);
      }
      return summary;
    });

    safeLogger.info('Invitations listed', {
      action: 'listInvitations',
      actorUid: uid,
      groupId,
    });

    return { invitations };
  },
);
