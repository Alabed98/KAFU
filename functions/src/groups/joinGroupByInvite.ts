import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS, MAX_GROUP_MEMBERS } from '../config/region';
import { getDb } from '../utils/firebase';
import { extractMemberProfile } from '../utils/groupHelpers';
import { safeLogger } from '../utils/logger';
import {
  assertNonEmptyString,
  assertRecord,
  hashInviteCode,
  requireAuthUid,
} from '../utils/validation';

export interface JoinGroupByInviteResponse {
  groupId: string;
}

export const joinGroupByInvite = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<JoinGroupByInviteResponse> => {
    const uid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const rawCode = assertNonEmptyString(input.code, 'code', 128);
    const codeHash = hashInviteCode(rawCode);

    const db = getDb();
    const inviteRef = db.collection('invitations').doc(codeHash);
    const userRef = db.collection('users').doc(uid);

    const joinedGroupId = await db.runTransaction(async (tx) => {
      const now = Timestamp.now();

      const inviteSnap = await tx.get(inviteRef);
      if (!inviteSnap.exists) {
        throw new HttpsError('not-found', 'Einladungscode ist ungültig.');
      }

      const inviteData = inviteSnap.data();
      if (!inviteData || typeof inviteData.groupId !== 'string') {
        throw new HttpsError('not-found', 'Einladungscode ist ungültig.');
      }

      if (inviteData.revoked === true) {
        throw new HttpsError('failed-precondition', 'Diese Einladung wurde widerrufen.');
      }

      const expiresAt = inviteData.expiresAt as Timestamp | undefined;
      if (!expiresAt || expiresAt.toMillis() <= now.toMillis()) {
        throw new HttpsError('failed-precondition', 'Diese Einladung ist abgelaufen.');
      }

      const groupId = inviteData.groupId;
      const groupRef = db.collection('groups').doc(groupId);
      const memberRef = groupRef.collection('groupMembers').doc(uid);

      const [groupSnap, memberSnap, userSnap] = await Promise.all([
        tx.get(groupRef),
        tx.get(memberRef),
        tx.get(userRef),
      ]);

      if (!groupSnap.exists) {
        throw new HttpsError('not-found', 'Die Gruppe existiert nicht mehr.');
      }

      if (memberSnap.exists) {
        throw new HttpsError('already-exists', 'Du bist bereits Mitglied dieser Gruppe.');
      }

      const groupData = groupSnap.data();
      const currentCount = groupData?.memberCount;
      if (typeof currentCount !== 'number' || !Number.isInteger(currentCount) || currentCount < 0) {
        throw new HttpsError(
          'internal',
          'Ungültiger Gruppenstatus: Mitgliederzahl konnte nicht geprüft werden.',
        );
      }
      if (currentCount >= MAX_GROUP_MEMBERS) {
        throw new HttpsError(
          'failed-precondition',
          `Die Gruppe hat bereits die maximale Größe von ${MAX_GROUP_MEMBERS} Mitgliedern erreicht.`,
        );
      }

      const profile = extractMemberProfile(uid, userSnap.data());

      tx.set(memberRef, {
        uid,
        role: 'member',
        displayName: profile.displayName,
        username: profile.username,
        photoUrl: profile.photoUrl,
        joinedAt: now,
      });

      tx.update(groupRef, {
        memberCount: currentCount + 1,
        updatedAt: now,
      });

      if (userSnap.exists) {
        tx.update(userRef, {
          activeGroupId: groupId,
          updatedAt: now,
        });
      } else {
        tx.set(
          userRef,
          {
            uid,
            username: profile.username,
            displayName: profile.displayName,
            photoUrl: profile.photoUrl,
            activeGroupId: groupId,
            createdAt: now,
            updatedAt: now,
          },
          { merge: true },
        );
      }

      return groupId;
    });

    safeLogger.info('Member joined group via invitation', {
      action: 'joinGroupByInvite',
      actorUid: uid,
      groupId: joinedGroupId,
      codeHashPrefix: codeHash.slice(0, 8),
    });

    return { groupId: joinedGroupId };
  },
);
