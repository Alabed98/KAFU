import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/kafu/screens/member_profile_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/repositories/chat_repository.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockChatRepository extends Mock implements ChatRepository {}

final DateTime _joinedAtUtc = DateTime.utc(2026, 3, 15, 10, 0);
final DateTime _birthdayUtc = DateTime.utc(1996, 8, 22, 12, 0);

AppSessionState _session({String currentUid = 'uid-self'}) {
  return AppSessionState.authenticated(
    uid: currentUid,
    profile: UserProfile(
      uid: currentUid,
      username: 'alex',
      displayName: 'Alex Admin',
      activeGroupId: 'grp-1',
      createdAt: _joinedAtUtc,
      updatedAt: _joinedAtUtc,
    ),
    activeGroupId: 'grp-1',
  );
}

List<GroupMember> _members() {
  return <GroupMember>[
    GroupMember(
      uid: 'uid-self',
      role: GroupMemberRole.admin,
      displayName: 'Alex Admin',
      username: 'alex',
      joinedAt: _joinedAtUtc,
    ),
    GroupMember(
      uid: 'uid-peer',
      role: GroupMemberRole.member,
      displayName: 'Mika Freund',
      username: 'mika',
      joinedAt: _joinedAtUtc.add(const Duration(days: 4)),
    ),
  ];
}

UserProfile _peerProfile({DateTime? birthday}) {
  return UserProfile(
    uid: 'uid-peer',
    username: 'mika',
    displayName: 'Mika Freund',
    birthday: birthday,
    activeGroupId: 'grp-1',
    createdAt: _joinedAtUtc,
    updatedAt: _joinedAtUtc,
  );
}

Widget _buildProfileApp({
  required String memberUid,
  required AsyncValue<List<GroupMember>> membersValue,
  AsyncValue<UserProfile?>? profileValue,
  ChatRepository? chatRepository,
  String currentUid = 'uid-self',
  List<String>? navigatedRoutes,
}) {
  final routesLog = navigatedRoutes ?? <String>[];
  final router = GoRouter(
    initialLocation: AppRoutes.kafuMemberProfile(memberUid),
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.kafu,
        builder: (_, _) => const Scaffold(body: Text('ROUTE_KAFU')),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.kafuMemberProfileSegment,
            builder: (_, state) => Scaffold(
              body: MemberProfileScreen(
                memberUid: state.pathParameters['uid']!,
              ),
            ),
          ),
        ],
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
    ],
  );

  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(_session(currentUid: currentUid)),
      activeGroupMembersProvider.overrideWithValue(membersValue),
      userProfileStreamProvider(
        memberUid,
      ).overrideWithValue(profileValue ?? const AsyncData<UserProfile?>(null)),
      if (chatRepository != null)
        chatRepositoryProvider.overrideWithValue(chatRepository),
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
  group('MemberProfileScreen 4 states (KAFU-1)', () {
    testWidgets('renders loading state while members stream is loading', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildProfileApp(
          memberUid: 'uid-peer',
          membersValue: const AsyncLoading<List<GroupMember>>(),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Wird geladen…'), findsOneWidget);
    });

    testWidgets('renders not-found empty state when member is missing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildProfileApp(
          memberUid: 'uid-unknown',
          membersValue: AsyncData<List<GroupMember>>(_members()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Dieses Mitglied wurde in der Gruppe nicht gefunden.'),
        findsOneWidget,
      );
    });

    testWidgets('renders error state with retry button when stream fails', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildProfileApp(
          memberUid: 'uid-peer',
          membersValue: const AsyncError<List<GroupMember>>(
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

  group('MemberProfileScreen details, private chat & ADR-005 honesty', () {
    testWidgets(
      'displays member details, formatted join date, optional birthday, and honest Phase 4 stats card',
      (tester) async {
        final peerMember = _members().last;
        final expectedJoinDate = DateFormat('dd.MM.yyyy')
            .format(peerMember.joinedAt.toLocal());
        final expectedBirthday = DateFormat('dd.MM.yyyy')
            .format(_birthdayUtc.toLocal());

        await tester.pumpWidget(
          _buildProfileApp(
            memberUid: 'uid-peer',
            membersValue: AsyncData<List<GroupMember>>(_members()),
            profileValue: AsyncData<UserProfile?>(
              _peerProfile(birthday: _birthdayUtc),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mika Freund'), findsOneWidget);
        expect(find.text('@mika'), findsOneWidget);
        expect(find.text('Mitglied'), findsOneWidget);
        expect(find.text('Dabei seit $expectedJoinDate'), findsOneWidget);
        expect(
          find.byKey(const Key('member-profile-birthday-row')),
          findsOneWidget,
        );
        expect(find.text(expectedBirthday), findsOneWidget);

        // Honest Phase 4 statistics note (ADR-005, no fake numbers).
        expect(find.text('Persönliche Statistiken'), findsOneWidget);
        expect(find.text('Phase 4'), findsOneWidget);
        expect(
          find.text(
            'Persönliche Statistiken aus gemeinsamen Events, Uploads, Tippspiel und Aktivitäten folgen in Phase 4 auf Basis echter Gruppendaten.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('omits birthday row when member has no birthday set', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildProfileApp(
          memberUid: 'uid-peer',
          membersValue: AsyncData<List<GroupMember>>(_members()),
          profileValue: AsyncData<UserProfile?>(_peerProfile()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('member-profile-birthday-row')),
        findsNothing,
      );
    });

    testWidgets('hides private message button when viewing own profile', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildProfileApp(
          memberUid: 'uid-self',
          currentUid: 'uid-self',
          membersValue: AsyncData<List<GroupMember>>(_members()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alex Admin (Du)'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      expect(
        find.byKey(const Key('member-profile-private-chat-button')),
        findsNothing,
      );
    });

    testWidgets(
      'starts private chat via chatActionsProvider and navigates to /chat/:chatId',
      (tester) async {
        final mockChatRepo = _MockChatRepository();
        when(
          () => mockChatRepo.createOrGetPrivateChat(
            groupId: 'grp-1',
            peerUid: 'uid-peer',
          ),
        ).thenAnswer((_) async => 'dm_uid-peer_uid-self');

        final routes = <String>[];
        await tester.pumpWidget(
          _buildProfileApp(
            memberUid: 'uid-peer',
            membersValue: AsyncData<List<GroupMember>>(_members()),
            chatRepository: mockChatRepo,
            navigatedRoutes: routes,
          ),
        );
        await tester.pumpAndSettle();

        final chatButton = find.byKey(
          const Key('member-profile-private-chat-button'),
        );
        expect(chatButton, findsOneWidget);

        await tester.tap(chatButton);
        await tester.pumpAndSettle();

        verify(
          () => mockChatRepo.createOrGetPrivateChat(
            groupId: 'grp-1',
            peerUid: 'uid-peer',
          ),
        ).called(1);
        expect(find.text('ROUTE_CHAT_dm_uid-peer_uid-self'), findsOneWidget);
        expect(routes.last, AppRoutes.chatRoom('dm_uid-peer_uid-self'));
      },
    );

    testWidgets('shows localized error card when starting private chat fails', (
      tester,
    ) async {
      final mockChatRepo = _MockChatRepository();
      when(
        () => mockChatRepo.createOrGetPrivateChat(
          groupId: 'grp-1',
          peerUid: 'uid-peer',
        ),
      ).thenThrow(const NetworkFailure(debugCode: 'dm-offline'));

      await tester.pumpWidget(
        _buildProfileApp(
          memberUid: 'uid-peer',
          membersValue: AsyncData<List<GroupMember>>(_members()),
          chatRepository: mockChatRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('member-profile-private-chat-button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('member-profile-error-card')),
        findsOneWidget,
      );
      expect(
        find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
        findsOneWidget,
      );
    });
  });
}
