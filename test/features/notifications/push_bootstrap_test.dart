import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/features/notifications/providers/push_bootstrap_provider.dart';
import 'package:kafu/features/notifications/widgets/notification_push_listener.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/app_notification.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/repositories/notification_repository.dart';
import 'package:kafu/services/notification_service.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockNotificationRepository extends Mock
    implements NotificationRepository {}

AppSessionState _authedSession({String uid = 'uid-1'}) {
  final now = DateTime.utc(2026, 12, 12, 10, 0);
  return AppSessionState.authenticated(
    uid: uid,
    profile: UserProfile(
      uid: uid,
      username: 'alex',
      displayName: 'Alex KAFU',
      activeGroupId: 'grp-1',
      createdAt: now,
      updatedAt: now,
    ),
    activeGroupId: 'grp-1',
  );
}

void main() {
  group('ForegroundPushMessage & FirebasePushMessagingClient', () {
    test(
      'parses payload, validates active routes, and omits PII in toString',
      () {
        final valid = ForegroundPushMessage.fromPayload(
          title: 'Geheimer Titel',
          body: 'Persönlicher Nachrichtentext',
          data: const <String, dynamic>{
            'category': 'chatMessage',
            'groupId': 'grp-1',
            'targetRoute': '/chat/group_main',
          },
        );

        expect(valid.title, 'Geheimer Titel');
        expect(valid.body, 'Persönlicher Nachrichtentext');
        expect(valid.category, NotificationCategory.chatMessage);
        expect(valid.groupId, 'grp-1');
        expect(valid.resolvedTargetRoute, '/chat/group_main');
        expect(valid.hasActiveTargetRoute, isTrue);
        expect(valid.toString(), isNot(contains('Geheimer Titel')));
        expect(
          valid.toString(),
          isNot(contains('Persönlicher Nachrichtentext')),
        );

        final blockedRestaurant = ForegroundPushMessage.fromPayload(
          title: 'Restaurant',
          data: const <String, dynamic>{
            'targetRoute': '/restaurants/rounds/r1',
          },
        );
        expect(blockedRestaurant.targetRoute, isNull);
        expect(blockedRestaurant.hasActiveTargetRoute, isFalse);

        final blockedExternal = ForegroundPushMessage.fromPayload(
          title: 'Phishing',
          data: const <String, dynamic>{
            'targetRoute': 'https://evil.example.com/chat',
          },
        );
        expect(blockedExternal.targetRoute, isNull);
      },
    );

    test('FirebasePushMessagingClient returns safe defaults on Windows without platform channels', () async {
      final client = FirebasePushMessagingClient();
      expect(await client.hasPermission(), isFalse);
      expect(await client.requestPermission(), isFalse);
      expect(await client.getToken(), isNull);
      expect(await client.getInitialTargetRoute(), isNull);
      expect(await client.onTokenRefresh.isEmpty, isTrue);
      expect(await client.onNotificationTapRoute.isEmpty, isTrue);
      expect(await client.onForegroundMessage.isEmpty, isTrue);
    });
  });

  group('PushBootstrapController & NotificationPushListener', () {
    late _MockNotificationRepository repository;
    late StreamController<String> tokenRefreshController;
    late StreamController<String> tapRouteController;
    late StreamController<ForegroundPushMessage> foregroundController;

    setUp(() {
      repository = _MockNotificationRepository();
      tokenRefreshController = StreamController<String>.broadcast();
      tapRouteController = StreamController<String>.broadcast();
      foregroundController =
          StreamController<ForegroundPushMessage>.broadcast();

      when(() => repository.onTokenRefresh)
          .thenAnswer((_) => tokenRefreshController.stream);
      when(() => repository.onSafeNotificationTapRoute)
          .thenAnswer((_) => tapRouteController.stream);
      when(() => repository.onForegroundMessage)
          .thenAnswer((_) => foregroundController.stream);
      when(() => repository.watchSettings(any())).thenAnswer(
        (_) =>
            Stream<NotificationSettings>.value(NotificationSettings.defaults()),
      );
      when(
        () => repository.registerCurrentFcmToken(
          uid: any(named: 'uid'),
          requestPermission: any(named: 'requestPermission'),
        ),
      ).thenAnswer((_) async => true);
      when(
        () => repository.saveFcmToken(
          uid: any(named: 'uid'),
          token: any(named: 'token'),
        ),
      ).thenAnswer((_) async {});
      when(() => repository.removeCurrentFcmToken(uid: any(named: 'uid')))
          .thenAnswer((_) async {});
      when(() => repository.getInitialSafeTargetRoute())
          .thenAnswer((_) async => null);
    });

    tearDown(() async {
      await tokenRefreshController.close();
      await tapRouteController.close();
      await foregroundController.close();
    });

    test('bootstraps once per uid, saves refreshed tokens, handles initial/tap routes, and resets on sign-out', () async {
      when(() => repository.getInitialSafeTargetRoute())
          .thenAnswer((_) async => '/events/evt-7');

      final container = ProviderContainer(
        overrides: [
          notificationRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(pushBootstrapProvider.notifier);
      await notifier.syncForSession(
        session: _authedSession(),
        notificationsEnabled: true,
      );
      // Repeated call for same uid must remain idempotent.
      await notifier.syncForSession(
        session: _authedSession(),
        notificationsEnabled: true,
      );

      verify(
        () => repository.registerCurrentFcmToken(
          uid: 'uid-1',
          requestPermission: true,
        ),
      ).called(1);
      expect(container.read(pushBootstrapProvider).hasRegisteredToken, isTrue);
      expect(
        container.read(pushBootstrapProvider).pendingDeepLinkRoute,
        '/events/evt-7',
      );

      notifier.consumePendingDeepLinkRoute();
      expect(
        container.read(pushBootstrapProvider).pendingDeepLinkRoute,
        isNull,
      );

      // Token refresh saves new token silently.
      tokenRefreshController.add('fresh-fcm-token');
      await Future<void>.delayed(Duration.zero);
      verify(
        () => repository.saveFcmToken(uid: 'uid-1', token: 'fresh-fcm-token'),
      ).called(1);

      // Background notification tap updates pending route.
      tapRouteController.add('/football/matches/bl_15_1');
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(pushBootstrapProvider).pendingDeepLinkRoute,
        '/football/matches/bl_15_1',
      );

      // Sign out cancels listeners and resets state.
      await notifier.syncForSession(
        session: const AppSessionState.unauthenticated(),
        notificationsEnabled: true,
      );
      expect(container.read(pushBootstrapProvider).bootstrappedUid, isNull);
      expect(container.read(pushBootstrapProvider).hasRegisteredToken, isFalse);
    });

    testWidgets(
      'NotificationPushListener navigates on tap deep-link and displays foreground SnackBar with action',
      (tester) async {
        final navigatedRoutes = <String>[];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appSessionProvider.overrideWithValue(_authedSession()),
              notificationRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              theme: KafuTheme.dark(),
              darkTheme: KafuTheme.dark(),
              themeMode: ThemeMode.dark,
              locale: const Locale('de'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: NotificationPushListener(
                onNavigateRoute: navigatedRoutes.add,
                child: const Scaffold(body: SizedBox.shrink()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap deep-link navigates directly.
        tapRouteController.add('/chat/group_main');
        await tester.pumpAndSettle();
        expect(navigatedRoutes, <String>['/chat/group_main']);

        // Blocked route (excluded restaurant path) shows localized error snackbar.
        tapRouteController.add('/restaurants/rounds/r1');
        await tester.pumpAndSettle();
        expect(navigatedRoutes, <String>['/chat/group_main']);
        expect(
          find.text(
            'Das Ziel dieser Benachrichtigung konnte nicht geöffnet werden.',
          ),
          findsOneWidget,
        );

        // Foreground push shows floating SnackBar and action navigates to match.
        foregroundController.add(
          const ForegroundPushMessage(
            title: 'Anpfiff in Kürze',
            body: 'Bayern – BVB startet gleich.',
            category: NotificationCategory.matchKickoff,
            targetRoute: '/football/matches/bl_15_1',
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('foreground-push-snackbar')),
          findsOneWidget,
        );
        expect(find.text('Anpfiff in Kürze'), findsOneWidget);

        await tester.tap(find.text('Weiter'));
        await tester.pumpAndSettle();
        expect(navigatedRoutes, <String>[
          '/chat/group_main',
          '/football/matches/bl_15_1',
        ]);
      },
    );

    testWidgets(
      'waits for persisted settings before bootstrapping and skips token registration when notificationsEnabled is false',
      (tester) async {
        final settingsController =
            StreamController<NotificationSettings>.broadcast();
        addTearDown(settingsController.close);

        when(() => repository.watchSettings('uid-1'))
            .thenAnswer((_) => settingsController.stream);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appSessionProvider.overrideWithValue(_authedSession()),
              notificationRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              theme: KafuTheme.dark(),
              darkTheme: KafuTheme.dark(),
              themeMode: ThemeMode.dark,
              locale: const Locale('de'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: NotificationPushListener(
                onNavigateRoute: (_) {},
                child: const Scaffold(body: SizedBox.shrink()),
              ),
            ),
          ),
        );
        await tester.pump();

        // While settings are still AsyncLoading, push registration must wait.
        verifyNever(
          () => repository.registerCurrentFcmToken(
            uid: any(named: 'uid'),
            requestPermission: any(named: 'requestPermission'),
          ),
        );

        // Once persisted settings resolve with notificationsEnabled: false,
        // token registration must remain skipped.
        settingsController.add(
          NotificationSettings(notificationsEnabled: false),
        );
        await tester.pumpAndSettle();

        verifyNever(
          () => repository.registerCurrentFcmToken(
            uid: any(named: 'uid'),
            requestPermission: any(named: 'requestPermission'),
          ),
        );
      },
    );
  });
}
