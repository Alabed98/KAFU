import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { KAFU_REGION } from '../config/region';
import { notifyOnEventWritten } from '../notifications/notificationTriggers';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import {
  computeEventReminders,
  remindersAlreadyMatch,
  type StoredReminderSummary,
} from './reminderLogic';

function extractTimestamp(value: unknown): Timestamp | null {
  if (value instanceof Timestamp) {
    return value;
  }
  if (value && typeof value === 'object' && 'toDate' in value && 'toMillis' in value) {
    return value as Timestamp;
  }
  return null;
}

function extractStoredReminders(data: DocumentData | undefined): StoredReminderSummary | null {
  const raw = data?.reminders;
  if (!raw || typeof raw !== 'object') {
    return null;
  }
  const record = raw as Record<string, unknown>;
  const h24Ts = extractTimestamp(record.h24At);
  const h2Ts = extractTimestamp(record.h2At);
  return {
    h24AtMillis: h24Ts ? h24Ts.toMillis() : null,
    h2AtMillis: h2Ts ? h2Ts.toMillis() : null,
    h24Status: typeof record.h24Status === 'string' ? record.h24Status : null,
    h2Status: typeof record.h2Status === 'string' ? record.h2Status : null,
  };
}

/**
 * EVT-6 (ADR-003): Maintains server-authoritative UTC reminder schedules (24h & 2h before startAt)
 * in groups/{groupId}/eventReminders/{eventId} and mirrors summary metadata on the event doc.
 * Handles create, startAt update, and delete (cancellation) without trigger loops.
 */
export const onEventWritten = onDocumentWritten(
  {
    document: 'groups/{groupId}/events/{eventId}',
    region: KAFU_REGION,
  },
  async (event) => {
    const change = event.data;
    if (!change) {
      return;
    }

    const { groupId, eventId } = event.params;
    const db = getDb();
    const reminderRef = db
      .collection('groups')
      .doc(groupId)
      .collection('eventReminders')
      .doc(eventId);
    const now = Timestamp.now();

    // Event deleted -> mark reminder schedule cancelled in server-only collection.
    if (!change.after.exists) {
      const beforeData = change.before.exists ? change.before.data() : undefined;
      const previousStartAt = extractTimestamp(beforeData?.startAt);

      await reminderRef.set({
        eventId,
        groupId,
        eventStartAt: previousStartAt,
        h24At: null,
        h2At: null,
        h24Status: 'cancelled',
        h2Status: 'cancelled',
        h24Sent: true,
        h2Sent: true,
        h24SentAt: null,
        h2SentAt: null,
        cancelled: true,
        cancelledAt: now,
        updatedAt: now,
      });

      await notifyOnEventWritten(db, groupId, eventId, beforeData, undefined);

      safeLogger.info('Event reminder schedule cancelled', {
        action: 'onEventWritten',
        groupId,
        eventId,
      });
      return;
    }

    const beforeData = change.before.exists ? change.before.data() : undefined;
    const afterData = change.after.data();
    await notifyOnEventWritten(db, groupId, eventId, beforeData, afterData);

    const startAtTs = extractTimestamp(afterData?.startAt);
    if (!startAtTs) {
      return;
    }

    const computed = computeEventReminders(startAtTs.toDate(), now.toDate());
    const existingReminders = extractStoredReminders(afterData);

    // Loop prevention: if event doc already has matching reminder metadata and startAt didn't change, exit.
    let startAtUnchanged = false;
    if (change.before.exists) {
      const beforeStartAt = extractTimestamp(change.before.data()?.startAt);
      startAtUnchanged =
        beforeStartAt !== null && beforeStartAt.toMillis() === startAtTs.toMillis();
      if (startAtUnchanged && remindersAlreadyMatch(existingReminders, computed)) {
        return;
      }
    }

    const h24Timestamp = Timestamp.fromDate(computed.h24At);
    const h2Timestamp = Timestamp.fromDate(computed.h2At);

    // Preserve already-sent reminder states when only non-time fields (e.g. description/location) changed.
    let existingRemData: DocumentData | undefined;
    if (startAtUnchanged) {
      const existingRemSnap = await reminderRef.get();
      if (existingRemSnap.exists && existingRemSnap.data()?.cancelled !== true) {
        existingRemData = existingRemSnap.data();
      }
    }

    const preserveH24Sent = startAtUnchanged && existingRemData?.h24Sent === true;
    const preserveH2Sent = startAtUnchanged && existingRemData?.h2Sent === true;

    // When startAt moves so a reminder time is in the future ('scheduled'), reset sent flags to false;
    // when already in the past, mark sent=true so past reminders are not retroactively dispatched.
    const reminderDoc = {
      eventId,
      groupId,
      eventStartAt: startAtTs,
      h24At: h24Timestamp,
      h2At: h2Timestamp,
      h24Status:
        preserveH24Sent && existingRemData?.h24Status === 'sent' ? 'sent' : computed.h24Status,
      h2Status: preserveH2Sent && existingRemData?.h2Status === 'sent' ? 'sent' : computed.h2Status,
      h24Sent: preserveH24Sent ? true : computed.h24Status !== 'scheduled',
      h2Sent: preserveH2Sent ? true : computed.h2Status !== 'scheduled',
      h24SentAt: preserveH24Sent ? (extractTimestamp(existingRemData?.h24SentAt) ?? null) : null,
      h2SentAt: preserveH2Sent ? (extractTimestamp(existingRemData?.h2SentAt) ?? null) : null,
      cancelled: false,
      cancelledAt: null,
      updatedAt: now,
    };

    const eventReminderMeta = {
      h24At: h24Timestamp,
      h2At: h2Timestamp,
      h24Status: computed.h24Status,
      h2Status: computed.h2Status,
      updatedAt: now,
    };

    await Promise.all([
      reminderRef.set(reminderDoc),
      change.after.ref.update({ reminders: eventReminderMeta }).catch((err: unknown) => {
        // Ignore NOT_FOUND if event was concurrently deleted right after write.
        if (err && typeof err === 'object' && 'code' in err && (err as { code: unknown }).code === 5) {
          return;
        }
        throw err;
      }),
    ]);

    safeLogger.info('Event reminder schedule synced', {
      action: 'onEventWritten',
      groupId,
      eventId,
    });
  },
);
