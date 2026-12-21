import { Timestamp } from 'firebase-admin/firestore';
import { onCall } from 'firebase-functions/v2/https';
import { buildGroupMainChatDoc, GROUP_MAIN_CHAT_ID } from '../chats/chatHelpers';
import { KAFU_CALLABLE_OPTIONS, MAX_GROUP_NAME_LENGTH } from '../config/region';
import { getDb } from '../utils/firebase';
import { extractMemberProfile } from '../utils/groupHelpers';
import { safeLogger } from '../utils/logger';
import {
  assertNonEmptyString,
  assertOptionalUrl,
  assertRecord,
  requireAuthUid,
} from '../utils/validation';

export interface CreateGroupResponse {
  groupId: string;
}

export const createGroup = onCall(KAFU_CALLABLE_OPTIONS, async (request): Promise<CreateGroupResponse> => {
  const uid = requireAuthUid(request);
  const input = assertRecord(request.data);
  const name = assertNonEmptyString(input.name, 'name', MAX_GROUP_NAME_LENGTH);
  const photoUrl = assertOptionalUrl(input.photoUrl, 'photoUrl');

  const db = getDb();
  const groupRef = db.collection('groups').doc();
  const memberRef = groupRef.collection('groupMembers').doc(uid);
  const groupChatRef = groupRef.collection('chats').doc(GROUP_MAIN_CHAT_ID);
  const userRef = db.collection('users').doc(uid);
  const now = Timestamp.now();

  await db.runTransaction(async (tx) => {
    const userSnap = await tx.get(userRef);
    const profile = extractMemberProfile(uid, userSnap.data());

    tx.set(groupRef, {
      id: groupRef.id,
      name,
      photoUrl,
      createdBy: uid,
      memberCount: 1,
      createdAt: now,
      updatedAt: now,
    });

    tx.set(memberRef, {
      uid,
      role: 'admin',
      displayName: profile.displayName,
      username: profile.username,
      photoUrl: profile.photoUrl,
      joinedAt: now,
    });

    tx.set(groupChatRef, buildGroupMainChatDoc(groupRef.id, now));

    if (userSnap.exists) {
      tx.update(userRef, {
        activeGroupId: groupRef.id,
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
          activeGroupId: groupRef.id,
          createdAt: now,
          updatedAt: now,
        },
        { merge: true },
      );
    }
  });

  safeLogger.info('Group created', {
    action: 'createGroup',
    actorUid: uid,
    groupId: groupRef.id,
  });

  return { groupId: groupRef.id };
});
