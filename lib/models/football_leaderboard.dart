import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Scope type of a server-computed football leaderboard (`FB-6`).
enum LeaderboardScopeType {
  overall('overall'),
  matchday('matchday');

  const LeaderboardScopeType(this.value);

  final String value;

  static LeaderboardScopeType fromValue(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'overall' => LeaderboardScopeType.overall,
      'matchday' => LeaderboardScopeType.matchday,
      _ => throw FormatException('Invalid LeaderboardScopeType "$raw".'),
    };
  }
}

/// Builds the canonical document ID for a matchday leaderboard scope.
String buildMatchdayLeaderboardScopeId({
  required String competitionId,
  required int matchday,
}) => 'matchday_${competitionId.trim()}_$matchday';

/// Single ranked member row inside a [FootballLeaderboard] (`FB-6`).
@immutable
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.uid,
    required this.displayName,
    this.photoUrl,
    required this.points,
    required this.exactCount,
    required this.correctCount,
    required this.totalPredictions,
  });

  factory LeaderboardEntry.fromMap(Map<String, dynamic> map) {
    final uid = map['uid'] as String?;
    final displayName = map['displayName'] as String? ?? '';
    final rank = map['rank'];
    final points = map['points'];
    final exactCount = map['exactCount'];
    final correctCount = map['correctCount'];
    final totalPredictions = map['totalPredictions'];

    if (uid == null ||
        uid.isEmpty ||
        rank is! num ||
        points is! num ||
        exactCount is! num ||
        correctCount is! num ||
        totalPredictions is! num) {
      throw const FormatException(
        'LeaderboardEntry is missing required fields.',
      );
    }

    final rawPhoto = map['photoUrl'] as String?;
    return LeaderboardEntry(
      rank: rank.toInt(),
      uid: uid,
      displayName: displayName,
      photoUrl: rawPhoto == null || rawPhoto.trim().isEmpty ? null : rawPhoto,
      points: points.toInt(),
      exactCount: exactCount.toInt(),
      correctCount: correctCount.toInt(),
      totalPredictions: totalPredictions.toInt(),
    );
  }

  final int rank;
  final String uid;
  final String displayName;
  final String? photoUrl;
  final int points;
  final int exactCount;
  final int correctCount;
  final int totalPredictions;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'rank': rank,
    'uid': uid,
    'displayName': displayName,
    'photoUrl': photoUrl,
    'points': points,
    'exactCount': exactCount,
    'correctCount': correctCount,
    'totalPredictions': totalPredictions,
  };

  LeaderboardEntry copyWith({
    int? rank,
    String? uid,
    String? displayName,
    String? photoUrl,
    bool clearPhotoUrl = false,
    int? points,
    int? exactCount,
    int? correctCount,
    int? totalPredictions,
  }) {
    return LeaderboardEntry(
      rank: rank ?? this.rank,
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      points: points ?? this.points,
      exactCount: exactCount ?? this.exactCount,
      correctCount: correctCount ?? this.correctCount,
      totalPredictions: totalPredictions ?? this.totalPredictions,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LeaderboardEntry &&
          rank == other.rank &&
          uid == other.uid &&
          displayName == other.displayName &&
          photoUrl == other.photoUrl &&
          points == other.points &&
          exactCount == other.exactCount &&
          correctCount == other.correctCount &&
          totalPredictions == other.totalPredictions;

  @override
  int get hashCode => Object.hash(
    rank,
    uid,
    displayName,
    photoUrl,
    points,
    exactCount,
    correctCount,
    totalPredictions,
  );
}

/// Sorts entries by PRD §4.6 tie-breakers (`points DESC`, `exactCount DESC`,
/// `correctCount DESC`) and assigns standard competition ranks (`1, 1, 3`).
///
/// Used by isolated Demo Mode (`FB-3`) and unit tests.
List<LeaderboardEntry> rankLeaderboardEntries(List<LeaderboardEntry> unsorted) {
  final sorted = List<LeaderboardEntry>.of(unsorted)
    ..sort((a, b) {
      final byPoints = b.points.compareTo(a.points);
      if (byPoints != 0) {
        return byPoints;
      }
      final byExact = b.exactCount.compareTo(a.exactCount);
      if (byExact != 0) {
        return byExact;
      }
      final byCorrect = b.correctCount.compareTo(a.correctCount);
      if (byCorrect != 0) {
        return byCorrect;
      }
      final byName = a.displayName.toLowerCase().compareTo(
        b.displayName.toLowerCase(),
      );
      if (byName != 0) {
        return byName;
      }
      return a.uid.compareTo(b.uid);
    });

  final ranked = <LeaderboardEntry>[];
  for (var i = 0; i < sorted.length; i++) {
    final current = sorted[i];
    final int rank;
    if (i == 0) {
      rank = 1;
    } else {
      final prev = ranked[i - 1];
      final tied =
          current.points == prev.points &&
          current.exactCount == prev.exactCount &&
          current.correctCount == prev.correctCount;
      rank = tied ? prev.rank : i + 1;
    }
    ranked.add(current.copyWith(rank: rank));
  }
  return List<LeaderboardEntry>.unmodifiable(ranked);
}

/// Immutable leaderboard document stored at
/// `groups/{groupId}/leaderboards/{scopeId}` (server-only writes, `FB-6`).
@immutable
class FootballLeaderboard {
  FootballLeaderboard({
    required this.scopeId,
    required this.groupId,
    required this.scopeType,
    this.competitionId,
    this.matchday,
    required List<LeaderboardEntry> entries,
    required DateTime updatedAt,
  }) : entries = List<LeaderboardEntry>.unmodifiable(entries),
       updatedAt = updatedAt.toUtc();

  factory FootballLeaderboard.fromMap(
    Map<String, dynamic> map, {
    String? fallbackScopeId,
    String? fallbackGroupId,
  }) {
    final scopeId = (map['scopeId'] as String?) ?? fallbackScopeId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final rawEntries = map['entries'];

    if (scopeId == null ||
        scopeId.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        rawEntries is! List<Object?>) {
      throw const FormatException(
        'FootballLeaderboard is missing required fields.',
      );
    }

    final entries = rawEntries
        .whereType<Map<Object?, Object?>>()
        .map(
          (entry) => LeaderboardEntry.fromMap(
            entry.map((key, value) => MapEntry(key.toString(), value)),
          ),
        )
        .toList(growable: false);

    return FootballLeaderboard(
      scopeId: scopeId,
      groupId: groupId,
      scopeType: LeaderboardScopeType.fromValue(map['scopeType'] as String?),
      competitionId: map['competitionId'] as String?,
      matchday: (map['matchday'] as num?)?.toInt(),
      entries: entries,
      updatedAt:
          tryParseUtcDateTime(map['updatedAt']) ?? DateTime.now().toUtc(),
    );
  }

  final String scopeId;
  final String groupId;
  final LeaderboardScopeType scopeType;
  final String? competitionId;
  final int? matchday;
  final List<LeaderboardEntry> entries;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'scopeId': scopeId,
    'groupId': groupId,
    'scopeType': scopeType.value,
    'competitionId': competitionId,
    'matchday': matchday,
    'entries': entries.map((e) => e.toMap()).toList(growable: false),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  FootballLeaderboard copyWith({
    String? scopeId,
    String? groupId,
    LeaderboardScopeType? scopeType,
    String? competitionId,
    bool clearCompetitionId = false,
    int? matchday,
    bool clearMatchday = false,
    List<LeaderboardEntry>? entries,
    DateTime? updatedAt,
  }) {
    return FootballLeaderboard(
      scopeId: scopeId ?? this.scopeId,
      groupId: groupId ?? this.groupId,
      scopeType: scopeType ?? this.scopeType,
      competitionId: clearCompetitionId
          ? null
          : (competitionId ?? this.competitionId),
      matchday: clearMatchday ? null : (matchday ?? this.matchday),
      entries: entries ?? this.entries,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FootballLeaderboard &&
          scopeId == other.scopeId &&
          groupId == other.groupId &&
          scopeType == other.scopeType &&
          competitionId == other.competitionId &&
          matchday == other.matchday &&
          listEquals(entries, other.entries) &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    scopeId,
    groupId,
    scopeType,
    competitionId,
    matchday,
    Object.hashAll(entries),
    updatedAt,
  );
}

/// Group-wide football prediction challenges (`FB-7`).
enum FootballChallengeType {
  bestMatchday('best_matchday'),
  firstTo100('first_to_100'),
  mostExact('most_exact');

  const FootballChallengeType(this.value);

  final String value;

  static FootballChallengeType fromValue(String? raw) {
    return switch (raw?.trim()) {
      'best_matchday' || 'bestMatchday' => FootballChallengeType.bestMatchday,
      'first_to_100' || 'firstTo100' => FootballChallengeType.firstTo100,
      'most_exact' || 'mostExact' => FootballChallengeType.mostExact,
      _ => throw FormatException('Invalid FootballChallengeType "$raw".'),
    };
  }
}

/// Immutable challenge status stored at
/// `groups/{groupId}/challenges/{challengeId}` (server-only writes, `FB-7`).
@immutable
class FootballChallenge {
  FootballChallenge({
    required this.id,
    required this.groupId,
    required this.type,
    this.leaderUid,
    this.leaderDisplayName,
    this.leaderPhotoUrl,
    required this.value,
    DateTime? achievedAt,
    Map<String, Object?> meta = const <String, Object?>{},
    required DateTime updatedAt,
  }) : achievedAt = achievedAt?.toUtc(),
       meta = Map<String, Object?>.unmodifiable(meta),
       updatedAt = updatedAt.toUtc();

  factory FootballChallenge.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final rawValue = map['value'];

    if (id == null ||
        id.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        rawValue is! num) {
      throw const FormatException(
        'FootballChallenge is missing required fields.',
      );
    }

    final rawMeta = map['meta'];
    final parsedMeta = rawMeta is Map<Object?, Object?>
        ? rawMeta.map((k, v) => MapEntry(k.toString(), v))
        : const <String, Object?>{};

    return FootballChallenge(
      id: id,
      groupId: groupId,
      type: FootballChallengeType.fromValue(
        (map['type'] as String?) ?? fallbackId,
      ),
      leaderUid: _optionalString(map['leaderUid']),
      leaderDisplayName: _optionalString(map['leaderDisplayName']),
      leaderPhotoUrl: _optionalString(map['leaderPhotoUrl']),
      value: rawValue.toInt(),
      achievedAt: tryParseUtcDateTime(map['achievedAt']),
      meta: parsedMeta,
      updatedAt:
          tryParseUtcDateTime(map['updatedAt']) ?? DateTime.now().toUtc(),
    );
  }

  final String id;
  final String groupId;
  final FootballChallengeType type;
  final String? leaderUid;
  final String? leaderDisplayName;
  final String? leaderPhotoUrl;
  final int value;
  final DateTime? achievedAt;
  final Map<String, Object?> meta;
  final DateTime updatedAt;

  bool get hasLeader => leaderUid != null && leaderUid!.isNotEmpty;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'groupId': groupId,
    'type': type.value,
    'leaderUid': leaderUid,
    'leaderDisplayName': leaderDisplayName,
    'leaderPhotoUrl': leaderPhotoUrl,
    'value': value,
    'achievedAt': achievedAt == null ? null : toUtcTimestamp(achievedAt!),
    'meta': meta,
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  FootballChallenge copyWith({
    String? id,
    String? groupId,
    FootballChallengeType? type,
    String? leaderUid,
    bool clearLeaderUid = false,
    String? leaderDisplayName,
    bool clearLeaderDisplayName = false,
    String? leaderPhotoUrl,
    bool clearLeaderPhotoUrl = false,
    int? value,
    DateTime? achievedAt,
    bool clearAchievedAt = false,
    Map<String, Object?>? meta,
    DateTime? updatedAt,
  }) {
    return FootballChallenge(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      type: type ?? this.type,
      leaderUid: clearLeaderUid ? null : (leaderUid ?? this.leaderUid),
      leaderDisplayName: clearLeaderDisplayName
          ? null
          : (leaderDisplayName ?? this.leaderDisplayName),
      leaderPhotoUrl: clearLeaderPhotoUrl
          ? null
          : (leaderPhotoUrl ?? this.leaderPhotoUrl),
      value: value ?? this.value,
      achievedAt: clearAchievedAt ? null : (achievedAt ?? this.achievedAt),
      meta: meta ?? this.meta,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FootballChallenge &&
          id == other.id &&
          groupId == other.groupId &&
          type == other.type &&
          leaderUid == other.leaderUid &&
          leaderDisplayName == other.leaderDisplayName &&
          leaderPhotoUrl == other.leaderPhotoUrl &&
          value == other.value &&
          achievedAt == other.achievedAt &&
          mapEquals(meta, other.meta) &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    type,
    leaderUid,
    leaderDisplayName,
    leaderPhotoUrl,
    value,
    achievedAt,
    Object.hashAllUnordered(meta.entries),
    updatedAt,
  );
}

String? _optionalString(Object? raw) {
  if (raw is! String) {
    return null;
  }
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}
