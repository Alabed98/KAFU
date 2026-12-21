import { FieldValue, Timestamp, type Firestore } from 'firebase-admin/firestore';
import { getAdminMessaging } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import {
  extractValidFcmTokens,
  isStaleFcmTokenError,
  shouldDeliverNotification,
  type NotificationCategory,
  type UserNotificationSettings,
} from './notificationFilter';

export interface MulticastSendPayload {
  tokens: string[];
  title: string;
  body: string;
  data: Record<string, string>;
}

export interface MulticastSendItemResult {
  success: boolean;
  errorCode?: string;
}

export interface MulticastSendResult {
  responses: MulticastSendItemResult[];
}

export interface FcmMulticastSender {
  sendMulticast(payload: MulticastSendPayload): Promise<MulticastSendResult>;
}

export interface DispatchNotificationInput {
  groupId: string;
  recipientUids: string[];
  actorId: string;
  category: NotificationCategory;
  title: string;
  body: string;
  targetRoute: string;
  now?: Timestamp;
}

export interface DispatchNotificationResult {
  createdCount: number;
  sentTokenCount: number;
  prunedTokensCount: number;
  skippedCount: number;
}

class FirebaseAdminFcmSender implements FcmMulticastSender {
  async sendMulticast(payload: MulticastSendPayload): Promise<MulticastSendResult> {
    try {
      const response = await getAdminMessaging().sendEachForMulticast({
        tokens: payload.tokens,
        notification: {
          title: payload.title,
          body: payload.body,
        },
        data: payload.data,
      });
      return {
        responses: response.responses.map((item) => ({
          success: item.success,
          errorCode: item.error?.code,
        })),
      };
    } catch {
      // Graceful no-op when FCM credentials/network are unavailable (e.g. local emulator).
      return {
        responses: payload.tokens.map(() => ({
          success: false,
          errorCode: 'messaging/unavailable',
        })),
      };
    }
  }
}

const defaultSender: FcmMulticastSender = new FirebaseAdminFcmSender();

function parseUserNotificationSettings(
  raw: Record<string, unknown> | undefined,
): UserNotificationSettings {
  if (!raw) {
    return {};
  }
  const notificationsEnabled =
    typeof raw.notificationsEnabled === 'boolean' ? raw.notificationsEnabled : undefined;
  const preferences: Partial<Record<NotificationCategory, boolean>> = {};
  if (raw.preferences && typeof raw.preferences === 'object' && !Array.isArray(raw.preferences)) {
    for (const [k, v] of Object.entries(raw.preferences as Record<string, unknown>)) {
      if (typeof v === 'boolean') {
        preferences[k as NotificationCategory] = v;
      }
    }
  }
  const fcmTokens = Array.isArray(raw.fcmTokens)
    ? raw.fcmTokens.filter((t): t is string => typeof t === 'string')
    : [];

  return { notificationsEnabled, preferences, fcmTokens };
}

/**
 * Loads all member UIDs for a group.
 */
export async function loadGroupMemberUids(db: Firestore, groupId: string): Promise<string[]> {
  const snap = await db.collection('groups').doc(groupId).collection('groupMembers').get();
  return snap.docs.map((d) => {
    const uid = d.data().uid;
    return typeof uid === 'string' && uid.length > 0 ? uid : d.id;
  });
}

/**
 * Dispatches in-app Firestore notifications under groups/{groupId}/notifications/{id}
 * and sends FCM multicast push notifications via an injectable sender.
 * Enforces ZERO self-notify, master/category preferences, and automatic stale FCM token pruning.
 * Never logs message contents, notification bodies, or FCM tokens.
 */
export async function dispatchGroupNotifications(
  db: Firestore,
  input: DispatchNotificationInput,
  sender: FcmMulticastSender = defaultSender,
): Promise<DispatchNotificationResult> {
  const now = input.now ?? Timestamp.now();
  const uniqueRecipients = [...new Set(input.recipientUids)].filter((uid) => uid.length > 0);

  let createdCount = 0;
  let skippedCount = 0;
  const tokenOwners: Array<{ uid: string; token: string }> = [];

  const settingsRefs = uniqueRecipients.map((uid) =>
    db.collection('users').doc(uid).collection('private').doc('settings'),
  );
  const settingsSnaps = settingsRefs.length > 0 ? await db.getAll(...settingsRefs) : [];

  const batch = db.batch();
  const notificationsCol = db.collection('groups').doc(input.groupId).collection('notifications');

  for (let i = 0; i < uniqueRecipients.length; i += 1) {
    const recipientUid = uniqueRecipients[i];
    const snap = settingsSnaps[i];
    const settings = snap?.exists
      ? parseUserNotificationSettings(snap.data() as Record<string, unknown>)
      : undefined;

    if (
      !shouldDeliverNotification({
        recipientUid,
        actorId: input.actorId,
        category: input.category,
        settings,
      })
    ) {
      skippedCount += 1;
      continue;
    }

    const notifRef = notificationsCol.doc();
    batch.set(notifRef, {
      id: notifRef.id,
      groupId: input.groupId,
      recipientUid,
      actorId: input.actorId,
      category: input.category,
      title: input.title,
      body: input.body,
      targetRoute: input.targetRoute,
      isRead: false,
      createdAt: now,
      updatedAt: now,
    });
    createdCount += 1;

    for (const token of extractValidFcmTokens(settings)) {
      tokenOwners.push({ uid: recipientUid, token });
    }
  }

  if (createdCount > 0) {
    await batch.commit();
  }

  let sentTokenCount = 0;
  let prunedTokensCount = 0;

  if (tokenOwners.length > 0) {
    const staleByUid = new Map<string, string[]>();
    const CHUNK_SIZE = 500;

    for (let i = 0; i < tokenOwners.length; i += CHUNK_SIZE) {
      const slice = tokenOwners.slice(i, i + CHUNK_SIZE);
      const result = await sender.sendMulticast({
        tokens: slice.map((item) => item.token),
        title: input.title,
        body: input.body,
        data: {
          groupId: input.groupId,
          category: input.category,
          targetRoute: input.targetRoute,
        },
      });

      for (let j = 0; j < slice.length; j += 1) {
        const res = result.responses[j];
        if (res?.success) {
          sentTokenCount += 1;
        } else if (isStaleFcmTokenError(res?.errorCode)) {
          const owner = slice[j];
          const existing = staleByUid.get(owner.uid) ?? [];
          existing.push(owner.token);
          staleByUid.set(owner.uid, existing);
        }
      }
    }

    if (staleByUid.size > 0) {
      const pruneBatch = db.batch();
      for (const [uid, staleTokens] of staleByUid.entries()) {
        const ref = db.collection('users').doc(uid).collection('private').doc('settings');
        pruneBatch.update(ref, {
          fcmTokens: FieldValue.arrayRemove(...staleTokens),
          updatedAt: now,
        });
        prunedTokensCount += staleTokens.length;
      }
      await pruneBatch.commit();
    }
  }

  safeLogger.info('Dispatched group notifications', {
    action: 'dispatchGroupNotifications',
    groupId: input.groupId,
    notificationCategory: input.category,
    count: createdCount,
  });

  return {
    createdCount,
    sentTokenCount,
    prunedTokensCount,
    skippedCount,
  };
}
