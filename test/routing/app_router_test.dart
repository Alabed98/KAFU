import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/app.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/features/auth/screens/login_screen.dart';
import 'package:kafu/features/auth/screens/splash_screen.dart';
import 'package:kafu/features/chat/screens/chat_room_screen.dart';
import 'package:kafu/features/events/screens/event_detail_screen.dart';
import 'package:kafu/features/events/screens/event_form_screen.dart';
import 'package:kafu/features/football/screens/football_match_detail_screen.dart';
import 'package:kafu/features/kafu/screens/member_profile_screen.dart';
import 'package:kafu/features/notifications/screens/notification_settings_screen.dart';
import 'package:kafu/features/notifications/screens/notifications_screen.dart';
import 'package:kafu/features/settings/screens/settings_screen.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/activity_providers.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/event_providers.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/providers/poll_providers.dart';
import 'package:kafu/routing/app_router.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/widgets/kafu_app_shell.dart';
import 'package:material_ui/material_ui.dart';

UserProfile _sampleProfile({
  String? activeGroupId,
  String username = 'alex',
  String displayName = 'Alex KAFU',
}) {
  final now = DateTime.utc(2026, 12, 8, 12, 0);
  return UserProfile(
    uid: 'user-1',
    username: username,
    displayName: displayName,
    activeGroupId: activeGroupId,
    createdAt: now,
    updatedAt: now,
  );
}

Group _sampleGroup() {
  final now = DateTime.utc(2026, 12, 8, 12, 0);
  return Group(
    id: 'group-1',
    name: 'KAFU Crew',
    createdBy: 'user-1',
    memberCount: 2,
    createdAt: now,
    updatedAt: now,
  );
}

List<GroupMember> _sampleMembers() {
  final now = DateTime.utc(2026, 12, 8, 12, 0);
  return <GroupMember>[
    GroupMember(
      uid: 'user-1',
      role: GroupMemberRole.admin,
      displayName: 'Alex KAFU',
      username: 'alex',
      joinedAt: now,
    ),
    GroupMember(
      uid: 'user-2',
      role: GroupMemberRole.member,
      displayName: 'Sam',
      username: 'sam',
      joinedAt: now,
    ),
  ];
}

ChatRoom _sampleMainChat() {
  final now = DateTime.utc(2026, 12, 9, 12, 0);
  return ChatRoom(
    id: AppConstants.groupMainChatId,
    groupId: 'group-1',
    type: ChatRoomType.group,
    participantIds: const <String>[],
    title: 'KAFU Crew',
    lastMessagePreview: 'Hallo zusammen!',
    lastMessageAt: now,
    lastMessageSenderId: 'user-1',
    createdAt: now,
    updatedAt: now,
  );
}

GroupEvent _sampleEvent() {
  final now = DateTime.utc(2026, 12, 9, 12, 0);
  return GroupEvent(
    id: 'evt-42',
    groupId: 'group-1',
    title: 'Stammtisch',
    description: 'Gemütlicher Abend',
    category: EventCategory.bar,
    startAt: DateTime.utc(2026, 12, 20, 19, 0),
    location: 'Altstadt',
    createdBy: 'user-1',
    createdByName: 'Alex KAFU',
    createdAt: now,
    updatedAt: now,
  );
}

/// Mutable session used to simulate the auth session resolving over time.
class _TestSession extends Notifier<AppSessionState> {
  @override
  AppSessionState build() => const AppSessionState.loading();

  void emit(AppSessionState session) => state = session;
}

final _testSessionProvider = NotifierProvider<_TestSession, AppSessionState>(
  _TestSession.new,
);

AppSessionState _authenticatedSession(Group group) {
  return AppSessionState.authenticated(
    uid: 'user-1',
    profile: _sampleProfile(activeGroupId: group.id),
    activeGroupId: group.id,
  );
}

List<dynamic> _authenticatedOverrides({
  required Group group,
  required List<GroupMember> members,
  required ChatRoom mainChat,
  required GroupEvent event,
  List<AppNotification> notifications = const <AppNotification>[],
  bool includeSession = true,
}) {
  return <dynamic>[
    if (includeSession)
      appSessionProvider.overrideWithValue(_authenticatedSession(group)),
    activeGroupProvider.overrideWith((ref) => Stream<Group?>.value(group)),
    activeGroupMembersProvider.overrideWith(
      (ref) => Stream<List<GroupMember>>.value(members),
    ),
    groupInvitationsProvider(group.id).overrideWith((ref) async => const []),
    activeGroupMainChatProvider.overrideWith(
      (ref) => Stream<ChatRoom?>.value(mainChat),
    ),
    activePrivateChatsProvider.overrideWith(
      (ref) => Stream<List<ChatRoom>>.value(const <ChatRoom>[]),
    ),
    chatRoomStreamProvider(AppConstants.groupMainChatId)
        .overrideWith((ref) => Stream<ChatRoom?>.value(mainChat)),
    chatLatestMessagesProvider(AppConstants.groupMainChatId).overrideWith(
      (ref) => Stream<PagedResult<ChatMessage>>.value(
        const PagedResult<ChatMessage>(items: <ChatMessage>[], hasMore: false),
      ),
    ),
    activeGroupEventsProvider.overrideWith(
      (ref) => Stream<List<GroupEvent>>.value(<GroupEvent>[event]),
    ),
    eventStreamProvider(event.id)
        .overrideWith((ref) => Stream<GroupEvent?>.value(event)),
    eventResponsesStreamProvider(
      event.id,
    ).overrideWith((ref) => Stream<List<EventRsvp>>.value(const <EventRsvp>[])),
    eventCommentsStreamProvider(event.id).overrideWith(
      (ref) => Stream<List<EventComment>>.value(const <EventComment>[]),
    ),
    activeOpenPollsProvider.overrideWith(
      (ref) => Stream<List<GroupPoll>>.value(const <GroupPoll>[]),
    ),
    footballMatchesStreamProvider.overrideWith(
      (ref) => Stream<List<FootballMatch>>.value(const <FootballMatch>[]),
    ),
    footballStandingsStreamProvider.overrideWith(
      (ref) => Stream<List<FootballStandingTable>>.value(
        const <FootballStandingTable>[],
      ),
    ),
    activeOwnPredictionsProvider.overrideWith(
      (ref) =>
          Stream<List<FootballPrediction>>.value(const <FootballPrediction>[]),
    ),
    activeFootballLeaderboardsProvider.overrideWith(
      (ref) => Stream<List<FootballLeaderboard>>.value(
        const <FootballLeaderboard>[],
      ),
    ),
    activeFootballChallengesProvider.overrideWith(
      (ref) =>
          Stream<List<FootballChallenge>>.value(const <FootballChallenge>[]),
    ),
    notificationSettingsStreamProvider.overrideWith(
      (ref) =>
          Stream<NotificationSettings>.value(NotificationSettings.defaults()),
    ),
    activeUserNotificationsProvider.overrideWith(
      (ref) => Stream<List<AppNotification>>.value(notifications),
    ),
    activeLatestActivitiesProvider.overrideWith(
      (ref) => Stream<PagedResult<ActivityItem>>.value(
        const PagedResult<ActivityItem>(
          items: <ActivityItem>[],
          hasMore: false,
        ),
      ),
    ),
    userProfileStreamProvider('user-2').overrideWith(
      (ref) => Stream<UserProfile?>.value(
        UserProfile(
          uid: 'user-2',
          username: 'sam',
          displayName: 'Sam',
          activeGroupId: group.id,
          createdAt: DateTime.utc(2026, 12, 8, 12, 0),
          updatedAt: DateTime.utc(2026, 12, 8, 12, 0),
        ),
      ),
    ),
  ];
}

void main() {
  group('appSessionProvider (live stream derivation)', () {
    test('derives loading while auth stream is loading', () {
      final container = ProviderContainer(
        overrides: [
          authUidStreamProvider.overrideWithValue(
            const AsyncLoading<String?>(),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(appSessionProvider),
        const AppSessionState.loading(),
      );
    });

    test('derives unauthenticated when auth stream emits null', () {
      final container = ProviderContainer(
        overrides: [
          authUidStreamProvider.overrideWithValue(
            const AsyncData<String?>(null),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(appSessionProvider),
        const AppSessionState.unauthenticated(),
      );
    });

    test('derives needsProfile when profile is missing or incomplete', () {
      final incomplete = _sampleProfile(username: '', displayName: '');
      final container = ProviderContainer(
        overrides: [
          authUidStreamProvider.overrideWithValue(
            const AsyncData<String?>('user-1'),
          ),
          userProfileStreamProvider('user-1')
              .overrideWithValue(AsyncData<UserProfile?>(incomplete)),
        ],
      );
      addTearDown(container.dispose);

      final session = container.read(appSessionProvider);
      expect(session.status, AppSessionStatus.needsProfile);
      expect(session.uid, 'user-1');
    });

    test(
      'derives needsGroup when profile is complete without activeGroupId',
      () {
        final profile = _sampleProfile();
        final container = ProviderContainer(
          overrides: [
            authUidStreamProvider.overrideWithValue(
              const AsyncData<String?>('user-1'),
            ),
            userProfileStreamProvider('user-1')
                .overrideWithValue(AsyncData<UserProfile?>(profile)),
          ],
        );
        addTearDown(container.dispose);

        final session = container.read(appSessionProvider);
        expect(session.status, AppSessionStatus.needsGroup);
        expect(session.profile, profile);
      },
    );

    test('derives authenticated when profile has activeGroupId', () {
      final profile = _sampleProfile(activeGroupId: 'group-1');
      final container = ProviderContainer(
        overrides: [
          authUidStreamProvider.overrideWithValue(
            const AsyncData<String?>('user-1'),
          ),
          userProfileStreamProvider('user-1')
              .overrideWithValue(AsyncData<UserProfile?>(profile)),
        ],
      );
      addTearDown(container.dispose);

      final session = container.read(appSessionProvider);
      expect(session.status, AppSessionStatus.authenticated);
      expect(session.activeGroupId, 'group-1');
    });
  });

  group('redirectForSession (pure guard logic)', () {
    test('redirects unauthenticated users to /login unless on auth routes', () {
      const unauth = AppSessionState.unauthenticated();

      expect(redirectForSession(unauth, AppRoutes.home), AppRoutes.login);
      expect(redirectForSession(unauth, AppRoutes.groupGate), AppRoutes.login);
      expect(redirectForSession(unauth, AppRoutes.settings), AppRoutes.login);
      expect(
        redirectForSession(unauth, AppRoutes.chatRoom('group_main')),
        AppRoutes.login,
      );
      expect(
        redirectForSession(unauth, AppRoutes.eventCreate),
        AppRoutes.login,
      );
      expect(
        redirectForSession(unauth, AppRoutes.eventDetail('evt-42')),
        AppRoutes.login,
      );
      expect(
        redirectForSession(unauth, AppRoutes.kafuMemberProfile('user-2')),
        AppRoutes.login,
      );
      expect(redirectForSession(unauth, AppRoutes.login), isNull);
      expect(redirectForSession(unauth, AppRoutes.register), isNull);
      expect(redirectForSession(unauth, AppRoutes.forgotPassword), isNull);
    });

    test('redirects authenticated users without profile to /profile-setup', () {
      const needsProfile = AppSessionState.needsProfile(uid: 'user-1');

      expect(
        redirectForSession(needsProfile, AppRoutes.home),
        AppRoutes.profileSetup,
      );
      expect(
        redirectForSession(needsProfile, AppRoutes.groupGate),
        AppRoutes.profileSetup,
      );
      expect(redirectForSession(needsProfile, AppRoutes.profileSetup), isNull);
    });

    test('redirects authenticated users without group to /group-gate', () {
      final needsGroup = AppSessionState.needsGroup(
        uid: 'user-1',
        profile: _sampleProfile(),
      );

      expect(
        redirectForSession(needsGroup, AppRoutes.home),
        AppRoutes.groupGate,
      );
      expect(
        redirectForSession(needsGroup, AppRoutes.chat),
        AppRoutes.groupGate,
      );
      expect(
        redirectForSession(needsGroup, AppRoutes.eventCreate),
        AppRoutes.groupGate,
      );
      expect(redirectForSession(needsGroup, AppRoutes.groupGate), isNull);
      expect(redirectForSession(needsGroup, AppRoutes.groupCreate), isNull);
      expect(redirectForSession(needsGroup, AppRoutes.groupJoin), isNull);
      expect(redirectForSession(needsGroup, AppRoutes.settings), isNull);
    });

    test('holds every location on /splash while the session is loading', () {
      const loading = AppSessionState.loading();

      expect(redirectForSession(loading, AppRoutes.splash), isNull);
      for (final location in <String>[
        AppRoutes.home,
        AppRoutes.settings,
        AppRoutes.settingsProfile,
        AppRoutes.chat,
        AppRoutes.chatRoom('group_main'),
        AppRoutes.events,
        AppRoutes.football,
        AppRoutes.kafu,
        AppRoutes.notifications,
        AppRoutes.login,
        AppRoutes.groupGate,
        AppRoutes.profileSetup,
      ]) {
        expect(
          redirectForSession(loading, location),
          AppRoutes.splash,
          reason: location,
        );
      }
    });

    test('moves away from /splash once the session has resolved', () {
      expect(
        redirectForSession(
          const AppSessionState.unauthenticated(),
          AppRoutes.splash,
        ),
        AppRoutes.login,
      );
      expect(
        redirectForSession(
          const AppSessionState.needsProfile(uid: 'user-1'),
          AppRoutes.splash,
        ),
        AppRoutes.profileSetup,
      );
      expect(
        redirectForSession(
          AppSessionState.needsGroup(uid: 'user-1', profile: _sampleProfile()),
          AppRoutes.splash,
        ),
        AppRoutes.groupGate,
      );
      expect(
        redirectForSession(_authenticatedSession(_sampleGroup()), '/splash'),
        AppRoutes.home,
      );
    });

    test('redirects authenticated members away from auth/gate to /home', () {
      final authed = AppSessionState.authenticated(
        uid: 'user-1',
        profile: _sampleProfile(activeGroupId: 'group-1'),
        activeGroupId: 'group-1',
      );

      expect(redirectForSession(authed, AppRoutes.login), AppRoutes.home);
      expect(redirectForSession(authed, AppRoutes.register), AppRoutes.home);
      expect(
        redirectForSession(authed, AppRoutes.profileSetup),
        AppRoutes.home,
      );
      expect(redirectForSession(authed, AppRoutes.groupGate), AppRoutes.home);
      expect(redirectForSession(authed, AppRoutes.home), isNull);
      expect(
        redirectForSession(authed, AppRoutes.chatRoom('group_main')),
        isNull,
      );
      expect(redirectForSession(authed, AppRoutes.eventCreate), isNull);
      expect(
        redirectForSession(authed, AppRoutes.eventDetail('evt-42')),
        isNull,
      );
      expect(redirectForSession(authed, AppRoutes.eventEdit('evt-42')), isNull);
      expect(redirectForSession(authed, AppRoutes.kafuGroupManagement), isNull);
      expect(
        redirectForSession(authed, AppRoutes.kafuMemberProfile('user-2')),
        isNull,
      );
      expect(
        redirectForSession(authed, AppRoutes.footballMatchDetail('match-1')),
        isNull,
      );
      expect(redirectForSession(authed, AppRoutes.notifications), isNull);
      expect(redirectForSession(authed, AppRoutes.settings), isNull);
      expect(
        redirectForSession(authed, AppRoutes.settingsNotifications),
        isNull,
      );
    });
  });

  group('AppRoutes.resolveDeepLinkRoute', () {
    test('accepts valid active Phase 1-3 routes', () {
      expect(AppRoutes.resolveDeepLinkRoute('/home'), AppRoutes.home);
      expect(
        AppRoutes.resolveDeepLinkRoute('/chat/group_main'),
        '/chat/group_main',
      );
      expect(
        AppRoutes.resolveDeepLinkRoute('/events/evt-42'),
        '/events/evt-42',
      );
      expect(
        AppRoutes.resolveDeepLinkRoute('/events/evt-42/edit'),
        '/events/evt-42/edit',
      );
      expect(AppRoutes.resolveDeepLinkRoute('/football'), AppRoutes.football);
      expect(
        AppRoutes.resolveDeepLinkRoute('/football/matches/m-12'),
        '/football/matches/m-12',
      );
      expect(
        AppRoutes.resolveDeepLinkRoute('/kafu/group-management'),
        AppRoutes.kafuGroupManagement,
      );
      expect(
        AppRoutes.resolveDeepLinkRoute('/kafu/members/u-2'),
        '/kafu/members/u-2',
      );
      expect(
        AppRoutes.resolveDeepLinkRoute('/notifications'),
        AppRoutes.notifications,
      );
      expect(
        AppRoutes.resolveDeepLinkRoute('/settings/notifications'),
        AppRoutes.settingsNotifications,
      );
    });

    test(
      'rejects excluded restaurant routes, external URLs, and traversal',
      () {
        expect(AppRoutes.resolveDeepLinkRoute(null), isNull);
        expect(AppRoutes.resolveDeepLinkRoute(''), isNull);
        expect(AppRoutes.resolveDeepLinkRoute('/restaurants'), isNull);
        expect(
          AppRoutes.resolveDeepLinkRoute('/restaurants/rounds/r-1'),
          isNull,
        );
        expect(AppRoutes.resolveDeepLinkRoute('https://evil.example'), isNull);
        expect(AppRoutes.resolveDeepLinkRoute('//evil.example/home'), isNull);
        expect(AppRoutes.resolveDeepLinkRoute('/events/../settings'), isNull);
        expect(AppRoutes.resolveDeepLinkRoute('/chat/group_main?x=1'), isNull);
        expect(AppRoutes.resolveDeepLinkRoute('/unknown/route'), isNull);
        expect(AppRoutes.resolveDeepLinkRoute(AppRoutes.splash), isNull);
      },
    );
  });

  group('KafuApp router widget tests', () {
    testWidgets(
      'loading session shows only the splash screen and blocks protected '
      'routes, then lands on /login when unauthenticated',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appSessionProvider.overrideWith(
              (ref) => ref.watch(_testSessionProvider),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KafuApp(),
          ),
        );
        // The loading indicator animates forever, so avoid pumpAndSettle.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final router = container.read(appRouterProvider);
        String currentPath() =>
            router.routerDelegate.currentConfiguration.uri.path;

        void expectOnlySplash() {
          expect(currentPath(), AppRoutes.splash);
          expect(find.byType(SplashScreen), findsOneWidget);
          expect(find.byType(KafuAppShell), findsNothing);
          expect(find.byType(NavigationBar), findsNothing);
          expect(
            find.byKey(const Key('shell-settings-avatar-button')),
            findsNothing,
          );
          expect(find.byType(SettingsScreen), findsNothing);
          expect(find.byType(LoginScreen), findsNothing);
        }

        expectOnlySplash();

        for (final location in <String>[
          AppRoutes.home,
          AppRoutes.settings,
          AppRoutes.chat,
          AppRoutes.kafu,
        ]) {
          router.go(location);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expectOnlySplash();
        }

        container
            .read(_testSessionProvider.notifier)
            .emit(const AppSessionState.unauthenticated());
        await tester.pumpAndSettle();

        expect(currentPath(), AppRoutes.login);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(SplashScreen), findsNothing);
        expect(find.byType(KafuAppShell), findsNothing);
      },
    );

    testWidgets('loading session lands on /home once authenticated', (
      tester,
    ) async {
      final group = _sampleGroup();
      final container = ProviderContainer(
        overrides: <dynamic>[
          appSessionProvider.overrideWith(
            (ref) => ref.watch(_testSessionProvider),
          ),
          ..._authenticatedOverrides(
            group: group,
            members: _sampleMembers(),
            mainChat: _sampleMainChat(),
            event: _sampleEvent(),
            includeSession: false,
          ),
        ].cast(),
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const KafuApp()),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final router = container.read(appRouterProvider);
      expect(router.routerDelegate.currentConfiguration.uri.path, '/splash');
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(KafuAppShell), findsNothing);

      container
          .read(_testSessionProvider.notifier)
          .emit(_authenticatedSession(group));
      await tester.pumpAndSettle();

      expect(router.routerDelegate.currentConfiguration.uri.path, '/home');
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(KafuAppShell), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('unauthenticated user is redirected to Login screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSessionProvider.overrideWithValue(
              const AppSessionState.unauthenticated(),
            ),
          ],
          child: const KafuApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Anmelden'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      // Navigate to register and verify RegisterScreen opens.
      await tester.tap(find.text('Noch kein Konto? Registrieren'));
      await tester.pumpAndSettle();
      expect(find.text('Konto erstellen'), findsOneWidget);
    });

    testWidgets('user without group is redirected to Group Gate screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSessionProvider.overrideWithValue(
              AppSessionState.needsGroup(
                uid: 'user-1',
                profile: _sampleProfile(),
              ),
            ),
          ],
          child: const KafuApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Deine KAFU-Gruppe'), findsOneWidget);
      expect(find.text('Neue Gruppe erstellen'), findsOneWidget);
      expect(find.text('Per Einladungscode beitreten'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets(
      'passes deep-link invite code query parameter to JoinGroupScreen',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appSessionProvider.overrideWithValue(
              AppSessionState.needsGroup(
                uid: 'user-1',
                profile: _sampleProfile(),
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KafuApp(),
          ),
        );
        await tester.pumpAndSettle();

        container
            .read(appRouterProvider)
            .go('${AppRoutes.groupJoin}?code=KAFU2026');
        await tester.pumpAndSettle();

        final field = tester.widget<TextFormField>(
          find.byKey(const Key('join-group-code-field')),
        );
        expect(field.controller?.text, 'KAFU2026');
      },
    );

    testWidgets('authenticated member sees 5-tab shell, preserves KAFU tab stack, '
        'and opens Settings via profile avatar', (tester) async {
      final group = _sampleGroup();
      final members = _sampleMembers();
      final mainChat = _sampleMainChat();
      final event = _sampleEvent();

      await tester.pumpWidget(
        ProviderScope(
          overrides: _authenticatedOverrides(
            group: group,
            members: members,
            mainChat: mainChat,
            event: event,
          ).cast(),
          child: const KafuApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Starts on Home tab with 5 bottom destinations.
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Hallo, Alex KAFU'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Events'), findsOneWidget);
      expect(find.text('Fußball'), findsOneWidget);
      expect(find.text('KAFU'), findsWidgets);

      // Open KAFU tab and navigate to nested Group Management screen.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('KAFU'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('KAFU Crew'), findsWidgets);

      await tester.tap(
        find.byKey(const Key('kafu-open-group-management-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gruppenverwaltung'), findsOneWidget);

      // Switch to Chat tab and verify real Phase 2 Chat screen.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Chat'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gruppenchat'), findsWidgets);

      // Return to KAFU tab and verify nested Group Management stack persisted.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('KAFU'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gruppenverwaltung'), findsOneWidget);

      // Open Settings via top-right profile avatar button.
      await tester.tap(find.byKey(const Key('shell-settings-avatar-button')));
      await tester.pumpAndSettle();
      expect(find.text('Einstellungen'), findsOneWidget);
      expect(find.text('Profil bearbeiten'), findsOneWidget);
      expect(find.text('Passwort ändern'), findsOneWidget);
    });

    testWidgets(
      'KafuAppShell shows notifications bell button and unread count badge',
      (tester) async {
        final now = DateTime.utc(2026, 12, 9, 12, 0);
        final unreadNotification = AppNotification(
          id: 'n-1',
          groupId: 'group-1',
          recipientUid: 'user-1',
          actorId: 'user-2',
          category: NotificationCategory.matchKickoff,
          title: 'Anpfiff in Kürze',
          body: 'Gib jetzt deinen Tipp ab!',
          targetRoute: '/football/matches/m-1',
          isRead: false,
          createdAt: now,
          updatedAt: now,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: _authenticatedOverrides(
              group: _sampleGroup(),
              members: _sampleMembers(),
              mainChat: _sampleMainChat(),
              event: _sampleEvent(),
              notifications: <AppNotification>[unreadNotification],
            ).cast(),
            child: const KafuApp(),
          ),
        );
        await tester.pumpAndSettle();

        final bellFinder = find.byKey(const Key('shell-notifications-button'));
        expect(bellFinder, findsOneWidget);
        final bellSize = tester.getSize(bellFinder);
        expect(bellSize.width, greaterThanOrEqualTo(48));
        expect(bellSize.height, greaterThanOrEqualTo(48));

        expect(
          find.byKey(const Key('shell-notifications-unread-badge')),
          findsOneWidget,
        );
        expect(find.text('1'), findsOneWidget);

        // Tapping the bell opens NotificationsScreen.
        await tester.tap(bellFinder);
        await tester.pumpAndSettle();
        expect(find.byType(NotificationsScreen), findsOneWidget);
      },
    );

    testWidgets(
      'wires Phase 3 routes: /football/matches/:matchId, /notifications, '
      'and /settings/notifications',
      (tester) async {
        final container = ProviderContainer(
          overrides: _authenticatedOverrides(
            group: _sampleGroup(),
            members: _sampleMembers(),
            mainChat: _sampleMainChat(),
            event: _sampleEvent(),
          ).cast(),
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KafuApp(),
          ),
        );
        await tester.pumpAndSettle();

        final router = container.read(appRouterProvider);

        // 1. /football/matches/:matchId -> FootballMatchDetailScreen
        router.go(AppRoutes.footballMatchDetail('demo_bl_15_1'));
        await tester.pumpAndSettle();
        final matchDetail = tester.widget<FootballMatchDetailScreen>(
          find.byType(FootballMatchDetailScreen),
        );
        expect(matchDetail.matchId, 'demo_bl_15_1');

        // 2. /notifications -> NotificationsScreen
        router.go(AppRoutes.notifications);
        await tester.pumpAndSettle();
        expect(find.byType(NotificationsScreen), findsOneWidget);

        // 3. /settings/notifications -> NotificationSettingsScreen
        router.go(AppRoutes.settingsNotifications);
        await tester.pumpAndSettle();
        expect(find.byType(NotificationSettingsScreen), findsOneWidget);
      },
    );

    testWidgets(
      'wires Phase 2 sub-routes: /chat/:chatId, /events/create, /events/:id, '
      '/events/:id/edit, and /kafu/members/:uid',
      (tester) async {
        final group = _sampleGroup();
        final members = _sampleMembers();
        final mainChat = _sampleMainChat();
        final event = _sampleEvent();

        final container = ProviderContainer(
          overrides: _authenticatedOverrides(
            group: group,
            members: members,
            mainChat: mainChat,
            event: event,
          ).cast(),
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KafuApp(),
          ),
        );
        await tester.pumpAndSettle();

        final router = container.read(appRouterProvider);

        // 1. /chat/:chatId -> ChatRoomScreen
        router.go(AppRoutes.chatRoom(AppConstants.groupMainChatId));
        await tester.pumpAndSettle();
        final chatRoom = tester.widget<ChatRoomScreen>(
          find.byType(ChatRoomScreen),
        );
        expect(chatRoom.chatId, AppConstants.groupMainChatId);

        // 2. /events/create -> EventFormScreen(eventId: null), MUST NOT match :eventId
        router.go(AppRoutes.eventCreate);
        await tester.pumpAndSettle();
        expect(find.byType(EventDetailScreen), findsNothing);
        final createForm = tester.widget<EventFormScreen>(
          find.byType(EventFormScreen),
        );
        expect(createForm.eventId, isNull);

        // 3. /events/:eventId -> EventDetailScreen
        router.go(AppRoutes.eventDetail(event.id));
        await tester.pumpAndSettle();
        final detailScreen = tester.widget<EventDetailScreen>(
          find.byType(EventDetailScreen),
        );
        expect(detailScreen.eventId, event.id);

        // 4. /events/:eventId/edit -> EventFormScreen(eventId: event.id)
        router.go(AppRoutes.eventEdit(event.id));
        await tester.pumpAndSettle();
        final editForm = tester.widget<EventFormScreen>(
          find.byType(EventFormScreen),
        );
        expect(editForm.eventId, event.id);

        // 5. /kafu/members/:uid -> MemberProfileScreen
        router.go(AppRoutes.kafuMemberProfile('user-2'));
        await tester.pumpAndSettle();
        final memberProfile = tester.widget<MemberProfileScreen>(
          find.byType(MemberProfileScreen),
        );
        expect(memberProfile.memberUid, 'user-2');
      },
    );
  });
}
