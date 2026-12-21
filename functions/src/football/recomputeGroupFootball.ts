import { Timestamp, type DocumentReference, type Firestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import { assertDocumentId, assertRecord, requireAuthUid } from '../utils/validation';
import { recomputeGroupFootballState } from './scoringEngine';
import type {
  FootballMatchStatus,
  MemberSummary,
  ScoringMatchInput,
  ScoringPredictionInput,
} from './types';

export interface RecomputeGroupFootballResult {
  groupId: string;
  scoredPredictions: number;
  updatedLeaderboards: number;
  updatedChallenges: number;
}

const VALID_MATCH_STATUSES = new Set<FootballMatchStatus>([
  'scheduled',
  'live',
  'finished',
  'postponed',
  'cancelled',
]);

function toMillis(value: unknown, fallback = 0): number {
  if (value instanceof Timestamp) return value.toMillis();
  if (value && typeof value === 'object' && 'toMillis' in value) {
    return (value as Timestamp).toMillis();
  }
  return fallback;
}

function asNullableInt(value: unknown): number | null {
  return typeof value === 'number' && Number.isInteger(value) ? value : null;
}

async function commitOperations(
  db: Firestore,
  ops: Array<(batch: FirebaseFirestore.WriteBatch) => void>,
): Promise<void> {
  const BATCH_LIMIT = 400;
  for (let i = 0; i < ops.length; i += BATCH_LIMIT) {
    const batch = db.batch();
    const slice = ops.slice(i, i + BATCH_LIMIT);
    for (const op of slice) {
      op(batch);
    }
    await batch.commit();
  }
}

/**
 * Server-authoritative, idempotent full recomputation for one group's predictions,
 * leaderboards (overall + matchdays), and challenges (best_matchday, first_to_100, most_exact).
 */
export async function recomputeGroupFootballInFirestore(
  db: Firestore,
  groupId: string,
  now: Timestamp = Timestamp.now(),
): Promise<RecomputeGroupFootballResult> {
  const groupRef = db.collection('groups').doc(groupId);
  const [membersSnap, predictionsSnap, existingLeaderboardsSnap] = await Promise.all([
    groupRef.collection('groupMembers').get(),
    groupRef.collection('footballPredictions').get(),
    groupRef.collection('leaderboards').get(),
  ]);

  const members: MemberSummary[] = membersSnap.docs.map((docSnap) => {
    const d = docSnap.data();
    return {
      uid: typeof d.uid === 'string' ? d.uid : docSnap.id,
      displayName:
        typeof d.displayName === 'string' && d.displayName.trim().length > 0
          ? d.displayName.trim()
          : 'Mitglied',
      photoUrl: typeof d.photoUrl === 'string' && d.photoUrl.trim().length > 0 ? d.photoUrl : null,
    };
  });

  const existingPredictionMeta = new Map<
    string,
    { points: number | null; isExact: boolean | null; isCorrect: boolean | null }
  >();
  const predictions: ScoringPredictionInput[] = [];
  const matchIds = new Set<string>();

  for (const docSnap of predictionsSnap.docs) {
    const d = docSnap.data();
    const matchId = typeof d.matchId === 'string' ? d.matchId : '';
    const uid = typeof d.uid === 'string' ? d.uid : '';
    const predHome = asNullableInt(d.predictedHomeGoals);
    const predAway = asNullableInt(d.predictedAwayGoals);
    if (!matchId || !uid || predHome === null || predAway === null) {
      continue;
    }
    matchIds.add(matchId);
    existingPredictionMeta.set(docSnap.id, {
      points: asNullableInt(d.points),
      isExact: typeof d.isExact === 'boolean' ? d.isExact : null,
      isCorrect: typeof d.isCorrect === 'boolean' ? d.isCorrect : null,
    });
    predictions.push({
      id: docSnap.id,
      matchId,
      uid,
      competitionId: typeof d.competitionId === 'string' ? d.competitionId : 'unknown',
      matchday: asNullableInt(d.matchday) ?? 1,
      predictedHomeGoals: predHome,
      predictedAwayGoals: predAway,
      createdAtMillis: toMillis(d.createdAt, 0),
    });
  }

  const matches: ScoringMatchInput[] = [];
  const uniqueMatchIds = [...matchIds];
  for (let i = 0; i < uniqueMatchIds.length; i += 100) {
    const chunk = uniqueMatchIds.slice(i, i + 100);
    const refs: DocumentReference[] = chunk.map((id) => db.collection('footballMatches').doc(id));
    const snaps = await db.getAll(...refs);
    for (const snap of snaps) {
      if (!snap.exists) continue;
      const d = snap.data();
      if (!d || d.source === 'demo') continue;
      const rawStatus = typeof d.status === 'string' ? (d.status as FootballMatchStatus) : null;
      const status: FootballMatchStatus =
        rawStatus && VALID_MATCH_STATUSES.has(rawStatus) ? rawStatus : 'scheduled';
      matches.push({
        id: snap.id,
        competitionId: typeof d.competitionId === 'string' ? d.competitionId : 'unknown',
        matchday: asNullableInt(d.matchday) ?? 1,
        kickoffAtMillis: toMillis(d.kickoffAt, 0),
        status,
        homeGoals90: asNullableInt(d.homeGoals90),
        awayGoals90: asNullableInt(d.awayGoals90),
      });
    }
  }

  const computed = recomputeGroupFootballState({
    groupId,
    members,
    matches,
    predictions,
  });

  const ops: Array<(batch: FirebaseFirestore.WriteBatch) => void> = [];
  let scoredCount = 0;

  for (const score of computed.predictionScores) {
    if (score.isScored) {
      scoredCount += 1;
    }
    const prev = existingPredictionMeta.get(score.predictionId);
    const changed =
      !prev ||
      prev.points !== score.points ||
      prev.isExact !== score.isExact ||
      prev.isCorrect !== score.isCorrect;

    if (changed) {
      const predRef = groupRef.collection('footballPredictions').doc(score.predictionId);
      ops.push((batch) => {
        batch.update(predRef, {
          points: score.points,
          isExact: score.isExact,
          isCorrect: score.isCorrect,
          scoredAt: score.isScored ? now : null,
          updatedAt: now,
        });
      });
    }
  }

  const activeScopeIds = new Set<string>();
  for (const lb of computed.leaderboards) {
    activeScopeIds.add(lb.scopeId);
    const lbRef = groupRef.collection('leaderboards').doc(lb.scopeId);
    ops.push((batch) => {
      batch.set(lbRef, {
        scopeId: lb.scopeId,
        groupId: lb.groupId,
        scopeType: lb.scopeType,
        competitionId: lb.competitionId,
        matchday: lb.matchday,
        entries: lb.entries,
        updatedAt: now,
      });
    });
  }

  // Remove stale matchday leaderboards if a match result was retracted/cancelled.
  for (const existingDoc of existingLeaderboardsSnap.docs) {
    if (!activeScopeIds.has(existingDoc.id)) {
      ops.push((batch) => {
        batch.delete(existingDoc.ref);
      });
    }
  }

  for (const ch of computed.challenges) {
    const chRef = groupRef.collection('challenges').doc(ch.id);
    ops.push((batch) => {
      batch.set(chRef, {
        id: ch.id,
        groupId: ch.groupId,
        type: ch.type,
        leaderUid: ch.leaderUid,
        leaderDisplayName: ch.leaderDisplayName,
        leaderPhotoUrl: ch.leaderPhotoUrl,
        value: ch.value,
        achievedAt: ch.achievedAtMillis !== null ? Timestamp.fromMillis(ch.achievedAtMillis) : null,
        meta: ch.meta,
        updatedAt: now,
      });
    });
  }

  await commitOperations(db, ops);

  safeLogger.info('Recomputed group football scores, leaderboards, and challenges', {
    action: 'recomputeGroupFootballInFirestore',
    groupId,
    count: scoredCount,
  });

  return {
    groupId,
    scoredPredictions: scoredCount,
    updatedLeaderboards: computed.leaderboards.length,
    updatedChallenges: computed.challenges.length,
  };
}

/**
 * Callable allowing any verified group member to trigger an idempotent recomputation.
 */
export const recalculateGroupFootball = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<RecomputeGroupFootballResult> => {
    const uid = requireAuthUid(request);
    const input = assertRecord(request.data);
    const groupId = assertDocumentId(input.groupId, 'groupId');

    const db = getDb();
    const memberSnap = await db
      .collection('groups')
      .doc(groupId)
      .collection('groupMembers')
      .doc(uid)
      .get();
    if (!memberSnap.exists) {
      throw new HttpsError('permission-denied', 'Kein Mitglied dieser Gruppe.');
    }

    return recomputeGroupFootballInFirestore(db, groupId);
  },
);
