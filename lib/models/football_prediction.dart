import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Deterministic Firestore document ID for a group member's match prediction
/// (`PRD §7`: `groups/{groupId}/footballPredictions/{matchId_uid}`).
String buildFootballPredictionId(String matchId, String uid) =>
    '${matchId.trim()}_${uid.trim()}';

/// Pure score outcome computed by [scoreFootballPrediction] (PRD §4.6 Punkteregel).
@immutable
class FootballPredictionScore {
  const FootballPredictionScore({
    required this.points,
    required this.isExact,
    required this.isCorrect,
  });

  final int points;
  final bool isExact;
  final bool isCorrect;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FootballPredictionScore &&
          points == other.points &&
          isExact == other.isExact &&
          isCorrect == other.isCorrect;

  @override
  int get hashCode => Object.hash(points, isExact, isCorrect);

  @override
  String toString() =>
      'FootballPredictionScore(points: $points, exact: $isExact, correct: $isCorrect)';
}

/// Evaluates a single prediction against a 90-minute match score according to
/// PRD §4.6 Punkteregel.
///
/// **Used strictly for isolated Demo Mode (`FB-3`) and unit tests.** Real-mode
/// predictions are 100% scored server-side by Cloud Functions.
///
/// Highest tier only (never summed):
/// - Exact result -> 5 points (`isExact: true`, `isCorrect: true`)
/// - Same goal difference with same winner, including non-exact draws (e.g.
///   1:1 on 2:2) -> 3 points (`isExact: false`, `isCorrect: true`)
/// - Same tendency (winner) -> 1 point (`isExact: false`, `isCorrect: true`)
/// - Otherwise -> 0 points (`isExact: false`, `isCorrect: false`)
FootballPredictionScore scoreFootballPrediction(
  int predHome,
  int predAway,
  int actualHome,
  int actualAway,
) {
  if (predHome == actualHome && predAway == actualAway) {
    return const FootballPredictionScore(
      points: AppConstants.footballExactPoints,
      isExact: true,
      isCorrect: true,
    );
  }

  final predDiff = predHome - predAway;
  final actualDiff = actualHome - actualAway;

  if (predDiff == actualDiff) {
    return const FootballPredictionScore(
      points: AppConstants.footballGoalDiffPoints,
      isExact: false,
      isCorrect: true,
    );
  }

  if (predDiff.sign == actualDiff.sign) {
    return const FootballPredictionScore(
      points: AppConstants.footballTendencyPoints,
      isExact: false,
      isCorrect: true,
    );
  }

  return const FootballPredictionScore(
    points: 0,
    isExact: false,
    isCorrect: false,
  );
}

/// Immutable match prediction stored at
/// `groups/{groupId}/footballPredictions/{matchId_uid}` (`FB-4`, `FB-5`).
@immutable
class FootballPrediction {
  FootballPrediction({
    required this.id,
    required this.groupId,
    required this.matchId,
    required this.uid,
    required this.competitionId,
    required this.matchday,
    required DateTime kickoffAt,
    required this.predictedHomeGoals,
    required this.predictedAwayGoals,
    this.points,
    this.isExact,
    this.isCorrect,
    DateTime? scoredAt,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : kickoffAt = kickoffAt.toUtc(),
       scoredAt = scoredAt?.toUtc(),
       createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc();

  factory FootballPrediction.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final matchId = map['matchId'] as String?;
    final uid = map['uid'] as String?;
    final competitionId = map['competitionId'] as String?;
    final rawMatchday = map['matchday'];
    final rawPredHome = map['predictedHomeGoals'];
    final rawPredAway = map['predictedAwayGoals'];

    if (id == null ||
        id.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        matchId == null ||
        matchId.isEmpty ||
        uid == null ||
        uid.isEmpty ||
        competitionId == null ||
        competitionId.isEmpty ||
        rawMatchday is! num ||
        rawPredHome is! num ||
        rawPredAway is! num) {
      throw const FormatException(
        'FootballPrediction is missing required fields.',
      );
    }

    final kickoffAt = parseUtcDateTime(
      map['kickoffAt'],
      fieldName: 'kickoffAt',
    );
    final createdAt = parseUtcDateTime(
      map['createdAt'],
      fieldName: 'createdAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? createdAt;

    return FootballPrediction(
      id: id,
      groupId: groupId,
      matchId: matchId,
      uid: uid,
      competitionId: competitionId,
      matchday: rawMatchday.toInt(),
      kickoffAt: kickoffAt,
      predictedHomeGoals: rawPredHome.toInt(),
      predictedAwayGoals: rawPredAway.toInt(),
      points: (map['points'] as num?)?.toInt(),
      isExact: map['isExact'] as bool?,
      isCorrect: map['isCorrect'] as bool?,
      scoredAt: tryParseUtcDateTime(map['scoredAt']),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String groupId;
  final String matchId;
  final String uid;
  final String competitionId;
  final int matchday;
  final DateTime kickoffAt;
  final int predictedHomeGoals;
  final int predictedAwayGoals;
  final int? points;
  final bool? isExact;
  final bool? isCorrect;
  final DateTime? scoredAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isScored => points != null;

  /// Enforces `FB-5`: foreign predictions are hidden before kickoff.
  bool isVisibleTo({required String? viewerUid, required DateTime nowUtc}) =>
      viewerUid == uid || !nowUtc.toUtc().isBefore(kickoffAt);

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'groupId': groupId,
    'matchId': matchId,
    'uid': uid,
    'competitionId': competitionId,
    'matchday': matchday,
    'kickoffAt': toUtcTimestamp(kickoffAt),
    'predictedHomeGoals': predictedHomeGoals,
    'predictedAwayGoals': predictedAwayGoals,
    'points': points,
    'isExact': isExact,
    'isCorrect': isCorrect,
    'scoredAt': scoredAt == null ? null : toUtcTimestamp(scoredAt!),
    'createdAt': toUtcTimestamp(createdAt),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  FootballPrediction copyWith({
    String? id,
    String? groupId,
    String? matchId,
    String? uid,
    String? competitionId,
    int? matchday,
    DateTime? kickoffAt,
    int? predictedHomeGoals,
    int? predictedAwayGoals,
    int? points,
    bool clearPoints = false,
    bool? isExact,
    bool clearIsExact = false,
    bool? isCorrect,
    bool clearIsCorrect = false,
    DateTime? scoredAt,
    bool clearScoredAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return FootballPrediction(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      matchId: matchId ?? this.matchId,
      uid: uid ?? this.uid,
      competitionId: competitionId ?? this.competitionId,
      matchday: matchday ?? this.matchday,
      kickoffAt: kickoffAt ?? this.kickoffAt,
      predictedHomeGoals: predictedHomeGoals ?? this.predictedHomeGoals,
      predictedAwayGoals: predictedAwayGoals ?? this.predictedAwayGoals,
      points: clearPoints ? null : (points ?? this.points),
      isExact: clearIsExact ? null : (isExact ?? this.isExact),
      isCorrect: clearIsCorrect ? null : (isCorrect ?? this.isCorrect),
      scoredAt: clearScoredAt ? null : (scoredAt ?? this.scoredAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FootballPrediction &&
          id == other.id &&
          groupId == other.groupId &&
          matchId == other.matchId &&
          uid == other.uid &&
          competitionId == other.competitionId &&
          matchday == other.matchday &&
          kickoffAt == other.kickoffAt &&
          predictedHomeGoals == other.predictedHomeGoals &&
          predictedAwayGoals == other.predictedAwayGoals &&
          points == other.points &&
          isExact == other.isExact &&
          isCorrect == other.isCorrect &&
          scoredAt == other.scoredAt &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    matchId,
    uid,
    competitionId,
    matchday,
    kickoffAt,
    predictedHomeGoals,
    predictedAwayGoals,
    points,
    isExact,
    isCorrect,
    scoredAt,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'FootballPrediction(id: $id, matchId: $matchId, points: $points)';
}
