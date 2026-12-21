import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/football/screens/football_screen.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/services/football_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'football_test_helpers.dart';

void main() {
  late MockFootballRepository footballRepo;

  setUp(() {
    footballRepo = MockFootballRepository();
  });

  group('FootballScreen states & Demo Mode (FB-1..FB-3)', () {
    testWidgets('renders loading state while real matches stream is pending', (
      tester,
    ) async {
      final controller = StreamController<List<FootballMatch>>();
      addTearDown(controller.close);
      stubDefaultRealFootballRepository(footballRepo);
      when(
        () => footballRepo.watchMatches(
          competitionId: any(named: 'competitionId'),
        ),
      ).thenAnswer((_) => controller.stream);

      await tester.pumpWidget(
        wrapFootballScreen(
          child: const FootballScreen(),
          session: buildFootballTestSession(),
          footballRepository: footballRepo,
        ),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const Key('football-demo-banner')), findsNothing);
    });

    testWidgets('renders error state and retries on tap', (tester) async {
      stubDefaultRealFootballRepository(footballRepo);
      var shouldFail = true;
      var callCount = 0;
      when(
        () => footballRepo.watchMatches(
          competitionId: any(named: 'competitionId'),
        ),
      ).thenAnswer((_) {
        callCount += 1;
        if (shouldFail) {
          return Stream<List<FootballMatch>>.error(const NetworkFailure());
        }
        return Stream<List<FootballMatch>>.value(<FootballMatch>[
          buildRealTestMatch(),
        ]);
      });

      await tester.pumpWidget(
        wrapFootballScreen(
          child: const FootballScreen(),
          session: buildFootballTestSession(),
          footballRepository: footballRepo,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('async-error')), findsOneWidget);
      shouldFail = false;
      final callsBeforeRetry = callCount;
      await tester.tap(find.text('Erneut versuchen'));
      await tester.pumpAndSettle();

      expect(callCount, greaterThan(callsBeforeRetry));
      expect(find.text('FC Bayern München'), findsOneWidget);
    });

    testWidgets(
      'auto-activates clearly labeled Demo Mode when no live API matches exist and filters competitions',
      (tester) async {
        stubDefaultRealFootballRepository(footballRepo);
        when(() => footballRepo.syncFootballData()).thenAnswer(
          (_) async => const FootballSyncResult(
            demoMode: true,
            syncedMatches: 0,
            message: 'api_not_configured',
          ),
        );

        FootballMatch? tappedMatch;
        await tester.pumpWidget(
          wrapFootballScreen(
            child: FootballScreen(onMatchTap: (m) => tappedMatch = m),
            session: buildFootballTestSession(),
            footballRepository: footballRepo,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('football-demo-banner')), findsOneWidget);
        expect(find.text('DEMO-MODUS'), findsWidgets);
        expect(find.text('Eintracht Frankfurt'), findsOneWidget);

        // Filter to Champions League
        await tester.tap(
          find.byKey(const Key('football-filter-champions_league')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Arsenal FC'), findsOneWidget);
        expect(find.text('Eintracht Frankfurt'), findsNothing);

        // Tap a demo match card -> triggers onMatchTap
        await tester.tap(
          find.byKey(const Key('football-match-card-demo_cl_6_1')),
        );
        await tester.pump();
        expect(tappedMatch?.id, 'demo_cl_6_1');

        // Trigger sync in demo mode -> shows honest demo notice snackbar
        await tester.tap(find.byKey(const Key('football-demo-sync-button')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Keine Fußball-API konfiguriert – Demo-Modus bleibt aktiv.',
          ),
          findsOneWidget,
        );

        // Switch to Standings, Leaderboard & Challenges in Demo Mode
        await tester.tap(find.byKey(const Key('football-tab-standings')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('football-demo-banner')), findsOneWidget);
        expect(find.text('FC Bayern München'), findsOneWidget);

        await tester.tap(find.byKey(const Key('football-tab-leaderboard')));
        await tester.pumpAndSettle();
        expect(find.text('Alex (Demo)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('football-tab-challenges')));
        await tester.pumpAndSettle();
        expect(find.text('Bester Spieltag'), findsOneWidget);
        expect(find.text('Zuerst 100 Punkte'), findsOneWidget);
        expect(find.text('Meiste exakte Tipps'), findsOneWidget);
      },
    );
  });

  group(
    'FootballScreen Real Mode: Matches, Standings, Leaderboards & Challenges',
    () {
      testWidgets(
        'displays real matches without Demo Banner, supports extra competitions, and syncs live data',
        (tester) async {
          final now = DateTime.now().toUtc();
          final finishedKickoff = now.subtract(const Duration(days: 1));
          final realMatches = <FootballMatch>[
            buildRealTestMatch(
              id: 'bl_14_1',
              matchday: 14,
              homeTeam: 'FC Bayern München',
              awayTeam: 'Borussia Dortmund',
              kickoffAt: finishedKickoff,
              status: FootballMatchStatus.finished,
              homeGoals90: 2,
              awayGoals90: 1,
            ),
            buildRealTestMatch(
              id: 'dfb_3_1',
              competitionId: 'dfb_pokal',
              competitionName: 'DFB-Pokal',
              matchday: 3,
              homeTeam: 'VfB Stuttgart',
              awayTeam: 'SC Freiburg',
              kickoffAt: now.add(const Duration(days: 3)),
              status: FootballMatchStatus.scheduled,
            ),
          ];
          final ownPreds = <FootballPrediction>[
            buildTestPrediction(
              matchId: 'bl_14_1',
              uid: 'uid-self',
              kickoffAt: finishedKickoff,
              home: 2,
              away: 1,
              points: 5,
              isExact: true,
              isCorrect: true,
            ),
          ];

          stubDefaultRealFootballRepository(
            footballRepo,
            matches: realMatches,
            ownPredictions: ownPreds,
          );
          when(() => footballRepo.syncFootballData()).thenAnswer(
            (_) async => const FootballSyncResult(
              demoMode: false,
              syncedMatches: 18,
              syncedStandings: 2,
              message: 'synced',
            ),
          );

          await tester.pumpWidget(
            wrapFootballScreen(
              child: const FootballScreen(),
              session: buildFootballTestSession(),
              footballRepository: footballRepo,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('football-demo-banner')), findsNothing);
          expect(find.text('FC Bayern München'), findsOneWidget);
          expect(find.text('Dein Tipp: 2:1'), findsOneWidget);
          expect(find.text('Exakt · +5 Pkt.'), findsOneWidget);
          expect(
            find.byKey(const Key('football-filter-dfb_pokal')),
            findsOneWidget,
          );

          await tester.tap(find.byKey(const Key('football-filter-dfb_pokal')));
          await tester.pumpAndSettle();
          expect(find.text('VfB Stuttgart'), findsOneWidget);
          expect(find.text('FC Bayern München'), findsNothing);

          await tester.tap(find.byKey(const Key('football-sync-chip')));
          await tester.pumpAndSettle();
          expect(find.text('18 Spiele aktualisiert.'), findsOneWidget);
        },
      );

      testWidgets(
        'keeps Real Mode leaderboards & challenges strictly separated from Demo data when empty',
        (tester) async {
          stubDefaultRealFootballRepository(
            footballRepo,
            matches: <FootballMatch>[buildRealTestMatch()],
            standings: const <FootballStandingTable>[],
            leaderboards: const <FootballLeaderboard>[],
            challenges: const <FootballChallenge>[],
          );

          await tester.pumpWidget(
            wrapFootballScreen(
              child: const FootballScreen(),
              session: buildFootballTestSession(),
              footballRepository: footballRepo,
            ),
          );
          await tester.pumpAndSettle();

          // Standings empty state (NOT demo standings)
          await tester.tap(find.byKey(const Key('football-tab-standings')));
          await tester.pumpAndSettle();
          expect(find.text('Keine Tabelle verfügbar'), findsOneWidget);
          expect(find.text('DEMO-MODUS'), findsNothing);

          // Leaderboard empty state (NOT demo leaderboard!)
          await tester.tap(find.byKey(const Key('football-tab-leaderboard')));
          await tester.pumpAndSettle();
          expect(find.text('Noch keine Rangliste'), findsOneWidget);
          expect(find.text('Alex (Demo)'), findsNothing);

          // Challenges empty state (NOT demo challenges!)
          await tester.tap(find.byKey(const Key('football-tab-challenges')));
          await tester.pumpAndSettle();
          expect(find.text('Noch keine Challenge-Daten'), findsOneWidget);
          expect(find.text('Alex (Demo)'), findsNothing);
        },
      );

      testWidgets(
        'renders real Standings, Overall & Matchday Leaderboards (with ties), and Challenges (FB-1, FB-6, FB-7)',
        (tester) async {
          stubDefaultRealFootballRepository(
            footballRepo,
            matches: <FootballMatch>[buildRealTestMatch()],
            standings: buildRealTestStandings(),
            leaderboards: buildRealTestLeaderboards(),
            challenges: buildRealTestChallenges(reached100: false),
          );

          await tester.pumpWidget(
            wrapFootballScreen(
              child: const FootballScreen(),
              session: buildFootballTestSession(),
              footballRepository: footballRepo,
            ),
          );
          await tester.pumpAndSettle();

          // Standings tab: Bundesliga & switch to Champions League
          await tester.tap(find.byKey(const Key('football-tab-standings')));
          await tester.pumpAndSettle();
          expect(find.text('FC Bayern München'), findsOneWidget);
          expect(find.text('+27'), findsOneWidget);
          expect(find.text('38'), findsOneWidget);

          await tester.tap(
            find.byKey(const Key('football-standings-filter-champions_league')),
          );
          await tester.pumpAndSettle();
          expect(find.text('FC Barcelona'), findsOneWidget);

          // Leaderboard tab: Overall shows shared ranks (#1, #1, #3) and self label
          await tester.tap(find.byKey(const Key('football-tab-leaderboard')));
          await tester.pumpAndSettle();
          expect(find.text('Alex (Du)'), findsOneWidget);
          expect(find.text('Mika'), findsOneWidget);
          expect(find.text('Lena'), findsOneWidget);
          expect(find.text('Platz 1'), findsNWidgets(2));
          expect(find.text('Platz 3'), findsOneWidget);
          expect(find.text('3 exakt · 6 richtig'), findsNWidgets(2));

          // Switch to Matchday leaderboard
          await tester.tap(find.text('Spieltag'));
          await tester.pumpAndSettle();
          expect(find.text('11 Pkt.'), findsOneWidget);
          expect(find.text('8 Pkt.'), findsOneWidget);

          // Challenges tab: Bester Spieltag, Zuerst 100 Punkte (progress), Meiste exakte (no leader)
          await tester.tap(find.byKey(const Key('football-tab-challenges')));
          await tester.pumpAndSettle();
          expect(find.text('Bester Spieltag'), findsOneWidget);
          expect(find.text('14 Pkt.'), findsOneWidget);
          expect(find.text('Zuerst 100 Punkte'), findsOneWidget);
          expect(find.text('42 / 100 Punkte'), findsOneWidget);
          expect(
            find.byKey(const Key('football-challenge-first-to-100-progress')),
            findsOneWidget,
          );
          expect(find.text('Meiste exakte Tipps'), findsOneWidget);
          expect(find.text('Noch kein Führender'), findsOneWidget);
        },
      );

      testWidgets(
        'shows achieved badge when first_to_100 challenge is reached',
        (tester) async {
          stubDefaultRealFootballRepository(
            footballRepo,
            matches: <FootballMatch>[buildRealTestMatch()],
            challenges: buildRealTestChallenges(reached100: true),
          );

          await tester.pumpWidget(
            wrapFootballScreen(
              child: const FootballScreen(),
              session: buildFootballTestSession(),
              footballRepository: footballRepo,
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('football-tab-challenges')));
          await tester.pumpAndSettle();

          expect(find.text('Erreicht!'), findsOneWidget);
        },
      );
    },
  );
}
