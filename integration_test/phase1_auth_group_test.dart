import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kafu/app.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/repositories/auth_repository.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/firebase_initializer.dart';
import 'package:kafu/services/group_service.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:material_ui/material_ui.dart';

/// Phase 1 End-to-End Acceptance Test (Step 1.9, PRD §4.1 & §8).
///
/// Run against a booted Android emulator with the local Firebase Emulator Suite
/// running (`firebase.cmd emulators:start --only auth,firestore,storage,functions`):
/// ```bash
/// flutter test integration_test/phase1_auth_group_test.dart \
///   --dart-define=USE_FIREBASE_EMULATORS=true
/// ```
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final envConfig = FirebaseRuntimeConfig.fromEnvironment();
    final emulatorConfig = FirebaseRuntimeConfig(
      useEmulators: true,
      emulatorHost: envConfig.emulatorHost,
      region: envConfig.region,
      projectId: envConfig.projectId,
    );
    await FirebaseInitializer.initialize(config: emulatorConfig);
  });

  testWidgets(
    'Phase 1 two-account acceptance: A creates group & invites B; outsider C is denied',
    (tester) async {
      final authRepository = AuthRepository(
        authService: AuthService(),
        storageService: StorageService(),
      );
      final groupRepository = GroupRepository(GroupService());
      final runId = DateTime.now().millisecondsSinceEpoch;

      final emailA = 'account_a_$runId@kafu.local';
      final emailB = 'account_b_$runId@kafu.local';
      final emailC = 'account_c_$runId@kafu.local';
      const password = 'KafuTestPassword123!';

      // 1. Account A registers, creates a group, and generates an invite code.
      final profileA = await authRepository.registerWithEmailAndPassword(
        email: emailA,
        password: password,
        displayName: 'Account A',
        username: 'acc_a_$runId',
      );
      final groupId = await groupRepository.createGroup(name: 'KAFU Crew');
      final invitation = await groupRepository.createInvitation(groupId);
      final inviteCode = invitation.code;
      expect(inviteCode, isNotNull);
      expect(inviteCode, isNotEmpty);

      final initialMembers = await groupRepository
          .watchGroupMembers(groupId)
          .first;
      expect(initialMembers, hasLength(1));
      expect(initialMembers.single.uid, profileA.uid);
      expect(initialMembers.single.role, GroupMemberRole.admin);

      await authRepository.signOut();

      // 2. Account B registers and joins via the invitation code.
      final profileB = await authRepository.registerWithEmailAndPassword(
        email: emailB,
        password: password,
        displayName: 'Account B',
        username: 'acc_b_$runId',
      );
      final joinedGroupId = await groupRepository.joinGroupByInvite(
        inviteCode!,
      );
      expect(joinedGroupId, groupId);

      final groupAfterJoin = await groupRepository.watchGroup(groupId).first;
      expect(groupAfterJoin, isNotNull);
      expect(groupAfterJoin!.memberCount, 2);

      final membersAfterJoin = await groupRepository
          .watchGroupMembers(groupId)
          .first;
      expect(membersAfterJoin, hasLength(2));
      expect(
        membersAfterJoin.map((m) => m.uid),
        containsAll(<String>[profileA.uid, profileB.uid]),
      );

      // Verify the live Flutter app routes Account B into the 5-tab KAFU shell.
      await tester.pumpWidget(const ProviderScope(child: KafuApp()));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Hallo, Account B'), findsOneWidget);

      await authRepository.signOut();

      // 3. Outsider Account C registers without joining and is denied group access.
      await authRepository.registerWithEmailAndPassword(
        email: emailC,
        password: password,
        displayName: 'Outsider C',
        username: 'acc_c_$runId',
      );

      await expectLater(
        groupRepository.watchGroup(groupId).first,
        throwsA(isA<ForbiddenFailure>()),
      );
      await expectLater(
        groupRepository.watchGroupMembers(groupId).first,
        throwsA(isA<ForbiddenFailure>()),
      );

      await authRepository.signOut();
    },
  );
}
