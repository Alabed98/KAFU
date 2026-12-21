import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/football/screens/football_match_detail_screen.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/models/group_member.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'football_test_helpers.dart';

void main() {
  late MockFootballRepository footballRepo;
  late MockGroupRepository groupRepo;

  setUpAll(() {
    registerFallbackValue(buildRealTestMatch());
  });

  setUp(() {
    footballRepo = MockFootballRepository();
    groupRepo = MockGroupRepository();
    when(() => groupRepo.watchGroupMembers(any())).thenAnswer(
      (_) => Stream<List<GroupMember>>.value(buildFootballTestMembers()),
    );
  });

  group('FootballMatchDetailScreen loading / empty / error states', () {
    testWidgets('renders loading, not-found, and error states cleanly', (
      tester,
    ) async {
      final match = buildRealTestMatch(id: 'm-1');
      stubDefaultRealFootballRepository(
        footballRepo,
        matches: <FootballMatch>[match],
      );

      final pending = StreamController<FootballMatch?>();
      addTearDown(pending.close);
      when(() => footballRepo.watchMatch('m-1'))
          .thenAnswer((_) => pending.stream);

      await tester.pumpWidget(
        wrapFootballScreen(
          child: const FootballMatchDetailScreen(matchId: 'm-1'),
          session: buildFootballTestSession(),
          footballRepository: footballRepo,
          groupRepository: groupRepo,
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Emit null -> not found state
      pending.add(null);
      await tester.pumpAndSettle();
      expect(find.text('Dieses Spiel wurde nicht gefunden.'), findsOneWidget);

      // Emit error -> error state with retry
      pending.addError(const NetworkFailure());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('async-error')), findsOneWidget);
    });
  });

  group('FootballMatchDetailScreen Real Mode predictions & visibility (FB-4, FB-5)', () {
    testWidgets(
      'allows submitting prediction before kickoff and hides peer predictions',
      (tester) async {
        final now = DateTime.utc(2026, 12, 10, 12, 0);
        final match = buildRealTestMatch(
          id: 'bl_15_1',
          kickoffAt: now.add(const Duration(hours: 5)),
          status: FootballMatchStatus.scheduled,
        );
        stubDefaultRealFootballRepository(
          footballRepo,
          matches: <FootballMatch>[match],
        );
        when(() => footballRepo.watchMatch('bl_15_1'))
            .thenAnswer((_) => Stream<FootballMatch?>.value(match));
        when(
          () => footballRepo.submitPrediction(
            groupId: 'grp-1',
            matchId: 'bl_15_1',
            predictedHomeGoals: 2,
            predictedAwayGoals: 0,
            match: match,
          ),
        ).thenAnswer((_) async {});

        await tester.pumpWidget(
          wrapFootballScreen(
            child: FootballMatchDetailScreen(
              matchId: 'bl_15_1',
              nowUtcOverride: now,
            ),
            session: buildFootballTestSession(),
            footballRepository: footballRepo,
            groupRepository: groupRepo,
          ),
        );
        await tester.pumpAndSettle();

        // Peer predictions MUST be hidden before kickoff (FB-5)
        expect(
          find.byKey(const Key('football-foreign-predictions-hidden')),
          findsOneWidget,
        );
        verifyNever(
          () => footballRepo.watchMatchPredictionsAfterKickoff(
            groupId: any(named: 'groupId'),
            match: any(named: 'match'),
          ),
        );

        // Adjust default 1:1 to 2:0 and submit
        await tester.tap(find.byKey(const Key('football-home-increment')));
        await tester.tap(find.byKey(const Key('football-away-decrement')));
        await tester.pump();

        expect(
          tester
              .widget<Text>(find.byKey(const Key('football-home-value')))
              .data,
          '2',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('football-away-value')))
              .data,
          '0',
        );

        await tester.tap(
          find.byKey(const Key('football-prediction-submit-button')),
        );
        await tester.pumpAndSettle();

        verify(
          () => footballRepo.submitPrediction(
            groupId: 'grp-1',
            matchId: 'bl_15_1',
            predictedHomeGoals: 2,
            predictedAwayGoals: 0,
            match: match,
          ),
        ).called(1);
        expect(find.text('Dein Tipp wurde gespeichert.'), findsOneWidget);
      },
    );

    testWidgets(
      'shows clear server rejection error if server clock rejects prediction after kickoff',
      (tester) async {
        final now = DateTime.utc(2026, 12, 10, 12, 0);
        final match = buildRealTestMatch(
          id: 'bl_15_2',
          kickoffAt: now.add(const Duration(minutes: 1)),
          status: FootballMatchStatus.scheduled,
        );
        stubDefaultRealFootballRepository(
          footballRepo,
          matches: <FootballMatch>[match],
        );
        when(() => footballRepo.watchMatch('bl_15_2'))
            .thenAnswer((_) => Stream<FootballMatch?>.value(match));
        when(
          () => footballRepo.submitPrediction(
            groupId: any(named: 'groupId'),
            matchId: any(named: 'matchId'),
            predictedHomeGoals: any(named: 'predictedHomeGoals'),
            predictedAwayGoals: any(named: 'predictedAwayGoals'),
            match: any(named: 'match'),
          ),
        ).thenThrow(
          const ValidationFailure(
            'Der Tipp kann nicht mehr gespeichert werden (Anpfiff erfolgt oder Spiel abgesagt).',
            debugCode: 'failed-precondition',
          ),
        );

        await tester.pumpWidget(
          wrapFootballScreen(
            child: FootballMatchDetailScreen(
              matchId: 'bl_15_2',
              nowUtcOverride: now,
            ),
            session: buildFootballTestSession(),
            footballRepository: footballRepo,
            groupRepository: groupRepo,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('football-prediction-submit-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('football-prediction-error-banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Der Tipp kann nicht mehr gespeichert werden'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'locks editor after kickoff and reveals peer predictions with scored points badges (FB-4, FB-5)',
      (tester) async {
        final now = DateTime.utc(2026, 12, 10, 18, 0);
        final kickoff = now.subtract(const Duration(hours: 3));
        final match = buildRealTestMatch(
          id: 'bl_14_1',
          kickoffAt: kickoff,
          status: FootballMatchStatus.finished,
          homeGoals90: 2,
          awayGoals90: 1,
        );
        final ownPred = buildTestPrediction(
          matchId: 'bl_14_1',
          uid: 'uid-self',
          kickoffAt: kickoff,
          home: 2,
          away: 1,
          points: 5,
          isExact: true,
          isCorrect: true,
        );
        final peerPreds = <FootballPrediction>[
          ownPred,
          buildTestPrediction(
            matchId: 'bl_14_1',
            uid: 'uid-mika',
            kickoffAt: kickoff,
            home: 3,
            away: 2,
            points: 3,
            isExact: false,
            isCorrect: true,
          ),
          buildTestPrediction(
            matchId: 'bl_14_1',
            uid: 'uid-lena',
            kickoffAt: kickoff,
            home: 1,
            away: 1,
            points: 0,
            isExact: false,
            isCorrect: false,
          ),
        ];

        stubDefaultRealFootballRepository(
          footballRepo,
          matches: <FootballMatch>[match],
          ownPredictions: <FootballPrediction>[ownPred],
        );
        when(() => footballRepo.watchMatch('bl_14_1'))
            .thenAnswer((_) => Stream<FootballMatch?>.value(match));
        when(
          () => footballRepo.watchMatchPredictionsAfterKickoff(
            groupId: 'grp-1',
            match: match,
          ),
        ).thenAnswer((_) => Stream<List<FootballPrediction>>.value(peerPreds));

        await tester.pumpWidget(
          wrapFootballScreen(
            child: FootballMatchDetailScreen(
              matchId: 'bl_14_1',
              nowUtcOverride: now,
            ),
            session: buildFootballTestSession(),
            footballRepository: footballRepo,
            groupRepository: groupRepo,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('football-prediction-locked-notice')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('football-prediction-submit-button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('football-foreign-predictions-hidden')),
          findsNothing,
        );

        expect(find.text('Alex (Du)'), findsOneWidget);
        expect(find.text('Mika'), findsOneWidget);
        expect(find.text('Lena'), findsOneWidget);
        expect(find.text('Exakt · +5 Pkt.'), findsWidgets);
        expect(find.text('Differenz · +3 Pkt.'), findsOneWidget);
        expect(find.text('0 Pkt.'), findsOneWidget);
      },
    );

    testWidgets('disables prediction editor for cancelled match', (
      tester,
    ) async {
      final now = DateTime.utc(2026, 12, 10, 12, 0);
      final match = buildRealTestMatch(
        id: 'bl_cancelled',
        kickoffAt: now.add(const Duration(hours: 6)),
        status: FootballMatchStatus.cancelled,
      );
      stubDefaultRealFootballRepository(
        footballRepo,
        matches: <FootballMatch>[match],
      );
      when(() => footballRepo.watchMatch('bl_cancelled'))
          .thenAnswer((_) => Stream<FootballMatch?>.value(match));

      await tester.pumpWidget(
        wrapFootballScreen(
          child: FootballMatchDetailScreen(
            matchId: 'bl_cancelled',
            nowUtcOverride: now,
          ),
          session: buildFootballTestSession(),
          footballRepository: footballRepo,
          groupRepository: groupRepo,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('football-prediction-cancelled-notice')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('football-prediction-submit-button')),
        findsNothing,
      );
    });
  });

  group('FootballMatchDetailScreen Demo Mode isolation (FB-3, FB-5)', () {
    testWidgets(
      'saves demo prediction locally without calling real repository and hides peer demo tips before kickoff',
      (tester) async {
        stubDefaultRealFootballRepository(footballRepo);

        await tester.pumpWidget(
          wrapFootballScreen(
            child: const FootballMatchDetailScreen(matchId: 'demo_bl_15_1'),
            session: buildFootballTestSession(),
            footballRepository: footballRepo,
            groupRepository: groupRepo,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('football-demo-banner')), findsOneWidget);
        expect(
          find.byKey(const Key('football-foreign-predictions-hidden')),
          findsOneWidget,
        );
        // Pre-seeded demo_alex / demo_mika tips on demo_bl_15_1 must NOT be visible before kickoff!
        expect(find.text('Alex (Demo)'), findsNothing);
        expect(find.text('Mika (Demo)'), findsNothing);

        await tester.tap(find.byKey(const Key('football-home-increment')));
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('football-prediction-submit-button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Dein Tipp: 2:1'), findsOneWidget);
        expect(find.text('Tipp ändern'), findsOneWidget);

        // Real backend MUST NEVER be called in Demo Mode!
        verifyNever(
          () => footballRepo.submitPrediction(
            groupId: any(named: 'groupId'),
            matchId: any(named: 'matchId'),
            predictedHomeGoals: any(named: 'predictedHomeGoals'),
            predictedAwayGoals: any(named: 'predictedAwayGoals'),
            match: any(named: 'match'),
          ),
        );
      },
    );

    testWidgets('reveals peer demo predictions on finished demo match', (
      tester,
    ) async {
      stubDefaultRealFootballRepository(footballRepo);

      await tester.pumpWidget(
        wrapFootballScreen(
          child: const FootballMatchDetailScreen(matchId: 'demo_bl_14_1'),
          session: buildFootballTestSession(),
          footballRepository: footballRepo,
          groupRepository: groupRepo,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('football-prediction-locked-notice')),
        findsOneWidget,
      );
      expect(find.text('Alex (Demo)'), findsOneWidget);
      expect(find.text('Mika (Demo)'), findsOneWidget);
      expect(find.text('Lena (Demo)'), findsOneWidget);
    });
  });
}
