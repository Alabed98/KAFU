import { Timestamp, type DocumentReference, type Firestore } from 'firebase-admin/firestore';
import { ANONYMIZED_SENDER_ID, ANONYMIZED_SENDER_NAME } from '../chats/chatHelpers';
import { deleteStorageFileSafe, deleteStoragePrefixSafe } from '../utils/groupHelpers';

const MAX_BATCH_WRITES = 400;
const MEDIA_REMOVED_PLACEHOLDER = '[Medien entfernt]';

export interface AnonymizeUserChatsResult {
  anonymizedMessagesCount: number;
  deletedMediaCount: number;
}

interface PendingUpdate {
  ref: DocumentReference;
  data: Record<string, unknown>;
}

async function commitUpdatesInChunks(db: Firestore, updates: PendingUpdate[]): Promise<void> {
  for (let i = 0; i < updates.length; i += MAX_BATCH_WRITES) {
    const chunk = updates.slice(i, i + MAX_BATCH_WRITES);
    const batch = db.batch();
    for (const item of chunk) {
      batch.update(item.ref, item.data);
    }
    await batch.commit();
  }
}

/**
 * AUTH-3 Phase 2: Anonymizes all chat messages authored by the deleted user across a group
 * (both group chat and private chats) and deletes their uploaded chat media files from Storage.
 */
export async function anonymizeUserChatsInGroup(
  db: Firestore,
  groupId: string,
  uid: string,
  now: Timestamp,
): Promise<AnonymizeUserChatsResult> {
  const chatsSnap = await db.collection('groups').doc(groupId).collection('chats').get();
  if (chatsSnap.empty) {
    return { anonymizedMessagesCount: 0, deletedMediaCount: 0 };
  }

  const pendingUpdates: PendingUpdate[] = [];
  const mediaPathsToDelete = new Set<string>();
  const mediaPrefixesToDelete = new Set<string>();
  let anonymizedMessagesCount = 0;

  for (const chatDoc of chatsSnap.docs) {
    const chatData = chatDoc.data();
    const messagesSnap = await chatDoc.ref.collection('messages').where('senderId', '==', uid).get();

    for (const msgDoc of messagesSnap.docs) {
      const data = msgDoc.data();
      const mediaType =
        data.type === 'image' || data.type === 'video' || data.type === 'audio';
      const hasMediaUrl = typeof data.mediaUrl === 'string' && data.mediaUrl.length > 0;
      const mediaStoragePath =
        typeof data.mediaStoragePath === 'string' && data.mediaStoragePath.trim().length > 0
          ? data.mediaStoragePath.trim()
          : null;
      const hasMedia = mediaType || hasMediaUrl || mediaStoragePath !== null;

      if (mediaStoragePath) {
        mediaPathsToDelete.add(mediaStoragePath);
      }
      if (hasMedia) {
        mediaPrefixesToDelete.add(`groups/${groupId}/chats/${chatDoc.id}/${msgDoc.id}/`);
      }

      const existingText = typeof data.text === 'string' ? data.text.trim() : '';
      let anonymizedText: string;
      if (data.isDeleted === true) {
        anonymizedText = '';
      } else if (hasMedia && existingText.length === 0) {
        anonymizedText = MEDIA_REMOVED_PLACEHOLDER;
      } else {
        anonymizedText = existingText;
      }

      pendingUpdates.push({
        ref: msgDoc.ref,
        data: {
          senderId: ANONYMIZED_SENDER_ID,
          senderDisplayName: ANONYMIZED_SENDER_NAME,
          isAnonymized: true,
          text: anonymizedText,
          mediaUrl: null,
          mediaStoragePath: null,
          mediaMimeType: null,
          mediaSizeBytes: null,
          audioDurationSeconds: null,
          updatedAt: now,
        },
      });
      anonymizedMessagesCount += 1;
    }

    if (chatData.lastMessageSenderId === uid) {
      pendingUpdates.push({
        ref: chatDoc.ref,
        data: {
          lastMessageSenderId: ANONYMIZED_SENDER_ID,
          updatedAt: now,
        },
      });
    }
  }

  if (pendingUpdates.length > 0) {
    await commitUpdatesInChunks(db, pendingUpdates);
  }

  let deletedMediaCount = 0;
  for (const mediaPath of mediaPathsToDelete) {
    const deleted = await deleteStorageFileSafe(mediaPath, 'deleteAccount');
    if (deleted) {
      deletedMediaCount += 1;
    }
  }
  for (const prefix of mediaPrefixesToDelete) {
    await deleteStoragePrefixSafe(prefix, 'deleteAccount');
  }

  return { anonymizedMessagesCount, deletedMediaCount };
}
