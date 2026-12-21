import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/group/providers/group_providers.dart';
import 'package:kafu/features/group/repositories/group_repository.dart';
import 'package:kafu/features/group/screens/create_group_screen.dart';
import 'package:kafu/features/group/screens/group_gate_screen.dart';
import 'package:kafu/features/group/screens/join_group_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockGroupRepository extends Mock implements GroupRepository {}

// Minimal valid 1x1 transparent PNG bytes for avatar preview tests.
final Uint8List _tinyPngBytes = Uint8List.fromList(<int>[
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

Widget _wrapScreen(
  Widget child, {
  required _MockGroupRepository repository,
  GroupAvatarPicker? avatarPicker,
}) {
  return ProviderScope(
    overrides: [
      groupRepositoryProvider.overrideWithValue(repository),
      if (avatarPicker != null)
        groupAvatarPickerProvider.overrideWithValue(avatarPicker),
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

void main() {
  late _MockGroupRepository repository;

  setUpAll(() {
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    repository = _MockGroupRepository();
  });

  group('GroupGateScreen', () {
    testWidgets(
      'renders logo, actions, and navigates to create/join/settings',
      (tester) async {
        final router = GoRouter(
          initialLocation: AppRoutes.groupGate,
          routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.groupGate,
              builder: (_, _) => const GroupGateScreen(),
            ),
            GoRoute(
              path: AppRoutes.groupCreate,
              builder: (_, _) => const Scaffold(body: Text('CREATE-TARGET')),
            ),
            GoRoute(
              path: AppRoutes.groupJoin,
              builder: (_, _) => const Scaffold(body: Text('JOIN-TARGET')),
            ),
            GoRoute(
              path: AppRoutes.settings,
              builder: (_, _) => const Scaffold(body: Text('SETTINGS-TARGET')),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp.router(
              theme: KafuTheme.dark(),
              locale: const Locale('de'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Deine KAFU-Gruppe'), findsOneWidget);
        expect(find.text('Neue Gruppe erstellen'), findsOneWidget);
        expect(find.text('Per Einladungscode beitreten'), findsOneWidget);

        await tester.tap(find.byKey(const Key('group-gate-create-button')));
        await tester.pumpAndSettle();
        expect(find.text('CREATE-TARGET'), findsOneWidget);

        router.pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('group-gate-join-button')));
        await tester.pumpAndSettle();
        expect(find.text('JOIN-TARGET'), findsOneWidget);

        router.pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('group-gate-settings-button')));
        await tester.pumpAndSettle();
        expect(find.text('SETTINGS-TARGET'), findsOneWidget);
      },
    );
  });

  group('CreateGroupScreen', () {
    testWidgets(
      'validates empty name, shows loading state, and submits trimmed name',
      (tester) async {
        final completer = Completer<String>();
        when(() => repository.createGroup(name: 'KAFU Crew'))
            .thenAnswer((_) => completer.future);

        await tester.pumpWidget(
          _wrapScreen(const CreateGroupScreen(), repository: repository),
        );

        // Submit with blank name -> inline validation blocks request.
        await tester.tap(find.byKey(const Key('create-group-submit-button')));
        await tester.pumpAndSettle();
        expect(find.text('Bitte gib einen Gruppennamen ein.'), findsOneWidget);
        verifyNever(() => repository.createGroup(name: any(named: 'name')));

        // Enter valid name with spaces -> loading spinner while in flight.
        await tester.enterText(
          find.byKey(const Key('create-group-name-field')),
          '  KAFU Crew  ',
        );
        await tester.tap(find.byKey(const Key('create-group-submit-button')));
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        completer.complete('grp-1');
        await tester.pumpAndSettle();

        verify(() => repository.createGroup(name: 'KAFU Crew')).called(1);
      },
    );

    testWidgets('picks optional avatar and surfaces repository error', (
      tester,
    ) async {
      when(() => repository.createGroup(name: 'Sonntagsrunde'))
          .thenThrow(const NetworkFailure(debugCode: 'unavailable'));

      await tester.pumpWidget(
        _wrapScreen(
          const CreateGroupScreen(),
          repository: repository,
          avatarPicker: () async => PickedGroupImage(
            bytes: _tinyPngBytes,
            fileName: 'crew.png',
            contentType: 'image/png',
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('create-group-pick-avatar')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('create-group-clear-avatar')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('create-group-name-field')),
        'Sonntagsrunde',
      );
      await tester.tap(find.byKey(const Key('create-group-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('create-group-error-card')), findsOneWidget);
      expect(
        find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
        findsOneWidget,
      );
    });
  });

  group('JoinGroupScreen', () {
    testWidgets(
      'accepts invite URL, shows loading state, and displays 10-member full error',
      (tester) async {
        final completer = Completer<String>();
        when(
          () => repository.joinGroupByInvite(
            'https://kafu.app/join?code=InviteCode10',
          ),
        ).thenAnswer((_) => completer.future);

        await tester.pumpWidget(
          _wrapScreen(const JoinGroupScreen(), repository: repository),
        );

        await tester.enterText(
          find.byKey(const Key('join-group-code-field')),
          'https://kafu.app/join?code=InviteCode10',
        );
        await tester.tap(find.byKey(const Key('join-group-submit-button')));
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        completer.completeError(
          const GroupFullFailure(debugCode: 'group-full'),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('join-group-error-card')), findsOneWidget);
        expect(
          find.text('Diese Gruppe ist voll (maximal 10 Mitglieder).'),
          findsOneWidget,
        );
      },
    );

    testWidgets('displays expired/revoked invitation error cleanly', (
      tester,
    ) async {
      when(
        () => repository.joinGroupByInvite('EXPIRED_CODE'),
      ).thenThrow(const InvalidInvitationFailure(debugCode: 'invite-expired'));

      await tester.pumpWidget(
        _wrapScreen(const JoinGroupScreen(), repository: repository),
      );

      await tester.enterText(
        find.byKey(const Key('join-group-code-field')),
        'EXPIRED_CODE',
      );
      await tester.tap(find.byKey(const Key('join-group-submit-button')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Dieser Einladungscode ist ungültig, abgelaufen oder wurde widerrufen.',
        ),
        findsOneWidget,
      );
    });
  });
}
