import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/home/screens/home_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/activity_providers.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/event_providers.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/providers/poll_providers.dart';
import 'package:kafu/repositories/activity_repository.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:kafu/widgets/kafu_logo.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockActivityRepository extends Mock implements ActivityRepository {}

final DateTime _nowUtc = DateTime.utc(2026, 12, 9, 14, 0);

AppSessionState _sampleSession() {
  return AppSessionState.authenticated(
    uid: 'uid-1',
    profile: UserProfile(
      uid: 'uid-1',
      username: 'alex',
      displayName: 'Alex KAFU',
      activeGroupId: 'grp-1',
      createdAt: _nowUtc,
      updatedAt: _nowUtc,
    ),
    activeGroupId: 'grp-1',
  );
}

Group _sampleGroup({int memberCount = 7}) {
  return Group(
    id: 'grp-1',
    name: 'Stammtisch Nord',
    createdBy: 'uid-1',
    memberCount: memberCount,
    createdAt: _nowUtc,
    updatedAt: _nowUtc,
  );
}

GroupEvent _sampleEvent() {
  return GroupEvent(
    id: 'evt-42',
    groupId: 'grp-1',
    title: 'Freitagabend in der Bar',
    description: 'Gemütlicher Abend',
    category: EventCategory.bar,
    startAt: DateTime.utc(2099, 5, 16, 18, 30),
    location: 'Hafenbar',
    createdBy: 'uid-1',
    createdByName: 'Alex KAFU',
    createdAt: _nowUtc,
    updatedAt: _nowUtc,
  );
}

ChatRoom _sampleGroupChat({String? preview}) {
  return ChatRoom(
    id: AppConstants.groupMainChatId,
    groupId: 'grp-1',
    type: ChatRoomType.group,
    participantIds: const <String>['uid-1', 'uid-2'],
    lastMessagePreview: preview,
    lastMessageAt: preview == null ? null : DateTime.utc(2026, 12, 9, 13, 45),
    lastMessageSenderId: preview == null ? null : 'uid-2',
    createdAt: _nowUtc,
    updatedAt: _nowUtc,
  );
}

GroupPoll _samplePoll() {
  return GroupPoll(
    id: 'poll-1',
    groupId: 'grp-1',
    chatId: AppConstants.groupMainChatId,
    question: 'Wohin gehen wir am Samstag?',
    options: const <PollOption>[
      PollOption(id: 'opt-1', label: 'Altstadt'),
      PollOption(id: 'opt-2', label: 'Brauhaus'),
    ],
    createdBy: 'uid-2',
    createdAt: _nowUtc,
    updatedAt: _nowUtc,
  );
}

ActivityItem _sampleActivity({
  String id = 'act-1',
  ActivityType type = ActivityType.eventCreated,
  String title = 'Neues Event: Freitagabend in der Bar',
  String? subtitle = 'Hafenbar',
  String? targetRoute = '/events/evt-42',
  DateTime? createdAt,
}) {
  return ActivityItem(
    id: id,
    groupId: 'grp-1',
    type: type,
    actorId: 'uid-2',
    actorDisplayName: 'Mika',
    title: title,
    subtitle: subtitle,
    targetId: 'evt-42',
    targetRoute: targetRoute,
    createdAt: createdAt ?? _nowUtc,
  );
}

FootballMatch _sampleMatch({
  String id = 'match-1',
  String competitionId = AppConstants.footballCompetitionBundesliga,
  String competitionName = 'Bundesliga',
  int matchday = 15,
  String homeTeam = 'Eintracht Frankfurt',
  String awayTeam = 'VfB Stuttgart',
  String source = 'api',
}) {
  return FootballMatch(
    id: id,
    competitionId: competitionId,
    competitionName: competitionName,
    season: '2026/27',
    matchday: matchday,
    homeTeam: homeTeam,
    awayTeam: awayTeam,
    kickoffAt: DateTime.utc(2099, 5, 17, 13, 30),
    status: FootballMatchStatus.scheduled,
    source: source,
    updatedAt: _nowUtc,
  );
}

Widget _buildHomeApp({
  required AsyncValue<Group?> groupValue,
  AsyncValue<List<GroupEvent>>? eventsValue,
  AsyncValue<ChatRoom?>? groupChatValue,
  AsyncValue<List<GroupPoll>>? openPollsValue,
  AsyncValue<List<FootballMatch>>? upcomingMatchesValue,
  bool isFootballDemoMode = false,
  AsyncValue<PagedResult<ActivityItem>>? activitiesValue,
  ActivityRepository? activityRepository,
  List<String>? navigatedRoutes,
}) {
  final routesLog = navigatedRoutes ?? <String>[];
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.home,
        builder: (_, _) => const Scaffold(body: HomeScreen()),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (_, state) {
          routesLog.add(state.uri.toString());
          return const Scaffold(body: Text('ROUTE_SETTINGS'));
        },
      ),
      GoRoute(
        path: AppRoutes.eventCreate,
        builder: (_, state) {
          routesLog.add(state.uri.toString());
          return const Scaffold(body: Text('ROUTE_EVENT_CREATE'));
        },
      ),
      GoRoute(
        path: AppRoutes.eventDetailPattern,
        builder: (_, state) {
          routesLog.add(state.uri.toString());
          return Scaffold(
            body: Text('ROUTE_EVENT_${state.pathParameters['eventId']}'),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.chatRoomPattern,
        builder: (_, state) {
          routesLog.add(state.uri.toString());
          return Scaffold(
            body: Text('ROUTE_CHAT_${state.pathParameters['chatId']}'),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.football,
        builder: (_, state) {
          routesLog.add(state.uri.toString());
          return const Scaffold(body: Text('ROUTE_FOOTBALL'));
        },
      ),
      GoRoute(
        path: AppRoutes.footballMatchDetailPattern,
        builder: (_, state) {
          routesLog.add(state.uri.toString());
          return Scaffold(
            body: Text(
              'ROUTE_FOOTBALL_MATCH_${state.pathParameters['matchId']}',
            ),
          );
        },
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(_sampleSession()),
      activeGroupProvider.overrideWithValue(groupValue),
      activeGroupEventsProvider.overrideWithValue(
        eventsValue ?? const AsyncData<List<GroupEvent>>(<GroupEvent>[]),
      ),
      activeGroupMainChatProvider.overrideWithValue(
        groupChatValue ?? const AsyncData<ChatRoom?>(null),
      ),
      activeOpenPollsProvider.overrideWithValue(
        openPollsValue ?? const AsyncData<List<GroupPoll>>(<GroupPoll>[]),
      ),
      effectiveUpcomingFootballMatchesProvider.overrideWithValue(
        upcomingMatchesValue ??
            const AsyncData<List<FootballMatch>>(<FootballMatch>[]),
      ),
      isFootballDemoModeProvider.overrideWithValue(isFootballDemoMode),
      if (activityRepository != null)
        activityRepositoryProvider.overrideWithValue(activityRepository)
      else
        activeLatestActivitiesProvider.overrideWithValue(
          activitiesValue ??
              const AsyncData<PagedResult<ActivityItem>>(
                PagedResult<ActivityItem>(
                  items: <ActivityItem>[],
                  hasMore: false,
                ),
              ),
        ),
    ],
    child: MaterialApp.router(
      theme: KafuTheme.dark(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  group('HomeScreen 4 core states', () {
    testWidgets('renders loading state when active group is loading', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildHomeApp(groupValue: const AsyncLoading<Group?>()),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Wird geladen…'), findsOneWidget);
    });

    testWidgets('renders empty state when active group is null', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildHomeApp(groupValue: const AsyncData<Group?>(null)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Deine KAFU-Gruppe'), findsOneWidget);
    });

    testWidgets('renders error state with retry button when group fails', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildHomeApp(
          groupValue: const AsyncError<Group?>(
            NetworkFailure(debugCode: 'offline'),
            StackTrace.empty,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
        findsOneWidget,
      );
      expect(find.text('Erneut versuchen'), findsOneWidget);
    });
  });

  group('HomeScreen header, quick actions & ADR-004 honesty', () {
    testWidgets(
      'displays greeting, KafuLogo, group name, member count, >=48px avatar -> settings, '
      'working Phase 2 quick actions, and NO dead Phase 3 buttons',
      (tester) async {
        final routes = <String>[];
        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup(memberCount: 7)),
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        // HOME-1: Header content.
        expect(find.byType(KafuLogo), findsOneWidget);
        expect(find.text('Hallo, Alex KAFU'), findsOneWidget);
        expect(find.text('Stammtisch Nord'), findsOneWidget);
        expect(find.text('7 von 10 Mitgliedern'), findsOneWidget);

        // Avatar touch target >= 48x48 and navigates to /settings.
        final avatarFinder = find.byKey(
          const Key('home-profile-avatar-button'),
        );
        final avatarSize = tester.getSize(avatarFinder);
        expect(avatarSize.width, greaterThanOrEqualTo(48));
        expect(avatarSize.height, greaterThanOrEqualTo(48));

        // HOME-3 + ADR-004: Working Phase 1-3 quick actions, NO restaurant button.
        expect(find.text('Treffen erstellen'), findsOneWidget);
        expect(find.text('Nachricht schreiben'), findsOneWidget);
        expect(find.text('Tipp abgeben'), findsOneWidget);
        expect(find.text('Restaurant vorschlagen'), findsNothing);
        expect(find.byKey(const Key('home-phase3-note')), findsNothing);

        // Tap avatar -> /settings.
        await tester.tap(avatarFinder);
        await tester.pumpAndSettle();
        expect(find.text('ROUTE_SETTINGS'), findsOneWidget);
        expect(routes.last, AppRoutes.settings);
      },
    );

    testWidgets(
      'quick action "Treffen erstellen" navigates to /events/create',
      (tester) async {
        final routes = <String>[];
        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('home-quick-action-create-event')),
        );
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_EVENT_CREATE'), findsOneWidget);
        expect(routes.last, AppRoutes.eventCreate);
      },
    );

    testWidgets(
      'quick action "Nachricht schreiben" navigates to group main chat',
      (tester) async {
        final routes = <String>[];
        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('home-quick-action-write-message')),
        );
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_CHAT_group_main'), findsOneWidget);
        expect(routes.last, AppRoutes.chatRoom(AppConstants.groupMainChatId));
      },
    );

    testWidgets('quick action "Tipp abgeben" navigates to /football', (
      tester,
    ) async {
      final routes = <String>[];
      await tester.pumpWidget(
        _buildHomeApp(
          groupValue: AsyncData<Group?>(_sampleGroup()),
          navigatedRoutes: routes,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('home-quick-action-submit-prediction')),
      );
      await tester.pumpAndSettle();

      expect(find.text('ROUTE_FOOTBALL'), findsOneWidget);
      expect(routes.last, AppRoutes.football);
    });
  });

  group('HomeScreen overview cards (HOME-2)', () {
    testWidgets('renders designed empty states for event, chat, polls & feed', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildHomeApp(groupValue: AsyncData<Group?>(_sampleGroup())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kein Event geplant'), findsOneWidget);
      expect(find.text('Noch keine Nachrichten'), findsOneWidget);
      expect(find.text('Keine offenen Umfragen'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home-upcoming-matches-empty')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Keine anstehenden Spiele'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home-activity-empty')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Noch keine Aktivitäten'), findsOneWidget);
    });

    testWidgets(
      'renders Upcoming Matches loading and error states cleanly (HOME-2)',
      (tester) async {
        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            upcomingMatchesValue: const AsyncLoading<List<FootballMatch>>(),
          ),
        );
        await tester.pump();

        await tester.scrollUntilVisible(
          find.byKey(const Key('home-upcoming-matches-loading')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(
          find.byKey(const Key('home-upcoming-matches-loading')),
          findsOneWidget,
        );

        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            upcomingMatchesValue: const AsyncError<List<FootballMatch>>(
              NetworkFailure(debugCode: 'matches-offline'),
              StackTrace.empty,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('home-upcoming-matches-error')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('home-upcoming-matches-retry-button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders Upcoming Matches with Demo badge when in demo mode and navigates on tap',
      (tester) async {
        final match = _sampleMatch(id: 'demo_bl_15_1', source: 'demo');
        final expectedKickoff = DateFormat('dd.MM.yyyy, HH:mm')
            .format(match.localKickoffAt);
        final routes = <String>[];

        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            upcomingMatchesValue: AsyncData<List<FootballMatch>>(
              <FootballMatch>[match],
            ),
            isFootballDemoMode: true,
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        final matchRow = find.byKey(
          const Key('home-upcoming-match-demo_bl_15_1'),
        );
        await tester.scrollUntilVisible(
          matchRow,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home-upcoming-matches-demo-badge')),
          findsOneWidget,
        );
        expect(find.text('DEMO-MODUS'), findsOneWidget);
        expect(find.text('Bundesliga · Spieltag 15'), findsOneWidget);
        expect(
          find.text('Eintracht Frankfurt – VfB Stuttgart'),
          findsOneWidget,
        );
        expect(find.text(expectedKickoff), findsOneWidget);

        await tester.tap(matchRow);
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_FOOTBALL_MATCH_demo_bl_15_1'), findsOneWidget);
        expect(routes.last, AppRoutes.footballMatchDetail('demo_bl_15_1'));
      },
    );

    testWidgets(
      'renders Next Event with local time, category, location and opens event detail on tap',
      (tester) async {
        final event = _sampleEvent();
        final expectedLocalTime = DateFormat('dd.MM.yyyy, HH:mm')
            .format(event.localStartAt);
        final routes = <String>[];

        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            eventsValue: AsyncData<List<GroupEvent>>(<GroupEvent>[event]),
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Freitagabend in der Bar'), findsOneWidget);
        expect(find.text('Bar'), findsOneWidget);
        expect(find.text('Hafenbar'), findsOneWidget);
        expect(find.text(expectedLocalTime), findsOneWidget);

        await tester.tap(find.byKey(const Key('home-next-event-card')));
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_EVENT_evt-42'), findsOneWidget);
        expect(routes.last, AppRoutes.eventDetail('evt-42'));
      },
    );

    testWidgets(
      'renders Latest Messages card with preview and opens group_main on tap',
      (tester) async {
        final routes = <String>[];
        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            groupChatValue: AsyncData<ChatRoom?>(
              _sampleGroupChat(preview: 'Seid ihr heute Abend dabei?'),
            ),
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Seid ihr heute Abend dabei?'), findsOneWidget);

        final card = find.byKey(const Key('home-latest-messages-card'));
        await tester.scrollUntilVisible(
          card,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_CHAT_group_main'), findsOneWidget);
        expect(routes.last, AppRoutes.chatRoom(AppConstants.groupMainChatId));
      },
    );

    testWidgets(
      'renders Open Polls card with count & question and opens poll chat on tap',
      (tester) async {
        final routes = <String>[];
        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            openPollsValue: AsyncData<List<GroupPoll>>(<GroupPoll>[
              _samplePoll(),
            ]),
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        final pollCard = find.byKey(const Key('home-open-polls-card'));
        await tester.scrollUntilVisible(
          pollCard,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('1 · Offen'), findsOneWidget);
        expect(find.text('Wohin gehen wir am Samstag?'), findsOneWidget);

        await tester.tap(pollCard);
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_CHAT_group_main'), findsOneWidget);
        expect(routes.last, AppRoutes.chatRoom(AppConstants.groupMainChatId));
      },
    );

    testWidgets(
      'renders real Upcoming Matches without Demo badge and opens /football via footer',
      (tester) async {
        final match = _sampleMatch(id: 'real_bl_15_1', source: 'api');
        final routes = <String>[];

        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            upcomingMatchesValue: AsyncData<List<FootballMatch>>(
              <FootballMatch>[match],
            ),
            isFootballDemoMode: false,
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        final openFootball = find.byKey(const Key('home-open-football-action'));
        await tester.scrollUntilVisible(
          openFootball,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home-upcoming-matches-demo-badge')),
          findsNothing,
        );
        expect(find.text('DEMO-MODUS'), findsNothing);

        await tester.tap(openFootball);
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_FOOTBALL'), findsOneWidget);
        expect(routes.last, AppRoutes.football);
      },
    );
  });

  group('HomeScreen activity feed & pagination (HOME-4)', () {
    testWidgets(
      'renders activities, navigates on targetRoute tap, and loads older page via Mehr laden',
      (tester) async {
        final mockActivityRepo = _MockActivityRepository();
        final latestActivity = _sampleActivity(
          id: 'act-1',
          title: 'Neues Event: Freitagabend in der Bar',
          targetRoute: AppRoutes.eventDetail('evt-42'),
          createdAt: _nowUtc,
        );
        final olderActivity = _sampleActivity(
          id: 'act-0',
          type: ActivityType.pollCreated,
          title: 'Neue Umfrage gestartet',
          subtitle: 'Wohin gehen wir am Samstag?',
          targetRoute: AppRoutes.chatRoom(AppConstants.groupMainChatId),
          createdAt: _nowUtc.subtract(const Duration(hours: 2)),
        );

        final streamController = StreamController<PagedResult<ActivityItem>>();
        addTearDown(streamController.close);

        when(() => mockActivityRepo.watchLatestActivities('grp-1'))
            .thenAnswer((_) => streamController.stream);
        when(
          () => mockActivityRepo.fetchOlderActivities(
            groupId: 'grp-1',
            cursor: 'cursor-1',
            limit: AppConstants.defaultActivityPageSize,
          ),
        ).thenAnswer(
          (_) async => PagedResult<ActivityItem>(
            items: <ActivityItem>[olderActivity],
            hasMore: false,
          ),
        );

        final routes = <String>[];
        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            activityRepository: mockActivityRepo,
            navigatedRoutes: routes,
          ),
        );

        // Emit first page with hasMore=true.
        streamController.add(
          PagedResult<ActivityItem>(
            items: <ActivityItem>[latestActivity],
            hasMore: true,
            nextCursor: 'cursor-1',
          ),
        );
        await tester.pumpAndSettle();

        final loadMoreButton = find.byKey(
          const Key('home-activity-load-more-button'),
        );
        await tester.scrollUntilVisible(
          loadMoreButton,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Neues Event: Freitagabend in der Bar'),
          findsOneWidget,
        );
        expect(loadMoreButton, findsOneWidget);

        // Tap "Ältere Aktivitäten laden" -> fetches older page and hides button.
        await tester.tap(loadMoreButton);
        await tester.pumpAndSettle();

        verify(
          () => mockActivityRepo.fetchOlderActivities(
            groupId: 'grp-1',
            cursor: 'cursor-1',
            limit: AppConstants.defaultActivityPageSize,
          ),
        ).called(1);
        expect(find.text('Neue Umfrage gestartet'), findsOneWidget);
        expect(loadMoreButton, findsNothing);

        // Tap activity item with valid targetRoute -> navigates to event detail.
        final itemFinder = find.byKey(const Key('home-activity-item-act-1'));
        await tester.scrollUntilVisible(
          itemFinder,
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(itemFinder);
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_EVENT_evt-42'), findsOneWidget);
        expect(routes.last, AppRoutes.eventDetail('evt-42'));
      },
    );

    testWidgets('renders activity feed error state with retry button', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildHomeApp(
          groupValue: AsyncData<Group?>(_sampleGroup()),
          activitiesValue: const AsyncError<PagedResult<ActivityItem>>(
            NetworkFailure(debugCode: 'feed-offline'),
            StackTrace.empty,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final retryFinder = find.byKey(const Key('home-activity-retry-button'));
      await tester.scrollUntilVisible(
        retryFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
        findsOneWidget,
      );
      expect(retryFinder, findsOneWidget);
    });

    testWidgets(
      'renders prediction_submitted activity with soccer badge and navigates to match detail',
      (tester) async {
        final routes = <String>[];
        final predictionActivity = _sampleActivity(
          id: 'act-pred-1',
          type: ActivityType.predictionSubmitted,
          title: 'Mika hat einen Tipp abgegeben',
          subtitle: 'Eintracht Frankfurt – VfB Stuttgart',
          targetRoute: AppRoutes.footballMatchDetail('match-9'),
        );

        await tester.pumpWidget(
          _buildHomeApp(
            groupValue: AsyncData<Group?>(_sampleGroup()),
            activitiesValue: AsyncData<PagedResult<ActivityItem>>(
              PagedResult<ActivityItem>(
                items: <ActivityItem>[predictionActivity],
                hasMore: false,
              ),
            ),
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        final rowFinder = find.byKey(
          const Key('home-activity-item-act-pred-1'),
        );
        await tester.scrollUntilVisible(
          rowFinder,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Tipp abgegeben'), findsWidgets);
        expect(find.text('Mika hat einen Tipp abgegeben'), findsOneWidget);
        expect(
          find.text('Eintracht Frankfurt – VfB Stuttgart'),
          findsOneWidget,
        );

        await tester.tap(rowFinder);
        await tester.pumpAndSettle();

        expect(find.text('ROUTE_FOOTBALL_MATCH_match-9'), findsOneWidget);
        expect(routes.last, AppRoutes.footballMatchDetail('match-9'));
      },
    );
  });
}
