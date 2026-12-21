import { Timestamp, type Firestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { KAFU_CALLABLE_OPTIONS } from '../config/region';
import { getDb } from '../utils/firebase';
import { safeLogger } from '../utils/logger';
import { assertDocumentId, requireAuthUid } from '../utils/validation';
import { EnvFootballApiAdapter, type FootballApiAdapter } from './footballApiAdapter';

export interface SyncFootballDataResponse {
  demoMode: boolean;
  syncedMatches: number;
  syncedStandings: number;
  message: string;
}

const DEFAULT_COMPETITIONS = ['bundesliga', 'champions_league'];

/**
 * Pure/injectable football sync logic so API configuration & Firestore upserts are testable.
 * When FOOTBALL_API_KEY is unset, returns demoMode: true cleanly without writing fake data!
 */
export async function executeFootballSync(
  db: Firestore,
  adapter: FootballApiAdapter,
  competitionIds: string[],
  now: Timestamp = Timestamp.now(),
): Promise<SyncFootballDataResponse> {
  if (!adapter.isConfigured()) {
    return {
      demoMode: true,
      syncedMatches: 0,
      syncedStandings: 0,
      message: 'api_not_configured',
    };
  }

  let syncedMatches = 0;
  let syncedStandings = 0;

  for (const competitionId of competitionIds) {
    const payload = await adapter.fetchCompetitionData(competitionId);

    const BATCH_LIMIT = 400;
    for (let i = 0; i < payload.matches.length; i += BATCH_LIMIT) {
      const batch = db.batch();
      const slice = payload.matches.slice(i, i + BATCH_LIMIT);
      for (const m of slice) {
        const ref = db.collection('footballMatches').doc(m.id);
        batch.set(
          ref,
          {
            id: m.id,
            competitionId: m.competitionId,
            competitionName: m.competitionName,
            season: m.season,
            matchday: m.matchday,
            homeTeam: m.homeTeam,
            awayTeam: m.awayTeam,
            homeCrestUrl: m.homeCrestUrl,
            awayCrestUrl: m.awayCrestUrl,
            kickoffAt: Timestamp.fromDate(m.kickoffAt),
            status: m.status,
            homeGoals90: m.homeGoals90,
            awayGoals90: m.awayGoals90,
            source: 'api',
            updatedAt: now,
          },
          { merge: true },
        );
      }
      await batch.commit();
      syncedMatches += slice.length;
    }

    if (payload.standing) {
      await db.collection('footballStandings').doc(payload.standing.competitionId).set({
        competitionId: payload.standing.competitionId,
        competitionName: payload.standing.competitionName,
        season: payload.standing.season,
        rows: payload.standing.rows,
        updatedAt: now,
      });
      syncedStandings += 1;
    }
  }

  safeLogger.info('Football data synced', {
    action: 'executeFootballSync',
    count: syncedMatches,
  });

  return {
    demoMode: false,
    syncedMatches,
    syncedStandings,
    message: 'synced',
  };
}

/**
 * FB-1..3: Callable Cloud Function syncing external football fixtures & standings into global cache.
 * Returns { demoMode: true, syncedMatches: 0, message: 'api_not_configured' } when API key is unset.
 */
export const syncFootballData = onCall(
  KAFU_CALLABLE_OPTIONS,
  async (request): Promise<SyncFootballDataResponse> => {
    requireAuthUid(request);

    let competitionIds = DEFAULT_COMPETITIONS;
    if (
      request.data !== undefined &&
      request.data !== null &&
      typeof request.data === 'object' &&
      !Array.isArray(request.data)
    ) {
      const record = request.data as Record<string, unknown>;
      if (record.competitionId !== undefined && record.competitionId !== null) {
        const compId = assertDocumentId(record.competitionId, 'competitionId');
        competitionIds = [compId];
      }
    }

    const adapter = new EnvFootballApiAdapter();
    try {
      return await executeFootballSync(getDb(), adapter, competitionIds);
    } catch {
      safeLogger.warn('External football API sync failed', {
        action: 'syncFootballData',
        errorCode: 'upstream_sync_failed',
      });
      throw new HttpsError(
        'unavailable',
        'Fußballdaten konnten derzeit nicht synchronisiert werden.',
      );
    }
  },
);
