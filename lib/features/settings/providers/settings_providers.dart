import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/settings/repositories/settings_repository.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/storage_service.dart';

/// Callback signature for selecting a new profile avatar in Settings.
typedef SettingsAvatarPicker = Future<AvatarUploadData?> Function();

/// Lazy service providers scoped to the Settings feature.
final settingsAuthServiceProvider = Provider<AuthService>(
  (ref) => AuthService(),
);

final settingsStorageServiceProvider = Provider<StorageService>(
  (ref) => StorageService(),
);

/// Repository provider for Settings, Edit Profile, and Change Password screens.
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(
    authService: ref.watch(settingsAuthServiceProvider),
    storageService: ref.watch(settingsStorageServiceProvider),
  );
});

/// Device image picker adapter for profile editing (overridable in widget tests).
final settingsAvatarPickerProvider = Provider<SettingsAvatarPicker>((ref) {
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

/// Controller handling async mutations for Settings screens.
class SettingsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  void reset() {
    state = const AsyncData<void>(null);
  }

  Future<AppFailure?> updateProfile({
    required String uid,
    required String displayName,
    required String username,
    DateTime? birthday,
    bool clearBirthday = false,
    AvatarUploadData? avatar,
    bool clearPhotoUrl = false,
  }) async {
    return _run(
      () => ref
          .read(settingsRepositoryProvider)
          .updateProfile(
            uid: uid,
            displayName: displayName,
            username: username,
            birthday: birthday,
            clearBirthday: clearBirthday,
            avatar: avatar,
            clearPhotoUrl: clearPhotoUrl,
          ),
    );
  }

  Future<AppFailure?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    return _run(
      () => ref
          .read(settingsRepositoryProvider)
          .changePassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
          ),
    );
  }

  Future<AppFailure?> signOut() async {
    return _run(() async {
      final uid = ref.read(appSessionProvider).uid;
      if (uid != null && uid.isNotEmpty) {
        try {
          await ref
              .read(notificationRepositoryProvider)
              .removeCurrentFcmToken(uid: uid);
        } catch (_) {
          // Best-effort token cleanup must never block signing out.
        }
      }
      await ref.read(settingsRepositoryProvider).signOut();
      return null;
    });
  }

  Future<AppFailure?> deleteAccount() async {
    return _run(() => ref.read(settingsRepositoryProvider).deleteAccount());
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

/// Global action state provider for Settings mutations.
final settingsControllerProvider =
    NotifierProvider<SettingsController, AsyncValue<void>>(
      SettingsController.new,
    );
