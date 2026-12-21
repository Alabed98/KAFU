import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import { assertDocumentId, assertRecord, requireAuthUid } from '../utils/validation';
import { buildPrivateChatDoc, buildPrivateChatId } from './chatHelpers';

export interface CreateOrGetPrivateChatResponse {
  chatId: string;
}

export const createOrGetPrivateChat = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<CreateOrGetPrivateChatResponse> => {
    const uid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');
    const peerUid = assertDocumentId(input.peerUid, 'peerUid');

    if (peerUid === uid) {
      throw new HttpsError(
        'invalid-argument',
        'Du kannst keinen Privatchat mit dir selbst starten.',
      );
    }

    const { chatId, participantIds } = buildPrivateChatId(uid, peerUid);
    const db = getDb();
    const groupRef = db.collection('groups').doc(groupId);
    const callerMemberRef = groupRef.collection('groupMembers').doc(uid);
    const peerMemberRef = groupRef.collection('groupMembers').doc(peerUid);
    const chatRef = groupRef.collection('chats').doc(chatId);

    await db.runTransaction(async (tx) => {
      const [groupSnap, callerSnap, peerSnap, chatSnap] = await Promise.all([
        tx.get(groupRef),
        tx.get(callerMemberRef),
        tx.get(peerMemberRef),
        tx.get(chatRef),
      ]);

      if (!callerSnap.exists) {
        throw new HttpsError('permission-denied', 'Du bist kein Mitglied dieser Gruppe.');
      }
      if (!groupSnap.exists) {
        throw new HttpsError('not-found', 'Gruppe nicht gefunden.');
      }
      if (!peerSnap.exists) {
        throw new HttpsError(
          'failed-precondition',
          'Das ausgewählte Mitglied gehört nicht zu dieser Gruppe.',
        );
      }

      if (!chatSnap.exists) {
        const now = Timestamp.now();
        tx.set(chatRef, buildPrivateChatDoc(groupId, chatId, participantIds, now));
      }
    });

    safeLogger.info('Private chat ensured', {
      action: 'createOrGetPrivateChat',
      actorUid: uid,
      targetUid: peerUid,
      groupId,
      chatType: 'private',
    });

    return { chatId };
  },
);
