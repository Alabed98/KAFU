import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/repositories/football_repository.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class MockFootballRepository extends Mock implements FootballRepository {}

class MockGroupRepository extends Mock implements GroupRepository {}

AppSessionState buildFootballTestSession({
  String uid = 'uid-self',
  String displayName = 'Alex',
  String groupId = 'grp-1',
}) {
  final now = DateTime.utc(2026, 12, 10, 12, 0);
  return AppSessionState.authenticated(
    uid: uid,
    profile: UserProfile(
      uid: uid,
      username: displayName.toLowerCase(),
      displayName: displayName,
      activeGroupId: groupId,
      createdAt: now,
      updatedAt: now,
    ),
    activeGroupId: groupId,
  );
}

List<GroupMember> buildFootballTestMembers() {
  final joined = DateTime.utc(2026, 1, 10, 12, 0);
  return <GroupMember>[
    GroupMember(
      uid: 'uid-self',
      role: GroupMemberRole.admin,
      displayName: 'Alex',
      username: 'alex',
      joinedAt: joined,
    ),
    GroupMember(
      uid: 'uid-mika',
      role: GroupMemberRole.member,
      displayName: 'Mika',
      username: 'mika',
      joinedAt: joined,
    ),
    GroupMember(
      uid: 'uid-lena',
      role: GroupMemberRole.member,
      displayName: 'Lena',
      username: 'lena',
      joinedAt: joined,
    ),
  ];
}

FootballMatch buildRealTestMatch({
  String id = 'bl_15_1',
  String competitionId = AppConstants.footballCompetitionBundesliga,
  String competitionName = 'Bundesliga',
  int matchday = 15,
  String homeTeam = 'FC Bayern München',
  String awayTeam = 'Borussia Dortmund',
  DateTime? kickoffAt,
  FootballMatchStatus status = FootballMatchStatus.scheduled,
  int? homeGoals90,
  int? awayGoals90,
}) {
  final now = DateTime.now().toUtc();
  return FootballMatch(
    id: id,
    competitionId: competitionId,
    competitionName: competitionName,
    season: '2026/27',
    matchday: matchday,
    homeTeam: homeTeam,
    awayTeam: awayTeam,
    kickoffAt: kickoffAt ?? now.add(const Duration(days: 2)),
    status: status,
    homeGoals90: homeGoals90,
    awayGoals90: awayGoals90,
    source: 'api',
    updatedAt: now,
  );
}

List<FootballStandingTable> buildRealTestStandings() {
  final now = DateTime.utc(2026, 12, 10, 12, 0);
  return <FootballStandingTable>[
    FootballStandingTable(
      competitionId: AppConstants.footballCompetitionBundesliga,
      competitionName: 'Bundesliga',
      season: '2026/27',
      updatedAt: now,
      rows: const <FootballStandingRow>[
        FootballStandingRow(
          position: 1,
          teamName: 'FC Bayern München',
          played: 15,
          won: 12,
          drawn: 2,
          lost: 1,
          goalsFor: 40,
          goalsAgainst: 13,
          goalDifference: 27,
          points: 38,
        ),
        FootballStandingRow(
          position: 2,
          teamName: 'Bayer 04 Leverkusen',
          played: 15,
          won: 10,
          drawn: 4,
          lost: 1,
          goalsFor: 33,
          goalsAgainst: 15,
          goalDifference: 18,
          points: 34,
        ),
      ],
    ),
    FootballStandingTable(
      competitionId: AppConstants.footballCompetitionChampionsLeague,
      competitionName: 'Champions League',
      season: '2026/27',
      updatedAt: now,
      rows: const <FootballStandingRow>[
        FootballStandingRow(
          position: 1,
          teamName: 'FC Barcelona',
          played: 6,
          won: 5,
          drawn: 1,
          lost: 0,
          goalsFor: 16,
          goalsAgainst: 5,
          goalDifference: 11,
          points: 16,
        ),
      ],
    ),
  ];
}

List<FootballLeaderboard> buildRealTestLeaderboards() {
  final now = DateTime.utc(2026, 12, 10, 12, 0);
  return <FootballLeaderboard>[
    FootballLeaderboard(
      scopeId: AppConstants.footballOverallLeaderboardId,
      groupId: 'grp-1',
      scopeType: LeaderboardScopeType.overall,
      updatedAt: now,
      entries: const <LeaderboardEntry>[
        LeaderboardEntry(
          rank: 1,
          uid: 'uid-self',
          displayName: 'Alex',
          points: 24,
          exactCount: 3,
          correctCount: 6,
          totalPredictions: 8,
        ),
        LeaderboardEntry(
          rank: 1,
          uid: 'uid-mika',
          displayName: 'Mika',
          points: 24,
          exactCount: 3,
          correctCount: 6,
          totalPredictions: 8,
        ),
        LeaderboardEntry(
          rank: 3,
          uid: 'uid-lena',
          displayName: 'Lena',
          points: 18,
          exactCount: 1,
          correctCount: 5,
          totalPredictions: 8,
        ),
      ],
    ),
    FootballLeaderboard(
      scopeId: buildMatchdayLeaderboardScopeId(
        competitionId: AppConstants.footballCompetitionBundesliga,
        matchday: 14,
      ),
      groupId: 'grp-1',
      scopeType: LeaderboardScopeType.matchday,
      competitionId: AppConstants.footballCompetitionBundesliga,
      matchday: 14,
      updatedAt: now,
      entries: const <LeaderboardEntry>[
        LeaderboardEntry(
          rank: 1,
          uid: 'uid-mika',
          displayName: 'Mika',
          points: 11,
          exactCount: 2,
          correctCount: 3,
          totalPredictions: 3,
        ),
        LeaderboardEntry(
          rank: 2,
          uid: 'uid-self',
          displayName: 'Alex',
          points: 8,
          exactCount: 1,
          correctCount: 2,
          totalPredictions: 3,
        ),
      ],
    ),
  ];
}

List<FootballChallenge> buildRealTestChallenges({bool reached100 = false}) {
  final now = DateTime.utc(2026, 12, 10, 12, 0);
  return <FootballChallenge>[
    FootballChallenge(
      id: AppConstants.footballChallengeBestMatchdayId,
      groupId: 'grp-1',
      type: FootballChallengeType.bestMatchday,
      leaderUid: 'uid-mika',
      leaderDisplayName: 'Mika',
      value: 14,
      meta: const <String, Object?>{
        'competitionId': AppConstants.footballCompetitionBundesliga,
        'matchday': 14,
      },
      updatedAt: now,
    ),
    FootballChallenge(
      id: AppConstants.footballChallengeFirstTo100Id,
      groupId: 'grp-1',
      type: FootballChallengeType.firstTo100,
      leaderUid: 'uid-self',
      leaderDisplayName: 'Alex',
      value: reached100 ? 102 : 42,
      achievedAt: reached100 ? now : null,
      meta: <String, Object?>{'target': 100, 'reached': reached100},
      updatedAt: now,
    ),
    FootballChallenge(
      id: AppConstants.footballChallengeMostExactId,
      groupId: 'grp-1',
      type: FootballChallengeType.mostExact,
      leaderUid: null,
      leaderDisplayName: null,
      value: 0,
      updatedAt: now,
    ),
  ];
}

FootballPrediction buildTestPrediction({
  required String matchId,
  required String uid,
  required DateTime kickoffAt,
  required int home,
  required int away,
  int? points,
  bool? isExact,
  bool? isCorrect,
}) {
  final created = kickoffAt.subtract(const Duration(hours: 2));
  return FootballPrediction(
    id: buildFootballPredictionId(matchId, uid),
    groupId: 'grp-1',
    matchId: matchId,
    uid: uid,
    competitionId: AppConstants.footballCompetitionBundesliga,
    matchday: 15,
    kickoffAt: kickoffAt,
    predictedHomeGoals: home,
    predictedAwayGoals: away,
    points: points,
    isExact: isExact,
    isCorrect: isCorrect,
    createdAt: created,
    updatedAt: created,
  );
}

void stubDefaultRealFootballRepository(
  MockFootballRepository repo, {
  List<FootballMatch> matches = const <FootballMatch>[],
  List<FootballStandingTable> standings = const <FootballStandingTable>[],
  List<FootballPrediction> ownPredictions = const <FootballPrediction>[],
  List<FootballLeaderboard> leaderboards = const <FootballLeaderboard>[],
  List<FootballChallenge> challenges = const <FootballChallenge>[],
}) {
  when(() => repo.watchMatches(competitionId: any(named: 'competitionId')))
      .thenAnswer((_) => Stream<List<FootballMatch>>.value(matches));
  when(() => repo.watchStandings())
      .thenAnswer((_) => Stream<List<FootballStandingTable>>.value(standings));
  when(
    () => repo.watchOwnPredictions(
      groupId: any(named: 'groupId'),
      uid: any(named: 'uid'),
    ),
  ).thenAnswer((_) => Stream<List<FootballPrediction>>.value(ownPredictions));
  when(() => repo.watchLeaderboards(any()))
      .thenAnswer((_) => Stream<List<FootballLeaderboard>>.value(leaderboards));
  when(() => repo.watchChallenges(any()))
      .thenAnswer((_) => Stream<List<FootballChallenge>>.value(challenges));
}

Widget wrapFootballScreen({
  required Widget child,
  required AppSessionState session,
  required MockFootballRepository footballRepository,
  MockGroupRepository? groupRepository,
}) {
  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(session),
      footballRepositoryProvider.overrideWithValue(footballRepository),
      if (groupRepository != null)
        groupRepositoryProvider.overrideWithValue(groupRepository),
    ],
    child: MaterialApp(
      theme: KafuTheme.dark(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

Widget wrapFootballRouter({
  required GoRouter router,
  required AppSessionState session,
  required MockFootballRepository footballRepository,
  MockGroupRepository? groupRepository,
}) {
  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(session),
      footballRepositoryProvider.overrideWithValue(footballRepository),
      if (groupRepository != null)
        groupRepositoryProvider.overrideWithValue(groupRepository),
    ],
    child: MaterialApp.router(
      theme: KafuTheme.dark(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}
