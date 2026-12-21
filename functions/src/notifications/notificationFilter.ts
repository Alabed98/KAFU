export type NotificationCategory =
  | 'chatMessage'
  | 'invitation'
  | 'eventChange'
  | 'eventReminder'
  | 'pollCreated'
  | 'matchKickoff'
  | 'predictionResults';

export const ALL_NOTIFICATION_CATEGORIES: readonly NotificationCategory[] = [
  'chatMessage',
  'invitation',
  'eventChange',
  'eventReminder',
  'pollCreated',
  'matchKickoff',
  'predictionResults',
] as const;

export interface UserNotificationSettings {
  notificationsEnabled?: boolean;
  preferences?: Partial<Record<NotificationCategory, boolean>>;
  fcmTokens?: string[];
}

export interface NotificationFilterInput {
  recipientUid: string;
  actorId: string;
  category: NotificationCategory;
  settings: UserNotificationSettings | null | undefined;
}

const STALE_FCM_ERROR_CODES = new Set<string>([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
  'messaging/mismatched-credential',
]);

/**
 * Pure notification delivery filter enforcing PRD §4.9:
 * 1. ZERO self-notify (recipientUid === actorId -> false)
 * 2. Master toggle (notificationsEnabled === false -> false)
 * 3. Per-category toggle (preferences[category] === false -> false; defaults to true when unset)
 */
export function shouldDeliverNotification(input: NotificationFilterInput): boolean {
  if (!input.recipientUid || input.recipientUid.trim().length === 0) {
    return false;
  }
  if (input.actorId && input.recipientUid === input.actorId) {
    return false;
  }
  const settings = input.settings;
  if (!settings) {
    return true;
  }
  if (settings.notificationsEnabled === false) {
    return false;
  }
  if (settings.preferences && settings.preferences[input.category] === false) {
    return false;
  }
  return true;
}

/**
 * Extracts up to 10 unique non-empty string FCM tokens from a user's private settings.
 */
export function extractValidFcmTokens(
  settings: UserNotificationSettings | null | undefined,
): string[] {
  if (!settings || !Array.isArray(settings.fcmTokens)) {
    return [];
  }
  const unique = new Set<string>();
  for (const token of settings.fcmTokens) {
    if (typeof token === 'string' && token.trim().length > 0 && token.trim().length <= 512) {
      unique.add(token.trim());
      if (unique.size >= 10) break;
    }
  }
  return [...unique];
}

/**
 * Returns true when an FCM error code indicates a permanently invalid/unregistered token
 * that should be pruned from users/{uid}/private/settings.
 */
export function isStaleFcmTokenError(errorCode: string | undefined): boolean {
  return typeof errorCode === 'string' && STALE_FCM_ERROR_CODES.has(errorCode);
}
