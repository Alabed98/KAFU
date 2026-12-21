import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/auth/providers/auth_providers.dart';
import 'package:kafu/features/auth/repositories/auth_repository.dart';
import 'package:kafu/features/auth/screens/forgot_password_screen.dart';
import 'package:kafu/features/auth/screens/login_screen.dart';
import 'package:kafu/features/auth/screens/profile_setup_screen.dart';
import 'package:kafu/features/auth/screens/register_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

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
    createdAt: now,
    updatedAt: now,
  );
}

Widget _wrapScreen({
  required Widget screen,
  required AuthRepository repository,
  AppSessionState session = const AppSessionState.unauthenticated(),
  AvatarImagePicker? avatarPicker,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(repository),
      appSessionProvider.overrideWithValue(session),
      if (avatarPicker != null)
        authAvatarPickerProvider.overrideWithValue(avatarPicker),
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

Widget _wrapRouter({
  required AuthRepository repository,
  String initialLocation = AppRoutes.login,
}) {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: <RouteBase>[
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: AppRoutes.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
    ],
  );
  return ProviderScope(
    overrides: [authRepositoryProvider.overrideWithValue(repository)],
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
  late _MockAuthRepository repository;

  setUp(() {
    repository = _MockAuthRepository();
  });

  group('LoginScreen', () {
    testWidgets('validates required fields before calling repository', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapScreen(screen: const LoginScreen(), repository: repository),
      );

      await tester.tap(find.byKey(const Key('login-submit-button')));
      await tester.pumpAndSettle();

      expect(find.text('Bitte gib deine E-Mail-Adresse ein.'), findsOneWidget);
      expect(find.text('Bitte gib dein Passwort ein.'), findsOneWidget);
      verifyNever(
        () => repository.signInWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    testWidgets('shows loading state and succeeds on valid credentials', (
      tester,
    ) async {
      final completer = Completer<String>();
      when(
        () => repository.signInWithEmailAndPassword(
          email: 'alex@kafu.app',
          password: 'password123',
        ),
      ).thenAnswer((_) => completer.future);

      await tester.pumpWidget(
        _wrapScreen(screen: const LoginScreen(), repository: repository),
      );

      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        'alex@kafu.app',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'password123',
      );
      await tester.tap(find.byKey(const Key('login-submit-button')));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      completer.complete('uid-1');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login-error-banner')), findsNothing);
      verify(
        () => repository.signInWithEmailAndPassword(
          email: 'alex@kafu.app',
          password: 'password123',
        ),
      ).called(1);
    });

    testWidgets('displays error banner when signIn fails', (tester) async {
      when(
        () => repository.signInWithEmailAndPassword(
          email: 'alex@kafu.app',
          password: 'wrong',
        ),
      ).thenThrow(
        const ValidationFailure('E-Mail oder Passwort ist nicht korrekt.'),
      );

      await tester.pumpWidget(
        _wrapScreen(screen: const LoginScreen(), repository: repository),
      );

      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        'alex@kafu.app',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'wrong',
      );
      await tester.tap(find.byKey(const Key('login-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login-error-banner')), findsOneWidget);
      expect(
        find.text('E-Mail oder Passwort ist nicht korrekt.'),
        findsOneWidget,
      );
    });

    testWidgets('navigates to register and forgot-password routes', (
      tester,
    ) async {
      await tester.pumpWidget(_wrapRouter(repository: repository));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login-forgot-password-link')));
      await tester.pumpAndSettle();
      expect(find.text('Passwort zurücksetzen'), findsOneWidget);

      await tester.tap(find.byKey(const Key('forgot-back-to-login-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login-register-link')));
      await tester.pumpAndSettle();
      expect(find.text('Konto erstellen'), findsOneWidget);
    });
  });

  group('RegisterScreen', () {
    testWidgets('validates password mismatch and required fields', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapScreen(screen: const RegisterScreen(), repository: repository),
      );

      await tester.enterText(
        find.byKey(const Key('register-display-name-field')),
        'Alex KAFU',
      );
      await tester.enterText(
        find.byKey(const Key('register-username-field')),
        'alex_1',
      );
      await tester.enterText(
        find.byKey(const Key('register-email-field')),
        'alex@kafu.app',
      );
      await tester.enterText(
        find.byKey(const Key('register-password-field')),
        'password123',
      );
      await tester.enterText(
        find.byKey(const Key('register-confirm-password-field')),
        'password999',
      );

      await tester.ensureVisible(
        find.byKey(const Key('register-submit-button')),
      );
      await tester.tap(find.byKey(const Key('register-submit-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Die Passwörter stimmen nicht überein.'),
        findsOneWidget,
      );
      verifyNever(
        () => repository.registerWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
          displayName: any(named: 'displayName'),
          username: any(named: 'username'),
        ),
      );
    });

    testWidgets('displays error banner when registration fails', (
      tester,
    ) async {
      when(
        () => repository.registerWithEmailAndPassword(
          email: 'alex@kafu.app',
          password: 'password123',
          displayName: 'Alex KAFU',
          username: 'alex_1',
        ),
      ).thenThrow(
        const ValidationFailure(
          'Für diese E-Mail-Adresse existiert bereits ein Konto.',
        ),
      );

      await tester.pumpWidget(
        _wrapScreen(screen: const RegisterScreen(), repository: repository),
      );

      await tester.enterText(
        find.byKey(const Key('register-display-name-field')),
        'Alex KAFU',
      );
      await tester.enterText(
        find.byKey(const Key('register-username-field')),
        'alex_1',
      );
      await tester.enterText(
        find.byKey(const Key('register-email-field')),
        'alex@kafu.app',
      );
      await tester.enterText(
        find.byKey(const Key('register-password-field')),
        'password123',
      );
      await tester.enterText(
        find.byKey(const Key('register-confirm-password-field')),
        'password123',
      );

      await tester.ensureVisible(
        find.byKey(const Key('register-submit-button')),
      );
      await tester.tap(find.byKey(const Key('register-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('register-error-banner')), findsOneWidget);
      expect(
        find.text('Für diese E-Mail-Adresse existiert bereits ein Konto.'),
        findsOneWidget,
      );
    });
  });

  group('ForgotPasswordScreen', () {
    testWidgets('shows honest confirmation banner after sending reset link', (
      tester,
    ) async {
      when(() => repository.sendPasswordResetEmail(email: 'alex@kafu.app'))
          .thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapScreen(
          screen: const ForgotPasswordScreen(),
          repository: repository,
        ),
      );

      await tester.enterText(
        find.byKey(const Key('forgot-email-field')),
        'alex@kafu.app',
      );
      await tester.tap(find.byKey(const Key('forgot-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('forgot-success-banner')), findsOneWidget);
      verify(() => repository.sendPasswordResetEmail(email: 'alex@kafu.app'))
          .called(1);
    });

    testWidgets('shows error banner on network failure', (tester) async {
      when(() => repository.sendPasswordResetEmail(email: 'alex@kafu.app'))
          .thenThrow(const NetworkFailure());

      await tester.pumpWidget(
        _wrapScreen(
          screen: const ForgotPasswordScreen(),
          repository: repository,
        ),
      );

      await tester.enterText(
        find.byKey(const Key('forgot-email-field')),
        'alex@kafu.app',
      );
      await tester.tap(find.byKey(const Key('forgot-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('forgot-error-banner')), findsOneWidget);
      expect(
        find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
        findsOneWidget,
      );
    });
  });

  group('ProfileSetupScreen', () {
    testWidgets('rejects oversized avatar before saving', (tester) async {
      await tester.pumpWidget(
        _wrapScreen(
          screen: const ProfileSetupScreen(),
          repository: repository,
          session: const AppSessionState.needsProfile(uid: 'uid-1'),
          avatarPicker: () async => AvatarUploadData(
            bytes: Uint8List(AppConstants.maxAvatarSizeBytes + 1),
            fileName: 'huge.png',
            contentType: 'image/png',
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('profile-setup-avatar-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('profile-setup-error-banner')),
        findsOneWidget,
      );
      expect(
        find.text('Das Profilbild darf maximal 10 MB groß sein.'),
        findsOneWidget,
      );
    });

    testWidgets('saves profile with valid avatar and fields', (tester) async {
      final avatar = AvatarUploadData(
        bytes: _validPngBytes,
        fileName: 'avatar.png',
        contentType: 'image/png',
      );

      when(
        () => repository.updateProfile(
          uid: 'uid-1',
          displayName: 'Alex KAFU',
          username: 'alex',
          birthday: null,
          clearBirthday: true,
          avatar: avatar,
        ),
      ).thenAnswer((_) async => _sampleProfile());

      await tester.pumpWidget(
        _wrapScreen(
          screen: const ProfileSetupScreen(),
          repository: repository,
          session: const AppSessionState.needsProfile(uid: 'uid-1'),
          avatarPicker: () async => avatar,
        ),
      );

      await tester.tap(find.byKey(const Key('profile-setup-avatar-button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('profile-setup-display-name-field')),
        'Alex KAFU',
      );
      await tester.enterText(
        find.byKey(const Key('profile-setup-username-field')),
        'alex',
      );
      await tester.ensureVisible(
        find.byKey(const Key('profile-setup-submit-button')),
      );
      await tester.tap(find.byKey(const Key('profile-setup-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile-setup-error-banner')), findsNothing);
      verify(
        () => repository.updateProfile(
          uid: 'uid-1',
          displayName: 'Alex KAFU',
          username: 'alex',
          birthday: null,
          clearBirthday: true,
          avatar: avatar,
        ),
      ).called(1);
    });
  });
}
