import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/notifications/screens/notification_settings_screen.dart';
import 'package:kafu/features/notifications/screens/notifications_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/repositories/notification_repository.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockNotificationRepository extends Mock
    implements NotificationRepository {}

AppSessionState _authedSession() {
  final now = DateTime.utc(2026, 12, 12, 10, 0);
  return AppSessionState.authenticated(
    uid: 'uid-1',
    profile: UserProfile(
      uid: 'uid-1',
      username: 'alex',
      displayName: 'Alex KAFU',
      activeGroupId: 'grp-1',
      createdAt: now,
      updatedAt: now,
    ),
    activeGroupId: 'grp-1',
  );
}

AppNotification _sampleNotification({
  required String id,
  NotificationCategory category = NotificationCategory.eventReminder,
  String title = 'Erinnerung: Stammtisch',
  String body = 'Dein Event beginnt in 2 Stunden.',
  String? targetRoute = '/events/evt-42',
  bool isRead = false,
}) {
  final now = DateTime.utc(2026, 12, 12, 10, 0);
  return AppNotification(
    id: id,
    groupId: 'grp-1',
    recipientUid: 'uid-1',
    actorId: 'uid-2',
    category: category,
    title: title,
    body: body,
    targetRoute: targetRoute,
    isRead: isRead,
    createdAt: now,
    updatedAt: now,
  );
}

Widget _wrapRouter({
  required NotificationRepository repository,
  void Function(String route)? onNavigateTarget,
}) {
  final router = GoRouter(
    initialLocation: AppRoutes.notifications,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.notifications,
        builder: (_, _) =>
            NotificationsScreen(onNavigateTarget: onNavigateTarget),
      ),
      GoRoute(
        path: AppRoutes.settingsNotifications,
        builder: (_, _) => const NotificationSettingsScreen(),
      ),
    ],
  );

  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      appSessionProvider.overrideWithValue(_authedSession()),
      notificationRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp.router(
      theme: KafuTheme.dark(),
      darkTheme: KafuTheme.dark(),
      themeMode: ThemeMode.dark,
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  late _MockNotificationRepository repository;

  setUp(() {
    repository = _MockNotificationRepository();
    when(() => repository.watchSettings('uid-1')).thenAnswer(
      (_) =>
          Stream<NotificationSettings>.value(NotificationSettings.defaults()),
    );
  });

  group('NotificationsScreen', () {
    testWidgets('renders loading, empty, and error states with retry', (
      tester,
    ) async {
      final controller = StreamController<List<AppNotification>>();
      addTearDown(controller.close);

      when(
        () => repository.watchUserNotifications(
          groupId: 'grp-1',
          uid: 'uid-1',
          limit: AppConstants.defaultNotificationsPageSize,
        ),
      ).thenAnswer((_) => controller.stream);

      await tester.pumpWidget(_wrapRouter(repository: repository));
      await tester.pump();

      // Loading state
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Empty state
      controller.add(const <AppNotification>[]);
      await tester.pumpAndSettle();
      expect(find.text('Alles auf dem neuesten Stand'), findsOneWidget);

      // Error state with retry
      controller.addError(const NetworkFailure(debugCode: 'unavailable'));
      await tester.pumpAndSettle();
      expect(
        find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
        findsOneWidget,
      );
      expect(find.text('Erneut versuchen'), findsOneWidget);
    });

    testWidgets(
      'displays unread badge, marks read on tap, navigates to deep link, and marks all read',
      (tester) async {
        final n1 = _sampleNotification(
          id: 'noti-1',
          category: NotificationCategory.eventReminder,
          title: 'Erinnerung: Stammtisch',
          targetRoute: '/events/evt-42',
          isRead: false,
        );
        final n2 = _sampleNotification(
          id: 'noti-2',
          category: NotificationCategory.matchKickoff,
          title: 'Anpfiff in Kürze',
          body: 'Bayern – BVB',
          targetRoute: '/football/matches/bl_15_1',
          isRead: false,
        );
        final n3 = _sampleNotification(
          id: 'noti-3',
          category: NotificationCategory.chatMessage,
          title: 'Neue Nachricht',
          body: 'Alex hat geschrieben.',
          targetRoute: '/chat/group_main',
          isRead: true,
        );

        when(
          () => repository.watchUserNotifications(
            groupId: 'grp-1',
            uid: 'uid-1',
            limit: AppConstants.defaultNotificationsPageSize,
          ),
        ).thenAnswer(
          (_) => Stream<List<AppNotification>>.value(<AppNotification>[
            n1,
            n2,
            n3,
          ]),
        );
        when(
          () => repository.markNotificationRead(
            groupId: 'grp-1',
            notificationId: 'noti-1',
          ),
        ).thenAnswer((_) async {});
        when(
          () => repository.markAllRead(
            groupId: 'grp-1',
            notifications: <AppNotification>[n1, n2, n3],
          ),
        ).thenAnswer((_) async {});

        final navigated = <String>[];
        await tester.pumpWidget(
          _wrapRouter(repository: repository, onNavigateTarget: navigated.add),
        );
        await tester.pumpAndSettle();

        expect(find.text('2 ungelesen'), findsOneWidget);
        expect(
          find.byKey(const Key('notification-unread-dot-noti-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('notification-unread-dot-noti-3')),
          findsNothing,
        );

        // Tap unread notification -> marks read and deep-links.
        await tester.tap(find.byKey(const Key('notification-tile-noti-1')));
        await tester.pumpAndSettle();

        verify(
          () => repository.markNotificationRead(
            groupId: 'grp-1',
            notificationId: 'noti-1',
          ),
        ).called(1);
        expect(navigated, <String>['/events/evt-42']);

        // Tap already-read notification -> navigates without redundant update.
        await tester.tap(find.byKey(const Key('notification-tile-noti-3')));
        await tester.pumpAndSettle();

        verifyNever(
          () => repository.markNotificationRead(
            groupId: 'grp-1',
            notificationId: 'noti-3',
          ),
        );
        expect(navigated, <String>['/events/evt-42', '/chat/group_main']);

        // Mark all read button invokes repository and shows confirmation.
        await tester.tap(
          find.byKey(const Key('notifications-mark-all-read-button')),
        );
        await tester.pumpAndSettle();

        verify(
          () => repository.markAllRead(
            groupId: 'grp-1',
            notifications: <AppNotification>[n1, n2, n3],
          ),
        ).called(1);
        expect(
          find.text('Alle Benachrichtigungen wurden als gelesen markiert.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'rejects unsafe or disabled restaurant deep-link routes with warning banner',
      (tester) async {
        final invalidRouteItem = _sampleNotification(
          id: 'noti-bad',
          targetRoute: '/restaurants/rounds/rnd-1',
          isRead: true,
        );

        when(
          () => repository.watchUserNotifications(
            groupId: 'grp-1',
            uid: 'uid-1',
            limit: AppConstants.defaultNotificationsPageSize,
          ),
        ).thenAnswer(
          (_) => Stream<List<AppNotification>>.value(<AppNotification>[
            invalidRouteItem,
          ]),
        );

        final navigated = <String>[];
        await tester.pumpWidget(
          _wrapRouter(repository: repository, onNavigateTarget: navigated.add),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('notification-tile-noti-bad')));
        await tester.pumpAndSettle();

        expect(navigated, isEmpty);
        expect(
          find.text(
            'Das Ziel dieser Benachrichtigung konnte nicht geöffnet werden.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'supports pagination load-more and opens notification settings from header',
      (tester) async {
        final fullPage = List<AppNotification>.generate(
          AppConstants.defaultNotificationsPageSize,
          (index) => _sampleNotification(
            id: 'noti-$index',
            title: 'Hinweis $index',
            isRead: true,
          ),
        );

        when(
          () => repository.watchUserNotifications(
            groupId: 'grp-1',
            uid: 'uid-1',
            limit: AppConstants.defaultNotificationsPageSize,
          ),
        ).thenAnswer((_) => Stream<List<AppNotification>>.value(fullPage));
        when(
          () => repository.watchUserNotifications(
            groupId: 'grp-1',
            uid: 'uid-1',
            limit: AppConstants.defaultNotificationsPageSize * 2,
          ),
        ).thenAnswer((_) => Stream<List<AppNotification>>.value(fullPage));

        await tester.pumpWidget(_wrapRouter(repository: repository));
        await tester.pumpAndSettle();

        await tester.dragUntilVisible(
          find.byKey(const Key('notifications-load-more-button')),
          find.byKey(const Key('notifications-inbox-list')),
          const Offset(0, -400),
        );
        await tester.tap(
          find.byKey(const Key('notifications-load-more-button')),
        );
        await tester.pumpAndSettle();

        verify(
          () => repository.watchUserNotifications(
            groupId: 'grp-1',
            uid: 'uid-1',
            limit: AppConstants.defaultNotificationsPageSize * 2,
          ),
        ).called(1);

        // Header button opens NotificationSettingsScreen.
        await tester.tap(
          find.byKey(const Key('notifications-open-settings-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('notification-master-switch')),
          findsOneWidget,
        );
      },
    );
  });
}
