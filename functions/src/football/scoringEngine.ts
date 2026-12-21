import {
  computeBestMatchdayChallenge,
  computeFirstTo100Challenge,
  computeMostExactChallenge,
  FIRST_TO_100_TARGET,
  type ScoredEvent,
} from './challengesEngine';
import type {
  ComputedChallenge,
  ComputedLeaderboard,
  ComputedPredictionScore,
  LeaderboardEntry,
  MemberSummary,
  PredictionScoreResult,
  RecomputeGroupInput,
  RecomputeGroupOutput,
  ScoringMatchInput,
} from './types';

export { FIRST_TO_100_TARGET };

/**
 * Pure KAFU prediction scoring rule (PRD §4.6):
 * Highest applicable tier ONLY (never summed):
 * - 5 pts: exact 90-minute score
 * - 3 pts: exact goal difference with same winner (INCLUDING draws, e.g. 1:1 on 2:2)
 * - 1 pt:  same tendency / winner
 * - 0 pts: otherwise
 */
export function scorePrediction(
  predictedHomeGoals: number,
  predictedAwayGoals: number,
  actualHomeGoals: number,
  actualAwayGoals: number,
): PredictionScoreResult {
  if (
    !Number.isInteger(predictedHomeGoals) ||
    !Number.isInteger(predictedAwayGoals) ||
    !Number.isInteger(actualHomeGoals) ||
    !Number.isInteger(actualAwayGoals) ||
    predictedHomeGoals < 0 ||
    predictedAwayGoals < 0 ||
    actualHomeGoals < 0 ||
    actualAwayGoals < 0
  ) {
    throw new RangeError('Goal counts must be non-negative integers.');
  }

  if (predictedHomeGoals === actualHomeGoals && predictedAwayGoals === actualAwayGoals) {
    return { points: 5, isExact: true, isCorrect: true };
  }

  const predDiff = predictedHomeGoals - predictedAwayGoals;
  const actualDiff = actualHomeGoals - actualAwayGoals;
  const predSign = Math.sign(predDiff);
  const actualSign = Math.sign(actualDiff);

  if (predDiff === actualDiff && predSign === actualSign) {
    return { points: 3, isExact: false, isCorrect: true };
  }

  if (predSign === actualSign) {
    return { points: 1, isExact: false, isCorrect: true };
  }

  return { points: 0, isExact: false, isCorrect: false };
}

/**
 * Only finished matches with valid non-negative 90-minute integer scores are scorable.
 * Cancelled, postponed, scheduled, and live matches are excluded.
 */
export function isMatchScorable(match: ScoringMatchInput | undefined): match is ScoringMatchInput & {
  homeGoals90: number;
  awayGoals90: number;
} {
  return (
    match !== undefined &&
    match.status === 'finished' &&
    typeof match.homeGoals90 === 'number' &&
    Number.isInteger(match.homeGoals90) &&
    match.homeGoals90 >= 0 &&
    typeof match.awayGoals90 === 'number' &&
    Number.isInteger(match.awayGoals90) &&
    match.awayGoals90 >= 0
  );
}

/**
 * Ranks leaderboard entries per PRD §4.6:
 * 1) points DESC, 2) exactCount DESC, 3) correctCount DESC, else shared competition rank (1, 1, 3).
 */
export function rankLeaderboardEntries(
  rawEntries: Omit<LeaderboardEntry, 'rank'>[],
): LeaderboardEntry[] {
  const sorted = [...rawEntries].sort((a, b) => {
    if (b.points !== a.points) return b.points - a.points;
    if (b.exactCount !== a.exactCount) return b.exactCount - a.exactCount;
    if (b.correctCount !== a.correctCount) return b.correctCount - a.correctCount;
    const nameCmp = a.displayName.localeCompare(b.displayName, 'de');
    if (nameCmp !== 0) return nameCmp;
    return a.uid.localeCompare(b.uid);
  });

  const ranked: LeaderboardEntry[] = [];
  for (let i = 0; i < sorted.length; i += 1) {
    const item = sorted[i];
    const prev = i > 0 ? ranked[i - 1] : null;
    const isTiedWithPrev =
      prev !== null &&
      prev.points === item.points &&
      prev.exactCount === item.exactCount &&
      prev.correctCount === item.correctCount;

    ranked.push({
      rank: isTiedWithPrev && prev ? prev.rank : i + 1,
      ...item,
    });
  }
  return ranked;
}

interface StatBucket {
  points: number;
  exactCount: number;
  correctCount: number;
  totalPredictions: number;
}

function emptyBucket(): StatBucket {
  return { points: 0, exactCount: 0, correctCount: 0, totalPredictions: 0 };
}

function buildLeaderboardEntries(
  buckets: Map<string, StatBucket>,
  memberLookup: Map<string, MemberSummary>,
): LeaderboardEntry[] {
  const raw: Omit<LeaderboardEntry, 'rank'>[] = [];
  for (const [uid, bucket] of buckets.entries()) {
    const member = memberLookup.get(uid);
    raw.push({
      uid,
      displayName: member?.displayName ?? 'Mitglied',
      photoUrl: member?.photoUrl ?? null,
      points: bucket.points,
      exactCount: bucket.exactCount,
      correctCount: bucket.correctCount,
      totalPredictions: bucket.totalPredictions,
    });
  }
  return rankLeaderboardEntries(raw);
}

/**
 * Pure, idempotent full recomputation of prediction scores, overall + matchday leaderboards,
 * and all 3 challenges from authoritative matches and predictions.
 */
export function recomputeGroupFootballState(input: RecomputeGroupInput): RecomputeGroupOutput {
  const memberLookup = new Map<string, MemberSummary>();
  for (const member of input.members) {
    memberLookup.set(member.uid, member);
  }

  const matchLookup = new Map<string, ScoringMatchInput>();
  for (const match of input.matches) {
    matchLookup.set(match.id, match);
  }

  const overallBuckets = new Map<string, StatBucket>();
  for (const member of input.members) {
    overallBuckets.set(member.uid, emptyBucket());
  }

  const matchdayBuckets = new Map<
    string,
    { competitionId: string; matchday: number; buckets: Map<string, StatBucket> }
  >();

  const predictionScores: ComputedPredictionScore[] = [];
  const scoredEvents: ScoredEvent[] = [];

  for (const prediction of input.predictions) {
    const match = matchLookup.get(prediction.matchId);
    if (!isMatchScorable(match)) {
      predictionScores.push({
        predictionId: prediction.id,
        matchId: prediction.matchId,
        uid: prediction.uid,
        points: null,
        isExact: null,
        isCorrect: null,
        isScored: false,
      });
      continue;
    }

    const score = scorePrediction(
      prediction.predictedHomeGoals,
      prediction.predictedAwayGoals,
      match.homeGoals90,
      match.awayGoals90,
    );

    predictionScores.push({
      predictionId: prediction.id,
      matchId: prediction.matchId,
      uid: prediction.uid,
      points: score.points,
      isExact: score.isExact,
      isCorrect: score.isCorrect,
      isScored: true,
    });
    scoredEvents.push({ prediction, match, score });

    const overall = overallBuckets.get(prediction.uid) ?? emptyBucket();
    overall.points += score.points;
    if (score.isExact) overall.exactCount += 1;
    if (score.isCorrect) overall.correctCount += 1;
    overall.totalPredictions += 1;
    overallBuckets.set(prediction.uid, overall);

    const scopeId = `matchday_${match.competitionId}_${match.matchday}`;
    let mdGroup = matchdayBuckets.get(scopeId);
    if (!mdGroup) {
      const buckets = new Map<string, StatBucket>();
      for (const member of input.members) {
        buckets.set(member.uid, emptyBucket());
      }
      mdGroup = {
        competitionId: match.competitionId,
        matchday: match.matchday,
        buckets,
      };
      matchdayBuckets.set(scopeId, mdGroup);
    }
    const mdBucket = mdGroup.buckets.get(prediction.uid) ?? emptyBucket();
    mdBucket.points += score.points;
    if (score.isExact) mdBucket.exactCount += 1;
    if (score.isCorrect) mdBucket.correctCount += 1;
    mdBucket.totalPredictions += 1;
    mdGroup.buckets.set(prediction.uid, mdBucket);
  }

  const overallEntries = buildLeaderboardEntries(overallBuckets, memberLookup);
  const leaderboards: ComputedLeaderboard[] = [
    {
      scopeId: 'overall',
      groupId: input.groupId,
      scopeType: 'overall',
      competitionId: null,
      matchday: null,
      entries: overallEntries,
    },
  ];

  for (const scopeId of [...matchdayBuckets.keys()].sort()) {
    const md = matchdayBuckets.get(scopeId);
    if (!md) continue;
    leaderboards.push({
      scopeId,
      groupId: input.groupId,
      scopeType: 'matchday',
      competitionId: md.competitionId,
      matchday: md.matchday,
      entries: buildLeaderboardEntries(md.buckets, memberLookup),
    });
  }

  const challenges: ComputedChallenge[] = [
    computeBestMatchdayChallenge(input.groupId, scoredEvents, memberLookup),
    computeFirstTo100Challenge(input.groupId, scoredEvents, overallEntries, memberLookup),
    computeMostExactChallenge(input.groupId, scoredEvents, overallEntries),
  ];

  return { predictionScores, leaderboards, challenges };
}
