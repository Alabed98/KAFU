import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/auth/models/auth_validators.dart';
import 'package:kafu/features/auth/repositories/auth_repository.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthService extends Mock implements AuthService {}

class _MockStorageService extends Mock implements StorageService {}

UserProfile _sampleProfile({String? photoUrl}) {
  final now = DateTime.utc(2026, 12, 8, 12, 0);
  return UserProfile(
    uid: 'uid-1',
    username: 'alex',
    displayName: 'Alex KAFU',
    photoUrl: photoUrl,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(Uint8List(0));
  });

  group('StorageService validation & naming', () {
    test('accepts supported raster MIME types and normalizes image/jpg', () {
      final bytes = Uint8List.fromList(<int>[1, 2, 3, 4]);

      expect(
        StorageService.validateAvatar(
          bytes: bytes,
          fileName: 'photo.jpg',
          contentType: 'image/jpg',
        ),
        'image/jpeg',
      );
      expect(
        StorageService.validateAvatar(
          bytes: bytes,
          fileName: 'photo.png',
          contentType: 'image/png',
        ),
        'image/png',
      );
      expect(
        StorageService.validateAvatar(bytes: bytes, fileName: 'photo.webp'),
        'image/webp',
      );
      expect(
        StorageService.validateAvatar(bytes: bytes, fileName: 'IMG_1001.HEIC'),
        'image/heic',
      );
      expect(
        StorageService.validateAvatar(bytes: bytes, fileName: 'IMG_1002.heif'),
        'image/heif',
      );
    });

    test('rejects empty, oversized (>10 MB), and non-raster files', () {
      expect(
        () => StorageService.validateAvatar(
          bytes: Uint8List(0),
          fileName: 'empty.jpg',
          contentType: 'image/jpeg',
        ),
        throwsA(isA<ValidationFailure>()),
      );

      final tooLarge = Uint8List(AppConstants.maxAvatarSizeBytes + 1);
      expect(
        () => StorageService.validateAvatar(
          bytes: tooLarge,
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

      final exactLimit = Uint8List(AppConstants.maxAvatarSizeBytes);
      expect(
        StorageService.validateAvatar(
          bytes: exactLimit,
          fileName: 'limit.png',
          contentType: 'image/png',
        ),
        'image/png',
      );

      final bytes = Uint8List.fromList(<int>[1, 2, 3]);
      for (final invalid in const <(String, String?)>[
        ('vector.svg', 'image/svg+xml'),
        ('anim.gif', 'image/gif'),
        ('doc.pdf', 'application/pdf'),
        ('unknown.bin', null),
      ]) {
        expect(
          () => StorageService.validateAvatar(
            bytes: bytes,
            fileName: invalid.$1,
            contentType: invalid.$2,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.debugCode,
              'debugCode',
              'avatar-invalid-mime',
            ),
          ),
        );
      }
    });

    test('sanitizes path traversal and unsafe characters in filenames', () {
      final safe = StorageService.sanitizeFileName(
        '../../secret/my avatar (1).PNG',
        contentType: 'image/png',
        timestamp: DateTime.utc(2026, 12, 8, 12, 0),
      );

      expect(safe.contains('/'), isFalse);
      expect(safe.contains('..'), isFalse);
      expect(safe.endsWith('.png'), isTrue);
    });
  });

  group('mapAuthError', () {
    test('maps FirebaseAuthException codes to typed AppFailures', () {
      expect(
        mapAuthError(FirebaseAuthException(code: 'network-request-failed')),
        isA<NetworkFailure>(),
      );
      expect(
        mapAuthError(FirebaseAuthException(code: 'invalid-credential')),
        isA<ValidationFailure>(),
      );
      expect(
        mapAuthError(FirebaseAuthException(code: 'wrong-password')),
        isA<ValidationFailure>(),
      );
      expect(
        mapAuthError(FirebaseAuthException(code: 'email-already-in-use')),
        isA<ValidationFailure>(),
      );
      expect(
        mapAuthError(FirebaseAuthException(code: 'weak-password')),
        isA<ValidationFailure>(),
      );
      expect(
        mapAuthError(FirebaseAuthException(code: 'requires-recent-login')),
        isA<UnauthorizedFailure>(),
      );
      expect(
        mapAuthError(FirebaseAuthException(code: 'user-disabled')),
        isA<ForbiddenFailure>(),
      );
      expect(
        mapAuthError(FirebaseAuthException(code: 'something-unexpected')),
        isA<UnknownFailure>(),
      );
    });

    test(
      'maps FirebaseFunctionsException failed-precondition to LastAdminFailure',
      () {
        final failure = mapAuthError(
          FirebaseFunctionsException(
            code: 'failed-precondition',
            message: 'Last admin cannot delete account',
          ),
        );
        expect(failure, isA<LastAdminFailure>());
        expect(
          mapAuthError(
            FirebaseFunctionsException(
              code: 'unauthenticated',
              message: 'nope',
            ),
          ),
          isA<UnauthorizedFailure>(),
        );
        expect(
          mapAuthError(
            FirebaseFunctionsException(code: 'unavailable', message: 'offline'),
          ),
          isA<NetworkFailure>(),
        );
      },
    );

    test(
      'maps generic FirebaseException and preserves existing AppFailure',
      () {
        expect(
          mapAuthError(
            FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
            ),
          ),
          isA<ForbiddenFailure>(),
        );
        expect(
          mapAuthError(
            FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
          ),
          isA<NetworkFailure>(),
        );

        const original = GroupFullFailure(debugCode: 'full');
        expect(mapAuthError(original), same(original));
        expect(mapAuthError(StateError('boom')), isA<UnknownFailure>());
      },
    );
  });

  group('AuthRepository', () {
    late _MockAuthService authService;
    late _MockStorageService storageService;
    late AuthRepository repository;

    setUp(() {
      authService = _MockAuthService();
      storageService = _MockStorageService();
      repository = AuthRepository(
        authService: authService,
        storageService: storageService,
      );
    });

    test(
      'signInWithEmailAndPassword delegates and maps auth exceptions',
      () async {
        when(
          () => authService.signInWithEmailAndPassword(
            email: 'alex@kafu.app',
            password: 'password123',
          ),
        ).thenAnswer((_) async => 'uid-1');

        final uid = await repository.signInWithEmailAndPassword(
          email: 'alex@kafu.app',
          password: 'password123',
        );
        expect(uid, 'uid-1');

        when(
          () => authService.signInWithEmailAndPassword(
            email: 'bad@kafu.app',
            password: 'wrong',
          ),
        ).thenThrow(FirebaseAuthException(code: 'invalid-credential'));

        await expectLater(
          repository.signInWithEmailAndPassword(
            email: 'bad@kafu.app',
            password: 'wrong',
          ),
          throwsA(isA<ValidationFailure>()),
        );
      },
    );

    test('updateProfile uploads avatar first when provided', () async {
      final avatarBytes = Uint8List.fromList(<int>[1, 2, 3]);
      final expectedProfile = _sampleProfile(
        photoUrl: 'https://storage.example/avatar.png',
      );

      when(
        () => storageService.uploadUserAvatar(
          uid: 'uid-1',
          bytes: avatarBytes,
          fileName: 'avatar.png',
          contentType: 'image/png',
        ),
      ).thenAnswer((_) async => 'https://storage.example/avatar.png');

      when(
        () => authService.saveUserProfile(
          uid: 'uid-1',
          displayName: 'Alex KAFU',
          username: 'alex',
          birthday: null,
          clearBirthday: false,
          photoUrl: 'https://storage.example/avatar.png',
          clearPhotoUrl: false,
        ),
      ).thenAnswer((_) async => expectedProfile);

      final result = await repository.updateProfile(
        uid: 'uid-1',
        displayName: 'Alex KAFU',
        username: 'alex',
        avatar: AvatarUploadData(
          bytes: avatarBytes,
          fileName: 'avatar.png',
          contentType: 'image/png',
        ),
      );

      expect(result, expectedProfile);
      verify(
        () => storageService.uploadUserAvatar(
          uid: 'uid-1',
          bytes: avatarBytes,
          fileName: 'avatar.png',
          contentType: 'image/png',
        ),
      ).called(1);
    });

    test(
      'deleteAccount maps failed-precondition to LastAdminFailure',
      () async {
        when(() => authService.deleteAccount()).thenThrow(
          FirebaseFunctionsException(
            code: 'failed-precondition',
            message: 'last admin',
          ),
        );

        await expectLater(
          repository.deleteAccount(),
          throwsA(isA<LastAdminFailure>()),
        );
      },
    );

    test(
      'streams forward auth UID and profile updates and map stream errors',
      () async {
        when(() => authService.authStateUidChanges()).thenAnswer(
          (_) => Stream<String?>.fromIterable(<String?>[null, 'uid-1']),
        );

        await expectLater(
          repository.authStateUidChanges(),
          emitsInOrder(<Object?>[null, 'uid-1', emitsDone]),
        );

        when(() => authService.watchUserProfile('uid-1')).thenAnswer(
          (_) => Stream<UserProfile?>.error(
            FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
            ),
          ),
        );

        await expectLater(
          repository.watchUserProfile('uid-1'),
          emitsError(isA<ForbiddenFailure>()),
        );
      },
    );

    test(
      'AuthValidators checks email, password, displayName, and username',
      () {
        expect(AuthValidators.validateEmail(''), isNotNull);
        expect(AuthValidators.validateEmail('invalid'), isNotNull);
        expect(AuthValidators.validateEmail('alex@kafu.app'), isNull);

        expect(AuthValidators.validateNewPassword('short'), isNotNull);
        expect(AuthValidators.validateNewPassword('12345678'), isNull);

        expect(
          AuthValidators.validatePasswordConfirmation(
            'different',
            password: '12345678',
          ),
          isNotNull,
        );
        expect(
          AuthValidators.validatePasswordConfirmation(
            '12345678',
            password: '12345678',
          ),
          isNull,
        );

        expect(AuthValidators.validateUsername('a'), isNotNull);
        expect(AuthValidators.validateUsername('has space'), isNotNull);
        expect(AuthValidators.validateUsername('alex_01'), isNull);
        expect(AuthValidators.validateDisplayName('   '), isNotNull);
        expect(AuthValidators.validateDisplayName('Alex'), isNull);
      },
    );
  });
}
