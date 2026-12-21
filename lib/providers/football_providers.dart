import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/models/football_demo_data.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/repositories/football_repository.dart';
import 'package:kafu/services/football_service.dart';

/// Low-level Firebase service for football data and EU callables (`FB-1..7`).
final footballServiceProvider = Provider<FootballService>(
  (ref) => FootballService(),
);

/// Shared repository for real-mode football data (ADR-013).
final footballRepositoryProvider = Provider<FootballRepository>(
  (ref) => FootballRepository(ref.watch(footballServiceProvider)),
);

/// Streams real server-synced matches from `footballMatches`.
final footballMatchesStreamProvider =
    StreamProvider.autoDispose<List<FootballMatch>>((ref) {
      return ref.watch(footballRepositoryProvider).watchMatches();
    });

/// Streams a single real match from `footballMatches/{matchId}`.
final footballMatchStreamProvider = StreamProvider.autoDispose
    .family<FootballMatch?, String>((ref, matchId) {
      return ref.watch(footballRepositoryProvider).watchMatch(matchId);
    });

/// Streams real server-synced standings tables from `footballStandings`.
final footballStandingsStreamProvider =
    StreamProvider.autoDispose<List<FootballStandingTable>>((ref) {
      return ref.watch(footballRepositoryProvider).watchStandings();
    });

/// Optional explicit user toggle to preview Football Demo Mode even when real
/// API matches exist (`FB-3`).
class FootballDemoPreviewNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnabled(bool enabled) {
    state = enabled;
  }

  void toggle() {
    state = !state;
  }
}

final footballDemoPreviewEnabledProvider =
    NotifierProvider<FootballDemoPreviewNotifier, bool>(
      FootballDemoPreviewNotifier.new,
    );

/// Whether the Football UI is currently operating in honest Demo Mode (`FB-3`).
///
/// Automatically `true` when the real `footballMatches` collection is empty
/// (no API configured yet) or when the user explicitly activates Demo Preview.
final isFootballDemoModeProvider = Provider.autoDispose<bool>((ref) {
  final previewEnabled = ref.watch(footballDemoPreviewEnabledProvider);
  if (previewEnabled) {
    return true;
  }
  final realMatchesAsync = ref.watch(footballMatchesStreamProvider);
  final realMatches = realMatchesAsync.asData?.value;
  return realMatches != null && realMatches.isEmpty;
});

/// Strictly local-only in-memory state controller for Football Demo Mode (`FB-3`).
///
/// NEVER writes to Firestore `footballPredictions`, `leaderboards`, or
/// `challenges` so demo predictions remain 100% isolated from real rankings.
class FootballDemoStateController extends Notifier<FootballDemoState> {
  @override
  FootballDemoState build() => FootballDemoState.initial();

  void submitDemoPrediction({
    required String matchId,
    required String uid,
    required String displayName,
    required int predictedHomeGoals,
    required int predictedAwayGoals,
    DateTime? nowUtc,
  }) {
    state = state.withPrediction(
      matchId: matchId,
      uid: uid,
      displayName: displayName,
      predictedHomeGoals: predictedHomeGoals,
      predictedAwayGoals: predictedAwayGoals,
      nowUtc: nowUtc,
    );
  }

  void resetDemoState({DateTime? referenceNowUtc}) {
    state = FootballDemoState.initial(referenceNowUtc: referenceNowUtc);
  }
}

/// Shared local-only state provider for Football Demo Mode (`FB-3`).
final footballDemoStateProvider =
    NotifierProvider<FootballDemoStateController, FootballDemoState>(
      FootballDemoStateController.new,
    );

/// Effective matches shown to the user: real matches in live mode, or clearly
/// marked demo matches when [isFootballDemoModeProvider] is `true`.
final effectiveFootballMatchesProvider =
    Provider.autoDispose<AsyncValue<List<FootballMatch>>>((ref) {
      final isDemo = ref.watch(isFootballDemoModeProvider);
      if (isDemo) {
        return AsyncData<List<FootballMatch>>(
          ref.watch(footballDemoStateProvider).matches,
        );
      }
      return ref.watch(footballMatchesStreamProvider);
    });

/// Upcoming non-cancelled matches sorted soonest first (used on Home `HOME-2`).
final effectiveUpcomingFootballMatchesProvider =
    Provider.autoDispose<AsyncValue<List<FootballMatch>>>((ref) {
      return ref.watch(effectiveFootballMatchesProvider).whenData((matches) {
        final nowUtc = DateTime.now().toUtc();
        final upcoming =
            matches
                .where(
                  (match) =>
                      !match.isCancelled &&
                      !match.isFinished &&
                      match.kickoffAt.isAfter(nowUtc),
                )
                .toList()
              ..sort((a, b) => a.kickoffAt.compareTo(b.kickoffAt));
        return List<FootballMatch>.unmodifiable(upcoming);
      });
    });

/// Effective standings tables (real standings or isolated demo standings).
final effectiveFootballStandingsProvider =
    Provider.autoDispose<AsyncValue<List<FootballStandingTable>>>((ref) {
      final isDemo = ref.watch(isFootballDemoModeProvider);
      if (isDemo) {
        return AsyncData<List<FootballStandingTable>>(
          ref.watch(footballDemoStateProvider).standings,
        );
      }
      return ref.watch(footballStandingsStreamProvider);
    });

/// Streams ONLY the current user's own real predictions in the active group
/// (`where('uid', isEqualTo: uid)`, always allowed by Firestore Rules).
final activeOwnPredictionsProvider =
    StreamProvider.autoDispose<List<FootballPrediction>>((ref) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      final uid = ref.watch(
        appSessionProvider.select((session) => session.uid),
      );
      if (groupId == null || groupId.isEmpty || uid == null || uid.isEmpty) {
        return Stream<List<FootballPrediction>>.value(
          const <FootballPrediction>[],
        );
      }
      return ref
          .watch(footballRepositoryProvider)
          .watchOwnPredictions(groupId: groupId, uid: uid);
    });

/// Streams all group predictions for [match] ONLY after kickoff has passed
/// (`FB-5`), returning an empty list beforehand without tripping Firestore Rules.
final matchPredictionsAfterKickoffProvider = StreamProvider.autoDispose
    .family<List<FootballPrediction>, FootballMatch>((ref, match) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty || match.isDemo) {
        return Stream<List<FootballPrediction>>.value(
          const <FootballPrediction>[],
        );
      }
      return ref
          .watch(footballRepositoryProvider)
          .watchMatchPredictionsAfterKickoff(groupId: groupId, match: match);
    });

/// Streams all real server-computed leaderboards in the active group (`FB-6`).
final activeFootballLeaderboardsProvider =
    StreamProvider.autoDispose<List<FootballLeaderboard>>((ref) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<List<FootballLeaderboard>>.value(
          const <FootballLeaderboard>[],
        );
      }
      return ref.watch(footballRepositoryProvider).watchLeaderboards(groupId);
    });

/// Streams a single real server-computed leaderboard by `scopeId` (`overall` or
/// `matchday_<competitionId>_<matchday>`).
final activeFootballLeaderboardProvider = StreamProvider.autoDispose
    .family<FootballLeaderboard?, String>((ref, scopeId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<FootballLeaderboard?>.value(null);
      }
      return ref
          .watch(footballRepositoryProvider)
          .watchLeaderboard(groupId: groupId, scopeId: scopeId);
    });

/// Streams all real server-computed challenges in the active group (`FB-7`).
final activeFootballChallengesProvider =
    StreamProvider.autoDispose<List<FootballChallenge>>((ref) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<List<FootballChallenge>>.value(
          const <FootballChallenge>[],
        );
      }
      return ref.watch(footballRepositoryProvider).watchChallenges(groupId);
    });

/// Controller handling real-mode football callables (`FB-2`, `FB-4`, `FB-6`).
class FootballActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  FootballRepository get _repository => ref.read(footballRepositoryProvider);

  Future<T> _run<T>(Future<T> Function() action) async {
    state = const AsyncLoading<void>();
    try {
      final result = await action();
      if (ref.mounted) {
        state = const AsyncData<void>(null);
      }
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<void>(error, stackTrace);
      }
      rethrow;
    }
  }

  Future<void> submitPrediction({
    required String groupId,
    required String matchId,
    required int predictedHomeGoals,
    required int predictedAwayGoals,
    FootballMatch? match,
  }) => _run(
    () => _repository.submitPrediction(
      groupId: groupId,
      matchId: matchId,
      predictedHomeGoals: predictedHomeGoals,
      predictedAwayGoals: predictedAwayGoals,
      match: match,
    ),
  );

  Future<FootballSyncResult> syncFootballData({String? competitionId}) =>
      _run(() => _repository.syncFootballData(competitionId: competitionId));

  Future<void> recalculateGroupFootball({required String groupId}) =>
      _run(() => _repository.recalculateGroupFootball(groupId: groupId));
}

/// Shared provider for [FootballActionsController].
final footballActionsProvider =
    NotifierProvider<FootballActionsController, AsyncValue<void>>(
      FootballActionsController.new,
    );
