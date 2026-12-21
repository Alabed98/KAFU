export type ActiveReminderStatus = 'scheduled' | 'past';
export type ReminderStatus = ActiveReminderStatus | 'cancelled';

export const REMINDER_24H_MS = 24 * 60 * 60 * 1000;
export const REMINDER_2H_MS = 2 * 60 * 60 * 1000;

export interface ComputedEventReminders {
  h24At: Date;
  h2At: Date;
  h24Status: ActiveReminderStatus;
  h2Status: ActiveReminderStatus;
}

export interface StoredReminderSummary {
  h24AtMillis: number | null;
  h2AtMillis: number | null;
  h24Status: string | null;
  h2Status: string | null;
}

/**
 * Pure UTC reminder schedule calculation for EVT-6 (ADR-003).
 * Default reminders: 24 hours and 2 hours before event startAt (UTC).
 */
export function computeEventReminders(
  startAt: Date,
  now: Date = new Date(),
): ComputedEventReminders {
  const startMs = startAt.getTime();
  const nowMs = now.getTime();
  const h24Ms = startMs - REMINDER_24H_MS;
  const h2Ms = startMs - REMINDER_2H_MS;

  return {
    h24At: new Date(h24Ms),
    h2At: new Date(h2Ms),
    h24Status: h24Ms > nowMs ? 'scheduled' : 'past',
    h2Status: h2Ms > nowMs ? 'scheduled' : 'past',
  };
}

/**
 * Checks whether stored reminder metadata already matches the freshly computed schedule,
 * preventing unnecessary writes and infinite Firestore trigger loops.
 */
export function remindersAlreadyMatch(
  existing: StoredReminderSummary | null,
  computed: ComputedEventReminders,
): boolean {
  if (!existing) {
    return false;
  }
  return (
    existing.h24AtMillis === computed.h24At.getTime() &&
    existing.h2AtMillis === computed.h2At.getTime() &&
    existing.h24Status === computed.h24Status &&
    existing.h2Status === computed.h2Status
  );
}
