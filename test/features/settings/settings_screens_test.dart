import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/notifications/screens/notification_settings_screen.dart';
import 'package:kafu/features/settings/providers/settings_providers.dart';
import 'package:kafu/features/settings/repositories/settings_repository.dart';
import 'package:kafu/features/settings/screens/change_password_screen.dart';
import 'package:kafu/features/settings/screens/edit_profile_screen.dart';
import 'package:kafu/features/settings/screens/settings_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/repositories/notification_repository.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockSettingsRepository extends Mock implements SettingsRepository {}

class _MockAuthService extends Mock implements AuthService {}

class _MockStorageService extends Mock implements StorageService {}

class _MockNotificationRepository extends Mock
    implements NotificationRepository {}

/// Valid 1x1 transparent PNG bytes so Flutter's [MemoryImage] decodes cleanly.
final Uint8List _validPngBytes = Uint8List.fromList(const <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

UserProfile _sampleProfile() {
  final now = DateTime.utc(2026, 12, 8, 12, 0);
  return UserProfile(
    uid: 'uid-1',
    username: 'alex',
    displayName: 'Alex KAFU',
    birthday: DateTime.utc(1996, 5, 14),
    activeGroupId: 'grp-1',
    createdAt: now,
    updatedAt: now,
  );
}

AppSessionState _authedSession() {
  return AppSessionState.authenticated(
    uid: 'uid-1',
    profile: _sampleProfile(),
    activeGroupId: 'grp-1',
  );
}

Widget _wrapScreen({
  required Widget screen,
  required SettingsRepository repository,
  AppSessionState? session,
  SettingsAvatarPicker? avatarPicker,
}) {
  return ProviderScope(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(repository),
      appSessionProvider.overrideWithValue(session ?? _authedSession()),
      if (avatarPicker != null)
        settingsAvatarPickerProvider.overrideWithValue(avatarPicker),
    ],
    child: MaterialApp(
      theme: KafuTheme.dark(),
      darkTheme: KafuTheme.dark(),
      themeMode: ThemeMode.dark,
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: screen,
    ),
  );
}

Widget _wrapSettingsRouter({
  required SettingsRepository repository,
  required NotificationRepository notificationRepository,
}) {
  final router = GoRouter(
    initialLocation: AppRoutes.settings,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.settings,
        builder: (_, _) => const SettingsScreen(),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.settingsProfileSegment,
            builder: (_, _) => const EditProfileScreen(),
          ),
          GoRoute(
            path: AppRoutes.settingsNotificationsSegment,
            builder: (_, _) => const NotificationSettingsScreen(),
          ),
          GoRoute(
            path: AppRoutes.settingsPasswordSegment,
            builder: (_, _) => const ChangePasswordScreen(),
          ),
        ],
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(repository),
      notificationRepositoryProvider.overrideWithValue(notificationRepository),
      appSessionProvider.overrideWithValue(_authedSession()),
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
  late _MockSettingsRepository repository;

  setUp(() {
    repository = _MockSettingsRepository();
  });

  group('SettingsRepository', () {
    test(
      'maps deleteAccount failed-precondition to LastAdminFailure',
      () async {
        final authService = _MockAuthService();
        final storageService = _MockStorageService();
        final repo = SettingsRepository(
          authService: authService,
          storageService: storageService,
        );

        when(() => authService.deleteAccount()).thenThrow(
          FirebaseFunctionsException(
            code: 'failed-precondition',
            message: 'last admin',
          ),
        );

        await expectLater(
          repo.deleteAccount(),
          throwsA(isA<LastAdminFailure>()),
        );
      },
    );
  });

  group('SettingsScreen', () {
    testWidgets(
      'shows profile summary, EU privacy card, and navigates to profile, notifications, and password subroutes',
      (tester) async {
        final notificationRepository = _MockNotificationRepository();
        when(() => notificationRepository.watchSettings('uid-1')).thenAnswer(
          (_) => Stream<NotificationSettings>.value(
            NotificationSettings.defaults(),
          ),
        );

        await tester.pumpWidget(
          _wrapSettingsRouter(
            repository: repository,
            notificationRepository: notificationRepository,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Alex KAFU'), findsOneWidget);
        expect(find.text('@alex'), findsOneWidget);
        expect(find.text('Datenschutz'), findsOneWidget);

        await tester.tap(find.byKey(const Key('settings-profile-tile')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('edit-profile-display-name-field')),
          findsOneWidget,
        );

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('settings-notifications-tile')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('notification-master-switch')),
          findsOneWidget,
        );

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('settings-password-tile')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('change-password-current-field')),
          findsOneWidget,
        );
      },
    );

    testWidgets('triggers logout via repository', (tester) async {
      when(() => repository.signOut()).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapScreen(screen: const SettingsScreen(), repository: repository),
      );

      final logoutButton = find.byKey(const Key('settings-logout-button'));
      await tester.ensureVisible(logoutButton);
      await tester.tap(logoutButton);
      await tester.pumpAndSettle();

      verify(() => repository.signOut()).called(1);
    });

    testWidgets(
      'delete account shows confirmation dialog and displays LastAdminFailure',
      (tester) async {
        when(
          () => repository.deleteAccount(),
        ).thenThrow(const LastAdminFailure(debugCode: 'failed-precondition'));

        await tester.pumpWidget(
          _wrapScreen(screen: const SettingsScreen(), repository: repository),
        );

        final deleteButton = find.byKey(
          const Key('settings-delete-account-button'),
        );
        await tester.scrollUntilVisible(
          deleteButton,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        // Confirmation dialog explains AUTH-3 anonymization & PRD §2 last-admin rule.
        expect(find.textContaining('anonymisiert erhalten'), findsOneWidget);
        expect(find.textContaining('einziger Admin'), findsOneWidget);

        // Canceling does not call deleteAccount.
        await tester.tap(find.byKey(const Key('delete-account-cancel-button')));
        await tester.pumpAndSettle();
        verifyNever(() => repository.deleteAccount());

        // Confirming invokes deleteAccount and surfaces the German last-admin error.
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('delete-account-confirm-button')),
        );
        await tester.pumpAndSettle();

        verify(() => repository.deleteAccount()).called(1);
        expect(find.byKey(const Key('settings-error-banner')), findsOneWidget);
        expect(
          find.text(
            'Als einziger Admin musst du zuerst ein anderes Mitglied zum Admin ernennen.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('EditProfileScreen', () {
    testWidgets('pre-fills profile, validates avatar MIME, and saves changes', (
      tester,
    ) async {
      var pickCount = 0;
      final validAvatar = AvatarUploadData(
        bytes: _validPngBytes,
        fileName: 'new_avatar.png',
        contentType: 'image/png',
      );

      when(
        () => repository.updateProfile(
          uid: 'uid-1',
          displayName: 'Alex Neu',
          username: 'alex_neu',
          birthday: DateTime.utc(1996, 5, 14),
          clearBirthday: false,
          avatar: validAvatar,
        ),
      ).thenAnswer((_) async => _sampleProfile());

      await tester.pumpWidget(
        _wrapScreen(
          screen: const EditProfileScreen(),
          repository: repository,
          avatarPicker: () async {
            pickCount++;
            if (pickCount == 1) {
              return AvatarUploadData(
                bytes: Uint8List.fromList(<int>[1, 2, 3]),
                fileName: 'bad.svg',
                contentType: 'image/svg+xml',
              );
            }
            return validAvatar;
          },
        ),
      );

      expect(find.text('Alex KAFU'), findsOneWidget);
      expect(find.text('alex'), findsOneWidget);

      // First pick is rejected (SVG is not an allowed raster image).
      await tester.tap(find.byKey(const Key('edit-profile-avatar-button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('edit-profile-error-banner')),
        findsOneWidget,
      );

      // Second pick is accepted and saved.
      await tester.tap(find.byKey(const Key('edit-profile-avatar-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('edit-profile-error-banner')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('edit-profile-display-name-field')),
        'Alex Neu',
      );
      await tester.enterText(
        find.byKey(const Key('edit-profile-username-field')),
        'alex_neu',
      );

      final saveButton = find.byKey(const Key('edit-profile-submit-button'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('edit-profile-success-banner')),
        findsOneWidget,
      );
      verify(
        () => repository.updateProfile(
          uid: 'uid-1',
          displayName: 'Alex Neu',
          username: 'alex_neu',
          birthday: DateTime.utc(1996, 5, 14),
          clearBirthday: false,
          avatar: validAvatar,
        ),
      ).called(1);
    });
  });

  group('ChangePasswordScreen', () {
    testWidgets('validates fields and prevents reusing current password', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapScreen(
          screen: const ChangePasswordScreen(),
          repository: repository,
        ),
      );

      await tester.enterText(
        find.byKey(const Key('change-password-current-field')),
        'oldpass123',
      );
      await tester.enterText(
        find.byKey(const Key('change-password-new-field')),
        'oldpass123',
      );
      await tester.enterText(
        find.byKey(const Key('change-password-confirm-field')),
        'different123',
      );

      await tester.tap(find.byKey(const Key('change-password-submit-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Das neue Passwort muss sich vom aktuellen unterscheiden.'),
        findsOneWidget,
      );
      expect(
        find.text('Die Passwörter stimmen nicht überein.'),
        findsOneWidget,
      );
      verifyNever(
        () => repository.changePassword(
          currentPassword: any(named: 'currentPassword'),
          newPassword: any(named: 'newPassword'),
        ),
      );
    });

    testWidgets('updates password and shows feedback on success and error', (
      tester,
    ) async {
      when(
        () => repository.changePassword(
          currentPassword: 'oldpass123',
          newPassword: 'newpassword123',
        ),
      ).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapScreen(
          screen: const ChangePasswordScreen(),
          repository: repository,
        ),
      );

      await tester.enterText(
        find.byKey(const Key('change-password-current-field')),
        'oldpass123',
      );
      await tester.enterText(
        find.byKey(const Key('change-password-new-field')),
        'newpassword123',
      );
      await tester.enterText(
        find.byKey(const Key('change-password-confirm-field')),
        'newpassword123',
      );
      await tester.tap(find.byKey(const Key('change-password-submit-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('change-password-success-banner')),
        findsOneWidget,
      );

      // Now verify wrong current password error surfaces clearly.
      when(
        () => repository.changePassword(
          currentPassword: 'wrongpass',
          newPassword: 'newpassword456',
        ),
      ).thenThrow(
        const ValidationFailure('E-Mail oder Passwort ist nicht korrekt.'),
      );

      await tester.enterText(
        find.byKey(const Key('change-password-current-field')),
        'wrongpass',
      );
      await tester.enterText(
        find.byKey(const Key('change-password-new-field')),
        'newpassword456',
      );
      await tester.enterText(
        find.byKey(const Key('change-password-confirm-field')),
        'newpassword456',
      );
      await tester.tap(find.byKey(const Key('change-password-submit-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('change-password-error-banner')),
        findsOneWidget,
      );
      expect(
        find.text('E-Mail oder Passwort ist nicht korrekt.'),
        findsOneWidget,
      );
    });
  });
}
