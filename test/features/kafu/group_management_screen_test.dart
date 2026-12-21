import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/kafu/screens/group_management_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_invitation.dart';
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

final DateTime _now = DateTime.utc(2026, 12, 8, 12, 0);

Group _sampleGroup({int memberCount = 2}) => Group(
  id: 'grp-1',
  name: 'KAFU Crew',
  createdBy: 'uid-admin',
  memberCount: memberCount,
  createdAt: _now,
  updatedAt: _now,
);

List<GroupMember> _sampleMembers() => <GroupMember>[
  GroupMember(
    uid: 'uid-admin',
    role: GroupMemberRole.admin,
    displayName: 'Alex Admin',
    username: 'alex',
    joinedAt: _now,
  ),
  GroupMember(
    uid: 'uid-member',
    role: GroupMemberRole.member,
    displayName: 'Mika Mitglied',
    username: 'mika',
    joinedAt: _now.add(const Duration(minutes: 5)),
  ),
];

AppSessionState _sessionFor(String uid) => AppSessionState.authenticated(
  uid: uid,
  profile: UserProfile(
    uid: uid,
    username: uid == 'uid-admin' ? 'alex' : 'mika',
    displayName: uid == 'uid-admin' ? 'Alex Admin' : 'Mika Mitglied',
    activeGroupId: 'grp-1',
    createdAt: _now,
    updatedAt: _now,
  ),
  activeGroupId: 'grp-1',
);

Widget _wrapManagement({
  required _MockGroupRepository repository,
  required String currentUid,
  GroupAvatarPicker? avatarPicker,
}) {
  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(_sessionFor(currentUid)),
      groupRepositoryProvider.overrideWithValue(repository),
      if (avatarPicker != null)
        groupAvatarPickerProvider.overrideWithValue(avatarPicker),
    ],
    child: MaterialApp(
      theme: KafuTheme.dark(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: GroupManagementScreen()),
    ),
  );
}

void main() {
  late _MockGroupRepository repository;

  setUpAll(() {
    registerFallbackValue(GroupMemberRole.member);
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    repository = _MockGroupRepository();
    when(() => repository.watchGroup('grp-1'))
        .thenAnswer((_) => Stream<Group?>.value(_sampleGroup()));
    when(() => repository.watchGroupMembers('grp-1'))
        .thenAnswer((_) => Stream<List<GroupMember>>.value(_sampleMembers()));
    when(() => repository.listInvitations('grp-1')).thenAnswer(
      (_) async => <GroupInvitation>[
        GroupInvitation(
          codeHash: 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2',
          groupId: 'grp-1',
          createdBy: 'uid-admin',
          createdAt: _now,
          expiresAt: DateTime.now().toUtc().add(const Duration(days: 6)),
          revoked: false,
        ),
        GroupInvitation(
          codeHash: 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef',
          groupId: 'grp-1',
          createdBy: 'uid-admin',
          createdAt: _now,
          expiresAt: DateTime.now().toUtc().add(const Duration(days: 5)),
          revoked: true,
          revokedAt: _now.add(const Duration(hours: 1)),
        ),
      ],
    );
  });

  testWidgets('non-admin hides edit, role, remove, and invitations controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapManagement(repository: repository, currentUid: 'uid-member'),
    );
    await tester.pumpAndSettle();

    expect(find.text('KAFU Crew'), findsOneWidget);
    expect(find.text('2 von 10 Mitgliedern'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('Mitglied'), findsOneWidget);

    // Admin controls must not be visible to regular members.
    expect(find.byKey(const Key('group-edit-name-button')), findsNothing);
    expect(find.byKey(const Key('group-edit-avatar-button')), findsNothing);
    expect(find.byKey(const Key('create-invitation-button')), findsNothing);
    expect(find.byKey(const Key('member-actions-uid-admin')), findsNothing);
    verifyNever(() => repository.listInvitations(any()));

    // Leave button remains accessible for all members.
    expect(find.byKey(const Key('leave-group-button')), findsOneWidget);
  });

  testWidgets(
    'admin can rename group, upload avatar, create/copy/revoke invite',
    (tester) async {
      final copiedTexts = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedTexts.add(args['text'] as String);
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      when(
        () => repository.updateGroupMetadata(
          groupId: 'grp-1',
          name: 'Stammtisch',
        ),
      ).thenAnswer((_) async {});
      when(
        () => repository.uploadGroupAvatar(
          groupId: 'grp-1',
          bytes: any(named: 'bytes'),
          fileName: 'group.png',
          contentType: 'image/png',
        ),
      ).thenAnswer((_) async => 'https://example.com/group.png');
      when(
        () => repository.updateGroupMetadata(
          groupId: 'grp-1',
          name: 'KAFU Crew',
          photoUrl: 'https://example.com/group.png',
        ),
      ).thenAnswer((_) async {});
      when(() => repository.createInvitation('grp-1')).thenAnswer(
        (_) async => GroupInvitation(
          codeHash: '1111222233334444555566667777888899990000aaaabbbbccccddddeeeeffff',
          groupId: 'grp-1',
          createdBy: 'uid-admin',
          createdAt: _now,
          expiresAt: DateTime.now().toUtc().add(const Duration(days: 7)),
          revoked: false,
          code: 'FRESH-CODE-77',
        ),
      );
      when(
        () => repository.revokeInvitation(
          groupId: 'grp-1',
          codeHash: 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2',
        ),
      ).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapManagement(
          repository: repository,
          currentUid: 'uid-admin',
          avatarPicker: () async => PickedGroupImage(
            bytes: Uint8List.fromList(<int>[1, 2, 3]),
            fileName: 'group.png',
            contentType: 'image/png',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Rename group.
      await tester.tap(find.byKey(const Key('group-edit-name-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('rename-group-field')),
        'Stammtisch',
      );
      await tester.tap(find.byKey(const Key('rename-group-confirm-button')));
      await tester.pumpAndSettle();
      verify(
        () => repository.updateGroupMetadata(
          groupId: 'grp-1',
          name: 'Stammtisch',
        ),
      ).called(1);

      // Upload group avatar.
      await tester.tap(find.byKey(const Key('group-edit-avatar-button')));
      await tester.pumpAndSettle();
      verify(
        () => repository.uploadGroupAvatar(
          groupId: 'grp-1',
          bytes: any(named: 'bytes'),
          fileName: 'group.png',
          contentType: 'image/png',
        ),
      ).called(1);

      // Create invitation & copy code to clipboard.
      final createInviteBtn = find.byKey(const Key('create-invitation-button'));
      await tester.scrollUntilVisible(
        createInviteBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(createInviteBtn);
      await tester.pumpAndSettle();
      expect(find.text('FRESH-CODE-77'), findsOneWidget);

      final copyBtn = find.byKey(const Key('copy-invitation-button'));
      await tester.scrollUntilVisible(
        copyBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(copyBtn);
      await tester.pumpAndSettle();
      expect(copiedTexts, <String>['FRESH-CODE-77']);
      expect(find.text('Kopiert'), findsOneWidget);

      // Revoke active invitation with confirmation dialog.
      const activeHash =
          'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2';
      final revokeBtn = find.byKey(const Key('revoke-invitation-$activeHash'));
      await tester.scrollUntilVisible(
        revokeBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(revokeBtn);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('revoke-invitation-confirm-button')),
      );
      await tester.pumpAndSettle();

      verify(
        () =>
            repository.revokeInvitation(groupId: 'grp-1', codeHash: activeHash),
      ).called(1);
    },
  );

  testWidgets(
    'admin can promote member, remove member, and sees last-admin error on leave',
    (tester) async {
      when(
        () => repository.updateMemberRole(
          groupId: 'grp-1',
          targetUid: 'uid-member',
          role: GroupMemberRole.admin,
        ),
      ).thenAnswer((_) async {});
      when(
        () =>
            repository.removeMember(groupId: 'grp-1', targetUid: 'uid-member'),
      ).thenAnswer((_) async {});
      when(() => repository.leaveGroup('grp-1'))
          .thenThrow(const LastAdminFailure(debugCode: 'last-admin'));

      await tester.pumpWidget(
        _wrapManagement(repository: repository, currentUid: 'uid-admin'),
      );
      await tester.pumpAndSettle();

      // Promote member to admin.
      await tester.tap(find.byKey(const Key('member-actions-uid-member')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zum Admin ernennen'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('member-action-confirm-button')));
      await tester.pumpAndSettle();
      verify(
        () => repository.updateMemberRole(
          groupId: 'grp-1',
          targetUid: 'uid-member',
          role: GroupMemberRole.admin,
        ),
      ).called(1);

      // Remove member.
      await tester.tap(find.byKey(const Key('member-actions-uid-member')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mitglied entfernen'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('member-action-confirm-button')));
      await tester.pumpAndSettle();
      verify(
        () =>
            repository.removeMember(groupId: 'grp-1', targetUid: 'uid-member'),
      ).called(1);

      // Leave group as last admin -> shows LastAdminFailure error card cleanly.
      final leaveBtn = find.byKey(const Key('leave-group-button'));
      await tester.scrollUntilVisible(
        leaveBtn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(leaveBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('leave-group-confirm-button')));
      await tester.pumpAndSettle();

      verify(() => repository.leaveGroup('grp-1')).called(1);
      final errorCard = find.byKey(const Key('group-management-error-card'));
      await tester.scrollUntilVisible(
        errorCard,
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(errorCard, findsOneWidget);
      expect(
        find.text(
          'Als einziger Admin musst du zuerst ein anderes Mitglied zum Admin ernennen.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('tapping a member tile navigates to member profile route', (
    tester,
  ) async {
    final navigated = <String>[];
    final router = GoRouter(
      initialLocation: AppRoutes.kafuGroupManagement,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.kafu,
          builder: (_, _) => const Scaffold(body: Text('KAFU_ROOT')),
          routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.kafuGroupManagementSegment,
              builder: (_, _) => const Scaffold(body: GroupManagementScreen()),
            ),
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
          appSessionProvider.overrideWithValue(_sessionFor('uid-admin')),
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

    await tester.tap(find.byKey(const Key('group-member-tile-uid-member')));
    await tester.pumpAndSettle();

    expect(find.text('MEMBER_uid-member'), findsOneWidget);
    expect(navigated.last, AppRoutes.kafuMemberProfile('uid-member'));
  });
}
