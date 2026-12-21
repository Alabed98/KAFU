import * as firebaseLogger from 'firebase-functions/logger';

/**
 * Allowed non-PII metadata keys for structured logs.
 * Explicitly excludes emails, birthdays, message contents, invite codes, and auth/FCM tokens.
 */
export interface SafeLogContext {
  action?: string;
  actorUid?: string;
  targetUid?: string;
  groupId?: string;
  chatType?: 'group' | 'private';
  eventId?: string;
  pollId?: string;
  matchId?: string;
  competitionId?: string;
  restaurantId?: string;
  roundId?: string;
  notificationCategory?: string;
  count?: number;
  activityType?: string;
  role?: 'admin' | 'member';
  codeHashPrefix?: string;
  deletedGroupsCount?: number;
  anonymizedMessagesCount?: number;
  deletedMediaCount?: number;
  groupDeleted?: boolean;
  reason?: string;
  errorCode?: string;
}

function sanitizeContext(context?: SafeLogContext): Record<string, unknown> {
  if (!context) {
    return {};
  }
  const safe: Record<string, unknown> = {};
  if (context.action !== undefined) safe.action = context.action;
  if (context.actorUid !== undefined) safe.actorUid = context.actorUid;
  if (context.targetUid !== undefined) safe.targetUid = context.targetUid;
  if (context.groupId !== undefined) safe.groupId = context.groupId;
  if (context.chatType !== undefined) safe.chatType = context.chatType;
  if (context.eventId !== undefined) safe.eventId = context.eventId;
  if (context.pollId !== undefined) safe.pollId = context.pollId;
  if (context.matchId !== undefined) safe.matchId = context.matchId;
  if (context.competitionId !== undefined) safe.competitionId = context.competitionId;
  if (context.restaurantId !== undefined) safe.restaurantId = context.restaurantId;
  if (context.roundId !== undefined) safe.roundId = context.roundId;
  if (context.notificationCategory !== undefined) {
    safe.notificationCategory = context.notificationCategory;
  }
  if (context.count !== undefined) safe.count = context.count;
  if (context.activityType !== undefined) safe.activityType = context.activityType;
  if (context.role !== undefined) safe.role = context.role;
  if (context.codeHashPrefix !== undefined) safe.codeHashPrefix = context.codeHashPrefix;
  if (context.deletedGroupsCount !== undefined) {
    safe.deletedGroupsCount = context.deletedGroupsCount;
  }
  if (context.anonymizedMessagesCount !== undefined) {
    safe.anonymizedMessagesCount = context.anonymizedMessagesCount;
  }
  if (context.deletedMediaCount !== undefined) {
    safe.deletedMediaCount = context.deletedMediaCount;
  }
  if (context.groupDeleted !== undefined) safe.groupDeleted = context.groupDeleted;
  if (context.reason !== undefined) safe.reason = context.reason;
  if (context.errorCode !== undefined) safe.errorCode = context.errorCode;
  return safe;
}

export const safeLogger = {
  info(message: string, context?: SafeLogContext): void {
    firebaseLogger.info(message, sanitizeContext(context));
  },
  warn(message: string, context?: SafeLogContext): void {
    firebaseLogger.warn(message, sanitizeContext(context));
  },
  error(message: string, context?: SafeLogContext): void {
    firebaseLogger.error(message, sanitizeContext(context));
  },
};
