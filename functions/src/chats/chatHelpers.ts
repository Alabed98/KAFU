import type { DocumentData, Timestamp } from 'firebase-admin/firestore';

export const GROUP_MAIN_CHAT_ID = 'group_main';
export const ANONYMIZED_SENDER_ID = 'deleted_user';
export const ANONYMIZED_SENDER_NAME = 'Gelöschtes Mitglied';

export interface ChatDocData {
  id: string;
  groupId: string;
  type: 'group' | 'private';
  participantIds: string[];
  title: string | null;
  lastMessagePreview: string | null;
  lastMessageAt: Timestamp | null;
  lastMessageSenderId: string | null;
  pinnedMessageId: string | null;
  createdAt: Timestamp;
  updatedAt: Timestamp;
}

export interface SerializedChatMetadata {
  chatId: string;
  id: string;
  groupId: string;
  type: 'group' | 'private';
  participantIds: string[];
  title: string | null;
  lastMessagePreview: string | null;
  lastMessageAt: string | null;
  lastMessageSenderId: string | null;
  pinnedMessageId: string | null;
  createdAt: string;
  updatedAt: string;
}

export function buildGroupMainChatDoc(groupId: string, now: Timestamp): ChatDocData {
  return {
    id: GROUP_MAIN_CHAT_ID,
    groupId,
    type: 'group',
    participantIds: [],
    title: 'Gruppenchat',
    lastMessagePreview: null,
    lastMessageAt: null,
    lastMessageSenderId: null,
    pinnedMessageId: null,
    createdAt: now,
    updatedAt: now,
  };
}

export function buildPrivateChatId(
  uidA: string,
  uidB: string,
): { chatId: string; participantIds: [string, string] } {
  const sorted: [string, string] = uidA < uidB ? [uidA, uidB] : [uidB, uidA];
  return {
    chatId: `dm_${sorted[0]}_${sorted[1]}`,
    participantIds: sorted,
  };
}

export function buildPrivateChatDoc(
  groupId: string,
  chatId: string,
  participantIds: [string, string],
  now: Timestamp,
): ChatDocData {
  return {
    id: chatId,
    groupId,
    type: 'private',
    participantIds,
    title: null,
    lastMessagePreview: null,
    lastMessageAt: null,
    lastMessageSenderId: null,
    pinnedMessageId: null,
    createdAt: now,
    updatedAt: now,
  };
}

function toIsoOrNull(value: unknown): string | null {
  if (value && typeof value === 'object' && 'toDate' in value) {
    return (value as Timestamp).toDate().toISOString();
  }
  return null;
}

export function serializeChatMetadata(
  chatId: string,
  groupId: string,
  data: DocumentData,
): SerializedChatMetadata {
  const nowIso = new Date().toISOString();
  return {
    chatId,
    id: typeof data.id === 'string' ? data.id : chatId,
    groupId: typeof data.groupId === 'string' ? data.groupId : groupId,
    type: data.type === 'private' ? 'private' : 'group',
    participantIds: Array.isArray(data.participantIds)
      ? data.participantIds.filter((v): v is string => typeof v === 'string')
      : [],
    title: typeof data.title === 'string' ? data.title : null,
    lastMessagePreview:
      typeof data.lastMessagePreview === 'string' ? data.lastMessagePreview : null,
    lastMessageAt: toIsoOrNull(data.lastMessageAt),
    lastMessageSenderId:
      typeof data.lastMessageSenderId === 'string' ? data.lastMessageSenderId : null,
    pinnedMessageId: typeof data.pinnedMessageId === 'string' ? data.pinnedMessageId : null,
    createdAt: toIsoOrNull(data.createdAt) ?? nowIso,
    updatedAt: toIsoOrNull(data.updatedAt) ?? nowIso,
  };
}
