import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/services/football_service.dart';

/// Shared repository for real-mode football matches, standings, predictions,
/// leaderboards, and challenges (`FB-1..7`, ADR-013).
///
/// Strictly separate from local Demo Mode (`FootballDemoState`): this
/// repository only communicates with authoritative Firestore / Cloud Functions.
class FootballRepository {
  const FootballRepository(this._service);

  final FootballService _service;

  static String? validateGoals(int goals) {
    if (goals < AppConstants.minPredictedGoals ||
        goals > AppConstants.maxPredictedGoals) {
      return 'Bitte gib eine Toranzahl zwischen ${AppConstants.minPredictedGoals} und ${AppConstants.maxPredictedGoals} ein.';
    }
    return null;
  }

  static String? validateMatchPredictable(
    FootballMatch match, {
    DateTime? nowUtc,
  }) {
    final clock = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    if (match.isCancelled) {
      return 'Abgesagte Spiele können nicht getippt werden.';
    }
    if (match.isFinished || match.hasKickedOffAt(clock)) {
      return 'Der Anpfiff ist bereits erfolgt. Tipps können nicht mehr abgegeben oder geändert werden.';
    }
    return null;
  }

  static AppFailure mapError(Object error) {
    if (error is AppFailure) {
      return error;
    }
    if (error is FirebaseFunctionsException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' => ForbiddenFailure(debugCode: code),
        'failed-precondition' => ValidationFailure(
          'Der Tipp kann nicht mehr gespeichert werden (Anpfiff erfolgt oder Spiel abgesagt).',
          debugCode: code,
        ),
        'invalid-argument' => ValidationFailure(
          'Ungültiger Tipp. Bitte prüfe deine Eingaben.',
          debugCode: code,
        ),
        'not-found' => ValidationFailure(
          'Das ausgewählte Spiel wurde nicht gefunden.',
          debugCode: code,
        ),
        'unavailable' || 'deadline-exceeded' => NetworkFailure(debugCode: code),
        _ => UnknownFailure(debugCode: code),
      };
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' ||
        'unauthorized' => ForbiddenFailure(debugCode: code),
        'unavailable' ||
        'network-request-failed' ||
        'deadline-exceeded' => NetworkFailure(debugCode: code),
        _ => UnknownFailure(debugCode: code),
      };
    }
    return const UnknownFailure(debugCode: 'football-unexpected');
  }

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } catch (error) {
      throw mapError(error);
    }
  }

  Stream<List<FootballMatch>> watchMatches({String? competitionId}) {
    return _service.watchMatches(competitionId: competitionId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<FootballMatch?> watchMatch(String matchId) {
    return _service.watchMatch(matchId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<List<FootballStandingTable>> watchStandings() {
    return _service.watchStandings().handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<FootballStandingTable?> watchCompetitionStanding(
    String competitionId,
  ) {
    return _service.watchCompetitionStanding(competitionId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  /// Streams ONLY [uid]'s own predictions in [groupId] (always permitted by
  /// Firestore Rules before and after kickoff, `FB-5`).
  Stream<List<FootballPrediction>> watchOwnPredictions({
    required String groupId,
    required String uid,
  }) {
    return _service.watchOwnPredictions(groupId: groupId, uid: uid).handleError(
      (Object error, StackTrace stackTrace) {
        Error.throwWithStackTrace(mapError(error), stackTrace);
      },
    );
  }

  /// Streams all group predictions for [match] ONLY once kickoff has started
  /// (`now >= match.kickoffAt`), returning an empty stream beforehand so
  /// Firestore Security Rules never reject the query (`FB-5`).
  Stream<List<FootballPrediction>> watchMatchPredictionsAfterKickoff({
    required String groupId,
    required FootballMatch match,
    DateTime? nowUtc,
  }) {
    final clock = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    if (!match.hasKickedOffAt(clock)) {
      return Stream<List<FootballPrediction>>.value(
        const <FootballPrediction>[],
      );
    }
    return _service
        .watchMatchPredictionsAfterKickoff(
          groupId: groupId,
          matchId: match.id,
          kickoffCutoffUtc: match.kickoffAt,
        )
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Stream<List<FootballLeaderboard>> watchLeaderboards(String groupId) {
    return _service.watchLeaderboards(groupId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<FootballLeaderboard?> watchLeaderboard({
    required String groupId,
    required String scopeId,
  }) {
    return _service
        .watchLeaderboard(groupId: groupId, scopeId: scopeId)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Stream<List<FootballChallenge>> watchChallenges(String groupId) {
    return _service.watchChallenges(groupId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  /// Submits or updates a real-mode prediction via the server-authoritative
  /// callable `submitFootballPrediction` (`FB-4`).
  Future<void> submitPrediction({
    required String groupId,
    required String matchId,
    required int predictedHomeGoals,
    required int predictedAwayGoals,
    FootballMatch? match,
    DateTime? nowUtc,
  }) {
    if (groupId.trim().isEmpty || matchId.trim().isEmpty) {
      return Future<void>.error(
        const ValidationFailure(
          'Ungültige Spiel- oder Gruppenzuordnung.',
          debugCode: 'missing-prediction-ids',
        ),
      );
    }
    final goalError =
        validateGoals(predictedHomeGoals) ?? validateGoals(predictedAwayGoals);
    if (goalError != null) {
      return Future<void>.error(
        ValidationFailure(goalError, debugCode: 'invalid-prediction-goals'),
      );
    }
    if (match != null) {
      if (match.isDemo) {
        return Future<void>.error(
          const ValidationFailure(
            'Demo-Spiele werden nicht an echte Ranglisten gesendet.',
            debugCode: 'demo-match-isolated',
          ),
        );
      }
      final kickoffError = validateMatchPredictable(match, nowUtc: nowUtc);
      if (kickoffError != null) {
        return Future<void>.error(
          ValidationFailure(kickoffError, debugCode: 'prediction-locked'),
        );
      }
    }

    return _guard(
      () => _service.submitFootballPrediction(
        groupId: groupId.trim(),
        matchId: matchId.trim(),
        predictedHomeGoals: predictedHomeGoals,
        predictedAwayGoals: predictedAwayGoals,
      ),
    );
  }

  Future<FootballSyncResult> syncFootballData({String? competitionId}) =>
      _guard(() => _service.syncFootballData(competitionId: competitionId));

  Future<void> recalculateGroupFootball({required String groupId}) =>
      _guard(() => _service.recalculateGroupFootball(groupId: groupId));
}
