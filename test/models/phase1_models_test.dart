import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_invitation.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/services/firebase_initializer.dart';

void main() {
  group('UserProfile', () {
    test(
      'round-trips via toMap/fromMap with UTC timestamps and optional fields',
      () {
        final createdAt = DateTime.utc(2026, 12, 8, 10, 0);
        final updatedAt = DateTime.utc(2026, 12, 8, 11, 30);
        final birthday = DateTime.utc(1996, 5, 14);

        final profile = UserProfile(
          uid: 'uid-1',
          username: 'mika',
          displayName: 'Mika',
          photoUrl: 'https://example.com/avatar.jpg',
          birthday: birthday,
          activeGroupId: 'grp-1',
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

        final map = profile.toMap();
        expect(map['createdAt'], isA<Timestamp>());
        expect(map['updatedAt'], isA<Timestamp>());
        expect(map['birthday'], isA<Timestamp>());

        final restored = UserProfile.fromMap(map);
        expect(restored, profile);
        expect(restored.hashCode, profile.hashCode);
        expect(restored.isComplete, isTrue);
        expect(restored.createdAt.isUtc, isTrue);
      },
    );

    test(
      'copyWith clears nullable fields cleanly and handles incomplete state',
      () {
        final now = DateTime.utc(2026, 12, 8, 10, 0);
        final profile = UserProfile(
          uid: 'uid-2',
          username: 'sam',
          displayName: 'Sam',
          photoUrl: 'https://example.com/sam.jpg',
          activeGroupId: 'grp-1',
          createdAt: now,
          updatedAt: now,
        );

        final cleared = profile.copyWith(
          clearPhotoUrl: true,
          clearActiveGroupId: true,
          username: '',
        );

        expect(cleared.photoUrl, isNull);
        expect(cleared.activeGroupId, isNull);
        expect(cleared.isComplete, isFalse);
        expect(cleared.uid, 'uid-2');
      },
    );
  });

  group('Group', () {
    test('round-trips via toMap/fromMap and preserves memberCount', () {
      final createdAt = DateTime.utc(2026, 12, 1, 18, 0);
      final updatedAt = DateTime.utc(2026, 12, 8, 18, 0);

      final group = Group(
        id: 'grp-42',
        name: 'KAFU Crew',
        photoUrl: 'https://example.com/group.png',
        createdBy: 'uid-1',
        memberCount: 7,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

      final restored = Group.fromMap(group.toMap());
      expect(restored, group);
      expect(restored.hashCode, group.hashCode);

      final renamed = group.copyWith(name: 'Stammtisch', clearPhotoUrl: true);
      expect(renamed.name, 'Stammtisch');
      expect(renamed.photoUrl, isNull);
    });

    test('throws FormatException when required fields are missing', () {
      expect(
        () => Group.fromMap(const <String, dynamic>{'name': 'Broken'}),
        throwsFormatException,
      );
    });
  });

  group('GroupMember', () {
    test('round-trips admin and member roles', () {
      final joinedAt = DateTime.utc(2026, 12, 8, 9, 15);
      final admin = GroupMember(
        uid: 'uid-1',
        role: GroupMemberRole.admin,
        displayName: 'Alex',
        username: 'alex',
        joinedAt: joinedAt,
      );

      final restored = GroupMember.fromMap(admin.toMap());
      expect(restored, admin);
      expect(restored.isAdmin, isTrue);

      final demoted = admin.copyWith(role: GroupMemberRole.member);
      expect(demoted.isAdmin, isFalse);
      expect(demoted.toMap()['role'], 'member');
    });

    test('rejects unknown role strings', () {
      expect(
        () => GroupMemberRole.fromValue('superadmin'),
        throwsFormatException,
      );
    });
  });

  group('GroupInvitation', () {
    test(
      'round-trips persistent fields without leaking transient plaintext code',
      () {
        final createdAt = DateTime.utc(2026, 12, 8, 12, 0);
        final expiresAt = createdAt.add(const Duration(days: 7));

        final freshInvite = GroupInvitation(
          codeHash: 'sha256-abc123',
          groupId: 'grp-1',
          createdBy: 'uid-1',
          createdAt: createdAt,
          expiresAt: expiresAt,
          revoked: false,
          code: 'SECRET-CODE-123',
        );

        final persistedMap = freshInvite.toMap();
        expect(persistedMap.containsKey('code'), isFalse);

        final restored = GroupInvitation.fromMap(persistedMap);
        expect(restored.code, isNull);
        expect(restored, freshInvite.copyWith(clearCode: true));
        expect(
          restored.isActiveAt(createdAt.add(const Duration(days: 3))),
          isTrue,
        );
        expect(
          restored.isActiveAt(expiresAt.add(const Duration(seconds: 1))),
          isFalse,
        );

        final revoked = restored.copyWith(
          revoked: true,
          revokedAt: createdAt.add(const Duration(hours: 2)),
        );
        expect(
          revoked.isActiveAt(createdAt.add(const Duration(hours: 3))),
          isFalse,
        );
        expect(GroupInvitation.fromMap(revoked.toMap()), revoked);
      },
    );
  });

  group('FirebaseRuntimeConfig', () {
    test('resolves Android emulator host to 10.0.2.2 and iOS to localhost', () {
      final androidCfg = FirebaseRuntimeConfig.fromEnvironment(
        platformOverride: TargetPlatform.android,
        isWebOverride: false,
      );
      final iosCfg = FirebaseRuntimeConfig.fromEnvironment(
        platformOverride: TargetPlatform.iOS,
        isWebOverride: false,
      );

      expect(androidCfg.emulatorHost, '10.0.2.2');
      expect(iosCfg.emulatorHost, 'localhost');
      expect(androidCfg.region, 'europe-west3');
    });
  });
}
