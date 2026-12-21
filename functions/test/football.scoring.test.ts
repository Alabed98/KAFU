import { describe, expect, it } from 'vitest';
import {
  mapExternalMatchStatus,
  resolveGoals90,
} from '../src/football/footballApiAdapter';
import {
  isMatchScorable,
  rankLeaderboardEntries,
  recomputeGroupFootballState,
  scorePrediction,
} from '../src/football/scoringEngine';
import type {
  MemberSummary,
  ScoringMatchInput,
  ScoringPredictionInput,
} from '../src/football/types';

const MEMBERS: MemberSummary[] = [
  { uid: 'alice', displayName: 'Alice', photoUrl: null },
  { uid: 'bob', displayName: 'Bob', photoUrl: null },
  { uid: 'charlie', displayName: 'Charlie', photoUrl: null },
];

describe('Football Scoring Engine (PRD §4.6)', () => {
  describe('scorePrediction (5 / 3 / 1 / 0, highest tier only)', () => {
    it('awards 5 points for exact result (including draws)', () => {
      expect(scorePrediction(2, 1, 2, 1)).toEqual({ points: 5, isExact: true, isCorrect: true });
      expect(scorePrediction(0, 0, 0, 0)).toEqual({ points: 5, isExact: true, isCorrect: true });
      expect(scorePrediction(2, 2, 2, 2)).toEqual({ points: 5, isExact: true, isCorrect: true });
    });

    it('awards 3 points for exact goal difference with same winner, including non-exact draws', () => {
      expect(scorePrediction(3, 2, 2, 1)).toEqual({ points: 3, isExact: false, isCorrect: true });
      expect(scorePrediction(1, 3, 0, 2)).toEqual({ points: 3, isExact: false, isCorrect: true });
      // PRD §4.6 explicit draw rule: 2:2 result, 1:1 tip -> 3 points
      expect(scorePrediction(1, 1, 2, 2)).toEqual({ points: 3, isExact: false, isCorrect: true });
      expect(scorePrediction(0, 0, 2, 2)).toEqual({ points: 3, isExact: false, isCorrect: true });
    });

    it('awards 1 point for correct tendency only', () => {
      expect(scorePrediction(3, 0, 2, 1)).toEqual({ points: 1, isExact: false, isCorrect: true });
      expect(scorePrediction(0, 1, 0, 3)).toEqual({ points: 1, isExact: false, isCorrect: true });
    });

    it('awards 0 points for wrong predictions', () => {
      expect(scorePrediction(1, 1, 2, 1)).toEqual({ points: 0, isExact: false, isCorrect: false });
      expect(scorePrediction(0, 2, 2, 1)).toEqual({ points: 0, isExact: false, isCorrect: false });
      expect(scorePrediction(2, 1, 2, 2)).toEqual({ points: 0, isExact: false, isCorrect: false });
    });

    it('rejects negative or non-integer goal counts', () => {
      expect(() => scorePrediction(-1, 0, 1, 0)).toThrow(RangeError);
      expect(() => scorePrediction(1.5, 0, 1, 0)).toThrow(RangeError);
    });
  });

  describe('isMatchScorable', () => {
    it('only scores finished matches with valid 90-minute integer scores', () => {
      const base: ScoringMatchInput = {
        id: 'm1',
        competitionId: 'bundesliga',
        matchday: 1,
        kickoffAtMillis: 1_700_000_000_000,
        status: 'finished',
        homeGoals90: 2,
        awayGoals90: 1,
      };
      expect(isMatchScorable(base)).toBe(true);
      expect(isMatchScorable({ ...base, status: 'cancelled' })).toBe(false);
      expect(isMatchScorable({ ...base, status: 'postponed' })).toBe(false);
      expect(isMatchScorable({ ...base, status: 'scheduled' })).toBe(false);
      expect(isMatchScorable({ ...base, status: 'live' })).toBe(false);
      expect(isMatchScorable({ ...base, homeGoals90: null })).toBe(false);
    });
  });

  describe('Leaderboard tie-breakers (1, 1, 3 competition ranking)', () => {
    it('orders by points DESC, exactCount DESC, correctCount DESC, and assigns shared ranks on full tie', () => {
      const ranked = rankLeaderboardEntries([
        {
          uid: 'u-charlie',
          displayName: 'Charlie',
          photoUrl: null,
          points: 10,
          exactCount: 2,
          correctCount: 2,
          totalPredictions: 3,
        },
        {
          uid: 'u-alice',
          displayName: 'Alice',
          photoUrl: null,
          points: 10,
          exactCount: 2,
          correctCount: 2,
          totalPredictions: 3,
        },
        {
          uid: 'u-bob',
          displayName: 'Bob',
          photoUrl: null,
          points: 10,
          exactCount: 1,
          correctCount: 4,
          totalPredictions: 4,
        },
        {
          uid: 'u-dave',
          displayName: 'Dave',
          photoUrl: null,
          points: 8,
          exactCount: 0,
          correctCount: 4,
          totalPredictions: 4,
        },
      ]);

      // Alice & Charlie share rank 1 (identical points/exact/correct); Bob is rank 3 (same points, fewer exacts); Dave is rank 4
      expect(ranked.map((e) => ({ uid: e.uid, rank: e.rank }))).toEqual([
        { uid: 'u-alice', rank: 1 },
        { uid: 'u-charlie', rank: 1 },
        { uid: 'u-bob', rank: 3 },
        { uid: 'u-dave', rank: 4 },
      ]);
    });

    it('breaks ties by correctCount DESC when points and exactCount are equal', () => {
      const ranked = rankLeaderboardEntries([
        {
          uid: 'u-fewer-correct',
          displayName: 'Alpha',
          photoUrl: null,
          points: 8,
          exactCount: 1,
          correctCount: 2,
          totalPredictions: 4,
        },
        {
          uid: 'u-more-correct',
          displayName: 'Zeta',
          photoUrl: null,
          points: 8,
          exactCount: 1,
          correctCount: 4,
          totalPredictions: 4,
        },
      ]);

      expect(ranked.map((e) => ({ uid: e.uid, rank: e.rank }))).toEqual([
        { uid: 'u-more-correct', rank: 1 },
        { uid: 'u-fewer-correct', rank: 2 },
      ]);
    });
  });

  describe('External API 90-minute score & status normalization (PRD §4.6)', () => {
    it('prefers regularTime (90 min) over fullTime when extra time or penalties occurred', () => {
      // Extra-time match: 1:1 after 90', 3:2 after 120' -> MUST use 1:1!
      expect(
        resolveGoals90({
          regularTime: { home: 1, away: 1 },
          fullTime: { home: 3, away: 2 },
        }),
      ).toEqual({ homeGoals90: 1, awayGoals90: 1 });

      // Regular 90-minute match without regularTime field -> uses fullTime
      expect(
        resolveGoals90({
          fullTime: { home: 2, away: 0 },
        }),
      ).toEqual({ homeGoals90: 2, awayGoals90: 0 });

      // Incomplete score -> returns nulls atomically (never mixes regularTime + fullTime)
      expect(
        resolveGoals90({
          regularTime: { home: 1, away: null },
          fullTime: { home: 2, away: 1 },
        }),
      ).toEqual({ homeGoals90: 2, awayGoals90: 1 });
      expect(resolveGoals90({ fullTime: { home: 1, away: null } })).toEqual({
        homeGoals90: null,
        awayGoals90: null,
      });
    });

    it('maps external match statuses cleanly to KAFU statuses', () => {
      expect(mapExternalMatchStatus('FINISHED')).toBe('finished');
      expect(mapExternalMatchStatus('IN_PLAY')).toBe('live');
      expect(mapExternalMatchStatus('PAUSED')).toBe('live');
      expect(mapExternalMatchStatus('POSTPONED')).toBe('postponed');
      expect(mapExternalMatchStatus('CANCELLED')).toBe('cancelled');
      expect(mapExternalMatchStatus('AWARDED')).toBe('cancelled');
      expect(mapExternalMatchStatus('SUSPENDED')).toBe('cancelled');
      expect(mapExternalMatchStatus('TIMED')).toBe('scheduled');
    });
  });

  describe('recomputeGroupFootballState (idempotency, corrections, cancelled, postponed, challenges)', () => {
    it('is 100% idempotent with zero double-counting, excludes cancelled/postponed, and handles result corrections', () => {
      const matches: ScoringMatchInput[] = [
        {
          id: 'bl-1',
          competitionId: 'bundesliga',
          matchday: 1,
          kickoffAtMillis: 1_700_000_000_000,
          status: 'finished',
          homeGoals90: 2,
          awayGoals90: 1,
        },
        {
          id: 'bl-2',
          competitionId: 'bundesliga',
          matchday: 1,
          kickoffAtMillis: 1_700_003_600_000,
          status: 'cancelled',
          homeGoals90: 1,
          awayGoals90: 0,
        },
        {
          id: 'bl-3',
          competitionId: 'bundesliga',
          matchday: 2,
          kickoffAtMillis: 1_700_600_000_000,
          status: 'postponed',
          homeGoals90: null,
          awayGoals90: null,
        },
      ];

      const predictions: ScoringPredictionInput[] = [
        {
          id: 'bl-1_alice',
          matchId: 'bl-1',
          uid: 'alice',
          competitionId: 'bundesliga',
          matchday: 1,
          predictedHomeGoals: 2,
          predictedAwayGoals: 1,
          createdAtMillis: 1_699_990_000_000,
        },
        {
          id: 'bl-1_bob',
          matchId: 'bl-1',
          uid: 'bob',
          competitionId: 'bundesliga',
          matchday: 1,
          predictedHomeGoals: 3,
          predictedAwayGoals: 2,
          createdAtMillis: 1_699_990_000_000,
        },
        {
          id: 'bl-1_charlie',
          matchId: 'bl-1',
          uid: 'charlie',
          competitionId: 'bundesliga',
          matchday: 1,
          predictedHomeGoals: 1,
          predictedAwayGoals: 1,
          createdAtMillis: 1_699_990_000_000,
        },
        // Prediction on cancelled match MUST NOT be scored
        {
          id: 'bl-2_alice',
          matchId: 'bl-2',
          uid: 'alice',
          competitionId: 'bundesliga',
          matchday: 1,
          predictedHomeGoals: 1,
          predictedAwayGoals: 0,
          createdAtMillis: 1_699_990_000_000,
        },
        // Prediction on postponed match MUST NOT be scored
        {
          id: 'bl-3_bob',
          matchId: 'bl-3',
          uid: 'bob',
          competitionId: 'bundesliga',
          matchday: 2,
          predictedHomeGoals: 2,
          predictedAwayGoals: 0,
          createdAtMillis: 1_699_990_000_000,
        },
      ];

      const run1 = recomputeGroupFootballState({
        groupId: 'g1',
        members: MEMBERS,
        matches,
        predictions,
      });
      const run2 = recomputeGroupFootballState({
        groupId: 'g1',
        members: MEMBERS,
        matches,
        predictions,
      });

      // Exact idempotency across repeated runs
      expect(run2).toEqual(run1);

      const overall = run1.leaderboards.find((l) => l.scopeId === 'overall');
      expect(overall?.entries.map((e) => [e.uid, e.points, e.exactCount, e.correctCount])).toEqual([
        ['alice', 5, 1, 1],
        ['bob', 3, 0, 1],
        ['charlie', 0, 0, 0],
      ]);

      // Cancelled and postponed predictions remain unscored (points: null)
      expect(run1.predictionScores.find((p) => p.predictionId === 'bl-2_alice')?.points).toBeNull();
      expect(run1.predictionScores.find((p) => p.predictionId === 'bl-3_bob')?.points).toBeNull();

      // Result correction: bl-1 corrected from 2:1 to 1:1 -> Charlie jumps to 5 pts, Alice/Bob drop to 0
      const correctedMatches = matches.map((m) =>
        m.id === 'bl-1' ? { ...m, homeGoals90: 1, awayGoals90: 1 } : m,
      );
      const corrected = recomputeGroupFootballState({
        groupId: 'g1',
        members: MEMBERS,
        matches: correctedMatches,
        predictions,
      });

      const overallAfter = corrected.leaderboards.find((l) => l.scopeId === 'overall');
      expect(
        overallAfter?.entries.map((e) => [e.uid, e.rank, e.points, e.exactCount]),
      ).toEqual([
        ['charlie', 1, 5, 1],
        ['alice', 2, 0, 0],
        ['bob', 2, 0, 0],
      ]);
    });

    it('computes all 3 challenges accurately: best_matchday, first_to_100 (progress & chronological winner), most_exact', () => {
      // Build 25 matches (5 pts each = 125 possible).
      // Alice scores 5 pts on matches 1..20 (reaches 100 at match 20, kickoff T+20), then 0 on 21..25 (total 100, 20 exacts).
      // Bob scores 3 pts on matches 1..15 (45 pts) and 5 pts on matches 16..25 (50 pts -> total 95... wait let's give Bob 105 total at match 22 so Bob finishes with MORE total points than Alice, proving first_to_100 picks Alice chronologically!).
      const matches: ScoringMatchInput[] = [];
      const predictions: ScoringPredictionInput[] = [];
      const baseKickoff = 1_700_000_000_000;

      for (let i = 1; i <= 25; i += 1) {
        const matchday = Math.ceil(i / 5);
        const matchId = `m-${String(i).padStart(2, '0')}`;
        matches.push({
          id: matchId,
          competitionId: 'bundesliga',
          matchday,
          kickoffAtMillis: baseKickoff + i * 100_000,
          status: 'finished',
          homeGoals90: 2,
          awayGoals90: 1,
        });

        // Alice: exact (5) on matches 1..20 -> hits 100 at match 20 (matchday 4, 25 pts/matchday), misses 21..25 (total 100, 20 exacts)
        predictions.push({
          id: `${matchId}_alice`,
          matchId,
          uid: 'alice',
          competitionId: 'bundesliga',
          matchday,
          predictedHomeGoals: i <= 20 ? 2 : 0,
          predictedAwayGoals: i <= 20 ? 1 : 2,
          createdAtMillis: baseKickoff,
        });

        // Bob: 3 pts (3:2) on matches 1..5 (15 pts), 5 pts (2:1) on matches 6..25 (100 pts) -> total 115 pts!
        // Cumulative Bob: after m-20 = 15 + 75 = 90; after m-21 = 95; after m-22 = 100 (at T+22 > Alice's T+20)!
        // Total exacts: Bob has 20 exacts (matches 6..25) vs Alice 20 exacts -> Bob wins most_exact tie-breaker via higher total points (115 > 100)!
        predictions.push({
          id: `${matchId}_bob`,
          matchId,
          uid: 'bob',
          competitionId: 'bundesliga',
          matchday,
          predictedHomeGoals: i <= 5 ? 3 : 2,
          predictedAwayGoals: i <= 5 ? 2 : 1,
          createdAtMillis: baseKickoff,
        });

        // Charlie: exact on matchday 5 only (matches 21..25 = 25 pts), wait let's give Charlie 0 elsewhere
        predictions.push({
          id: `${matchId}_charlie`,
          matchId,
          uid: 'charlie',
          competitionId: 'bundesliga',
          matchday,
          predictedHomeGoals: i >= 21 ? 2 : 0,
          predictedAwayGoals: i >= 21 ? 1 : 3,
          createdAtMillis: baseKickoff,
        });
      }

      // First test BEFORE anyone reaches 100 (only first 10 matches)
      const partial = recomputeGroupFootballState({
        groupId: 'g1',
        members: MEMBERS,
        matches: matches.slice(0, 10),
        predictions: predictions.filter((p) => Number(p.matchId.slice(2)) <= 10),
      });
      const first100Progress = partial.challenges.find((c) => c.type === 'first_to_100');
      expect(first100Progress?.leaderUid).toBe('alice');
      expect(first100Progress?.value).toBe(50);
      expect(first100Progress?.achievedAtMillis).toBeNull();
      expect(first100Progress?.meta).toMatchObject({ target: 100, reached: false });

      // Now full 25 matches
      const full = recomputeGroupFootballState({
        groupId: 'g1',
        members: MEMBERS,
        matches,
        predictions,
      });

      const overall = full.leaderboards.find((l) => l.scopeId === 'overall');
      expect(overall?.entries[0]?.uid).toBe('bob');
      expect(overall?.entries[0]?.points).toBe(115);

      // first_to_100 MUST pick Alice chronologically (T+20) even though Bob ended with 115 pts!
      const first100 = full.challenges.find((c) => c.type === 'first_to_100');
      expect(first100?.leaderUid).toBe('alice');
      expect(first100?.value).toBe(100);
      expect(first100?.achievedAtMillis).toBe(baseKickoff + 20 * 100_000);
      expect(first100?.meta).toMatchObject({ target: 100, reached: true, matchId: 'm-20' });

      // best_matchday: Alice achieved 25 pts on matchday 1 (earliest), beating later 25-pt matchdays
      const bestMatchday = full.challenges.find((c) => c.type === 'best_matchday');
      expect(bestMatchday?.leaderUid).toBe('alice');
      expect(bestMatchday?.value).toBe(25);
      expect(bestMatchday?.meta).toMatchObject({ competitionId: 'bundesliga', matchday: 1 });

      // most_exact: Alice & Bob both have 20 exacts; Bob wins tie-breaker via higher total points (115 > 100)
      const mostExact = full.challenges.find((c) => c.type === 'most_exact');
      expect(mostExact?.leaderUid).toBe('bob');
      expect(mostExact?.value).toBe(20);
    });
  });
});
