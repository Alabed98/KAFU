import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Lifecycle status of a football match (`FB-1`, `FB-4`, PRD §4.6).
enum FootballMatchStatus {
  scheduled('scheduled'),
  live('live'),
  finished('finished'),
  postponed('postponed'),
  cancelled('cancelled');

  const FootballMatchStatus(this.value);

  final String value;

  static FootballMatchStatus fromValue(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'scheduled' => FootballMatchStatus.scheduled,
      'live' => FootballMatchStatus.live,
      'finished' => FootballMatchStatus.finished,
      'postponed' => FootballMatchStatus.postponed,
      'cancelled' || 'canceled' => FootballMatchStatus.cancelled,
      _ => throw FormatException('Invalid FootballMatchStatus "$raw".'),
    };
  }
}

/// Immutable match record stored at `footballMatches/{matchId}` (server-only)
/// or constructed locally for the clearly labeled Demo Mode (`FB-1..4`).
@immutable
class FootballMatch {
  FootballMatch({
    required this.id,
    required this.competitionId,
    required this.competitionName,
    required this.season,
    required this.matchday,
    required this.homeTeam,
    required this.awayTeam,
    this.homeCrestUrl,
    this.awayCrestUrl,
    required DateTime kickoffAt,
    required this.status,
    this.homeGoals90,
    this.awayGoals90,
    this.source = 'api',
    required DateTime updatedAt,
  }) : kickoffAt = kickoffAt.toUtc(),
       updatedAt = updatedAt.toUtc();

  factory FootballMatch.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final competitionId = map['competitionId'] as String?;
    final competitionName = map['competitionName'] as String?;
    final season = map['season'] as String?;
    final rawMatchday = map['matchday'];
    final homeTeam = map['homeTeam'] as String?;
    final awayTeam = map['awayTeam'] as String?;

    if (id == null ||
        id.isEmpty ||
        competitionId == null ||
        competitionId.isEmpty ||
        competitionName == null ||
        competitionName.isEmpty ||
        season == null ||
        season.isEmpty ||
        rawMatchday is! num ||
        homeTeam == null ||
        homeTeam.trim().isEmpty ||
        awayTeam == null ||
        awayTeam.trim().isEmpty) {
      throw const FormatException('FootballMatch is missing required fields.');
    }

    final kickoffAt = parseUtcDateTime(
      map['kickoffAt'],
      fieldName: 'kickoffAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? kickoffAt;

    return FootballMatch(
      id: id,
      competitionId: competitionId,
      competitionName: competitionName,
      season: season,
      matchday: rawMatchday.toInt(),
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      homeCrestUrl: _optionalString(map['homeCrestUrl']),
      awayCrestUrl: _optionalString(map['awayCrestUrl']),
      kickoffAt: kickoffAt,
      status: FootballMatchStatus.fromValue(map['status'] as String?),
      homeGoals90: (map['homeGoals90'] as num?)?.toInt(),
      awayGoals90: (map['awayGoals90'] as num?)?.toInt(),
      source: _optionalString(map['source']) ?? 'api',
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String competitionId;
  final String competitionName;
  final String season;
  final int matchday;
  final String homeTeam;
  final String awayTeam;
  final String? homeCrestUrl;
  final String? awayCrestUrl;
  final DateTime kickoffAt;
  final FootballMatchStatus status;
  final int? homeGoals90;
  final int? awayGoals90;
  final String source;
  final DateTime updatedAt;

  /// True once [nowUtc] has reached or passed [kickoffAt] (`FB-4`, `FB-5`).
  bool hasKickedOffAt(DateTime nowUtc) => !nowUtc.toUtc().isBefore(kickoffAt);

  /// Convenience getter against current UTC time.
  bool get hasKickedOffNow => hasKickedOffAt(DateTime.now().toUtc());

  /// True if predictions may still be submitted or changed at [nowUtc].
  bool canPredictAt(DateTime nowUtc) =>
      status != FootballMatchStatus.cancelled &&
      status != FootballMatchStatus.finished &&
      !hasKickedOffAt(nowUtc);

  bool get isDemo => source == 'demo';
  bool get isFinished => status == FootballMatchStatus.finished;
  bool get isCancelled => status == FootballMatchStatus.cancelled;
  bool get hasScore => homeGoals90 != null && awayGoals90 != null;
  DateTime get localKickoffAt => kickoffAt.toLocal();

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'competitionId': competitionId,
    'competitionName': competitionName,
    'season': season,
    'matchday': matchday,
    'homeTeam': homeTeam,
    'awayTeam': awayTeam,
    'homeCrestUrl': homeCrestUrl,
    'awayCrestUrl': awayCrestUrl,
    'kickoffAt': toUtcTimestamp(kickoffAt),
    'status': status.value,
    'homeGoals90': homeGoals90,
    'awayGoals90': awayGoals90,
    'source': source,
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  FootballMatch copyWith({
    String? id,
    String? competitionId,
    String? competitionName,
    String? season,
    int? matchday,
    String? homeTeam,
    String? awayTeam,
    String? homeCrestUrl,
    bool clearHomeCrestUrl = false,
    String? awayCrestUrl,
    bool clearAwayCrestUrl = false,
    DateTime? kickoffAt,
    FootballMatchStatus? status,
    int? homeGoals90,
    bool clearHomeGoals90 = false,
    int? awayGoals90,
    bool clearAwayGoals90 = false,
    String? source,
    DateTime? updatedAt,
  }) {
    return FootballMatch(
      id: id ?? this.id,
      competitionId: competitionId ?? this.competitionId,
      competitionName: competitionName ?? this.competitionName,
      season: season ?? this.season,
      matchday: matchday ?? this.matchday,
      homeTeam: homeTeam ?? this.homeTeam,
      awayTeam: awayTeam ?? this.awayTeam,
      homeCrestUrl: clearHomeCrestUrl
          ? null
          : (homeCrestUrl ?? this.homeCrestUrl),
      awayCrestUrl: clearAwayCrestUrl
          ? null
          : (awayCrestUrl ?? this.awayCrestUrl),
      kickoffAt: kickoffAt ?? this.kickoffAt,
      status: status ?? this.status,
      homeGoals90: clearHomeGoals90 ? null : (homeGoals90 ?? this.homeGoals90),
      awayGoals90: clearAwayGoals90 ? null : (awayGoals90 ?? this.awayGoals90),
      source: source ?? this.source,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FootballMatch &&
          id == other.id &&
          competitionId == other.competitionId &&
          competitionName == other.competitionName &&
          season == other.season &&
          matchday == other.matchday &&
          homeTeam == other.homeTeam &&
          awayTeam == other.awayTeam &&
          homeCrestUrl == other.homeCrestUrl &&
          awayCrestUrl == other.awayCrestUrl &&
          kickoffAt == other.kickoffAt &&
          status == other.status &&
          homeGoals90 == other.homeGoals90 &&
          awayGoals90 == other.awayGoals90 &&
          source == other.source &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    competitionId,
    competitionName,
    season,
    matchday,
    homeTeam,
    awayTeam,
    homeCrestUrl,
    awayCrestUrl,
    kickoffAt,
    status,
    homeGoals90,
    awayGoals90,
    source,
    updatedAt,
  );

  @override
  String toString() =>
      'FootballMatch(id: $id, competition: $competitionId, md: $matchday, status: ${status.value})';
}

/// Single team row in a competition standings table (`FB-1`).
@immutable
class FootballStandingRow {
  const FootballStandingRow({
    required this.position,
    required this.teamName,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.goalsFor,
    required this.goalsAgainst,
    required this.goalDifference,
    required this.points,
  });

  factory FootballStandingRow.fromMap(Map<String, dynamic> map) {
    final teamName = map['teamName'] as String?;
    final position = map['position'];
    final played = map['played'];
    final won = map['won'];
    final drawn = map['drawn'];
    final lost = map['lost'];
    final goalsFor = map['goalsFor'];
    final goalsAgainst = map['goalsAgainst'];
    final goalDifference = map['goalDifference'];
    final points = map['points'];

    if (teamName == null ||
        teamName.trim().isEmpty ||
        position is! num ||
        played is! num ||
        won is! num ||
        drawn is! num ||
        lost is! num ||
        goalsFor is! num ||
        goalsAgainst is! num ||
        goalDifference is! num ||
        points is! num) {
      throw const FormatException(
        'FootballStandingRow is missing required fields.',
      );
    }

    return FootballStandingRow(
      position: position.toInt(),
      teamName: teamName,
      played: played.toInt(),
      won: won.toInt(),
      drawn: drawn.toInt(),
      lost: lost.toInt(),
      goalsFor: goalsFor.toInt(),
      goalsAgainst: goalsAgainst.toInt(),
      goalDifference: goalDifference.toInt(),
      points: points.toInt(),
    );
  }

  final int position;
  final String teamName;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;
  final int goalDifference;
  final int points;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'position': position,
    'teamName': teamName,
    'played': played,
    'won': won,
    'drawn': drawn,
    'lost': lost,
    'goalsFor': goalsFor,
    'goalsAgainst': goalsAgainst,
    'goalDifference': goalDifference,
    'points': points,
  };

  FootballStandingRow copyWith({
    int? position,
    String? teamName,
    int? played,
    int? won,
    int? drawn,
    int? lost,
    int? goalsFor,
    int? goalsAgainst,
    int? goalDifference,
    int? points,
  }) {
    return FootballStandingRow(
      position: position ?? this.position,
      teamName: teamName ?? this.teamName,
      played: played ?? this.played,
      won: won ?? this.won,
      drawn: drawn ?? this.drawn,
      lost: lost ?? this.lost,
      goalsFor: goalsFor ?? this.goalsFor,
      goalsAgainst: goalsAgainst ?? this.goalsAgainst,
      goalDifference: goalDifference ?? this.goalDifference,
      points: points ?? this.points,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FootballStandingRow &&
          position == other.position &&
          teamName == other.teamName &&
          played == other.played &&
          won == other.won &&
          drawn == other.drawn &&
          lost == other.lost &&
          goalsFor == other.goalsFor &&
          goalsAgainst == other.goalsAgainst &&
          goalDifference == other.goalDifference &&
          points == other.points;

  @override
  int get hashCode => Object.hash(
    position,
    teamName,
    played,
    won,
    drawn,
    lost,
    goalsFor,
    goalsAgainst,
    goalDifference,
    points,
  );
}

/// Competition standings document stored at `footballStandings/{competitionId}`.
@immutable
class FootballStandingTable {
  FootballStandingTable({
    required this.competitionId,
    required this.competitionName,
    required this.season,
    required List<FootballStandingRow> rows,
    required DateTime updatedAt,
  }) : rows = List<FootballStandingRow>.unmodifiable(rows),
       updatedAt = updatedAt.toUtc();

  factory FootballStandingTable.fromMap(
    Map<String, dynamic> map, {
    String? fallbackCompetitionId,
  }) {
    final competitionId =
        (map['competitionId'] as String?) ?? fallbackCompetitionId;
    final competitionName = map['competitionName'] as String?;
    final season = map['season'] as String?;
    final rawRows = map['rows'];

    if (competitionId == null ||
        competitionId.isEmpty ||
        competitionName == null ||
        competitionName.isEmpty ||
        season == null ||
        season.isEmpty ||
        rawRows is! List<Object?>) {
      throw const FormatException(
        'FootballStandingTable is missing required fields.',
      );
    }

    final rows = rawRows
        .whereType<Map<Object?, Object?>>()
        .map(
          (entry) => FootballStandingRow.fromMap(
            entry.map((key, value) => MapEntry(key.toString(), value)),
          ),
        )
        .toList(growable: false);

    return FootballStandingTable(
      competitionId: competitionId,
      competitionName: competitionName,
      season: season,
      rows: rows,
      updatedAt:
          tryParseUtcDateTime(map['updatedAt']) ?? DateTime.now().toUtc(),
    );
  }

  final String competitionId;
  final String competitionName;
  final String season;
  final List<FootballStandingRow> rows;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'competitionId': competitionId,
    'competitionName': competitionName,
    'season': season,
    'rows': rows.map((row) => row.toMap()).toList(growable: false),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  FootballStandingTable copyWith({
    String? competitionId,
    String? competitionName,
    String? season,
    List<FootballStandingRow>? rows,
    DateTime? updatedAt,
  }) {
    return FootballStandingTable(
      competitionId: competitionId ?? this.competitionId,
      competitionName: competitionName ?? this.competitionName,
      season: season ?? this.season,
      rows: rows ?? this.rows,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FootballStandingTable &&
          competitionId == other.competitionId &&
          competitionName == other.competitionName &&
          season == other.season &&
          listEquals(rows, other.rows) &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    competitionId,
    competitionName,
    season,
    Object.hashAll(rows),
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
