import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/kafu/screens/kafu_tab_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockGroupRepository extends Mock implements GroupRepository {}

AppSessionState _session({String? activeGroupId = 'grp-1'}) {
  final now = DateTime.utc(2026, 12, 8, 12, 0);
  final profile = UserProfile(
    uid: 'uid-1',
    username: 'alex',
    displayName: 'Alex',
    activeGroupId: activeGroupId,
    createdAt: now,
    updatedAt: now,
  );
  if (activeGroupId == null) {
    return AppSessionState.needsGroup(uid: 'uid-1', profile: profile);
  }
  return AppSessionState.authenticated(
    uid: 'uid-1',
    profile: profile,
    activeGroupId: activeGroupId,
  );
}

Widget _wrapTab({
  required _MockGroupRepository repository,
  required AppSessionState session,
}) {
  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(session),
      groupRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp(
      theme: KafuTheme.dark(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: KafuTabScreen()),
    ),
  );
}

void main() {
  late _MockGroupRepository repository;

  setUp(() {
    repository = _MockGroupRepository();
    when(() => repository.watchGroupMembers('grp-1')).thenAnswer(
      (_) => Stream<List<GroupMember>>.value(<GroupMember>[
        GroupMember(
          uid: 'uid-1',
          role: GroupMemberRole.admin,
          displayName: 'Alex',
          username: 'alex',
          joinedAt: DateTime.utc(2026, 12, 8, 12, 0),
        ),
        GroupMember(
          uid: 'uid-2',
          role: GroupMemberRole.member,
          displayName: 'Mika',
          username: 'mika',
          joinedAt: DateTime.utc(2026, 12, 8, 12, 5),
        ),
      ]),
    );
  });

  testWidgets('renders loading, success group card, and honest Phase 4 notes', (
    tester,
  ) async {
    final controller = StreamController<Group?>();
    addTearDown(controller.close);
    when(() => repository.watchGroup('grp-1'))
        .thenAnswer((_) => controller.stream);

    await tester.pumpWidget(
      _wrapTab(repository: repository, session: _session()),
    );

    // Loading state.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Success state.
    final now = DateTime.utc(2026, 12, 8, 12, 0);
    controller.add(
      Group(
        id: 'grp-1',
        name: 'Freundeskreis',
        createdBy: 'uid-1',
        memberCount: 6,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('kafu-active-group-card')), findsOneWidget);
    expect(find.text('Freundeskreis'), findsOneWidget);
    expect(find.text('6 von 10 Mitgliedern'), findsOneWidget);
    expect(
      find.byKey(const Key('kafu-open-group-management-button')),
      findsOneWidget,
    );
    expect(find.text('KAFU-Kasse'), findsOneWidget);
    expect(find.text('Erinnerungsalbum'), findsOneWidget);
    expect(find.text('Geburtstage'), findsOneWidget);
    expect(find.text('Statistiken'), findsOneWidget);
  });

  testWidgets('renders error state with retry button when stream fails', (
    tester,
  ) async {
    when(() => repository.watchGroup('grp-1')).thenAnswer(
      (_) => Stream<Group?>.error(const NetworkFailure(debugCode: 'offline')),
    );

    await tester.pumpWidget(
      _wrapTab(repository: repository, session: _session()),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
      findsOneWidget,
    );
    expect(find.text('Erneut versuchen'), findsOneWidget);
  });

  testWidgets('renders empty state when active group is missing', (
    tester,
  ) async {
    when(() => repository.watchGroup('grp-1'))
        .thenAnswer((_) => Stream<Group?>.value(null));

    await tester.pumpWidget(
      _wrapTab(repository: repository, session: _session()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Deine KAFU-Gruppe'), findsOneWidget);
  });

  testWidgets('tapping a member tile navigates to member profile route', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 8, 12, 0);
    when(() => repository.watchGroup('grp-1')).thenAnswer(
      (_) => Stream<Group?>.value(
        Group(
          id: 'grp-1',
          name: 'Freundeskreis',
          createdBy: 'uid-1',
          memberCount: 2,
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );

    final navigated = <String>[];
    final router = GoRouter(
      initialLocation: AppRoutes.kafu,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.kafu,
          builder: (_, _) => const Scaffold(body: KafuTabScreen()),
          routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.kafuMemberProfileSegment,
              builder: (_, state) {
                navigated.add(state.uri.toString());
                return Scaffold(
                  body: Text('MEMBER_${state.pathParameters['uid']}'),
                );
              },
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSessionProvider.overrideWithValue(_session()),
          groupRepositoryProvider.overrideWithValue(repository),
        ],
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

    final tile = find.byKey(const Key('kafu-member-tile-uid-2'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(find.text('MEMBER_uid-2'), findsOneWidget);
    expect(navigated.last, AppRoutes.kafuMemberProfile('uid-2'));
  });
}
