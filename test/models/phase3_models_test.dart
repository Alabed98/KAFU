import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/football_demo_data.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/models/restaurant.dart';
import 'package:kafu/routing/app_routes.dart';

void main() {
  group(
    'Restaurant, RestaurantRound, RestaurantVote & tallying (RES-1..3)',
    () {
      final baseTime = DateTime.utc(2026, 12, 9, 12, 0);
      final closesAt = DateTime.utc(2026, 12, 10, 18, 0);

      final r1 = Restaurant(
        id: 'res-1',
        groupId: 'grp-1',
        name: 'Trattoria Roma',
        address: 'Hauptstraße 1',
        priceLevel: 2,
        notes: 'Beste Pasta',
        imageUrls: const <String>['https://storage.example.com/r1.jpg'],
        imageStoragePaths: const <String>[
          'groups/grp-1/restaurants/res-1/a.jpg',
        ],
        createdBy: 'uid-1',
        createdByName: 'Alex',
        createdAt: baseTime,
        updatedAt: baseTime,
      );
      final r2 = r1.copyWith(id: 'res-2', name: 'Sushi Bar', priceLevel: 3);
      final r3 = r1.copyWith(id: 'res-3', name: 'Burger Haus', priceLevel: 1);

      final round = RestaurantRound(
        id: 'rnd-1',
        groupId: 'grp-1',
        title: 'Freitagabend',
        restaurantIds: const <String>['res-1', 'res-2', 'res-3'],
        closesAt: closesAt,
        createdBy: 'uid-1',
        createdByName: 'Alex',
        createdAt: baseTime,
        updatedAt: baseTime,
      );

      test('round-trips Restaurant, RestaurantRound, and RestaurantVote', () {
        final rMap = r1.toMap();
        expect(rMap['createdAt'], isA<Timestamp>());
        expect(Restaurant.fromMap(rMap), r1);
        expect(r1.priceSymbol, '€€');
        expect(r1.toString(), isNot(contains('Beste Pasta')));

        final roundMap = round.toMap();
        expect(roundMap['closesAt'], isA<Timestamp>());
        expect(RestaurantRound.fromMap(roundMap), round);

        final vote = RestaurantVote(
          uid: 'uid-1',
          restaurantId: 'res-2',
          updatedAt: baseTime,
        );
        expect(RestaurantVote.fromMap(vote.toMap()), vote);
      });

      test(
        'evaluates isOpenAt accurately for open, expired, and closed rounds',
        () {
          expect(
            round.isOpenAt(closesAt.subtract(const Duration(seconds: 1))),
            isTrue,
          );
          expect(round.isOpenAt(closesAt), isFalse);
          expect(
            round.isOpenAt(closesAt.add(const Duration(minutes: 1))),
            isFalse,
          );
          expect(round.copyWith(isClosed: true).isOpenAt(baseTime), isFalse);
        },
      );

      test('highlights zero leaders when no votes have been cast', () {
        final results = computeRestaurantRoundResults(
          restaurants: <Restaurant>[r1, r2, r3],
          round: round,
          votes: const <RestaurantVote>[],
          currentUid: 'uid-1',
        );
        expect(results.totalVotes, 0);
        expect(results.hasVotes, isFalse);
        expect(results.hasTie, isFalse);
        expect(results.leadingRestaurantIds, isEmpty);
        expect(results.candidates.every((c) => !c.isLeading), isTrue);
      });

      test(
        'highlights ALL tied leaders when multiple restaurants tie (RES-2)',
        () {
          final votes = <RestaurantVote>[
            RestaurantVote(
              uid: 'uid-1',
              restaurantId: 'res-1',
              updatedAt: baseTime,
            ),
            RestaurantVote(
              uid: 'uid-2',
              restaurantId: 'res-1',
              updatedAt: baseTime,
            ),
            RestaurantVote(
              uid: 'uid-3',
              restaurantId: 'res-2',
              updatedAt: baseTime,
            ),
            RestaurantVote(
              uid: 'uid-4',
              restaurantId: 'res-2',
              updatedAt: baseTime,
            ),
            RestaurantVote(
              uid: 'uid-5',
              restaurantId: 'res-3',
              updatedAt: baseTime,
            ),
          ];

          final results = computeRestaurantRoundResults(
            restaurants: <Restaurant>[r1, r2, r3],
            round: round,
            votes: votes,
            currentUid: 'uid-3',
          );

          expect(results.totalVotes, 5);
          expect(results.hasTie, isTrue);
          expect(results.leadingRestaurantIds, const <String>{
            'res-1',
            'res-2',
          });
          expect(results.currentUserRestaurantId, 'res-2');

          final tallyById = <String, RestaurantCandidateTally>{
            for (final c in results.candidates) c.restaurant.id: c,
          };
          expect(tallyById['res-1']!.isLeading, isTrue);
          expect(tallyById['res-2']!.isLeading, isTrue);
          expect(tallyById['res-3']!.isLeading, isFalse);
          expect(tallyById['res-2']!.isSelectedByCurrentUser, isTrue);
          expect(tallyById['res-1']!.percentage, closeTo(0.4, 0.0001));
        },
      );

      test('enforces single changeable vote per user and ignores unknown IDs (RES-3)', () {
        final t1 = DateTime.utc(2026, 12, 9, 12, 1);
        final t2 = DateTime.utc(2026, 12, 9, 12, 5);
        final votes = <RestaurantVote>[
          RestaurantVote(uid: 'uid-1', restaurantId: 'res-1', updatedAt: t1),
          RestaurantVote(uid: 'uid-1', restaurantId: 'res-3', updatedAt: t2),
          RestaurantVote(
            uid: 'uid-2',
            restaurantId: 'res-unknown',
            updatedAt: t2,
          ),
        ];

        final results = computeRestaurantRoundResults(
          restaurants: <Restaurant>[r1, r2, r3],
          round: round,
          votes: votes,
          currentUid: 'uid-1',
        );

        expect(results.totalVotes, 1);
        expect(results.hasTie, isFalse);
        expect(results.leadingRestaurantIds, const <String>{'res-3'});
        expect(results.currentUserRestaurantId, 'res-3');
        expect(results.candidates.first.restaurant.id, 'res-3');
        expect(results.candidates.first.isLeading, isTrue);
      });
    },
  );

  group('Football models, scoring (PRD §4.6), ranking & Demo Mode (FB-1..7)', () {
    test('scoreFootballPrediction implements exact 5/3/1/0 & draw rules', () {
      // Exact result -> 5
      expect(
        scoreFootballPrediction(2, 1, 2, 1),
        const FootballPredictionScore(
          points: 5,
          isExact: true,
          isCorrect: true,
        ),
      );
      expect(
        scoreFootballPrediction(2, 2, 2, 2),
        const FootballPredictionScore(
          points: 5,
          isExact: true,
          isCorrect: true,
        ),
      );

      // Correct goal difference with same winner -> 3
      expect(
        scoreFootballPrediction(3, 2, 2, 1),
        const FootballPredictionScore(
          points: 3,
          isExact: false,
          isCorrect: true,
        ),
      );
      expect(
        scoreFootballPrediction(0, 2, 1, 3),
        const FootballPredictionScore(
          points: 3,
          isExact: false,
          isCorrect: true,
        ),
      );

      // Non-exact draw -> 3 (PRD §4.6: 1:1 on 2:2 gives 3 points)
      expect(
        scoreFootballPrediction(1, 1, 2, 2),
        const FootballPredictionScore(
          points: 3,
          isExact: false,
          isCorrect: true,
        ),
      );
      expect(
        scoreFootballPrediction(0, 0, 3, 3),
        const FootballPredictionScore(
          points: 3,
          isExact: false,
          isCorrect: true,
        ),
      );

      // Correct tendency only -> 1
      expect(
        scoreFootballPrediction(3, 0, 2, 1),
        const FootballPredictionScore(
          points: 1,
          isExact: false,
          isCorrect: true,
        ),
      );
      expect(
        scoreFootballPrediction(1, 4, 0, 1),
        const FootballPredictionScore(
          points: 1,
          isExact: false,
          isCorrect: true,
        ),
      );

      // Wrong -> 0
      expect(
        scoreFootballPrediction(1, 1, 2, 1),
        const FootballPredictionScore(
          points: 0,
          isExact: false,
          isCorrect: false,
        ),
      );
      expect(
        scoreFootballPrediction(0, 1, 2, 1),
        const FootballPredictionScore(
          points: 0,
          isExact: false,
          isCorrect: false,
        ),
      );
      expect(
        scoreFootballPrediction(2, 1, 2, 2),
        const FootballPredictionScore(
          points: 0,
          isExact: false,
          isCorrect: false,
        ),
      );
    });

    test('FootballMatch, StandingTable, Prediction, Leaderboard & Challenge round-trip', () {
      final kickoff = DateTime.utc(2026, 12, 12, 14, 30);
      final updated = DateTime.utc(2026, 12, 12, 16, 30);
      final match = FootballMatch(
        id: 'bl_15_1',
        competitionId: AppConstants.footballCompetitionBundesliga,
        competitionName: 'Bundesliga',
        season: '2026/27',
        matchday: 15,
        homeTeam: 'FC Bayern München',
        awayTeam: 'Borussia Dortmund',
        homeCrestUrl: 'https://cdn.example.com/fcb.png',
        awayCrestUrl: 'https://cdn.example.com/bvb.png',
        kickoffAt: kickoff,
        status: FootballMatchStatus.finished,
        homeGoals90: 2,
        awayGoals90: 1,
        source: 'api',
        updatedAt: updated,
      );
      expect(FootballMatch.fromMap(match.toMap()), match);
      expect(
        match.hasKickedOffAt(kickoff.subtract(const Duration(seconds: 1))),
        isFalse,
      );
      expect(match.hasKickedOffAt(kickoff), isTrue);
      expect(
        match.canPredictAt(kickoff.subtract(const Duration(hours: 1))),
        isFalse,
      );

      final scheduled = match.copyWith(
        status: FootballMatchStatus.scheduled,
        clearHomeGoals90: true,
        clearAwayGoals90: true,
      );
      expect(
        scheduled.canPredictAt(kickoff.subtract(const Duration(minutes: 1))),
        isTrue,
      );
      expect(scheduled.canPredictAt(kickoff), isFalse);
      expect(
        scheduled
            .copyWith(status: FootballMatchStatus.cancelled)
            .canPredictAt(kickoff.subtract(const Duration(hours: 5))),
        isFalse,
      );

      final standing = FootballStandingTable(
        competitionId: 'bundesliga',
        competitionName: 'Bundesliga',
        season: '2026/27',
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
        ],
        updatedAt: updated,
      );
      expect(FootballStandingTable.fromMap(standing.toMap()), standing);

      final prediction = FootballPrediction(
        id: buildFootballPredictionId('bl_15_1', 'uid-1'),
        groupId: 'grp-1',
        matchId: 'bl_15_1',
        uid: 'uid-1',
        competitionId: 'bundesliga',
        matchday: 15,
        kickoffAt: kickoff,
        predictedHomeGoals: 2,
        predictedAwayGoals: 1,
        points: 5,
        isExact: true,
        isCorrect: true,
        scoredAt: updated,
        createdAt: kickoff.subtract(const Duration(hours: 3)),
        updatedAt: updated,
      );
      expect(FootballPrediction.fromMap(prediction.toMap()), prediction);
      // FB-5 visibility rule: own always visible; foreign hidden before kickoff
      expect(
        prediction.isVisibleTo(
          viewerUid: 'uid-1',
          nowUtc: kickoff.subtract(const Duration(hours: 1)),
        ),
        isTrue,
      );
      expect(
        prediction.isVisibleTo(
          viewerUid: 'uid-2',
          nowUtc: kickoff.subtract(const Duration(minutes: 1)),
        ),
        isFalse,
      );
      expect(
        prediction.isVisibleTo(viewerUid: 'uid-2', nowUtc: kickoff),
        isTrue,
      );

      final leaderboard = FootballLeaderboard(
        scopeId: buildMatchdayLeaderboardScopeId(
          competitionId: 'bundesliga',
          matchday: 15,
        ),
        groupId: 'grp-1',
        scopeType: LeaderboardScopeType.matchday,
        competitionId: 'bundesliga',
        matchday: 15,
        entries: const <LeaderboardEntry>[
          LeaderboardEntry(
            rank: 1,
            uid: 'uid-1',
            displayName: 'Alex',
            points: 12,
            exactCount: 2,
            correctCount: 3,
            totalPredictions: 4,
          ),
        ],
        updatedAt: updated,
      );
      expect(FootballLeaderboard.fromMap(leaderboard.toMap()), leaderboard);

      final challenge = FootballChallenge(
        id: AppConstants.footballChallengeMostExactId,
        groupId: 'grp-1',
        type: FootballChallengeType.mostExact,
        leaderUid: 'uid-1',
        leaderDisplayName: 'Alex',
        value: 4,
        achievedAt: updated,
        meta: const <String, Object?>{'matchday': 15},
        updatedAt: updated,
      );
      expect(FootballChallenge.fromMap(challenge.toMap()), challenge);
      expect(challenge.hasLeader, isTrue);
    });

    test('rankLeaderboardEntries applies PRD tie-breakers and shared ranks (1, 1, 3)', () {
      final ranked = rankLeaderboardEntries(const <LeaderboardEntry>[
        LeaderboardEntry(
          rank: 0,
          uid: 'u3',
          displayName: 'Clara',
          points: 10,
          exactCount: 1,
          correctCount: 4,
          totalPredictions: 5,
        ),
        LeaderboardEntry(
          rank: 0,
          uid: 'u1',
          displayName: 'Alex',
          points: 15,
          exactCount: 2,
          correctCount: 4,
          totalPredictions: 5,
        ),
        LeaderboardEntry(
          rank: 0,
          uid: 'u2',
          displayName: 'Ben',
          points: 15,
          exactCount: 2,
          correctCount: 4,
          totalPredictions: 5,
        ),
        LeaderboardEntry(
          rank: 0,
          uid: 'u4',
          displayName: 'Dana',
          points: 15,
          exactCount: 1,
          correctCount: 5,
          totalPredictions: 5,
        ),
      ]);

      expect(ranked.map((e) => e.uid).toList(), <String>[
        'u1',
        'u2',
        'u4',
        'u3',
      ]);
      expect(ranked.map((e) => e.rank).toList(), <int>[1, 1, 3, 4]);
    });

    test('FootballDemoState builds isolated Bundesliga & CL demo data and local tips (FB-3)', () {
      final now = DateTime.utc(2026, 12, 9, 12, 0);
      final initial = FootballDemoState.initial(referenceNowUtc: now);

      expect(initial.matches.every((m) => m.isDemo), isTrue);
      expect(
        initial.matches.any(
          (m) => m.competitionId == AppConstants.footballCompetitionBundesliga,
        ),
        isTrue,
      );
      expect(
        initial.matches.any(
          (m) =>
              m.competitionId ==
              AppConstants.footballCompetitionChampionsLeague,
        ),
        isTrue,
      );
      expect(initial.matches.any((m) => m.isFinished), isTrue);
      expect(initial.matches.any((m) => m.canPredictAt(now)), isTrue);
      expect(initial.standings.length, 2);
      expect(initial.overallLeaderboard.entries, isNotEmpty);
      expect(initial.challenges.length, 3);

      // Foreign predictions on upcoming demo match remain hidden before kickoff
      final upcoming = initial.matches.firstWhere((m) => m.canPredictAt(now));
      final hidden = initial.visiblePredictionsForMatch(
        upcoming,
        viewerUid: 'user-self',
        nowUtc: now,
      );
      expect(hidden, isEmpty);

      // User places local demo tip -> visible to self only, updates local state
      final updated = initial.withPrediction(
        matchId: upcoming.id,
        uid: 'user-self',
        displayName: 'Ich',
        predictedHomeGoals: 2,
        predictedAwayGoals: 0,
        nowUtc: now,
      );
      final own = updated.predictionForUserAndMatch(
        uid: 'user-self',
        matchId: upcoming.id,
      );
      expect(own, isNotNull);
      expect(own!.predictedHomeGoals, 2);
      expect(own.predictedAwayGoals, 0);
      expect(own.groupId, FootballDemoData.demoGroupId);

      // Finished match rejects new demo prediction
      final finished = initial.matches.firstWhere((m) => m.isFinished);
      expect(
        () => updated.withPrediction(
          matchId: finished.id,
          uid: 'user-self',
          displayName: 'Ich',
          predictedHomeGoals: 2,
          predictedAwayGoals: 1,
          nowUtc: now,
        ),
        throwsStateError,
      );
    });
  });

  group(
    'NotificationSettings, AppNotification & deep-link validator (PRD §4.9)',
    () {
      test(
        'supports all 7 PRD §4.9 notification categories & master toggle',
        () {
          expect(NotificationCategory.values.length, 7);
          for (final category in NotificationCategory.values) {
            expect(NotificationCategory.fromValue(category.value), category);
          }

          final now = DateTime.utc(2026, 12, 9, 18, 0);
          final settings = NotificationSettings(
            notificationsEnabled: true,
            preferences: const <NotificationCategory, bool>{
              NotificationCategory.chatMessage: true,
              NotificationCategory.matchKickoff: false,
            },
            fcmTokens: const <String>['secret-fcm-token-123'],
            updatedAt: now,
          );

          expect(
            settings.isCategoryEnabled(NotificationCategory.chatMessage),
            isTrue,
          );
          expect(
            settings.isCategoryEnabled(NotificationCategory.matchKickoff),
            isFalse,
          );
          expect(
            settings.isCategoryEnabled(NotificationCategory.eventReminder),
            isTrue,
          );
          expect(settings.toString(), isNot(contains('secret-fcm-token-123')));

          final restored = NotificationSettings.fromMap(settings.toMap());
          expect(restored, settings);

          // Master toggle off disables all effective deliveries while preserving toggles
          final muted = settings.copyWith(notificationsEnabled: false);
          for (final category in NotificationCategory.values) {
            expect(muted.isCategoryEnabled(category), isFalse);
          }
          expect(
            muted.isCategoryToggleOn(NotificationCategory.chatMessage),
            isTrue,
          );
          expect(
            muted.isCategoryToggleOn(NotificationCategory.matchKickoff),
            isFalse,
          );
        },
      );

      test(
        'AppNotification round-trips and never leaks body in toString()',
        () {
          final now = DateTime.utc(2026, 12, 9, 19, 0);
          final notification = AppNotification(
            id: 'noti-1',
            groupId: 'grp-1',
            recipientUid: 'uid-2',
            actorId: 'uid-1',
            category: NotificationCategory.eventReminder,
            title: 'Event in 2 Stunden',
            body: 'Geheimer Treffpunkt im Text',
            targetRoute: '/events/evt-42',
            isRead: false,
            createdAt: now,
            updatedAt: now,
          );

          final restored = AppNotification.fromMap(notification.toMap());
          expect(restored, notification);
          expect(restored.hasSafeTargetRoute, isTrue);
          expect(restored.toString(), isNot(contains('Geheimer Treffpunkt')));
        },
      );

      test('isSafeNotificationTargetRoute allows internal KAFU paths and rejects unsafe routes', () {
        const safeRoutes = <String>[
          '/home',
          '/chat',
          '/chat/group_main',
          '/events/evt-1',
          '/football',
          '/football/matches/bl_15_1',
          '/restaurants',
          '/restaurants/rounds/rnd-1',
          '/kafu/members/uid-1',
          '/settings/notifications',
          '/notifications',
        ];
        for (final route in safeRoutes) {
          expect(isSafeNotificationTargetRoute(route), isTrue, reason: route);
        }

        const unsafeRoutes = <String?>[
          null,
          '',
          '   ',
          ' /home',
          'home',
          '//evil.example.com/chat',
          'https://evil.example.com/events/1',
          'javascript:alert(1)',
          '/chat/../settings',
          r'/chat\secret',
          '/chat/1?token=abc',
          '/chat/1#frag',
          '/homeevil',
          '/admin/panel',
          '/login',
        ];
        for (final route in unsafeRoutes) {
          expect(
            isSafeNotificationTargetRoute(route),
            isFalse,
            reason: '$route',
          );
        }
      });

      test('AppRoutes builds all Phase 3 route paths cleanly', () {
        expect(AppRoutes.restaurants, '/restaurants');
        expect(AppRoutes.restaurantPropose, '/restaurants/propose');
        expect(
          AppRoutes.restaurantRoundDetail('rnd-9'),
          '/restaurants/rounds/rnd-9',
        );
        expect(
          AppRoutes.footballMatchDetail('bl_15_1'),
          '/football/matches/bl_15_1',
        );
        expect(AppRoutes.settingsNotifications, '/settings/notifications');
        expect(AppRoutes.notifications, '/notifications');
      });
    },
  );
}
