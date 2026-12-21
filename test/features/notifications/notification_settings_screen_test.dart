import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/notifications/screens/notification_settings_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/repositories/notification_repository.dart';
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

Widget _wrapScreen(NotificationRepository repository) {
  return ProviderScope(
    retry: (_, _) => null,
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
      home: const NotificationSettingsScreen(),
    ),
  );
}

void main() {
  late _MockNotificationRepository repository;

  setUpAll(() {
    registerFallbackValue(NotificationCategory.chatMessage);
  });

  setUp(() {
    repository = _MockNotificationRepository();
  });

  group('NotificationSettingsScreen (PRD §4.9, §4.10, EVT-6)', () {
    testWidgets('renders loading and error states with retry', (tester) async {
      final controller = StreamController<NotificationSettings>();
      addTearDown(controller.close);

      when(() => repository.watchSettings('uid-1'))
          .thenAnswer((_) => controller.stream);

      await tester.pumpWidget(_wrapScreen(repository));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      controller.addError(const NetworkFailure(debugCode: 'unavailable'));
      await tester.pumpAndSettle();
      expect(
        find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
        findsOneWidget,
      );
      expect(find.text('Erneut versuchen'), findsOneWidget);
    });

    testWidgets(
      'displays all 7 PRD §4.9 category toggles, self-mute note, and updates individual toggles',
      (tester) async {
        final settings = NotificationSettings(
          notificationsEnabled: true,
          preferences: const <NotificationCategory, bool>{
            NotificationCategory.eventReminder: true,
            NotificationCategory.matchKickoff: false,
          },
          fcmTokens: const <String>['token-1'],
        );

        when(() => repository.watchSettings('uid-1'))
            .thenAnswer((_) => Stream<NotificationSettings>.value(settings));
        when(
          () => repository.setCategoryEnabled(
            uid: 'uid-1',
            category: NotificationCategory.eventReminder,
            enabled: false,
          ),
        ).thenAnswer((_) async {});

        await tester.pumpWidget(_wrapScreen(repository));
        await tester.pumpAndSettle();

        // All 7 PRD §4.9 categories exist (and zero restaurant toggles).
        for (final category in NotificationCategory.values) {
          final finder = find.byKey(
            Key('notification-category-switch-${category.value}'),
          );
          await tester.dragUntilVisible(
            finder,
            find.byKey(const Key('notification-settings-list')),
            const Offset(0, -200),
          );
          expect(finder, findsOneWidget);
        }
        expect(find.textContaining('Restaurant'), findsNothing);

        // Self-mute note is present at the bottom.
        await tester.dragUntilVisible(
          find.byKey(const Key('notification-self-mute-note')),
          find.byKey(const Key('notification-settings-list')),
          const Offset(0, -200),
        );
        expect(
          find.text(
            'Über deine eigenen Aktionen erhältst du keine Benachrichtigung.',
          ),
          findsOneWidget,
        );

        // Toggle eventReminder off.
        final reminderTile = find.byKey(
          const Key('notification-category-switch-eventReminder'),
        );
        await tester.dragUntilVisible(
          reminderTile,
          find.byKey(const Key('notification-settings-list')),
          const Offset(0, 200),
        );
        await tester.tap(reminderTile);
        await tester.pumpAndSettle();

        verify(
          () => repository.setCategoryEnabled(
            uid: 'uid-1',
            category: NotificationCategory.eventReminder,
            enabled: false,
          ),
        ).called(1);
        await tester.dragUntilVisible(
          find.byKey(const Key('notification-settings-feedback-banner')),
          find.byKey(const Key('notification-settings-list')),
          const Offset(0, 300),
        );
        expect(
          find.text('Benachrichtigungseinstellungen gespeichert.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'master toggle off disables category controls and unregisters device token',
      (tester) async {
        final settingsController =
            StreamController<NotificationSettings>.broadcast();
        addTearDown(settingsController.close);

        when(() => repository.watchSettings('uid-1'))
            .thenAnswer((_) => settingsController.stream);
        when(
          () =>
              repository.setNotificationsEnabled(uid: 'uid-1', enabled: false),
        ).thenAnswer((_) async {});
        when(() => repository.removeCurrentFcmToken(uid: 'uid-1'))
            .thenAnswer((_) async {});

        await tester.pumpWidget(_wrapScreen(repository));
        settingsController.add(
          NotificationSettings(
            notificationsEnabled: true,
            fcmTokens: const <String>['token-1'],
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('notification-master-switch')));
        await tester.pumpAndSettle();

        verify(
          () =>
              repository.setNotificationsEnabled(uid: 'uid-1', enabled: false),
        ).called(1);
        verify(() => repository.removeCurrentFcmToken(uid: 'uid-1')).called(1);

        // Emit updated disabled state -> category switches become disabled.
        settingsController.add(
          NotificationSettings(notificationsEnabled: false),
        );
        await tester.pumpAndSettle();

        final chatSwitch = tester.widget<SwitchListTile>(
          find.byKey(const Key('notification-category-switch-chatMessage')),
        );
        expect(chatSwitch.onChanged, isNull);
        expect(
          find.text(
            'Push-Benachrichtigungen sind auf diesem Gerät deaktiviert.',
          ),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'device push register/unregister buttons and error feedback work cleanly',
      (tester) async {
        when(() => repository.watchSettings('uid-1')).thenAnswer(
          (_) => Stream<NotificationSettings>.value(
            NotificationSettings(
              notificationsEnabled: true,
              fcmTokens: const <String>[],
            ),
          ),
        );
        when(
          () => repository.registerCurrentFcmToken(
            uid: 'uid-1',
            requestPermission: true,
          ),
        ).thenAnswer((_) async => true);
        when(() => repository.removeCurrentFcmToken(uid: 'uid-1'))
            .thenThrow(const NetworkFailure(debugCode: 'unavailable'));

        await tester.pumpWidget(_wrapScreen(repository));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('notification-register-device-button')),
        );
        await tester.pumpAndSettle();

        verify(
          () => repository.registerCurrentFcmToken(
            uid: 'uid-1',
            requestPermission: true,
          ),
        ).called(1);
        expect(
          find.text(
            'Dieses Gerät ist für Push-Benachrichtigungen registriert.',
          ),
          findsWidgets,
        );

        // Now unregister button is shown; tapping it surfaces localized NetworkFailure.
        await tester.tap(
          find.byKey(const Key('notification-unregister-device-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
          findsOneWidget,
        );
      },
    );
  });
}
