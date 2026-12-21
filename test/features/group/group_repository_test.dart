import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/group/repositories/group_repository.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/services/group_service.dart';
import 'package:mocktail/mocktail.dart';

class _MockGroupService extends Mock implements GroupService {}

void main() {
  late _MockGroupService service;
  late GroupRepository repository;

  setUp(() {
    service = _MockGroupService();
    repository = GroupRepository(service);
  });

  group('GroupRepository.extractInviteCode', () {
    test('extracts trimmed raw code and preserves case', () {
      expect(
        GroupRepository.extractInviteCode('  AbCd1234_-XyZ  '),
        'AbCd1234_-XyZ',
      );
    });

    test(
      'extracts code from query parameter ?code=... (case-insensitive key)',
      () {
        expect(
          GroupRepository.extractInviteCode(
            'https://kafu.app/join?code=MyCode_123',
          ),
          'MyCode_123',
        );
        expect(
          GroupRepository.extractInviteCode(
            'kafu://join?ref=friend&CODE=MixedCase99',
          ),
          'MixedCase99',
        );
      },
    );

    test('extracts code from /join/<code...> path segments', () {
      expect(
        GroupRepository.extractInviteCode('https://kafu.app/join/Token_ABC-9'),
        'Token_ABC-9',
      );
      expect(
        GroupRepository.extractInviteCode('/join/ShortPathCode/'),
        'ShortPathCode',
      );
    });

    test('returns empty string for blank inputs and URLs without a code', () {
      expect(GroupRepository.extractInviteCode('   '), '');
      expect(GroupRepository.extractInviteCode('https://kafu.app/join/'), '');
      expect(
        GroupRepository.extractInviteCode('https://kafu.app/join?code=   '),
        '',
      );
      expect(GroupRepository.extractInviteCode('https://kafu.app/about'), '');
    });
  });

  group('GroupRepository.validateGroupName', () {
    test('accepts 1 to 60 trimmed characters and rejects empty or >60', () {
      expect(GroupRepository.validateGroupName('   '), isNotNull);
      expect(GroupRepository.validateGroupName(null), isNotNull);
      expect(GroupRepository.validateGroupName('A'), isNull);
      expect(GroupRepository.validateGroupName('a' * 60), isNull);
      expect(GroupRepository.validateGroupName('a' * 61), isNotNull);
    });
  });

  group('GroupRepository error mapping & delegation', () {
    test(
      'joinGroupByInvite parses invite URL and delegates clean code',
      () async {
        when(() => service.joinGroupByInvite('SecretCode42'))
            .thenAnswer((_) async => 'grp-1');

        final groupId = await repository.joinGroupByInvite(
          'https://kafu.app/join?code=SecretCode42',
        );

        expect(groupId, 'grp-1');
        verify(() => service.joinGroupByInvite('SecretCode42')).called(1);
      },
    );

    test(
      'joinGroupByInvite rejects empty code without calling service',
      () async {
        await expectLater(
          repository.joinGroupByInvite('   '),
          throwsA(isA<InvalidInvitationFailure>()),
        );
        verifyNever(() => service.joinGroupByInvite(any()));
      },
    );

    test('maps 10-member full error to GroupFullFailure', () async {
      when(() => service.joinGroupByInvite('FULLCODE')).thenThrow(
        FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'Die Gruppe hat bereits die maximale Größe von 10 Mitgliedern erreicht.',
        ),
      );

      await expectLater(
        repository.joinGroupByInvite('FULLCODE'),
        throwsA(isA<GroupFullFailure>()),
      );
    });

    test(
      'maps expired, revoked, and unknown codes to InvalidInvitationFailure',
      () async {
        when(() => service.joinGroupByInvite('REVOKED')).thenThrow(
          FirebaseFunctionsException(
            code: 'failed-precondition',
            message: 'Diese Einladung wurde widerrufen.',
          ),
        );
        when(() => service.joinGroupByInvite('EXPIRED')).thenThrow(
          FirebaseFunctionsException(
            code: 'failed-precondition',
            message: 'Diese Einladung ist abgelaufen.',
          ),
        );
        when(() => service.joinGroupByInvite('MISSING')).thenThrow(
          FirebaseFunctionsException(
            code: 'not-found',
            message: 'Einladungscode ist ungültig.',
          ),
        );

        await expectLater(
          repository.joinGroupByInvite('REVOKED'),
          throwsA(
            isA<InvalidInvitationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'invite-revoked',
            ),
          ),
        );
        await expectLater(
          repository.joinGroupByInvite('EXPIRED'),
          throwsA(
            isA<InvalidInvitationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'invite-expired',
            ),
          ),
        );
        await expectLater(
          repository.joinGroupByInvite('MISSING'),
          throwsA(isA<InvalidInvitationFailure>()),
        );
      },
    );

    test('maps already-member error to ValidationFailure', () async {
      when(() => service.joinGroupByInvite('DUP')).thenThrow(
        FirebaseFunctionsException(
          code: 'already-exists',
          message: 'Du bist bereits Mitglied dieser Gruppe.',
        ),
      );

      await expectLater(
        repository.joinGroupByInvite('DUP'),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.debugCode,
            'debugCode',
            'already-member',
          ),
        ),
      );
    });

    test('maps leaveGroup and updateMemberRole last-admin errors to LastAdminFailure', () async {
      when(() => service.leaveGroup('grp-1')).thenThrow(
        FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'Als letzter Admin musst du zuerst einen Nachfolger ernennen, bevor du die Gruppe verlässt.',
        ),
      );
      when(
        () => service.updateMemberRole(
          groupId: 'grp-1',
          targetUid: 'uid-1',
          role: GroupMemberRole.member,
        ),
      ).thenThrow(
        FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'Der letzte Admin kann nicht herabgestuft werden.',
        ),
      );

      await expectLater(
        repository.leaveGroup('grp-1'),
        throwsA(isA<LastAdminFailure>()),
      );
      await expectLater(
        repository.updateMemberRole(
          groupId: 'grp-1',
          targetUid: 'uid-1',
          role: GroupMemberRole.member,
        ),
        throwsA(isA<LastAdminFailure>()),
      );
    });

    test('maps auth, permission, and network errors cleanly', () {
      expect(
        GroupRepository.mapError(
          FirebaseFunctionsException(code: 'unauthenticated', message: 'auth'),
        ),
        isA<UnauthorizedFailure>(),
      );
      expect(
        GroupRepository.mapError(
          FirebaseFunctionsException(code: 'permission-denied', message: 'no'),
        ),
        isA<ForbiddenFailure>(),
      );
      expect(
        GroupRepository.mapError(
          FirebaseFunctionsException(code: 'unavailable', message: 'offline'),
        ),
        isA<NetworkFailure>(),
      );
    });

    test('createGroup trims name and rejects blank names locally', () async {
      when(() => service.createGroup(name: 'Stammtisch', photoUrl: null))
          .thenAnswer((_) async => 'grp-99');

      final createdId = await repository.createGroup(name: '  Stammtisch  ');
      expect(createdId, 'grp-99');

      await expectLater(
        repository.createGroup(name: '   '),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  group('GroupService.uploadGroupAvatar client-side validation', () {
    test(
      'rejects empty, oversized (>10 MB), and non-raster MIME uploads',
      () async {
        final realService = GroupService();

        await expectLater(
          realService.uploadGroupAvatar(
            groupId: 'grp-1',
            bytes: Uint8List(0),
            fileName: 'avatar.jpg',
            contentType: 'image/jpeg',
          ),
          throwsA(isA<ValidationFailure>()),
        );

        await expectLater(
          realService.uploadGroupAvatar(
            groupId: 'grp-1',
            bytes: Uint8List(AppConstants.maxAvatarSizeBytes + 1),
            fileName: 'huge.jpg',
            contentType: 'image/jpeg',
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'avatar-too-large',
            ),
          ),
        );

        await expectLater(
          realService.uploadGroupAvatar(
            groupId: 'grp-1',
            bytes: Uint8List.fromList(<int>[1, 2, 3]),
            fileName: 'vector.svg',
            contentType: 'image/svg+xml',
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'unsupported-avatar-mime',
            ),
          ),
        );
      },
    );
  });
}
