import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Result returned by the server callable `syncFootballData` (`FB-2`, `FB-3`).
@immutable
class FootballSyncResult {
  const FootballSyncResult({
    required this.demoMode,
    required this.syncedMatches,
    this.syncedStandings = 0,
    this.message,
  });

  final bool demoMode;
  final int syncedMatches;
  final int syncedStandings;
  final String? message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FootballSyncResult &&
          demoMode == other.demoMode &&
          syncedMatches == other.syncedMatches &&
          syncedStandings == other.syncedStandings &&
          message == other.message;

  @override
  int get hashCode =>
      Object.hash(demoMode, syncedMatches, syncedStandings, message);
}

/// Low-level Firestore + EU (`europe-west3`) Cloud Functions service for
/// football matches, standings, predictions, leaderboards, and challenges
/// (`FB-1..7`).
class FootballService {
  FootballService({this.firestore, this.functions});

  @visibleForTesting
  final FirebaseFirestore? firestore;
  @visibleForTesting
  final FirebaseFunctions? functions;

  FirebaseFirestore _db() {
    if (firestore != null) {
      return firestore!;
    }
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }
    return FirebaseFirestore.instance;
  }

  FirebaseFunctions _fns() {
    if (functions != null) {
      return functions!;
    }
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }
    return FirebaseFunctions.instanceFor(region: AppConstants.firebaseRegion);
  }

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, dynamic> payload,
  ) async {
    final result = await _fns().httpsCallable(name).call<dynamic>(payload);
    final raw = result.data;
    if (raw is Map<Object?, Object?>) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    return const <String, dynamic>{};
  }

  /// Streams real server-synced football matches sorted ascending by kickoff.
  Stream<List<FootballMatch>> watchMatches({String? competitionId}) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<FootballMatch>>.error(error);
    }
    Query<Map<String, dynamic>> query = db.collection('footballMatches');
    if (competitionId != null && competitionId.trim().isNotEmpty) {
      query = query.where('competitionId', isEqualTo: competitionId.trim());
    }
    query = query.orderBy('kickoffAt');
    return query.snapshots().map((snapshot) {
      final matches = snapshot.docs
          .map((doc) => FootballMatch.fromMap(doc.data(), fallbackId: doc.id))
          .toList(growable: false);
      return List<FootballMatch>.unmodifiable(matches);
    });
  }

  /// Streams a single real match from `footballMatches/{matchId}`.
  Stream<FootballMatch?> watchMatch(String matchId) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<FootballMatch?>.error(error);
    }
    return db.collection('footballMatches').doc(matchId).snapshots().map((
      snap,
    ) {
      final data = snap.data();
      if (!snap.exists || data == null) {
        return null;
      }
      return FootballMatch.fromMap(data, fallbackId: snap.id);
    });
  }

  /// Streams all real server-synced competition standings tables.
  Stream<List<FootballStandingTable>> watchStandings() {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<FootballStandingTable>>.error(error);
    }
    return db.collection('footballStandings').snapshots().map((snapshot) {
      final tables = snapshot.docs
          .map(
            (doc) => FootballStandingTable.fromMap(
              doc.data(),
              fallbackCompetitionId: doc.id,
            ),
          )
          .toList(growable: false);
      return List<FootballStandingTable>.unmodifiable(tables);
    });
  }

  /// Streams a single competition standings table.
  Stream<FootballStandingTable?> watchCompetitionStanding(
    String competitionId,
  ) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<FootballStandingTable?>.error(error);
    }
    return db
        .collection('footballStandings')
        .doc(competitionId)
        .snapshots()
        .map((snap) {
          final data = snap.data();
          if (!snap.exists || data == null) {
            return null;
          }
          return FootballStandingTable.fromMap(
            data,
            fallbackCompetitionId: snap.id,
          );
        });
  }

  /// Streams ONLY [uid]'s own predictions in [groupId].
  ///
  /// Filtering by `uid == request.auth.uid` ensures Firestore Rules always allow
  /// the query even for matches that have not kicked off yet (`FB-5`).
  Stream<List<FootballPrediction>> watchOwnPredictions({
    required String groupId,
    required String uid,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<FootballPrediction>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('footballPredictions')
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map(
                (doc) => FootballPrediction.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<FootballPrediction>.unmodifiable(items);
        });
  }

  /// Streams ALL group members' predictions for [matchId] once kickoff has
  /// passed (`nowUtc >= match.kickoffAt`).
  ///
  /// Includes `.where('kickoffAt', isLessThanOrEqualTo: ...)` alongside
  /// `matchId` (matching composite index `(matchId ASC, kickoffAt ASC)` and
  /// Firestore list rule `request.time >= resource.data.kickoffAt`, `FB-5`).
  Stream<List<FootballPrediction>> watchMatchPredictionsAfterKickoff({
    required String groupId,
    required String matchId,
    required DateTime kickoffCutoffUtc,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<FootballPrediction>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('footballPredictions')
        .where('matchId', isEqualTo: matchId)
        .where(
          'kickoffAt',
          isLessThanOrEqualTo: toUtcTimestamp(kickoffCutoffUtc),
        )
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map(
                (doc) => FootballPrediction.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<FootballPrediction>.unmodifiable(items);
        });
  }

  /// Streams all server-computed leaderboards in [groupId] (`FB-6`).
  Stream<List<FootballLeaderboard>> watchLeaderboards(String groupId) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<FootballLeaderboard>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('leaderboards')
        .snapshots()
        .map((snapshot) {
          final boards = snapshot.docs
              .map(
                (doc) => FootballLeaderboard.fromMap(
                  doc.data(),
                  fallbackScopeId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<FootballLeaderboard>.unmodifiable(boards);
        });
  }

  /// Streams a single leaderboard document `groups/{groupId}/leaderboards/{scopeId}`.
  Stream<FootballLeaderboard?> watchLeaderboard({
    required String groupId,
    required String scopeId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<FootballLeaderboard?>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('leaderboards')
        .doc(scopeId)
        .snapshots()
        .map((snap) {
          final data = snap.data();
          if (!snap.exists || data == null) {
            return null;
          }
          return FootballLeaderboard.fromMap(
            data,
            fallbackScopeId: snap.id,
            fallbackGroupId: groupId,
          );
        });
  }

  /// Streams all server-computed challenges in [groupId] (`FB-7`).
  Stream<List<FootballChallenge>> watchChallenges(String groupId) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<FootballChallenge>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('challenges')
        .snapshots()
        .map((snapshot) {
          final challenges = snapshot.docs
              .map(
                (doc) => FootballChallenge.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<FootballChallenge>.unmodifiable(challenges);
        });
  }

  /// Submits or updates a prediction via EU callable `submitFootballPrediction`
  /// (`FB-4`, server-time kickoff check & zero client point tampering).
  Future<void> submitFootballPrediction({
    required String groupId,
    required String matchId,
    required int predictedHomeGoals,
    required int predictedAwayGoals,
  }) async {
    await _call('submitFootballPrediction', <String, dynamic>{
      'groupId': groupId,
      'matchId': matchId,
      'predictedHomeGoals': predictedHomeGoals,
      'predictedAwayGoals': predictedAwayGoals,
    });
  }

  /// Triggers server-side football API synchronization (`FB-2`, `FB-3`).
  ///
  /// Returns `demoMode: true` cleanly when no external API key is configured.
  Future<FootballSyncResult> syncFootballData({String? competitionId}) async {
    final data = await _call('syncFootballData', <String, dynamic>{
      if (competitionId != null && competitionId.trim().isNotEmpty)
        'competitionId': competitionId.trim(),
    });
    return FootballSyncResult(
      demoMode: data['demoMode'] == true,
      syncedMatches: (data['syncedMatches'] as num?)?.toInt() ?? 0,
      syncedStandings: (data['syncedStandings'] as num?)?.toInt() ?? 0,
      message: data['message'] as String?,
    );
  }

  /// Triggers idempotent server-side leaderboard/challenge recomputation (`FB-6`).
  Future<void> recalculateGroupFootball({required String groupId}) async {
    await _call('recalculateGroupFootball', <String, dynamic>{
      'groupId': groupId,
    });
  }
}
