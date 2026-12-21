import { Timestamp, type DocumentReference, type Firestore } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { KAFU_REGION } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import {
  dispatchGroupNotifications,
  loadGroupMemberUids,
  type FcmMulticastSender,
} from './notificationDispatcher';

export const KICKOFF_REMINDER_WINDOW_MS = 30 * 60 * 1000;

export interface EventReminderDispatchSummary {
  processedH24: number;
  processedH2: number;
  notificationsCreated: number;
}

export interface KickoffReminderDispatchSummary {
  processedMatches: number;
  notificationsCreated: number;
}

function extractTimestamp(value: unknown): Timestamp | null {
  if (value instanceof Timestamp) return value;
  if (value && typeof value === 'object' && 'toMillis' in value) {
    return value as Timestamp;
  }
  return null;
}

async function claimEventReminderSlot(
  db: Firestore,
  reminderRef: DocumentReference,
  slot: 'h24' | 'h2',
  now: Timestamp,
): Promise<{
  claimed: boolean;
  shouldNotify: boolean;
  groupId: string;
  eventId: string;
} | null> {
  const sentField = slot === 'h24' ? 'h24Sent' : 'h2Sent';
  const statusField = slot === 'h24' ? 'h24Status' : 'h2Status';
  const atField = slot === 'h24' ? 'h24At' : 'h2At';
  const sentAtField = slot === 'h24' ? 'h24SentAt' : 'h2SentAt';

  return db.runTransaction(async (tx) => {
    const snap = await tx.get(reminderRef);
    if (!snap.exists) return null;

    const data = snap.data() ?? {};
    if (data.cancelled === true || data[sentField] === true) {
      return null;
    }

    const dueAt = extractTimestamp(data[atField]);
    if (!dueAt || dueAt.toMillis() > now.toMillis()) {
      return null;
    }

    const groupId = typeof data.groupId === 'string' ? data.groupId : '';
    const eventId = typeof data.eventId === 'string' ? data.eventId : snap.id;
    if (!groupId || !eventId) {
      return null;
    }

    const eventStartAt = extractTimestamp(data.eventStartAt);
    const eventStillUpcoming = eventStartAt !== null && eventStartAt.toMillis() > now.toMillis();

    tx.update(reminderRef, {
      [sentField]: true,
      [statusField]: eventStillUpcoming ? 'sent' : 'past',
      [sentAtField]: eventStillUpcoming ? now : null,
      updatedAt: now,
    });

    return {
      claimed: true,
      shouldNotify: eventStillUpcoming,
      groupId,
      eventId,
    };
  });
}

/**
 * EVT-6: Pure/testable processor for due 24h & 2h event reminders.
 * Claims each reminder slot atomically (idempotent), skips cancelled/deleted/started events,
 * excludes declined RSVPs, and dispatches 'eventReminder' notifications.
 */
export async function processDueEventReminders(
  db: Firestore,
  now: Timestamp = Timestamp.now(),
  sender?: FcmMulticastSender,
): Promise<EventReminderDispatchSummary> {
  const [h24Snap, h2Snap] = await Promise.all([
    db
      .collectionGroup('eventReminders')
      .where('cancelled', '==', false)
      .where('h24Sent', '==', false)
      .where('h24At', '<=', now)
      .get(),
    db
      .collectionGroup('eventReminders')
      .where('cancelled', '==', false)
      .where('h2Sent', '==', false)
      .where('h2At', '<=', now)
      .get(),
  ]);

  let processedH24 = 0;
  let processedH2 = 0;
  let notificationsCreated = 0;

  const jobs: Array<{ ref: DocumentReference; slot: 'h24' | 'h2' }> = [
    ...h24Snap.docs.map((d) => ({ ref: d.ref, slot: 'h24' as const })),
    ...h2Snap.docs.map((d) => ({ ref: d.ref, slot: 'h2' as const })),
  ];

  for (const job of jobs) {
    const claim = await claimEventReminderSlot(db, job.ref, job.slot, now);
    if (!claim || !claim.claimed || !claim.shouldNotify) {
      continue;
    }

    const eventRef = db
      .collection('groups')
      .doc(claim.groupId)
      .collection('events')
      .doc(claim.eventId);
    const [eventSnap, memberUids, responsesSnap] = await Promise.all([
      eventRef.get(),
      loadGroupMemberUids(db, claim.groupId),
      eventRef.collection('responses').get(),
    ]);

    if (!eventSnap.exists) {
      continue;
    }

    const declinedUids = new Set<string>();
    for (const resp of responsesSnap.docs) {
      if (resp.data().status === 'declined') {
        declinedUids.add(resp.id);
      }
    }

    const eligibleRecipients = memberUids.filter((uid) => !declinedUids.has(uid));
    const eventTitleRaw = eventSnap.data()?.title;
    const eventTitle =
      typeof eventTitleRaw === 'string' && eventTitleRaw.trim().length > 0
        ? eventTitleRaw.trim().slice(0, 100)
        : 'Treffen';

    const label = job.slot === 'h24' ? 'in 24 Stunden' : 'in 2 Stunden';
    const dispatchRes = await dispatchGroupNotifications(
      db,
      {
        groupId: claim.groupId,
        recipientUids: eligibleRecipients,
        actorId: 'system',
        category: 'eventReminder',
        title: `Erinnerung: ${eventTitle}`,
        body: `Dein Event beginnt ${label}.`,
        targetRoute: `/events/${claim.eventId}`,
        now,
      },
      sender,
    );

    if (job.slot === 'h24') processedH24 += 1;
    else processedH2 += 1;
    notificationsCreated += dispatchRes.createdCount;
  }

  safeLogger.info('Processed due event reminders', {
    action: 'processDueEventReminders',
    count: processedH24 + processedH2,
  });

  return { processedH24, processedH2, notificationsCreated };
}

/**
 * PRD §4.9: Pure/testable processor for upcoming football match kickoff reminders (within 30 minutes).
 * Atomically marks matches with kickoffNotified: true for idempotency.
 */
export async function processDueKickoffReminders(
  db: Firestore,
  now: Timestamp = Timestamp.now(),
  sender?: FcmMulticastSender,
): Promise<KickoffReminderDispatchSummary> {
  const windowEnd = Timestamp.fromMillis(now.toMillis() + KICKOFF_REMINDER_WINDOW_MS);
  const matchesSnap = await db
    .collection('footballMatches')
    .where('status', '==', 'scheduled')
    .where('kickoffAt', '>', now)
    .where('kickoffAt', '<=', windowEnd)
    .get();

  const dueMatches = matchesSnap.docs.filter(
    (docSnap) => docSnap.data().kickoffNotified !== true && docSnap.data().source !== 'demo',
  );
  if (dueMatches.length === 0) {
    return { processedMatches: 0, notificationsCreated: 0 };
  }

  const groupsSnap = await db.collection('groups').get();
  const groupIds = groupsSnap.docs.map((d) => d.id);

  let processedMatches = 0;
  let notificationsCreated = 0;

  for (const matchDoc of dueMatches) {
    const claimed = await db.runTransaction(async (tx) => {
      const fresh = await tx.get(matchDoc.ref);
      if (!fresh.exists) return null;
      const d = fresh.data() ?? {};
      if (d.status !== 'scheduled' || d.kickoffNotified === true || d.source === 'demo') {
        return null;
      }
      const kickoffAt = extractTimestamp(d.kickoffAt);
      if (!kickoffAt || kickoffAt.toMillis() <= now.toMillis()) return null;

      tx.update(matchDoc.ref, {
        kickoffNotified: true,
        kickoffNotifiedAt: now,
      });

      return {
        matchId: fresh.id,
        homeTeam: typeof d.homeTeam === 'string' ? d.homeTeam.trim() : 'Heim',
        awayTeam: typeof d.awayTeam === 'string' ? d.awayTeam.trim() : 'Auswärts',
      };
    });

    if (!claimed) continue;

    for (const groupId of groupIds) {
      const memberUids = await loadGroupMemberUids(db, groupId);
      const res = await dispatchGroupNotifications(
        db,
        {
          groupId,
          recipientUids: memberUids,
          actorId: 'system',
          category: 'matchKickoff',
          title: `Anpfiff in Kürze: ${claimed.homeTeam} – ${claimed.awayTeam}`,
          body: 'Gib jetzt noch deinen Tipp vor dem Anpfiff ab!',
          targetRoute: `/football/matches/${claimed.matchId}`,
          now,
        },
        sender,
      );
      notificationsCreated += res.createdCount;
    }

    processedMatches += 1;
  }

  safeLogger.info('Processed due kickoff reminders', {
    action: 'processDueKickoffReminders',
    count: processedMatches,
  });

  return { processedMatches, notificationsCreated };
}

/**
 * Scheduled Cloud Function (europe-west3) dispatching due EVT-6 24h & 2h event reminders.
 */
export const dispatchDueEventReminders = onSchedule(
  {
    schedule: 'every 15 minutes',
    region: KAFU_REGION,
    timeZone: 'Europe/Berlin',
  },
  async () => {
    await processDueEventReminders(getDb());
  },
);

/**
 * Scheduled Cloud Function (europe-west3) dispatching matchKickoff reminders within 30 min of kickoff.
 */
export const dispatchDueKickoffReminders = onSchedule(
  {
    schedule: 'every 10 minutes',
    region: KAFU_REGION,
    timeZone: 'Europe/Berlin',
  },
  async () => {
    await processDueKickoffReminders(getDb());
  },
);
