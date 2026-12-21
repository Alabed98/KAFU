import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/storage_service.dart';

export 'package:kafu/providers/app_session_provider.dart'
    show
        authRepositoryProvider,
        authServiceProvider,
        authUidStreamProvider,
        currentUserProfileProvider,
        storageServiceProvider,
        userProfileStreamProvider;

/// Callback signature for picking an avatar image from the device gallery.
typedef AvatarImagePicker = Future<AvatarUploadData?> Function();

/// Device image picker adapter for profile setup (overridable in widget tests).
final authAvatarPickerProvider = Provider<AvatarImagePicker>((ref) {
  final picker = ImagePicker();
  return () async {
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) {
      return null;
    }
    final bytes = await picked.readAsBytes();
    return AvatarUploadData(
      bytes: bytes,
      fileName: picked.name,
      contentType: picked.mimeType,
    );
  };
});

/// Action controller driving loading/error states across Auth screens.
class AuthActionController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  void reset() {
    state = const AsyncData<void>(null);
  }

  Future<AppFailure?> signIn({
    required String email,
    required String password,
  }) async {
    return _run(
      () => ref
          .read(authRepositoryProvider)
          .signInWithEmailAndPassword(email: email, password: password),
    );
  }

  Future<AppFailure?> register({
    required String email,
    required String password,
    required String displayName,
    required String username,
  }) async {
    return _run(
      () => ref
          .read(authRepositoryProvider)
          .registerWithEmailAndPassword(
            email: email,
            password: password,
            displayName: displayName,
            username: username,
          ),
    );
  }

  Future<AppFailure?> sendPasswordResetEmail({required String email}) async {
    return _run(
      () =>
          ref.read(authRepositoryProvider).sendPasswordResetEmail(email: email),
    );
  }

  Future<AppFailure?> completeProfileSetup({
    required String uid,
    required String displayName,
    required String username,
    DateTime? birthday,
    bool clearBirthday = false,
    AvatarUploadData? avatar,
  }) async {
    return _run(
      () => ref
          .read(authRepositoryProvider)
          .updateProfile(
            uid: uid,
            displayName: displayName,
            username: username,
            birthday: birthday,
            clearBirthday: clearBirthday,
            avatar: avatar,
          ),
    );
  }

  Future<AppFailure?> _run(Future<Object?> Function() action) async {
    state = const AsyncLoading<void>();
    try {
      await action();
      if (ref.mounted) {
        state = const AsyncData<void>(null);
      }
      return null;
    } on AppFailure catch (failure, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<void>(failure, stackTrace);
      }
      return failure;
    } catch (error, stackTrace) {
      final failure = mapAuthError(error);
      if (ref.mounted) {
        state = AsyncError<void>(failure, stackTrace);
      }
      return failure;
    }
  }
}

/// Global action state provider for login, register, reset, and profile setup.
final authActionControllerProvider =
    NotifierProvider<AuthActionController, AsyncValue<void>>(
      AuthActionController.new,
    );
