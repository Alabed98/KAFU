import { Timestamp, type DocumentData, type Firestore } from 'firebase-admin/firestore';
import { onDocumentCreated } from 'firebase-functions/v2/firestore';
import { GROUP_MAIN_CHAT_ID } from '../chats/chatHelpers';
import { KAFU_REGION } from '../config/region';
import { getDb } from '../utils/firebase';
import { dispatchGroupNotifications, loadGroupMemberUids } from './notificationDispatcher';

function normalizeName(value: unknown, fallback = 'Mitglied'): string {
  if (typeof value === 'string' && value.trim().length > 0) {
    return value.trim().slice(0, 80);
  }
  return fallback;
}

function truncate(value: unknown, maxLen: number): string {
  if (typeof value !== 'string') return '';
  const trimmed = value.trim();
  if (trimmed.length <= maxLen) return trimmed;
  return `${trimmed.slice(0, maxLen - 1)}…`;
}

function extractMillis(value: unknown): number | null {
  if (value instanceof Timestamp) return value.toMillis();
  if (value && typeof value === 'object' && 'toMillis' in value) {
    return (value as Timestamp).toMillis();
  }
  return null;
}

export function didEventUserFieldsChange(
  before: DocumentData | undefined,
  after: DocumentData | undefined,
): boolean {
  if (!before || !after) return true;
  return (
    before.title !== after.title ||
    before.description !== after.description ||
    before.category !== after.category ||
    before.location !== after.location ||
    (before.budgetCents ?? null) !== (after.budgetCents ?? null) ||
    extractMillis(before.startAt) !== extractMillis(after.startAt)
  );
}

/**
 * PRD §4.9: Dispatches chatMessage notifications for group & private chats.
 * - Private chats notify ONLY the other participant (ZERO leak to other members/admins).
 * - NEVER includes raw message text or PII in notification body or logs.
 */
export async function notifyOnChatMessage(
  db: Firestore,
  groupId: string,
  chatId: string,
  data: DocumentData,
): Promise<void> {
  if (data.isDeleted === true || data.isAnonymized === true) return;

  const messageType = typeof data.type === 'string' ? data.type : 'text';
  // Polls trigger their own dedicated 'pollCreated' notification.
  if (messageType === 'poll') return;

  const senderId = typeof data.senderId === 'string' ? data.senderId : '';
  if (!senderId) return;

  const senderName = normalizeName(data.senderDisplayName);

  if (chatId === GROUP_MAIN_CHAT_ID) {
    const memberUids = await loadGroupMemberUids(db, groupId);
    let body = `${senderName} hat im Gruppenchat geschrieben.`;
    if (messageType === 'image') body = `${senderName} hat ein Bild geteilt.`;
    else if (messageType === 'video') body = `${senderName} hat ein Video geteilt.`;
    else if (messageType === 'audio') body = `${senderName} hat eine Sprachnachricht gesendet.`;

    await dispatchGroupNotifications(db, {
      groupId,
      recipientUids: memberUids,
      actorId: senderId,
      category: 'chatMessage',
      title: 'Neue Nachricht im Gruppenchat',
      body,
      targetRoute: `/chat/${GROUP_MAIN_CHAT_ID}`,
    });
    return;
  }

  // Private chat: strictly isolate to chat participants and NEVER leak message text!
  const chatSnap = await db
    .collection('groups')
    .doc(groupId)
    .collection('chats')
    .doc(chatId)
    .get();
  if (!chatSnap.exists) return;

  const chatData = chatSnap.data();
  const participants = Array.isArray(chatData?.participantIds)
    ? chatData.participantIds.filter((u): u is string => typeof u === 'string')
    : [];
  const recipients = participants.filter((uid) => uid !== senderId);
  if (recipients.length === 0) return;

  await dispatchGroupNotifications(db, {
    groupId,
    recipientUids: recipients,
    actorId: senderId,
    category: 'chatMessage',
    title: `Neue private Nachricht von ${senderName}`,
    body: 'Öffne den Chat, um die Nachricht zu lesen.',
    targetRoute: `/chat/${chatId}`,
  });
}

/**
 * PRD §4.9: Dispatches pollCreated notifications (respecting private chat isolation).
 */
export async function notifyOnPollCreated(
  db: Firestore,
  groupId: string,
  data: DocumentData,
): Promise<void> {
  const actorId = typeof data.createdBy === 'string' ? data.createdBy : '';
  const chatId = typeof data.chatId === 'string' ? data.chatId : GROUP_MAIN_CHAT_ID;
  if (!actorId) return;

  let recipientUids: string[];
  if (chatId === GROUP_MAIN_CHAT_ID) {
    recipientUids = await loadGroupMemberUids(db, groupId);
  } else {
    const chatSnap = await db
      .collection('groups')
      .doc(groupId)
      .collection('chats')
      .doc(chatId)
      .get();
    recipientUids = Array.isArray(chatSnap.data()?.participantIds)
      ? chatSnap.data()?.participantIds.filter((u: unknown): u is string => typeof u === 'string')
      : [];
  }

  const question = truncate(data.question, 100);
  await dispatchGroupNotifications(db, {
    groupId,
    recipientUids,
    actorId,
    category: 'pollCreated',
    title: 'Neue Umfrage gestartet',
    body: chatId === GROUP_MAIN_CHAT_ID && question ? question : 'Stimme jetzt ab!',
    targetRoute: `/chat/${chatId}`,
  });
}

/**
 * PRD §4.9: Dispatches eventChange notifications on event create, user-field update, or delete.
 * Ignores server-side mirror writes where only `reminders` changed (preventing duplicate notifications).
 */
export async function notifyOnEventWritten(
  db: Firestore,
  groupId: string,
  eventId: string,
  beforeData: DocumentData | undefined,
  afterData: DocumentData | undefined,
): Promise<void> {
  if (!beforeData && afterData) {
    const actorId = typeof afterData.createdBy === 'string' ? afterData.createdBy : '';
    const title = truncate(afterData.title, 100) || 'Neues Event';
    const creatorName = normalizeName(afterData.createdByName);
    const memberUids = await loadGroupMemberUids(db, groupId);

    await dispatchGroupNotifications(db, {
      groupId,
      recipientUids: memberUids,
      actorId,
      category: 'eventChange',
      title: `Neues Event: ${title}`,
      body: `${creatorName} hat ein neues Treffen erstellt.`,
      targetRoute: `/events/${eventId}`,
    });
    return;
  }

  if (beforeData && afterData) {
    if (!didEventUserFieldsChange(beforeData, afterData)) {
      return;
    }

    const actorId = typeof afterData.createdBy === 'string' ? afterData.createdBy : '';
    const title = truncate(afterData.title, 100) || 'Event';
    const memberUids = await loadGroupMemberUids(db, groupId);

    await dispatchGroupNotifications(db, {
      groupId,
      recipientUids: memberUids,
      actorId,
      category: 'eventChange',
      title: `Event aktualisiert: ${title}`,
      body: 'Details oder Uhrzeit des Events wurden geändert.',
      targetRoute: `/events/${eventId}`,
    });
    return;
  }

  if (beforeData && !afterData) {
    const actorId = typeof beforeData.createdBy === 'string' ? beforeData.createdBy : '';
    const title = truncate(beforeData.title, 100) || 'Event';
    const memberUids = await loadGroupMemberUids(db, groupId);

    await dispatchGroupNotifications(db, {
      groupId,
      recipientUids: memberUids,
      actorId,
      category: 'eventChange',
      title: `Event abgesagt: ${title}`,
      body: 'Dieses Event wurde entfernt.',
      targetRoute: '/events',
    });
  }
}

/**
 * PRD §4.9: Dispatches invitation notification when a group admin creates an invitation.
 * NEVER exposes the invite code or hash.
 */
export const onInvitationCreatedNotification = onDocumentCreated(
  {
    document: 'invitations/{codeHash}',
    region: KAFU_REGION,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const data = snap.data();
    const groupId = typeof data.groupId === 'string' ? data.groupId : '';
    const actorId = typeof data.createdBy === 'string' ? data.createdBy : '';
    if (!groupId || !actorId) return;

    const db = getDb();
    const memberUids = await loadGroupMemberUids(db, groupId);

    await dispatchGroupNotifications(db, {
      groupId,
      recipientUids: memberUids,
      actorId,
      category: 'invitation',
      title: 'Neue Gruppeneinladung',
      body: 'Eine neue Einladung für eure Gruppe wurde erstellt.',
      targetRoute: '/kafu/group-management',
    });
  },
);
