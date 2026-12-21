import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import { assertDocumentId, assertRecord, requireAuthUid } from '../utils/validation';
import {
  buildGroupMainChatDoc,
  GROUP_MAIN_CHAT_ID,
  serializeChatMetadata,
  type SerializedChatMetadata,
} from './chatHelpers';

export type EnsureGroupChatResponse = SerializedChatMetadata;

export const ensureGroupChat = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<EnsureGroupChatResponse> => {
    const uid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');

    const db = getDb();
    const groupRef = db.collection('groups').doc(groupId);
    const memberRef = groupRef.collection('groupMembers').doc(uid);
    const chatRef = groupRef.collection('chats').doc(GROUP_MAIN_CHAT_ID);

    const metadata = await db.runTransaction(async (tx) => {
      const [groupSnap, memberSnap, chatSnap] = await Promise.all([
        tx.get(groupRef),
        tx.get(memberRef),
        tx.get(chatRef),
      ]);

      if (!memberSnap.exists) {
        throw new HttpsError('permission-denied', 'Du bist kein Mitglied dieser Gruppe.');
      }
      if (!groupSnap.exists) {
        throw new HttpsError('not-found', 'Gruppe nicht gefunden.');
      }

      if (chatSnap.exists) {
        return serializeChatMetadata(GROUP_MAIN_CHAT_ID, groupId, chatSnap.data() ?? {});
      }

      const now = Timestamp.now();
      const chatDoc = buildGroupMainChatDoc(groupId, now);
      tx.set(chatRef, chatDoc);
      return serializeChatMetadata(GROUP_MAIN_CHAT_ID, groupId, chatDoc);
    });

    safeLogger.info('Group chat ensured', {
      action: 'ensureGroupChat',
      actorUid: uid,
      groupId,
      chatType: 'group',
    });

    return metadata;
  },
);
