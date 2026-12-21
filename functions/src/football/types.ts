export type FootballMatchStatus =
  | 'scheduled'
  | 'live'
  | 'finished'
  | 'postponed'
  | 'cancelled';

export type LeaderboardScopeType = 'overall' | 'matchday';

export type ChallengeType = 'best_matchday' | 'first_to_100' | 'most_exact';

export interface MemberSummary {
  uid: string;
  displayName: string;
  photoUrl: string | null;
}

export interface ScoringMatchInput {
  id: string;
  competitionId: string;
  matchday: number;
  kickoffAtMillis: number;
  status: FootballMatchStatus;
  homeGoals90: number | null;
  awayGoals90: number | null;
}

export interface ScoringPredictionInput {
  id: string;
  matchId: string;
  uid: string;
  competitionId: string;
  matchday: number;
  predictedHomeGoals: number;
  predictedAwayGoals: number;
  createdAtMillis: number;
}

export interface PredictionScoreResult {
  points: 0 | 1 | 3 | 5;
  isExact: boolean;
  isCorrect: boolean;
}

export interface ComputedPredictionScore {
  predictionId: string;
  matchId: string;
  uid: string;
  points: number | null;
  isExact: boolean | null;
  isCorrect: boolean | null;
  isScored: boolean;
}

export interface LeaderboardEntry {
  rank: number;
  uid: string;
  displayName: string;
  photoUrl: string | null;
  points: number;
  exactCount: number;
  correctCount: number;
  totalPredictions: number;
}

export interface ComputedLeaderboard {
  scopeId: string;
  groupId: string;
  scopeType: LeaderboardScopeType;
  competitionId: string | null;
  matchday: number | null;
  entries: LeaderboardEntry[];
}

export interface ComputedChallenge {
  id: ChallengeType;
  groupId: string;
  type: ChallengeType;
  leaderUid: string | null;
  leaderDisplayName: string | null;
  leaderPhotoUrl: string | null;
  value: number;
  achievedAtMillis: number | null;
  meta: Record<string, unknown>;
}

export interface RecomputeGroupInput {
  groupId: string;
  members: MemberSummary[];
  matches: ScoringMatchInput[];
  predictions: ScoringPredictionInput[];
}

export interface RecomputeGroupOutput {
  predictionScores: ComputedPredictionScore[];
  leaderboards: ComputedLeaderboard[];
  challenges: ComputedChallenge[];
}

export interface FootballStandingRow {
  position: number;
  teamName: string;
  played: number;
  won: number;
  drawn: number;
  lost: number;
  goalsFor: number;
  goalsAgainst: number;
  goalDifference: number;
  points: number;
}

export interface NormalizedFootballMatch {
  id: string;
  competitionId: string;
  competitionName: string;
  season: string;
  matchday: number;
  homeTeam: string;
  awayTeam: string;
  homeCrestUrl: string | null;
  awayCrestUrl: string | null;
  kickoffAt: Date;
  status: FootballMatchStatus;
  homeGoals90: number | null;
  awayGoals90: number | null;
  source: 'api';
}

export interface NormalizedFootballStanding {
  competitionId: string;
  competitionName: string;
  season: string;
  rows: FootballStandingRow[];
}
