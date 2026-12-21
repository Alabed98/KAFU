import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/models/restaurant.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/providers/restaurant_providers.dart';
import 'package:kafu/repositories/football_repository.dart';
import 'package:kafu/repositories/notification_repository.dart';
import 'package:kafu/repositories/restaurant_repository.dart';
import 'package:kafu/services/football_service.dart';
import 'package:kafu/services/notification_service.dart';
import 'package:kafu/services/restaurant_service.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:mocktail/mocktail.dart';

class _MockRestaurantService extends Mock implements RestaurantService {}

class _MockStorageService extends Mock implements StorageService {}

class _MockFootballService extends Mock implements FootballService {}

class _MockNotificationService extends Mock implements NotificationService {}

void main() {
  setUpAll(() {
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(NotificationCategory.chatMessage);
  });

  group('StorageService.validateRestaurantImage (RES-1, storage.rules)', () {
    test('accepts valid raster images <= 10 MB and blocks SVG / oversized', () {
      expect(
        StorageService.validateRestaurantImage(
          bytes: Uint8List(2048),
          fileName: 'pizza.JPG',
        ),
        'image/jpeg',
      );
      expect(
        StorageService.validateRestaurantImage(
          bytes: Uint8List(1024),
          fileName: 'pasta.webp',
          contentType: 'image/webp',
        ),
        'image/webp',
      );

      expect(
        () => StorageService.validateRestaurantImage(
          bytes: Uint8List(AppConstants.maxImageSizeBytes + 1),
          fileName: 'huge.png',
          contentType: 'image/png',
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.debugCode,
            'debugCode',
            'restaurant-image-too-large',
          ),
        ),
      );

      expect(
        () => StorageService.validateRestaurantImage(
          bytes: Uint8List.fromList(<int>[1, 2, 3]),
          fileName: 'xss.svg',
          contentType: 'image/svg+xml',
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.debugCode,
            'debugCode',
            'restaurant-image-invalid-mime',
          ),
        ),
      );
    });
  });

  group('RestaurantRepository & Restaurant providers (RES-1..3)', () {
    late _MockRestaurantService restaurantService;
    late _MockStorageService storageService;
    late RestaurantRepository repository;

    setUp(() {
      restaurantService = _MockRestaurantService();
      storageService = _MockStorageService();
      repository = RestaurantRepository(
        restaurantService: restaurantService,
        storageService: storageService,
      );
    });

    test('validates restaurant & round fields cleanly', () {
      expect(RestaurantRepository.validateName(''), isNotNull);
      expect(RestaurantRepository.validateName('Osteria'), isNull);
      expect(RestaurantRepository.validateAddress(' '), isNotNull);
      expect(RestaurantRepository.validatePriceLevel(0), isNotNull);
      expect(RestaurantRepository.validatePriceLevel(5), isNotNull);
      expect(RestaurantRepository.validatePriceLevel(3), isNull);
      expect(
        RestaurantRepository.validateRoundRestaurantIds(const <String>['r1']),
        isNotNull,
      );
      expect(
        RestaurantRepository.validateRoundRestaurantIds(const <String>[
          'r1',
          'r1',
        ]),
        isNotNull,
      );
      expect(
        RestaurantRepository.validateRoundRestaurantIds(const <String>[
          'r1',
          'r2',
        ]),
        isNull,
      );
      final now = DateTime.utc(2026, 12, 9, 12, 0);
      expect(
        RestaurantRepository.validateRoundClosesAt(
          now.subtract(const Duration(minutes: 1)),
          nowUtc: now,
        ),
        isNotNull,
      );
      expect(
        RestaurantRepository.validateRoundClosesAt(
          now.add(const Duration(hours: 2)),
          nowUtc: now,
        ),
        isNull,
      );
    });

    test(
      'createRestaurant uploads image and rolls back storage on write error',
      () async {
        final bytes = Uint8List.fromList(<int>[10, 20, 30]);
        when(() => restaurantService.newRestaurantId('grp-1'))
            .thenReturn('res-9');
        when(
          () => storageService.uploadRestaurantImage(
            groupId: 'grp-1',
            restaurantId: 'res-9',
            uploaderUid: 'uid-1',
            bytes: bytes,
            fileName: 'dish.jpg',
            contentType: 'image/jpeg',
          ),
        ).thenAnswer(
          (_) async => const RestaurantImageUploadResult(
            downloadUrl: 'https://storage.example.com/dish.jpg',
            storagePath: 'groups/grp-1/restaurants/res-9/dish.jpg',
            mimeType: 'image/jpeg',
            sizeBytes: 3,
          ),
        );
        when(
          () => restaurantService.createRestaurant(
            groupId: 'grp-1',
            restaurantId: 'res-9',
            name: 'Trattoria',
            address: 'Markt 1',
            priceLevel: 2,
            notes: 'Lecker',
            imageUrls: const <String>['https://storage.example.com/dish.jpg'],
            imageStoragePaths: const <String>[
              'groups/grp-1/restaurants/res-9/dish.jpg',
            ],
            createdBy: 'uid-1',
            createdByName: 'Alex',
          ),
        ).thenThrow(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        );
        when(
          () => storageService.deleteStoragePath(
            'groups/grp-1/restaurants/res-9/dish.jpg',
          ),
        ).thenAnswer((_) async {});

        await expectLater(
          repository.createRestaurant(
            groupId: 'grp-1',
            name: ' Trattoria ',
            address: ' Markt 1 ',
            priceLevel: 2,
            notes: ' Lecker ',
            images: <PickedRestaurantImage>[
              PickedRestaurantImage(
                bytes: bytes,
                fileName: 'dish.jpg',
                contentType: 'image/jpeg',
              ),
            ],
            createdBy: 'uid-1',
            createdByName: 'Alex',
          ),
          throwsA(isA<ForbiddenFailure>()),
        );

        verify(
          () => storageService.deleteStoragePath(
            'groups/grp-1/restaurants/res-9/dish.jpg',
          ),
        ).called(1);
      },
    );

    test(
      'castVote rejects closed/expired rounds & non-candidate restaurants',
      () async {
        final now = DateTime.utc(2026, 12, 9, 12, 0);
        final openRound = RestaurantRound(
          id: 'rnd-1',
          groupId: 'grp-1',
          title: 'Abendessen',
          restaurantIds: const <String>['res-1', 'res-2'],
          closesAt: now.add(const Duration(hours: 2)),
          createdBy: 'uid-1',
          createdByName: 'Alex',
          createdAt: now,
          updatedAt: now,
        );

        await expectLater(
          repository.castVote(
            groupId: 'grp-1',
            roundId: 'rnd-1',
            uid: 'uid-1',
            restaurantId: 'res-1',
            round: openRound.copyWith(isClosed: true),
            nowUtc: now,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'round-closed',
            ),
          ),
        );

        await expectLater(
          repository.castVote(
            groupId: 'grp-1',
            roundId: 'rnd-1',
            uid: 'uid-1',
            restaurantId: 'res-999',
            round: openRound,
            nowUtc: now,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'invalid-round-candidate',
            ),
          ),
        );

        when(
          () => restaurantService.castVote(
            groupId: 'grp-1',
            roundId: 'rnd-1',
            uid: 'uid-1',
            restaurantId: 'res-2',
          ),
        ).thenAnswer((_) async {});

        await repository.castVote(
          groupId: 'grp-1',
          roundId: 'rnd-1',
          uid: 'uid-1',
          restaurantId: 'res-2',
          round: openRound,
          nowUtc: now,
        );

        verify(
          () => restaurantService.castVote(
            groupId: 'grp-1',
            roundId: 'rnd-1',
            uid: 'uid-1',
            restaurantId: 'res-2',
          ),
        ).called(1);
      },
    );

    test('restaurantRoundResultsProvider computes tied leaders live', () async {
      final now = DateTime.utc(2026, 12, 9, 12, 0);
      final profile = UserProfile(
        uid: 'uid-1',
        username: 'alex',
        displayName: 'Alex',
        activeGroupId: 'grp-1',
        createdAt: now,
        updatedAt: now,
      );
      final r1 = Restaurant(
        id: 'res-1',
        groupId: 'grp-1',
        name: 'Pasta',
        address: 'A',
        priceLevel: 2,
        createdBy: 'uid-1',
        createdByName: 'Alex',
        createdAt: now,
        updatedAt: now,
      );
      final r2 = r1.copyWith(id: 'res-2', name: 'Ramen');
      final round = RestaurantRound(
        id: 'rnd-1',
        groupId: 'grp-1',
        title: 'Heute',
        restaurantIds: const <String>['res-1', 'res-2'],
        closesAt: now.add(const Duration(hours: 3)),
        createdBy: 'uid-1',
        createdByName: 'Alex',
        createdAt: now,
        updatedAt: now,
      );

      when(
        () => restaurantService.watchGroupRestaurants('grp-1'),
      ).thenAnswer((_) => Stream<List<Restaurant>>.value(<Restaurant>[r1, r2]));
      when(
        () => restaurantService.watchRestaurantRound(
          groupId: 'grp-1',
          roundId: 'rnd-1',
        ),
      ).thenAnswer((_) => Stream<RestaurantRound?>.value(round));
      when(
        () => restaurantService.watchRestaurantVotes(
          groupId: 'grp-1',
          roundId: 'rnd-1',
        ),
      ).thenAnswer(
        (_) => Stream<List<RestaurantVote>>.value(<RestaurantVote>[
          RestaurantVote(uid: 'uid-1', restaurantId: 'res-1', updatedAt: now),
          RestaurantVote(uid: 'uid-2', restaurantId: 'res-2', updatedAt: now),
        ]),
      );

      final container = ProviderContainer(
        overrides: [
          appSessionProvider.overrideWithValue(
            AppSessionState.authenticated(
              uid: 'uid-1',
              profile: profile,
              activeGroupId: 'grp-1',
            ),
          ),
          restaurantRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      // Keep autoDispose providers active while awaiting initial emissions.
      final sub = container.listen(
        restaurantRoundResultsProvider('rnd-1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      await container.read(activeGroupRestaurantsProvider.future);
      await container.read(restaurantRoundStreamProvider('rnd-1').future);
      await container.read(restaurantVotesStreamProvider('rnd-1').future);

      final results = container
          .read(restaurantRoundResultsProvider('rnd-1'))
          .asData
          ?.value;
      expect(results, isNotNull);
      expect(results!.hasTie, isTrue);
      expect(results.leadingRestaurantIds, const <String>{'res-1', 'res-2'});
      expect(results.currentUserRestaurantId, 'res-1');
    });
  });

  group('FootballRepository & strict Demo Mode isolation (FB-1..7)', () {
    late _MockFootballService footballService;
    late FootballRepository repository;

    setUp(() {
      footballService = _MockFootballService();
      repository = FootballRepository(footballService);
    });

    test(
      'blocks demo matches, out-of-range goals, and post-kickoff submissions',
      () async {
        final now = DateTime.utc(2026, 12, 10, 12, 0);
        final demoMatch = FootballMatch(
          id: 'demo_bl_15_1',
          competitionId: 'bundesliga',
          competitionName: 'Bundesliga',
          season: '2026/27 (Demo)',
          matchday: 15,
          homeTeam: 'A',
          awayTeam: 'B',
          kickoffAt: now.add(const Duration(hours: 2)),
          status: FootballMatchStatus.scheduled,
          source: 'demo',
          updatedAt: now,
        );

        await expectLater(
          repository.submitPrediction(
            groupId: 'grp-1',
            matchId: demoMatch.id,
            predictedHomeGoals: 2,
            predictedAwayGoals: 1,
            match: demoMatch,
            nowUtc: now,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'demo-match-isolated',
            ),
          ),
        );

        final lockedMatch = demoMatch.copyWith(
          id: 'api_1',
          source: 'api',
          kickoffAt: now.subtract(const Duration(minutes: 5)),
        );
        await expectLater(
          repository.submitPrediction(
            groupId: 'grp-1',
            matchId: lockedMatch.id,
            predictedHomeGoals: 2,
            predictedAwayGoals: 1,
            match: lockedMatch,
            nowUtc: now,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'prediction-locked',
            ),
          ),
        );

        await expectLater(
          repository.submitPrediction(
            groupId: 'grp-1',
            matchId: 'api_1',
            predictedHomeGoals: -1,
            predictedAwayGoals: 1,
          ),
          throwsA(isA<ValidationFailure>()),
        );

        verifyZeroInteractions(footballService);
      },
    );

    test(
      'watchMatchPredictionsAfterKickoff guards pre-kickoff queries (FB-5)',
      () async {
        final now = DateTime.utc(2026, 12, 10, 12, 0);
        final futureMatch = FootballMatch(
          id: 'm-future',
          competitionId: 'bundesliga',
          competitionName: 'Bundesliga',
          season: '2026/27',
          matchday: 15,
          homeTeam: 'A',
          awayTeam: 'B',
          kickoffAt: now.add(const Duration(hours: 1)),
          status: FootballMatchStatus.scheduled,
          updatedAt: now,
        );

        final preKickoff = await repository
            .watchMatchPredictionsAfterKickoff(
              groupId: 'grp-1',
              match: futureMatch,
              nowUtc: now,
            )
            .first;
        expect(preKickoff, isEmpty);
        verifyZeroInteractions(footballService);

        final startedMatch = futureMatch.copyWith(
          id: 'm-started',
          kickoffAt: now.subtract(const Duration(minutes: 10)),
        );
        when(
          () => footballService.watchMatchPredictionsAfterKickoff(
            groupId: 'grp-1',
            matchId: 'm-started',
            kickoffCutoffUtc: startedMatch.kickoffAt,
          ),
        ).thenAnswer(
          (_) => Stream<List<FootballPrediction>>.value(<FootballPrediction>[
            FootballPrediction(
              id: 'm-started_uid-2',
              groupId: 'grp-1',
              matchId: 'm-started',
              uid: 'uid-2',
              competitionId: 'bundesliga',
              matchday: 15,
              kickoffAt: startedMatch.kickoffAt,
              predictedHomeGoals: 1,
              predictedAwayGoals: 1,
              createdAt: now.subtract(const Duration(hours: 2)),
              updatedAt: now.subtract(const Duration(hours: 2)),
            ),
          ]),
        );

        final postKickoff = await repository
            .watchMatchPredictionsAfterKickoff(
              groupId: 'grp-1',
              match: startedMatch,
              nowUtc: now,
            )
            .first;
        expect(postKickoff.length, 1);
        expect(postKickoff.first.uid, 'uid-2');
      },
    );

    test('maps FirebaseFunctionsException codes cleanly', () {
      expect(
        FootballRepository.mapError(
          FirebaseFunctionsException(
            code: 'failed-precondition',
            message: 'late',
          ),
        ),
        isA<ValidationFailure>(),
      );
      expect(
        FootballRepository.mapError(
          FirebaseFunctionsException(code: 'permission-denied', message: 'no'),
        ),
        isA<ForbiddenFailure>(),
      );
      expect(
        FootballRepository.mapError(
          FirebaseFunctionsException(code: 'unavailable', message: 'offline'),
        ),
        isA<NetworkFailure>(),
      );
    });

    test('isFootballDemoModeProvider auto-enables on empty real matches and demo tips stay 100% local (FB-3)', () async {
      when(() => footballService.watchMatches(competitionId: null)).thenAnswer(
        (_) => Stream<List<FootballMatch>>.value(const <FootballMatch>[]),
      );

      final container = ProviderContainer(
        overrides: [footballRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      final sub = container.listen(isFootballDemoModeProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(footballMatchesStreamProvider.future);
      expect(container.read(isFootballDemoModeProvider), isTrue);

      final demoState = container.read(footballDemoStateProvider);
      final openMatch = demoState.matches.firstWhere((m) => !m.isFinished);

      container
          .read(footballDemoStateProvider.notifier)
          .submitDemoPrediction(
            matchId: openMatch.id,
            uid: 'uid-1',
            displayName: 'Alex',
            predictedHomeGoals: 3,
            predictedAwayGoals: 1,
          );

      final saved = container
          .read(footballDemoStateProvider)
          .predictionForUserAndMatch(uid: 'uid-1', matchId: openMatch.id);
      expect(saved, isNotNull);
      expect(saved!.predictedHomeGoals, 3);
      expect(saved.predictedAwayGoals, 1);

      // Verify real backend was NEVER touched by demo predictions!
      verifyNever(
        () => footballService.submitFootballPrediction(
          groupId: any(named: 'groupId'),
          matchId: any(named: 'matchId'),
          predictedHomeGoals: any(named: 'predictedHomeGoals'),
          predictedAwayGoals: any(named: 'predictedAwayGoals'),
        ),
      );
    });
  });

  group('NotificationRepository & NotificationService (PRD §4.9, §4.10)', () {
    late _MockNotificationService notificationService;
    late NotificationRepository repository;

    setUp(() {
      notificationService = _MockNotificationService();
      repository = NotificationRepository(notificationService);
    });

    test('FirebasePushMessagingClient & NotificationService construct lazily on Windows without platform errors', () async {
      final client = FirebasePushMessagingClient();
      expect(await client.requestPermission(), isFalse);
      expect(await client.getToken(), isNull);
      expect(await client.getInitialTargetRoute(), isNull);

      final service = NotificationService(messagingClient: client);
      expect(await service.fetchDeviceFcmToken(), isNull);
    });

    test(
      'toggles master & category preferences and maps errors cleanly',
      () async {
        when(
          () => notificationService.setNotificationsEnabled(
            uid: 'uid-1',
            enabled: false,
          ),
        ).thenAnswer((_) async {});
        when(
          () => notificationService.setCategoryEnabled(
            uid: 'uid-1',
            category: NotificationCategory.matchKickoff,
            enabled: false,
          ),
        ).thenAnswer((_) async {});

        await repository.setNotificationsEnabled(uid: 'uid-1', enabled: false);
        await repository.setCategoryEnabled(
          uid: 'uid-1',
          category: NotificationCategory.matchKickoff,
          enabled: false,
        );

        verify(
          () => notificationService.setNotificationsEnabled(
            uid: 'uid-1',
            enabled: false,
          ),
        ).called(1);
        verify(
          () => notificationService.setCategoryEnabled(
            uid: 'uid-1',
            category: NotificationCategory.matchKickoff,
            enabled: false,
          ),
        ).called(1);

        when(
          () => notificationService.setNotificationsEnabled(
            uid: 'uid-1',
            enabled: true,
          ),
        ).thenThrow(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        );
        await expectLater(
          repository.setNotificationsEnabled(uid: 'uid-1', enabled: true),
          throwsA(isA<NetworkFailure>()),
        );
      },
    );

    test('registers and removes FCM tokens cleanly', () async {
      when(
        () => notificationService.fetchDeviceFcmToken(requestPermission: true),
      ).thenAnswer((_) async => 'tok-abc');
      when(
        () => notificationService.addFcmToken(uid: 'uid-1', token: 'tok-abc'),
      ).thenAnswer((_) async {});

      final registered = await repository.registerCurrentFcmToken(uid: 'uid-1');
      expect(registered, isTrue);
      verify(
        () => notificationService.addFcmToken(uid: 'uid-1', token: 'tok-abc'),
      ).called(1);

      when(
        () => notificationService.fetchDeviceFcmToken(requestPermission: true),
      ).thenAnswer((_) async => null);
      expect(await repository.registerCurrentFcmToken(uid: 'uid-1'), isFalse);

      when(
        () =>
            notificationService.removeFcmToken(uid: 'uid-1', token: 'tok-abc'),
      ).thenAnswer((_) async {});
      await repository.removeCurrentFcmToken(uid: 'uid-1', token: 'tok-abc');
      verify(
        () =>
            notificationService.removeFcmToken(uid: 'uid-1', token: 'tok-abc'),
      ).called(1);
    });

    test('markAllRead batches only unread IDs and unreadNotificationsCountProvider counts unread', () async {
      final now = DateTime.utc(2026, 12, 9, 18, 0);
      final profile = UserProfile(
        uid: 'uid-1',
        username: 'alex',
        displayName: 'Alex',
        activeGroupId: 'grp-1',
        createdAt: now,
        updatedAt: now,
      );
      final n1 = AppNotification(
        id: 'n1',
        groupId: 'grp-1',
        recipientUid: 'uid-1',
        actorId: 'uid-2',
        category: NotificationCategory.chatMessage,
        title: 'Neue Nachricht',
        body: 'Inhalt',
        isRead: false,
        createdAt: now,
        updatedAt: now,
      );
      final n2 = n1.copyWith(id: 'n2', isRead: true);
      final n3 = n1.copyWith(id: 'n3', isRead: false);

      when(
        () => notificationService.markAllNotificationsRead(
          groupId: 'grp-1',
          notificationIds: const <String>['n1', 'n3'],
        ),
      ).thenAnswer((_) async {});

      await repository.markAllRead(
        groupId: 'grp-1',
        notifications: <AppNotification>[n1, n2, n3],
      );
      verify(
        () => notificationService.markAllNotificationsRead(
          groupId: 'grp-1',
          notificationIds: const <String>['n1', 'n3'],
        ),
      ).called(1);

      when(
        () => notificationService.watchUserNotifications(
          groupId: 'grp-1',
          uid: 'uid-1',
          limit: AppConstants.defaultNotificationsPageSize,
        ),
      ).thenAnswer(
        (_) =>
            Stream<List<AppNotification>>.value(<AppNotification>[n1, n2, n3]),
      );

      final container = ProviderContainer(
        overrides: [
          appSessionProvider.overrideWithValue(
            AppSessionState.authenticated(
              uid: 'uid-1',
              profile: profile,
              activeGroupId: 'grp-1',
            ),
          ),
          notificationRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(unreadNotificationsCountProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(activeUserNotificationsProvider.future);
      expect(container.read(unreadNotificationsCountProvider), 2);
    });
  });
}
