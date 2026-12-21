import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/chat/screens/chat_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/repositories/chat_repository.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockChatRepository extends Mock implements ChatRepository {}

class _MockGroupRepository extends Mock implements GroupRepository {}

final DateTime _now = DateTime.utc(2026, 12, 9, 14, 30);

AppSessionState _session() => AppSessionState.authenticated(
  uid: 'uid-1',
  profile: UserProfile(
    uid: 'uid-1',
    username: 'alex',
    displayName: 'Alex',
    activeGroupId: 'grp-1',
    createdAt: _now,
    updatedAt: _now,
  ),
  activeGroupId: 'grp-1',
);

Group _group() => Group(
  id: 'grp-1',
  name: 'KAFU Crew',
  createdBy: 'uid-1',
  memberCount: 2,
  createdAt: _now,
  updatedAt: _now,
);

List<GroupMember> _members() => <GroupMember>[
  GroupMember(
    uid: 'uid-1',
    role: GroupMemberRole.admin,
    displayName: 'Alex',
    username: 'alex',
    joinedAt: _now,
  ),
  GroupMember(
    uid: 'uid-2',
    role: GroupMemberRole.member,
    displayName: 'Samira',
    username: 'samira',
    joinedAt: _now,
  ),
];

Widget _buildApp({
  required _MockChatRepository chatRepo,
  required _MockGroupRepository groupRepo,
  List<String>? navigatedChatIds,
}) {
  final router = GoRouter(
    initialLocation: AppRoutes.chat,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.chat,
        builder: (context, state) => const Scaffold(body: ChatScreen()),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.chatRoomSegment,
            builder: (context, state) {
              final chatId = state.pathParameters['chatId'] ?? '';
              navigatedChatIds?.add(chatId);
              return Scaffold(body: Text('ROOM:$chatId'));
            },
          ),
        ],
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(_session()),
      chatRepositoryProvider.overrideWithValue(chatRepo),
      groupRepositoryProvider.overrideWithValue(groupRepo),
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
  late _MockChatRepository chatRepo;
  late _MockGroupRepository groupRepo;

  setUp(() {
    chatRepo = _MockChatRepository();
    groupRepo = _MockGroupRepository();
    when(() => groupRepo.watchGroup('grp-1'))
        .thenAnswer((_) => Stream<Group?>.value(_group()));
    when(() => groupRepo.watchGroupMembers('grp-1'))
        .thenAnswer((_) => Stream<List<GroupMember>>.value(_members()));
  });

  testWidgets('renders loading, empty private chats, and group chat card', (
    tester,
  ) async {
    final groupChatController = StreamController<ChatRoom?>();
    final privateChatsController = StreamController<List<ChatRoom>>();
    addTearDown(groupChatController.close);
    addTearDown(privateChatsController.close);

    when(
      () => chatRepo.watchChatRoom(
        groupId: 'grp-1',
        chatId: AppConstants.groupMainChatId,
      ),
    ).thenAnswer((_) => groupChatController.stream);
    when(
      () => chatRepo.watchPrivateChats(groupId: 'grp-1', currentUid: 'uid-1'),
    ).thenAnswer((_) => privateChatsController.stream);

    await tester.pumpWidget(
      _buildApp(chatRepo: chatRepo, groupRepo: groupRepo),
    );

    // Loading state.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Emit group chat & empty private chats list.
    groupChatController.add(
      ChatRoom(
        id: AppConstants.groupMainChatId,
        groupId: 'grp-1',
        type: ChatRoomType.group,
        participantIds: const <String>['uid-1', 'uid-2'],
        lastMessagePreview: 'Treffen wir uns um 20 Uhr?',
        lastMessageAt: _now,
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    privateChatsController.add(const <ChatRoom>[]);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chat-group-main-card')), findsOneWidget);
    expect(find.text('KAFU Crew'), findsOneWidget);
    expect(find.text('Treffen wir uns um 20 Uhr?'), findsOneWidget);
    expect(find.text('Noch keine privaten Chats'), findsOneWidget);
  });

  testWidgets('renders error state with retry and recovers cleanly', (
    tester,
  ) async {
    var shouldFail = true;
    when(
      () => chatRepo.watchChatRoom(
        groupId: 'grp-1',
        chatId: AppConstants.groupMainChatId,
      ),
    ).thenAnswer((_) {
      if (shouldFail) {
        return Stream<ChatRoom?>.error(
          const NetworkFailure(debugCode: 'offline'),
        );
      }
      return Stream<ChatRoom?>.value(null);
    });
    when(
      () => chatRepo.watchPrivateChats(groupId: 'grp-1', currentUid: 'uid-1'),
    ).thenAnswer((_) {
      if (shouldFail) {
        return Stream<List<ChatRoom>>.error(
          const NetworkFailure(debugCode: 'offline'),
        );
      }
      return Stream<List<ChatRoom>>.value(const <ChatRoom>[]);
    });

    await tester.pumpWidget(
      _buildApp(chatRepo: chatRepo, groupRepo: groupRepo),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
      findsOneWidget,
    );
    shouldFail = false;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chat-group-main-card')), findsOneWidget);
  });

  testWidgets('lists private chats and starts new 1:1 chat via member picker', (
    tester,
  ) async {
    final navigated = <String>[];
    final dmId = buildPrivateChatId('uid-1', 'uid-2');

    when(
      () => chatRepo.watchChatRoom(
        groupId: 'grp-1',
        chatId: AppConstants.groupMainChatId,
      ),
    ).thenAnswer((_) => Stream<ChatRoom?>.value(null));
    when(
      () => chatRepo.watchPrivateChats(groupId: 'grp-1', currentUid: 'uid-1'),
    ).thenAnswer(
      (_) => Stream<List<ChatRoom>>.value(<ChatRoom>[
        ChatRoom(
          id: dmId,
          groupId: 'grp-1',
          type: ChatRoomType.private,
          participantIds: const <String>['uid-1', 'uid-2'],
          lastMessagePreview: 'Bis gleich!',
          lastMessageAt: _now,
          createdAt: _now,
          updatedAt: _now,
        ),
      ]),
    );
    when(
      () => chatRepo.createOrGetPrivateChat(groupId: 'grp-1', peerUid: 'uid-2'),
    ).thenAnswer((_) async => dmId);

    await tester.pumpWidget(
      _buildApp(
        chatRepo: chatRepo,
        groupRepo: groupRepo,
        navigatedChatIds: navigated,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(Key('chat-private-card-$dmId')), findsOneWidget);
    expect(find.text('Samira'), findsOneWidget);
    expect(find.text('Bis gleich!'), findsOneWidget);

    // Start new private chat -> picker excludes current user uid-1.
    await tester.tap(find.byKey(const Key('chat-start-private-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('start-private-member-uid-1')), findsNothing);
    expect(find.byKey(const Key('start-private-member-uid-2')), findsOneWidget);

    await tester.tap(find.byKey(const Key('start-private-member-uid-2')));
    await tester.pumpAndSettle();

    verify(
      () => chatRepo.createOrGetPrivateChat(groupId: 'grp-1', peerUid: 'uid-2'),
    ).called(1);
    expect(navigated, <String>[dmId]);
  });

  testWidgets(
    'tapping missing group chat calls ensureGroupChat and opens room',
    (tester) async {
      final navigated = <String>[];
      when(
        () => chatRepo.watchChatRoom(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer((_) => Stream<ChatRoom?>.value(null));
      when(
        () => chatRepo.watchPrivateChats(groupId: 'grp-1', currentUid: 'uid-1'),
      ).thenAnswer((_) => Stream<List<ChatRoom>>.value(const <ChatRoom>[]));
      when(() => chatRepo.ensureGroupChat('grp-1'))
          .thenAnswer((_) async => AppConstants.groupMainChatId);

      await tester.pumpWidget(
        _buildApp(
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          navigatedChatIds: navigated,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('chat-group-main-card')));
      await tester.pumpAndSettle();

      verify(() => chatRepo.ensureGroupChat('grp-1')).called(1);
      expect(navigated, <String>[AppConstants.groupMainChatId]);
    },
  );
}
