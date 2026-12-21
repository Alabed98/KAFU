import type {
  FootballMatchStatus,
  FootballStandingRow,
  NormalizedFootballMatch,
  NormalizedFootballStanding,
} from './types';

export interface CompetitionSyncPayload {
  matches: NormalizedFootballMatch[];
  standing: NormalizedFootballStanding | null;
}

export interface FootballApiAdapter {
  isConfigured(): boolean;
  fetchCompetitionData(competitionId: string): Promise<CompetitionSyncPayload>;
}

const DEFAULT_API_BASE_URL = 'https://api.football-data.org/v4';

const COMPETITION_CODE_MAP: Record<string, { code: string; name: string }> = {
  bundesliga: { code: 'BL1', name: 'Bundesliga' },
  champions_league: { code: 'CL', name: 'Champions League' },
};

export function mapExternalMatchStatus(raw: unknown): FootballMatchStatus {
  const upper = typeof raw === 'string' ? raw.toUpperCase() : '';
  switch (upper) {
    case 'FINISHED':
      return 'finished';
    case 'IN_PLAY':
    case 'PAUSED':
    case 'LIVE':
      return 'live';
    case 'POSTPONED':
      return 'postponed';
    case 'CANCELLED':
    case 'AWARDED':
    case 'SUSPENDED':
      return 'cancelled';
    default:
      return 'scheduled';
  }
}

export interface ExternalMatchScore {
  regularTime?: { home?: number | null; away?: number | null };
  fullTime?: { home?: number | null; away?: number | null };
}

interface ExternalMatchJson {
  id?: number | string;
  utcDate?: string;
  status?: string;
  matchday?: number;
  season?: { startDate?: string };
  homeTeam?: { name?: string; shortName?: string; crest?: string };
  awayTeam?: { name?: string; shortName?: string; crest?: string };
  score?: ExternalMatchScore;
}

/**
 * Extracts 90-minute (+ stoppage time) goals per PRD §4.6:
 * Uses `regularTime` atomically when both home & away are present (extra-time / penalty matches),
 * otherwise falls back to `fullTime` atomically.
 */
export function resolveGoals90(score?: ExternalMatchScore): {
  homeGoals90: number | null;
  awayGoals90: number | null;
} {
  const regHome = asNonNegativeIntOrNull(score?.regularTime?.home);
  const regAway = asNonNegativeIntOrNull(score?.regularTime?.away);
  if (regHome !== null && regAway !== null) {
    return { homeGoals90: regHome, awayGoals90: regAway };
  }
  const ftHome = asNonNegativeIntOrNull(score?.fullTime?.home);
  const ftAway = asNonNegativeIntOrNull(score?.fullTime?.away);
  if (ftHome !== null && ftAway !== null) {
    return { homeGoals90: ftHome, awayGoals90: ftAway };
  }
  return { homeGoals90: null, awayGoals90: null };
}

interface ExternalStandingTableEntry {
  position?: number;
  team?: { name?: string; shortName?: string };
  playedGames?: number;
  won?: number;
  draw?: number;
  lost?: number;
  goalsFor?: number;
  goalsAgainst?: number;
  goalDifference?: number;
  points?: number;
}

function asNonNegativeIntOrNull(value: unknown): number | null {
  return typeof value === 'number' && Number.isInteger(value) && value >= 0 ? value : null;
}

function asValidUrlOrNull(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  if (
    trimmed.length > 0 &&
    trimmed.length <= 2048 &&
    (trimmed.startsWith('https://') || trimmed.startsWith('http://'))
  ) {
    return trimmed;
  }
  return null;
}

/**
 * External football API adapter reading FOOTBALL_API_KEY from environment / Secret Manager.
 * NEVER hardcodes or logs secrets.
 */
export class EnvFootballApiAdapter implements FootballApiAdapter {
  private getApiKey(): string {
    return (process.env.FOOTBALL_API_KEY ?? '').trim();
  }

  private getBaseUrl(): string {
    const configured = (process.env.FOOTBALL_API_BASE_URL ?? DEFAULT_API_BASE_URL).trim();
    return configured.replace(/\/+$/, '');
  }

  isConfigured(): boolean {
    return this.getApiKey().length > 0;
  }

  async fetchCompetitionData(competitionId: string): Promise<CompetitionSyncPayload> {
    const apiKey = this.getApiKey();
    if (!apiKey) {
      return { matches: [], standing: null };
    }

    const mapping = COMPETITION_CODE_MAP[competitionId] ?? {
      code: competitionId.toUpperCase(),
      name: competitionId,
    };
    const baseUrl = this.getBaseUrl();
    const headers: Record<string, string> = {
      'X-Auth-Token': apiKey,
      Accept: 'application/json',
    };

    const [matchesRes, standingsRes] = await Promise.all([
      fetch(`${baseUrl}/competitions/${encodeURIComponent(mapping.code)}/matches`, { headers }),
      fetch(`${baseUrl}/competitions/${encodeURIComponent(mapping.code)}/standings`, { headers }),
    ]);

    if (!matchesRes.ok) {
      throw new Error(`football_api_matches_http_${matchesRes.status}`);
    }

    const matchesJson = (await matchesRes.json()) as {
      competition?: { name?: string };
      matches?: ExternalMatchJson[];
    };
    const competitionName =
      typeof matchesJson.competition?.name === 'string' &&
      matchesJson.competition.name.trim().length > 0
        ? matchesJson.competition.name.trim()
        : mapping.name;

    const matches: NormalizedFootballMatch[] = [];
    let resolvedSeason = String(new Date().getUTCFullYear());

    for (const item of matchesJson.matches ?? []) {
      if (item.id === undefined || !item.utcDate) continue;
      const kickoffDate = new Date(item.utcDate);
      if (Number.isNaN(kickoffDate.getTime())) continue;

      const seasonStart = item.season?.startDate?.slice(0, 4);
      if (seasonStart) resolvedSeason = seasonStart;

      // PRD §4.6: score after 90 minutes (regularTime preferred over fullTime if extra time existed)
      const { homeGoals90, awayGoals90 } = resolveGoals90(item.score);

      matches.push({
        id: `${competitionId}_${String(item.id)}`,
        competitionId,
        competitionName,
        season: resolvedSeason,
        matchday:
          typeof item.matchday === 'number' && Number.isInteger(item.matchday) && item.matchday >= 1
            ? item.matchday
            : 1,
        homeTeam: (item.homeTeam?.shortName || item.homeTeam?.name || 'Heim').trim(),
        awayTeam: (item.awayTeam?.shortName || item.awayTeam?.name || 'Auswärts').trim(),
        homeCrestUrl: asValidUrlOrNull(item.homeTeam?.crest),
        awayCrestUrl: asValidUrlOrNull(item.awayTeam?.crest),
        kickoffAt: kickoffDate,
        status: mapExternalMatchStatus(item.status),
        homeGoals90,
        awayGoals90,
        source: 'api',
      });
    }

    let standing: NormalizedFootballStanding | null = null;
    if (standingsRes.ok) {
      const standingsJson = (await standingsRes.json()) as {
        standings?: Array<{ type?: string; table?: ExternalStandingTableEntry[] }>;
      };
      const totalTable =
        standingsJson.standings?.find((s) => s.type === 'TOTAL')?.table ??
        standingsJson.standings?.[0]?.table ??
        [];
      const rows: FootballStandingRow[] = totalTable
        .filter((row) => typeof row.position === 'number')
        .map((row) => ({
          position: row.position ?? 0,
          teamName: (row.team?.shortName || row.team?.name || 'Team').trim(),
          played: row.playedGames ?? 0,
          won: row.won ?? 0,
          drawn: row.draw ?? 0,
          lost: row.lost ?? 0,
          goalsFor: row.goalsFor ?? 0,
          goalsAgainst: row.goalsAgainst ?? 0,
          goalDifference: row.goalDifference ?? 0,
          points: row.points ?? 0,
        }));

      if (rows.length > 0) {
        standing = {
          competitionId,
          competitionName,
          season: resolvedSeason,
          rows,
        };
      }
    }

    return { matches, standing };
  }
}
