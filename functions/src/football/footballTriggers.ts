import { Timestamp } from 'firebase-admin/firestore';
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { KAFU_REGION } from '../config/region';
import {
  dispatchGroupNotifications,
  loadGroupMemberUids,
} from '../notifications/notificationDispatcher';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import { recomputeGroupFootballInFirestore } from './recomputeGroupFootball';

function extractTimestamp(value: unknown): Timestamp | null {
  if (value instanceof Timestamp) return value;
  if (value && typeof value === 'object' && 'toMillis' in value) {
    return value as Timestamp;
  }
  return null;
}

function asNullableInt(value: unknown): number | null {
  return typeof value === 'number' && Number.isInteger(value) ? value : null;
}

/**
 * FB-4..7: Reacts to server-authoritative writes on footballMatches/{matchId}.
 * 1. Propagates postponed/rescheduled kickoffAt to all group predictions (preserving hidden-until-kickoff).
 * 2. Idempotently recomputes prediction scores, leaderboards, and challenges on finish/correction/cancel.
 * 3. Dispatches predictionResults notifications when a match finishes or its result is corrected.
 */
export const onFootballMatchWritten = onDocumentWritten(
  {
    document: 'footballMatches/{matchId}',
    region: KAFU_REGION,
  },
  async (event) => {
    const change = event.data;
    if (!change || !change.after.exists) {
      return;
    }

    const { matchId } = event.params;
    const beforeData = change.before.exists ? change.before.data() : undefined;
    const afterData = change.after.data();
    if (!afterData) {
      return;
    }

    const beforeKickoff = extractTimestamp(beforeData?.kickoffAt);
    const afterKickoff = extractTimestamp(afterData.kickoffAt);
    const kickoffChanged =
      beforeKickoff !== null &&
      afterKickoff !== null &&
      beforeKickoff.toMillis() !== afterKickoff.toMillis();

    const beforeStatus = typeof beforeData?.status === 'string' ? beforeData.status : null;
    const afterStatus = typeof afterData.status === 'string' ? afterData.status : 'scheduled';
    const beforeHome = asNullableInt(beforeData?.homeGoals90);
    const beforeAway = asNullableInt(beforeData?.awayGoals90);
    const afterHome = asNullableInt(afterData.homeGoals90);
    const afterAway = asNullableInt(afterData.awayGoals90);

    const isFinishedWithScore =
      afterStatus === 'finished' && afterHome !== null && afterAway !== null;
    const scoreOrFinishChanged =
      isFinishedWithScore &&
      (beforeStatus !== 'finished' || beforeHome !== afterHome || beforeAway !== afterAway);
    const retractedFromFinished =
      beforeStatus === 'finished' && (afterStatus !== 'finished' || !isFinishedWithScore);
    const becameCancelled = afterStatus === 'cancelled' && beforeStatus !== 'cancelled';

    const scoringRelevantChanged =
      scoreOrFinishChanged || retractedFromFinished || becameCancelled;

    if (!kickoffChanged && !scoringRelevantChanged) {
      return;
    }

    const db = getDb();
    const now = Timestamp.now();

    // If a postponed match moved to a future kickoff after already being kickoff-notified, reset flag.
    if (kickoffChanged && afterKickoff && afterKickoff.toMillis() > now.toMillis()) {
      if (afterData.kickoffNotified === true) {
        await change.after.ref.update({
          kickoffNotified: false,
          kickoffNotifiedAt: null,
        });
      }
    }

    const predictionsSnap = await db
      .collectionGroup('footballPredictions')
      .where('matchId', '==', matchId)
      .get();

    if (predictionsSnap.empty) {
      return;
    }

    // 1. Propagate updated kickoffAt to all predictions for postponed/rescheduled matches.
    if (kickoffChanged && afterKickoff) {
      const BATCH_LIMIT = 400;
      for (let i = 0; i < predictionsSnap.docs.length; i += BATCH_LIMIT) {
        const batch = db.batch();
        for (const predDoc of predictionsSnap.docs.slice(i, i + BATCH_LIMIT)) {
          batch.update(predDoc.ref, {
            kickoffAt: afterKickoff,
            updatedAt: now,
          });
        }
        await batch.commit();
      }

      safeLogger.info('Propagated rescheduled match kickoffAt to predictions', {
        action: 'onFootballMatchWritten',
        matchId,
        count: predictionsSnap.size,
      });
    }

    // 2. Recompute every affected group idempotently and dispatch predictionResults notifications.
    if (scoringRelevantChanged) {
      const affectedGroupIds = new Set<string>();
      for (const predDoc of predictionsSnap.docs) {
        const groupId = predDoc.data().groupId;
        if (typeof groupId === 'string' && groupId.length > 0) {
          affectedGroupIds.add(groupId);
        }
      }

      const homeTeam = typeof afterData.homeTeam === 'string' ? afterData.homeTeam.trim() : 'Heim';
      const awayTeam =
        typeof afterData.awayTeam === 'string' ? afterData.awayTeam.trim() : 'Auswärts';
      const isCorrection = beforeStatus === 'finished' && scoreOrFinishChanged;

      for (const groupId of affectedGroupIds) {
        await recomputeGroupFootballInFirestore(db, groupId, now);

        if (scoreOrFinishChanged) {
          const memberUids = await loadGroupMemberUids(db, groupId);
          await dispatchGroupNotifications(db, {
            groupId,
            recipientUids: memberUids,
            actorId: 'system',
            category: 'predictionResults',
            title: isCorrection
              ? `Ergebnis korrigiert: ${homeTeam} ${afterHome}:${afterAway} ${awayTeam}`
              : `Ergebnis ausgewertet: ${homeTeam} ${afterHome}:${afterAway} ${awayTeam}`,
            body: 'Punkte, Ranglisten und Challenges wurden aktualisiert.',
            targetRoute: `/football/matches/${matchId}`,
            now,
          });
        }
      }

      safeLogger.info('Processed football match scoring update', {
        action: 'onFootballMatchWritten',
        matchId,
        count: affectedGroupIds.size,
      });
    }
  },
);
