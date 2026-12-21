import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { writeGroupActivity } from '../activities/activityTriggers';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import { assertDocumentId, assertRecord, requireAuthUid } from '../utils/validation';

export interface SubmitFootballPredictionResponse {
  id: string;
  groupId: string;
  matchId: string;
  uid: string;
  predictedHomeGoals: number;
  predictedAwayGoals: number;
  kickoffAt: string;
  isUpdate: boolean;
}

function assertGoalCount(value: unknown, fieldName: string): number {
  if (typeof value !== 'number' || !Number.isInteger(value) || value < 0 || value > 20) {
    throw new HttpsError(
      'invalid-argument',
      `Feld '${fieldName}' muss eine ganze Zahl zwischen 0 und 20 sein.`,
    );
  }
  return value;
}

function extractTimestamp(value: unknown): Timestamp | null {
  if (value instanceof Timestamp) return value;
  if (value && typeof value === 'object' && 'toMillis' in value) {
    return value as Timestamp;
  }
  return null;
}

/**
 * FB-4 / FB-5: Server-authoritative football prediction submission.
 * Enforces membership, non-cancelled match, server-time kickoff deadline, and zero client point tampering.
 */
export const submitFootballPrediction = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<SubmitFootballPredictionResponse> => {
    const uid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');
    const matchId = assertDocumentId(input.matchId, 'matchId');
    const predictedHomeGoals = assertGoalCount(input.predictedHomeGoals, 'predictedHomeGoals');
    const predictedAwayGoals = assertGoalCount(input.predictedAwayGoals, 'predictedAwayGoals');

    const db = getDb();
    const predictionId = `${matchId}_${uid}`;
    const groupRef = db.collection('groups').doc(groupId);
    const memberRef = groupRef.collection('groupMembers').doc(uid);
    const matchRef = db.collection('footballMatches').doc(matchId);
    const predictionRef = groupRef.collection('footballPredictions').doc(predictionId);

    const txResult = await db.runTransaction(async (tx) => {
      const [memberSnap, matchSnap, existingPredSnap] = await Promise.all([
        tx.get(memberRef),
        tx.get(matchRef),
        tx.get(predictionRef),
      ]);

      if (!memberSnap.exists) {
        throw new HttpsError('permission-denied', 'Kein Mitglied dieser Gruppe.');
      }

      if (!matchSnap.exists) {
        throw new HttpsError('not-found', 'Spiel nicht gefunden.');
      }

      const matchData = matchSnap.data() ?? {};
      if (matchData.source === 'demo') {
        throw new HttpsError(
          'failed-precondition',
          'Demo-Spiele können nicht für echte Ranglisten getippt werden.',
        );
      }
      const status = typeof matchData.status === 'string' ? matchData.status : 'scheduled';
      if (status === 'cancelled') {
        throw new HttpsError(
          'failed-precondition',
          'Abgesagte Spiele können nicht getippt werden.',
        );
      }
      if (status === 'finished' || status === 'live') {
        throw new HttpsError(
          'failed-precondition',
          'Für bereits gestartete oder beendete Spiele ist kein Tipp mehr möglich.',
        );
      }

      const kickoffAt = extractTimestamp(matchData.kickoffAt);
      if (!kickoffAt) {
        throw new HttpsError('failed-precondition', 'Ungültiger Anpfiffzeitpunkt.');
      }

      // STRICT SERVER CLOCK CHECK (PRD FB-4 / GEMINI.md)
      const now = Timestamp.now();
      if (now.toMillis() >= kickoffAt.toMillis()) {
        throw new HttpsError(
          'failed-precondition',
          'Tippabgabe nach Anpfiff nicht mehr möglich.',
        );
      }

      const existingCreatedAt = existingPredSnap.exists
        ? extractTimestamp(existingPredSnap.data()?.createdAt)
        : null;
      const createdAt = existingCreatedAt ?? now;
      const isUpdate = existingPredSnap.exists;

      const competitionId =
        typeof matchData.competitionId === 'string' && matchData.competitionId.trim().length > 0
          ? matchData.competitionId.trim()
          : 'unknown';
      const matchday =
        typeof matchData.matchday === 'number' && Number.isInteger(matchData.matchday)
          ? matchData.matchday
          : 1;

      tx.set(predictionRef, {
        id: predictionId,
        groupId,
        matchId,
        uid,
        competitionId,
        matchday,
        kickoffAt,
        predictedHomeGoals,
        predictedAwayGoals,
        points: null,
        isExact: null,
        isCorrect: null,
        scoredAt: null,
        createdAt,
        updatedAt: now,
      });

      const displayNameRaw = memberSnap.data()?.displayName;
      const displayName =
        typeof displayNameRaw === 'string' && displayNameRaw.trim().length > 0
          ? displayNameRaw.trim().slice(0, 80)
          : 'Mitglied';
      const homeTeam = typeof matchData.homeTeam === 'string' ? matchData.homeTeam.trim() : '';
      const awayTeam = typeof matchData.awayTeam === 'string' ? matchData.awayTeam.trim() : '';

      return {
        kickoffAt,
        isUpdate,
        displayName,
        matchSubtitle: homeTeam && awayTeam ? `${homeTeam} – ${awayTeam}` : null,
      };
    });

    // Record safe non-PII activity WITHOUT exposing predicted goals before kickoff (FB-5).
    if (!txResult.isUpdate) {
      await writeGroupActivity(db, {
        groupId,
        type: 'prediction_submitted',
        actorId: uid,
        actorDisplayName: txResult.displayName,
        title: `${txResult.displayName} hat einen Tipp abgegeben`,
        subtitle: txResult.matchSubtitle,
        targetId: matchId,
        targetRoute: `/football/matches/${matchId}`,
      });
    }

    safeLogger.info('Football prediction saved', {
      action: 'submitFootballPrediction',
      actorUid: uid,
      groupId,
      matchId,
    });

    return {
      id: predictionId,
      groupId,
      matchId,
      uid,
      predictedHomeGoals,
      predictedAwayGoals,
      kickoffAt: txResult.kickoffAt.toDate().toISOString(),
      isUpdate: txResult.isUpdate,
    };
  },
);
