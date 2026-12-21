import { Timestamp, type Firestore } from 'firebase-admin/firestore';
import { onDocumentCreated, onDocumentWritten } from 'firebase-functions/v2/firestore';
import { GROUP_MAIN_CHAT_ID } from '../chats/chatHelpers';
import { KAFU_REGION } from '../config/region';
import {
  notifyOnChatMessage,
  notifyOnPollCreated,
} from '../notifications/notificationTriggers';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';

export type ActivityType =
  | 'event_created'
  | 'event_rsvp'
  | 'poll_created'
  | 'chat_media'
  | 'chat_message'
  | 'restaurant_proposed'
  | 'restaurant_round_created'
  | 'prediction_submitted';

export interface CreateActivityInput {
  groupId: string;
  type: ActivityType;
  actorId: string;
  actorDisplayName: string;
  title: string;
  subtitle: string | null;
  targetId: string | null;
  targetRoute: string | null;
  createdAt?: Timestamp;
}

export function normalizeActivityDisplayName(value: unknown): string {
  if (typeof value === 'string' && value.trim().length > 0) {
    return value.trim().slice(0, 80);
  }
  return 'Mitglied';
}

export function truncateActivityText(value: unknown, maxLen: number): string | null {
  if (typeof value !== 'string') {
    return null;
  }
  const trimmed = value.trim();
  if (trimmed.length === 0) {
    return null;
  }
  return trimmed.length > maxLen ? `${trimmed.slice(0, maxLen - 1)}…` : trimmed;
}

export async function resolveMemberDisplayName(
  db: Firestore,
  groupId: string,
  uid: string,
): Promise<string> {
  const memberSnap = await db
    .collection('groups')
    .doc(groupId)
    .collection('groupMembers')
    .doc(uid)
    .get();
  return normalizeActivityDisplayName(memberSnap.data()?.displayName);
}

export async function writeGroupActivity(
  db: Firestore,
  input: CreateActivityInput,
): Promise<void> {
  const activityRef = db.collection('groups').doc(input.groupId).collection('activities').doc();
  const createdAt = input.createdAt ?? Timestamp.now();

  await activityRef.set({
    id: activityRef.id,
    groupId: input.groupId,
    type: input.type,
    actorId: input.actorId,
    actorDisplayName: input.actorDisplayName,
    title: input.title,
    subtitle: input.subtitle,
    targetId: input.targetId,
    targetRoute: input.targetRoute,
    createdAt,
  });

  safeLogger.info('Group activity recorded', {
    action: 'writeGroupActivity',
    groupId: input.groupId,
    actorUid: input.actorId,
    activityType: input.type,
  });
}

/**
 * HOME-4: Records an activity item when a new group event is created.
 */
export const onEventCreatedActivity = onDocumentCreated(
  {
    document: 'groups/{groupId}/events/{eventId}',
    region: KAFU_REGION,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) {
      return;
    }
    const { groupId, eventId } = event.params;
    const data = snap.data();
    const actorId = typeof data.createdBy === 'string' ? data.createdBy : '';
    if (!actorId) {
      return;
    }

    const db = getDb();
    const actorDisplayName =
      typeof data.createdByName === 'string' && data.createdByName.trim().length > 0
        ? normalizeActivityDisplayName(data.createdByName)
        : await resolveMemberDisplayName(db, groupId, actorId);

    await writeGroupActivity(db, {
      groupId,
      type: 'event_created',
      actorId,
      actorDisplayName,
      title: `${actorDisplayName} hat ein Event erstellt`,
      subtitle: truncateActivityText(data.title, 120),
      targetId: eventId,
      targetRoute: `/events/${eventId}`,
    });
  },
);

/**
 * HOME-4: Records an activity item when a member responds "going" to an event.
 */
export const onEventRsvpActivity = onDocumentWritten(
  {
    document: 'groups/{groupId}/events/{eventId}/responses/{uid}',
    region: KAFU_REGION,
  },
  async (event) => {
    const change = event.data;
    if (!change || !change.after.exists) {
      return;
    }

    const beforeStatus = change.before.exists ? change.before.data()?.status : null;
    const afterStatus = change.after.data()?.status;
    if (afterStatus !== 'going' || beforeStatus === 'going') {
      return;
    }

    const { groupId, eventId, uid } = event.params;
    const db = getDb();
    const [actorDisplayName, eventSnap] = await Promise.all([
      resolveMemberDisplayName(db, groupId, uid),
      db.collection('groups').doc(groupId).collection('events').doc(eventId).get(),
    ]);

    const eventTitle = truncateActivityText(eventSnap.data()?.title, 120);

    await writeGroupActivity(db, {
      groupId,
      type: 'event_rsvp',
      actorId: uid,
      actorDisplayName,
      title: `${actorDisplayName} ist dabei`,
      subtitle: eventTitle,
      targetId: eventId,
      targetRoute: `/events/${eventId}`,
    });
  },
);

/**
 * HOME-4: Records an activity item when a poll is created in the group chat.
 * Private chat polls are never leaked into the group activity feed.
 */
export const onPollCreatedActivity = onDocumentCreated(
  {
    document: 'groups/{groupId}/polls/{pollId}',
    region: KAFU_REGION,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) {
      return;
    }

    const { groupId, pollId } = event.params;
    const data = snap.data();
    const chatId = typeof data.chatId === 'string' ? data.chatId : '';
    const db = getDb();

    // PRD §4.9: Dispatch pollCreated notification (with private chat isolation).
    await notifyOnPollCreated(db, groupId, data);

    // Never leak private chat polls into group activity feed.
    if (chatId !== GROUP_MAIN_CHAT_ID) {
      return;
    }

    const actorId = typeof data.createdBy === 'string' ? data.createdBy : '';
    if (!actorId) {
      return;
    }

    const actorDisplayName = await resolveMemberDisplayName(db, groupId, actorId);

    await writeGroupActivity(db, {
      groupId,
      type: 'poll_created',
      actorId,
      actorDisplayName,
      title: `${actorDisplayName} hat eine Umfrage gestartet`,
      subtitle: truncateActivityText(data.question, 120),
      targetId: pollId,
      targetRoute: `/chat/${GROUP_MAIN_CHAT_ID}`,
    });
  },
);

/**
 * HOME-4: Records an activity item for new messages/media in the main group chat ONLY.
 * Strictly ignores private chats (dm_*) and never logs or exposes private message content.
 */
export const onGroupChatMessageActivity = onDocumentCreated(
  {
    document: 'groups/{groupId}/chats/{chatId}/messages/{messageId}',
    region: KAFU_REGION,
  },
  async (event) => {
    const { groupId, chatId, messageId } = event.params;
    const snap = event.data;
    if (!snap) {
      return;
    }
    const data = snap.data();
    const db = getDb();

    // PRD §4.9: Dispatch chat notification (private chats strictly notify ONLY the peer, no text leak).
    await notifyOnChatMessage(db, groupId, chatId, data);

    // HARD PRIVACY BOUNDARY: Never process or leak private chat messages into group activities.
    if (chatId !== GROUP_MAIN_CHAT_ID) {
      return;
    }
    if (data.isDeleted === true || data.isAnonymized === true) {
      return;
    }

    const messageType = typeof data.type === 'string' ? data.type : 'text';
    // Poll creation already produces a dedicated 'poll_created' activity.
    if (messageType === 'poll') {
      return;
    }

    const actorId = typeof data.senderId === 'string' ? data.senderId : '';
    if (!actorId) {
      return;
    }

    const actorDisplayName =
      typeof data.senderDisplayName === 'string' && data.senderDisplayName.trim().length > 0
        ? normalizeActivityDisplayName(data.senderDisplayName)
        : await resolveMemberDisplayName(db, groupId, actorId);

    const isMedia =
      messageType === 'image' || messageType === 'video' || messageType === 'audio';

    let title: string;
    if (messageType === 'image') {
      title = `${actorDisplayName} hat ein Bild geteilt`;
    } else if (messageType === 'video') {
      title = `${actorDisplayName} hat ein Video geteilt`;
    } else if (messageType === 'audio') {
      title = `${actorDisplayName} hat eine Sprachnachricht gesendet`;
    } else {
      title = `${actorDisplayName} hat im Gruppenchat geschrieben`;
    }

    await writeGroupActivity(db, {
      groupId,
      type: isMedia ? 'chat_media' : 'chat_message',
      actorId,
      actorDisplayName,
      title,
      subtitle: null,
      targetId: messageId,
      targetRoute: `/chat/${GROUP_MAIN_CHAT_ID}`,
    });
  },
);
