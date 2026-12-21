import type {
  ComputedChallenge,
  LeaderboardEntry,
  MemberSummary,
  PredictionScoreResult,
  ScoringMatchInput,
  ScoringPredictionInput,
} from './types';

export const FIRST_TO_100_TARGET = 100;

export interface ScoredEvent {
  prediction: ScoringPredictionInput;
  match: ScoringMatchInput;
  score: PredictionScoreResult;
}

export function computeBestMatchdayChallenge(
  groupId: string,
  scoredEvents: ScoredEvent[],
  memberLookup: Map<string, MemberSummary>,
): ComputedChallenge {
  interface MatchdayAgg {
    uid: string;
    competitionId: string;
    matchday: number;
    points: number;
    exactCount: number;
    correctCount: number;
    latestKickoffMillis: number;
  }

  const aggs = new Map<string, MatchdayAgg>();
  for (const ev of scoredEvents) {
    const key = `${ev.prediction.uid}::${ev.match.competitionId}::${ev.match.matchday}`;
    const existing = aggs.get(key) ?? {
      uid: ev.prediction.uid,
      competitionId: ev.match.competitionId,
      matchday: ev.match.matchday,
      points: 0,
      exactCount: 0,
      correctCount: 0,
      latestKickoffMillis: ev.match.kickoffAtMillis,
    };
    existing.points += ev.score.points;
    if (ev.score.isExact) existing.exactCount += 1;
    if (ev.score.isCorrect) existing.correctCount += 1;
    if (ev.match.kickoffAtMillis > existing.latestKickoffMillis) {
      existing.latestKickoffMillis = ev.match.kickoffAtMillis;
    }
    aggs.set(key, existing);
  }

  let best: MatchdayAgg | null = null;
  for (const candidate of aggs.values()) {
    if (candidate.points <= 0) continue;
    if (
      !best ||
      candidate.points > best.points ||
      (candidate.points === best.points && candidate.exactCount > best.exactCount) ||
      (candidate.points === best.points &&
        candidate.exactCount === best.exactCount &&
        candidate.correctCount > best.correctCount) ||
      (candidate.points === best.points &&
        candidate.exactCount === best.exactCount &&
        candidate.correctCount === best.correctCount &&
        candidate.latestKickoffMillis < best.latestKickoffMillis) ||
      (candidate.points === best.points &&
        candidate.exactCount === best.exactCount &&
        candidate.correctCount === best.correctCount &&
        candidate.latestKickoffMillis === best.latestKickoffMillis &&
        candidate.uid.localeCompare(best.uid) < 0)
    ) {
      best = candidate;
    }
  }

  if (!best) {
    return {
      id: 'best_matchday',
      groupId,
      type: 'best_matchday',
      leaderUid: null,
      leaderDisplayName: null,
      leaderPhotoUrl: null,
      value: 0,
      achievedAtMillis: null,
      meta: {},
    };
  }

  const member = memberLookup.get(best.uid);
  return {
    id: 'best_matchday',
    groupId,
    type: 'best_matchday',
    leaderUid: best.uid,
    leaderDisplayName: member?.displayName ?? 'Mitglied',
    leaderPhotoUrl: member?.photoUrl ?? null,
    value: best.points,
    achievedAtMillis: best.latestKickoffMillis,
    meta: {
      competitionId: best.competitionId,
      matchday: best.matchday,
      exactCount: best.exactCount,
      correctCount: best.correctCount,
    },
  };
}

export function computeFirstTo100Challenge(
  groupId: string,
  scoredEvents: ScoredEvent[],
  overallEntries: LeaderboardEntry[],
  memberLookup: Map<string, MemberSummary>,
): ComputedChallenge {
  const chronological = [...scoredEvents].sort((a, b) => {
    if (a.match.kickoffAtMillis !== b.match.kickoffAtMillis) {
      return a.match.kickoffAtMillis - b.match.kickoffAtMillis;
    }
    if (a.match.id !== b.match.id) {
      return a.match.id.localeCompare(b.match.id);
    }
    if (a.prediction.createdAtMillis !== b.prediction.createdAtMillis) {
      return a.prediction.createdAtMillis - b.prediction.createdAtMillis;
    }
    return a.prediction.uid.localeCompare(b.prediction.uid);
  });

  const cumulativePoints = new Map<string, number>();
  const cumulativeExacts = new Map<string, number>();
  const achieved = new Map<
    string,
    {
      uid: string;
      achievedAtMillis: number;
      pointsAtCrossing: number;
      exactAtCrossing: number;
      createdAtMillis: number;
      matchId: string;
    }
  >();

  for (const ev of chronological) {
    const uid = ev.prediction.uid;
    const nextPoints = (cumulativePoints.get(uid) ?? 0) + ev.score.points;
    const nextExacts = (cumulativeExacts.get(uid) ?? 0) + (ev.score.isExact ? 1 : 0);
    cumulativePoints.set(uid, nextPoints);
    cumulativeExacts.set(uid, nextExacts);

    if (nextPoints >= FIRST_TO_100_TARGET && !achieved.has(uid)) {
      achieved.set(uid, {
        uid,
        achievedAtMillis: ev.match.kickoffAtMillis,
        pointsAtCrossing: nextPoints,
        exactAtCrossing: nextExacts,
        createdAtMillis: ev.prediction.createdAtMillis,
        matchId: ev.match.id,
      });
    }
  }

  if (achieved.size > 0) {
    const winner = [...achieved.values()].sort((a, b) => {
      if (a.achievedAtMillis !== b.achievedAtMillis) {
        return a.achievedAtMillis - b.achievedAtMillis;
      }
      if (b.pointsAtCrossing !== a.pointsAtCrossing) {
        return b.pointsAtCrossing - a.pointsAtCrossing;
      }
      if (b.exactAtCrossing !== a.exactAtCrossing) {
        return b.exactAtCrossing - a.exactAtCrossing;
      }
      if (a.createdAtMillis !== b.createdAtMillis) {
        return a.createdAtMillis - b.createdAtMillis;
      }
      return a.uid.localeCompare(b.uid);
    })[0];

    const member = memberLookup.get(winner.uid);
    return {
      id: 'first_to_100',
      groupId,
      type: 'first_to_100',
      leaderUid: winner.uid,
      leaderDisplayName: member?.displayName ?? 'Mitglied',
      leaderPhotoUrl: member?.photoUrl ?? null,
      value: winner.pointsAtCrossing,
      achievedAtMillis: winner.achievedAtMillis,
      meta: {
        target: FIRST_TO_100_TARGET,
        reached: true,
        matchId: winner.matchId,
      },
    };
  }

  // Nobody reached 100 yet: track frontrunner progress honestly without marking achieved.
  const top = overallEntries.find((entry) => entry.points > 0) ?? null;
  return {
    id: 'first_to_100',
    groupId,
    type: 'first_to_100',
    leaderUid: top?.uid ?? null,
    leaderDisplayName: top?.displayName ?? null,
    leaderPhotoUrl: top?.photoUrl ?? null,
    value: top?.points ?? 0,
    achievedAtMillis: null,
    meta: {
      target: FIRST_TO_100_TARGET,
      reached: false,
    },
  };
}

export function computeMostExactChallenge(
  groupId: string,
  scoredEvents: ScoredEvent[],
  overallEntries: LeaderboardEntry[],
): ComputedChallenge {
  const latestExactMillis = new Map<string, number>();
  for (const ev of scoredEvents) {
    if (!ev.score.isExact) continue;
    const prev = latestExactMillis.get(ev.prediction.uid) ?? 0;
    if (ev.match.kickoffAtMillis > prev) {
      latestExactMillis.set(ev.prediction.uid, ev.match.kickoffAtMillis);
    }
  }

  const withExact = overallEntries.filter((entry) => entry.exactCount > 0);
  if (withExact.length === 0) {
    return {
      id: 'most_exact',
      groupId,
      type: 'most_exact',
      leaderUid: null,
      leaderDisplayName: null,
      leaderPhotoUrl: null,
      value: 0,
      achievedAtMillis: null,
      meta: {},
    };
  }

  const winner = [...withExact].sort((a, b) => {
    if (b.exactCount !== a.exactCount) return b.exactCount - a.exactCount;
    if (b.points !== a.points) return b.points - a.points;
    if (b.correctCount !== a.correctCount) return b.correctCount - a.correctCount;
    return a.uid.localeCompare(b.uid);
  })[0];

  return {
    id: 'most_exact',
    groupId,
    type: 'most_exact',
    leaderUid: winner.uid,
    leaderDisplayName: winner.displayName,
    leaderPhotoUrl: winner.photoUrl,
    value: winner.exactCount,
    achievedAtMillis: latestExactMillis.get(winner.uid) ?? null,
    meta: {
      points: winner.points,
      correctCount: winner.correctCount,
      totalPredictions: winner.totalPredictions,
    },
  };
}
