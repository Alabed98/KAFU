import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';

/// Isolated local-only participant metadata for Football Demo Mode (`FB-3`).
@immutable
class FootballDemoParticipant {
  const FootballDemoParticipant({required this.uid, required this.displayName});

  final String uid;
  final String displayName;
}

/// Complete, self-contained, in-memory state for Football Demo Mode (`FB-3`).
///
/// Strictly separated from Firestore `footballPredictions`, `leaderboards`, and
/// `challenges` so demo tips and demo rankings NEVER leak into real group data.
@immutable
class FootballDemoState {
  FootballDemoState({
    required List<FootballMatch> matches,
    required List<FootballStandingTable> standings,
    required List<FootballPrediction> predictions,
    required Map<String, String> participantNames,
    required this.overallLeaderboard,
    required Map<String, FootballLeaderboard> matchdayLeaderboards,
    required List<FootballChallenge> challenges,
  }) : matches = List<FootballMatch>.unmodifiable(matches),
       standings = List<FootballStandingTable>.unmodifiable(standings),
       predictions = List<FootballPrediction>.unmodifiable(predictions),
       participantNames = Map<String, String>.unmodifiable(participantNames),
       matchdayLeaderboards = Map<String, FootballLeaderboard>.unmodifiable(
         matchdayLeaderboards,
       ),
       challenges = List<FootballChallenge>.unmodifiable(challenges);

  factory FootballDemoState.initial({DateTime? referenceNowUtc}) {
    final nowUtc = (referenceNowUtc ?? DateTime.now().toUtc()).toUtc();
    final matches = FootballDemoData.buildMatches(referenceNowUtc: nowUtc);
    final standings = FootballDemoData.buildStandings(referenceNowUtc: nowUtc);
    final participants = <String, String>{
      for (final p in FootballDemoData.sampleParticipants) p.uid: p.displayName,
    };
    final seededPredictions = FootballDemoData.buildInitialPredictions(
      matches: matches,
      referenceNowUtc: nowUtc,
    );
    return FootballDemoState._recompute(
      matches: matches,
      standings: standings,
      predictions: seededPredictions,
      participantNames: participants,
      updatedAtUtc: nowUtc,
    );
  }

  factory FootballDemoState._recompute({
    required List<FootballMatch> matches,
    required List<FootballStandingTable> standings,
    required List<FootballPrediction> predictions,
    required Map<String, String> participantNames,
    required DateTime updatedAtUtc,
  }) {
    final matchesById = <String, FootballMatch>{
      for (final match in matches) match.id: match,
    };

    final scoredPredictions = predictions
        .map((prediction) {
          final match = matchesById[prediction.matchId];
          if (match == null ||
              match.status != FootballMatchStatus.finished ||
              !match.hasScore) {
            return prediction.copyWith(
              clearPoints: true,
              clearIsExact: true,
              clearIsCorrect: true,
              clearScoredAt: true,
            );
          }
          final outcome = scoreFootballPrediction(
            prediction.predictedHomeGoals,
            prediction.predictedAwayGoals,
            match.homeGoals90!,
            match.awayGoals90!,
          );
          return prediction.copyWith(
            points: outcome.points,
            isExact: outcome.isExact,
            isCorrect: outcome.isCorrect,
            scoredAt: updatedAtUtc,
          );
        })
        .toList(growable: false);

    final overallEntries = _aggregateEntries(
      predictions: scoredPredictions,
      participantNames: participantNames,
    );
    final overallLeaderboard = FootballLeaderboard(
      scopeId: AppConstants.footballOverallLeaderboardId,
      groupId: FootballDemoData.demoGroupId,
      scopeType: LeaderboardScopeType.overall,
      entries: overallEntries,
      updatedAt: updatedAtUtc,
    );

    final predictionsByScope = <String, List<FootballPrediction>>{};
    final scopeMeta = <String, ({String competitionId, int matchday})>{};
    for (final match in matches) {
      final scopeId = buildMatchdayLeaderboardScopeId(
        competitionId: match.competitionId,
        matchday: match.matchday,
      );
      predictionsByScope.putIfAbsent(scopeId, () => <FootballPrediction>[]);
      scopeMeta[scopeId] = (
        competitionId: match.competitionId,
        matchday: match.matchday,
      );
    }
    for (final prediction in scoredPredictions) {
      final scopeId = buildMatchdayLeaderboardScopeId(
        competitionId: prediction.competitionId,
        matchday: prediction.matchday,
      );
      predictionsByScope
          .putIfAbsent(scopeId, () => <FootballPrediction>[])
          .add(prediction);
      scopeMeta.putIfAbsent(
        scopeId,
        () => (
          competitionId: prediction.competitionId,
          matchday: prediction.matchday,
        ),
      );
    }

    final matchdayLeaderboards = <String, FootballLeaderboard>{};
    for (final entry in predictionsByScope.entries) {
      final meta = scopeMeta[entry.key]!;
      matchdayLeaderboards[entry.key] = FootballLeaderboard(
        scopeId: entry.key,
        groupId: FootballDemoData.demoGroupId,
        scopeType: LeaderboardScopeType.matchday,
        competitionId: meta.competitionId,
        matchday: meta.matchday,
        entries: _aggregateEntries(
          predictions: entry.value,
          participantNames: participantNames,
        ),
        updatedAt: updatedAtUtc,
      );
    }

    final challenges = _computeChallenges(
      scoredPredictions: scoredPredictions,
      overallEntries: overallEntries,
      matchdayLeaderboards: matchdayLeaderboards,
      participantNames: participantNames,
      updatedAtUtc: updatedAtUtc,
    );

    return FootballDemoState(
      matches: matches,
      standings: standings,
      predictions: scoredPredictions,
      participantNames: participantNames,
      overallLeaderboard: overallLeaderboard,
      matchdayLeaderboards: matchdayLeaderboards,
      challenges: challenges,
    );
  }

  final List<FootballMatch> matches;
  final List<FootballStandingTable> standings;
  final List<FootballPrediction> predictions;
  final Map<String, String> participantNames;
  final FootballLeaderboard overallLeaderboard;
  final Map<String, FootballLeaderboard> matchdayLeaderboards;
  final List<FootballChallenge> challenges;

  /// Returns all predictions visible to [viewerUid] for [match] at [nowUtc]
  /// (enforcing `FB-5` hidden foreign predictions before kickoff even in demo).
  List<FootballPrediction> visiblePredictionsForMatch(
    FootballMatch match, {
    String? viewerUid,
    DateTime? nowUtc,
  }) {
    final clock = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    return predictions
        .where(
          (p) =>
              p.matchId == match.id &&
              p.isVisibleTo(viewerUid: viewerUid, nowUtc: clock),
        )
        .toList(growable: false);
  }

  /// Returns [uid]'s own demo prediction for [matchId], if any.
  FootballPrediction? predictionForUserAndMatch({
    required String uid,
    required String matchId,
  }) {
    for (final prediction in predictions) {
      if (prediction.uid == uid && prediction.matchId == matchId) {
        return prediction;
      }
    }
    return null;
  }

  /// Records or updates a local-only demo prediction before kickoff.
  FootballDemoState withPrediction({
    required String matchId,
    required String uid,
    required String displayName,
    required int predictedHomeGoals,
    required int predictedAwayGoals,
    DateTime? nowUtc,
  }) {
    final clock = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    final match = matches.firstWhere(
      (m) => m.id == matchId,
      orElse: () => throw StateError('Demo match "$matchId" not found.'),
    );
    if (!match.canPredictAt(clock)) {
      throw StateError('Kickoff already passed for demo match "$matchId".');
    }

    final predictionId = buildFootballPredictionId(matchId, uid);
    final updatedList = <FootballPrediction>[];
    var replaced = false;

    for (final existing in predictions) {
      if (existing.id == predictionId) {
        updatedList.add(
          existing.copyWith(
            predictedHomeGoals: predictedHomeGoals,
            predictedAwayGoals: predictedAwayGoals,
            updatedAt: clock,
          ),
        );
        replaced = true;
      } else {
        updatedList.add(existing);
      }
    }

    if (!replaced) {
      updatedList.add(
        FootballPrediction(
          id: predictionId,
          groupId: FootballDemoData.demoGroupId,
          matchId: match.id,
          uid: uid,
          competitionId: match.competitionId,
          matchday: match.matchday,
          kickoffAt: match.kickoffAt,
          predictedHomeGoals: predictedHomeGoals,
          predictedAwayGoals: predictedAwayGoals,
          createdAt: clock,
          updatedAt: clock,
        ),
      );
    }

    final updatedParticipants = <String, String>{
      ...participantNames,
      uid: displayName.trim().isEmpty ? uid : displayName.trim(),
    };

    return FootballDemoState._recompute(
      matches: matches,
      standings: standings,
      predictions: updatedList,
      participantNames: updatedParticipants,
      updatedAtUtc: clock,
    );
  }

  static List<LeaderboardEntry> _aggregateEntries({
    required List<FootballPrediction> predictions,
    required Map<String, String> participantNames,
  }) {
    final statsByUid =
        <String, ({int pts, int exact, int correct, int total})>{};
    for (final uid in participantNames.keys) {
      statsByUid[uid] = (pts: 0, exact: 0, correct: 0, total: 0);
    }

    for (final p in predictions) {
      if (!p.isScored) {
        continue;
      }
      final prev =
          statsByUid[p.uid] ?? (pts: 0, exact: 0, correct: 0, total: 0);
      statsByUid[p.uid] = (
        pts: prev.pts + (p.points ?? 0),
        exact: prev.exact + (p.isExact == true ? 1 : 0),
        correct: prev.correct + (p.isCorrect == true ? 1 : 0),
        total: prev.total + 1,
      );
    }

    final unsorted = statsByUid.entries
        .map(
          (entry) => LeaderboardEntry(
            rank: 0,
            uid: entry.key,
            displayName: participantNames[entry.key] ?? entry.key,
            points: entry.value.pts,
            exactCount: entry.value.exact,
            correctCount: entry.value.correct,
            totalPredictions: entry.value.total,
          ),
        )
        .toList(growable: false);

    return rankLeaderboardEntries(unsorted);
  }

  static List<FootballChallenge> _computeChallenges({
    required List<FootballPrediction> scoredPredictions,
    required List<LeaderboardEntry> overallEntries,
    required Map<String, FootballLeaderboard> matchdayLeaderboards,
    required Map<String, String> participantNames,
    required DateTime updatedAtUtc,
  }) {
    // 1. Best matchday
    LeaderboardEntry? bestMdLeader;
    String? bestMdCompetition;
    int? bestMdNumber;
    for (final board in matchdayLeaderboards.values) {
      if (board.entries.isEmpty) {
        continue;
      }
      final top = board.entries.first;
      if (top.points > (bestMdLeader?.points ?? 0)) {
        bestMdLeader = top;
        bestMdCompetition = board.competitionId;
        bestMdNumber = board.matchday;
      }
    }

    // 2. First to 100 cumulative points (or current progress leader)
    final chronological = scoredPredictions.where((p) => p.isScored).toList()
      ..sort((a, b) => a.kickoffAt.compareTo(b.kickoffAt));
    final cumulativeByUid = <String, int>{};
    String? firstTo100Uid;
    DateTime? firstTo100At;
    for (final p in chronological) {
      final nextTotal = (cumulativeByUid[p.uid] ?? 0) + (p.points ?? 0);
      cumulativeByUid[p.uid] = nextTotal;
      if (firstTo100Uid == null &&
          nextTotal >= AppConstants.footballFirstTo100Target) {
        firstTo100Uid = p.uid;
        firstTo100At = p.kickoffAt;
      }
    }
    final topProgress = overallEntries.isEmpty ? null : overallEntries.first;

    // 3. Most exact results
    LeaderboardEntry? mostExactLeader;
    for (final entry in overallEntries) {
      if (entry.exactCount > (mostExactLeader?.exactCount ?? 0)) {
        mostExactLeader = entry;
      }
    }

    return <FootballChallenge>[
      FootballChallenge(
        id: AppConstants.footballChallengeBestMatchdayId,
        groupId: FootballDemoData.demoGroupId,
        type: FootballChallengeType.bestMatchday,
        leaderUid: bestMdLeader?.uid,
        leaderDisplayName: bestMdLeader?.displayName,
        value: bestMdLeader?.points ?? 0,
        meta: <String, Object?>{
          'competitionId': ?bestMdCompetition,
          'matchday': ?bestMdNumber,
          'demo': true,
        },
        updatedAt: updatedAtUtc,
      ),
      FootballChallenge(
        id: AppConstants.footballChallengeFirstTo100Id,
        groupId: FootballDemoData.demoGroupId,
        type: FootballChallengeType.firstTo100,
        leaderUid: firstTo100Uid ?? topProgress?.uid,
        leaderDisplayName: firstTo100Uid != null
            ? participantNames[firstTo100Uid]
            : topProgress?.displayName,
        value: firstTo100Uid != null
            ? AppConstants.footballFirstTo100Target
            : (topProgress?.points ?? 0),
        achievedAt: firstTo100At,
        meta: <String, Object?>{
          'target': AppConstants.footballFirstTo100Target,
          'reached': firstTo100Uid != null,
          'demo': true,
        },
        updatedAt: updatedAtUtc,
      ),
      FootballChallenge(
        id: AppConstants.footballChallengeMostExactId,
        groupId: FootballDemoData.demoGroupId,
        type: FootballChallengeType.mostExact,
        leaderUid: mostExactLeader?.uid,
        leaderDisplayName: mostExactLeader?.displayName,
        value: mostExactLeader?.exactCount ?? 0,
        meta: const <String, Object?>{'demo': true},
        updatedAt: updatedAtUtc,
      ),
    ];
  }
}

/// Static builder for clearly marked Football Demo Mode fixtures, standings,
/// and sample demo predictions (`FB-3`).
abstract final class FootballDemoData {
  static const String demoGroupId = 'demo_group_local';
  static const String demoSeason = '2026/27 (Demo)';

  static const List<FootballDemoParticipant> sampleParticipants =
      <FootballDemoParticipant>[
        FootballDemoParticipant(uid: 'demo_alex', displayName: 'Alex (Demo)'),
        FootballDemoParticipant(uid: 'demo_mika', displayName: 'Mika (Demo)'),
        FootballDemoParticipant(uid: 'demo_lena', displayName: 'Lena (Demo)'),
      ];

  /// Builds deterministic Bundesliga & Champions League demo fixtures with both
  /// finished past matches and upcoming open matches relative to [referenceNowUtc].
  static List<FootballMatch> buildMatches({DateTime? referenceNowUtc}) {
    final now = (referenceNowUtc ?? DateTime.now().toUtc()).toUtc();
    final pastBase = DateTime.utc(
      now.year,
      now.month,
      now.day,
      14,
      30,
    ).subtract(const Duration(days: 2));
    final futureBase = DateTime.utc(
      now.year,
      now.month,
      now.day,
      14,
      30,
    ).add(const Duration(days: 2));

    return List<FootballMatch>.unmodifiable(<FootballMatch>[
      // Bundesliga — finished demo matchday 14
      FootballMatch(
        id: 'demo_bl_14_1',
        competitionId: AppConstants.footballCompetitionBundesliga,
        competitionName: 'Bundesliga',
        season: demoSeason,
        matchday: 14,
        homeTeam: 'FC Bayern München',
        awayTeam: 'Borussia Dortmund',
        kickoffAt: pastBase,
        status: FootballMatchStatus.finished,
        homeGoals90: 2,
        awayGoals90: 1,
        source: 'demo',
        updatedAt: now,
      ),
      FootballMatch(
        id: 'demo_bl_14_2',
        competitionId: AppConstants.footballCompetitionBundesliga,
        competitionName: 'Bundesliga',
        season: demoSeason,
        matchday: 14,
        homeTeam: 'Bayer 04 Leverkusen',
        awayTeam: 'RB Leipzig',
        kickoffAt: pastBase.add(const Duration(hours: 3)),
        status: FootballMatchStatus.finished,
        homeGoals90: 2,
        awayGoals90: 2,
        source: 'demo',
        updatedAt: now,
      ),
      // Bundesliga — upcoming demo matchday 15
      FootballMatch(
        id: 'demo_bl_15_1',
        competitionId: AppConstants.footballCompetitionBundesliga,
        competitionName: 'Bundesliga',
        season: demoSeason,
        matchday: 15,
        homeTeam: 'Eintracht Frankfurt',
        awayTeam: 'VfB Stuttgart',
        kickoffAt: futureBase,
        status: FootballMatchStatus.scheduled,
        source: 'demo',
        updatedAt: now,
      ),
      FootballMatch(
        id: 'demo_bl_15_2',
        competitionId: AppConstants.footballCompetitionBundesliga,
        competitionName: 'Bundesliga',
        season: demoSeason,
        matchday: 15,
        homeTeam: 'Borussia Dortmund',
        awayTeam: 'SC Freiburg',
        kickoffAt: futureBase.add(const Duration(hours: 3)),
        status: FootballMatchStatus.scheduled,
        source: 'demo',
        updatedAt: now,
      ),
      // Champions League — finished demo matchday 5
      FootballMatch(
        id: 'demo_cl_5_1',
        competitionId: AppConstants.footballCompetitionChampionsLeague,
        competitionName: 'Champions League',
        season: demoSeason,
        matchday: 5,
        homeTeam: 'Real Madrid',
        awayTeam: 'FC Bayern München',
        kickoffAt: pastBase.subtract(const Duration(days: 1)),
        status: FootballMatchStatus.finished,
        homeGoals90: 1,
        awayGoals90: 1,
        source: 'demo',
        updatedAt: now,
      ),
      // Champions League — upcoming demo matchday 6
      FootballMatch(
        id: 'demo_cl_6_1',
        competitionId: AppConstants.footballCompetitionChampionsLeague,
        competitionName: 'Champions League',
        season: demoSeason,
        matchday: 6,
        homeTeam: 'Arsenal FC',
        awayTeam: 'Bayer 04 Leverkusen',
        kickoffAt: futureBase.add(const Duration(days: 2, hours: 5)),
        status: FootballMatchStatus.scheduled,
        source: 'demo',
        updatedAt: now,
      ),
      FootballMatch(
        id: 'demo_cl_6_2',
        competitionId: AppConstants.footballCompetitionChampionsLeague,
        competitionName: 'Champions League',
        season: demoSeason,
        matchday: 6,
        homeTeam: 'FC Barcelona',
        awayTeam: 'Borussia Dortmund',
        kickoffAt: futureBase.add(const Duration(days: 3, hours: 5)),
        status: FootballMatchStatus.scheduled,
        source: 'demo',
        updatedAt: now,
      ),
    ]);
  }

  /// Builds sample standings tables for Bundesliga and Champions League (Demo).
  static List<FootballStandingTable> buildStandings({
    DateTime? referenceNowUtc,
  }) {
    final now = (referenceNowUtc ?? DateTime.now().toUtc()).toUtc();
    return List<FootballStandingTable>.unmodifiable(<FootballStandingTable>[
      FootballStandingTable(
        competitionId: AppConstants.footballCompetitionBundesliga,
        competitionName: 'Bundesliga',
        season: demoSeason,
        updatedAt: now,
        rows: const <FootballStandingRow>[
          FootballStandingRow(
            position: 1,
            teamName: 'FC Bayern München',
            played: 14,
            won: 11,
            drawn: 2,
            lost: 1,
            goalsFor: 38,
            goalsAgainst: 12,
            goalDifference: 26,
            points: 35,
          ),
          FootballStandingRow(
            position: 2,
            teamName: 'Bayer 04 Leverkusen',
            played: 14,
            won: 9,
            drawn: 4,
            lost: 1,
            goalsFor: 31,
            goalsAgainst: 15,
            goalDifference: 16,
            points: 31,
          ),
          FootballStandingRow(
            position: 3,
            teamName: 'Eintracht Frankfurt',
            played: 14,
            won: 8,
            drawn: 3,
            lost: 3,
            goalsFor: 29,
            goalsAgainst: 19,
            goalDifference: 10,
            points: 27,
          ),
          FootballStandingRow(
            position: 4,
            teamName: 'Borussia Dortmund',
            played: 14,
            won: 8,
            drawn: 2,
            lost: 4,
            goalsFor: 27,
            goalsAgainst: 20,
            goalDifference: 7,
            points: 26,
          ),
          FootballStandingRow(
            position: 5,
            teamName: 'RB Leipzig',
            played: 14,
            won: 7,
            drawn: 4,
            lost: 3,
            goalsFor: 24,
            goalsAgainst: 16,
            goalDifference: 8,
            points: 25,
          ),
          FootballStandingRow(
            position: 6,
            teamName: 'VfB Stuttgart',
            played: 14,
            won: 7,
            drawn: 3,
            lost: 4,
            goalsFor: 26,
            goalsAgainst: 21,
            goalDifference: 5,
            points: 24,
          ),
        ],
      ),
      FootballStandingTable(
        competitionId: AppConstants.footballCompetitionChampionsLeague,
        competitionName: 'Champions League',
        season: demoSeason,
        updatedAt: now,
        rows: const <FootballStandingRow>[
          FootballStandingRow(
            position: 1,
            teamName: 'FC Barcelona',
            played: 5,
            won: 4,
            drawn: 1,
            lost: 0,
            goalsFor: 14,
            goalsAgainst: 5,
            goalDifference: 9,
            points: 13,
          ),
          FootballStandingRow(
            position: 2,
            teamName: 'Arsenal FC',
            played: 5,
            won: 4,
            drawn: 0,
            lost: 1,
            goalsFor: 11,
            goalsAgainst: 4,
            goalDifference: 7,
            points: 12,
          ),
          FootballStandingRow(
            position: 3,
            teamName: 'FC Bayern München',
            played: 5,
            won: 3,
            drawn: 1,
            lost: 1,
            goalsFor: 12,
            goalsAgainst: 6,
            goalDifference: 6,
            points: 10,
          ),
          FootballStandingRow(
            position: 4,
            teamName: 'Real Madrid',
            played: 5,
            won: 3,
            drawn: 1,
            lost: 1,
            goalsFor: 10,
            goalsAgainst: 6,
            goalDifference: 4,
            points: 10,
          ),
        ],
      ),
    ]);
  }

  /// Builds pre-seeded local-only demo predictions for finished demo matches
  /// so Demo Mode leaderboards & challenges are demonstrably populated.
  static List<FootballPrediction> buildInitialPredictions({
    required List<FootballMatch> matches,
    DateTime? referenceNowUtc,
  }) {
    final now = (referenceNowUtc ?? DateTime.now().toUtc()).toUtc();
    final byId = <String, FootballMatch>{for (final m in matches) m.id: m};
    final seeded = <FootballPrediction>[];

    void addSeed(String matchId, String uid, int home, int away) {
      final match = byId[matchId];
      if (match == null) {
        return;
      }
      final createdAt = match.kickoffAt.subtract(const Duration(hours: 6));
      seeded.add(
        FootballPrediction(
          id: buildFootballPredictionId(matchId, uid),
          groupId: demoGroupId,
          matchId: matchId,
          uid: uid,
          competitionId: match.competitionId,
          matchday: match.matchday,
          kickoffAt: match.kickoffAt,
          predictedHomeGoals: home,
          predictedAwayGoals: away,
          createdAt: createdAt,
          updatedAt: createdAt.isBefore(now) ? createdAt : now,
        ),
      );
    }

    // Finished BL 14: Bayern 2:1 BVB, Leverkusen 2:2 Leipzig
    addSeed('demo_bl_14_1', 'demo_alex', 2, 1); // 5 pts exact
    addSeed('demo_bl_14_1', 'demo_mika', 3, 2); // 3 pts goal diff
    addSeed('demo_bl_14_1', 'demo_lena', 3, 0); // 1 pt tendency

    addSeed('demo_bl_14_2', 'demo_alex', 1, 1); // 3 pts draw diff
    addSeed('demo_bl_14_2', 'demo_mika', 2, 2); // 5 pts exact
    addSeed('demo_bl_14_2', 'demo_lena', 2, 1); // 0 pts wrong

    // Finished CL 5: Real 1:1 Bayern
    addSeed('demo_cl_5_1', 'demo_alex', 1, 1); // 5 pts exact
    addSeed('demo_cl_5_1', 'demo_mika', 0, 0); // 3 pts draw diff
    addSeed('demo_cl_5_1', 'demo_lena', 2, 0); // 0 pts wrong

    // Upcoming BL 15 (hidden before kickoff per FB-5!)
    addSeed('demo_bl_15_1', 'demo_alex', 2, 1);
    addSeed('demo_bl_15_1', 'demo_mika', 1, 1);

    return List<FootballPrediction>.unmodifiable(seeded);
  }
}
