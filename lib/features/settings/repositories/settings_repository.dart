import 'package:kafu/models/user_profile.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/storage_service.dart';

/// Repository backing Settings screens (`PRD §4.10`, `AUTH-1`, `AUTH-2`, `AUTH-3`).
///
/// Wraps shared root services ([AuthService], [StorageService]) without
/// importing internal files of other features.
class SettingsRepository {
  SettingsRepository({
    required this._authService,
    required this._storageService,
  });

  final AuthService _authService;
  final StorageService _storageService;

  Future<UserProfile> updateProfile({
    required String uid,
    required String displayName,
    required String username,
    DateTime? birthday,
    bool clearBirthday = false,
    AvatarUploadData? avatar,
    bool clearPhotoUrl = false,
  }) async {
    try {
      String? uploadedPhotoUrl;
      if (avatar != null) {
        uploadedPhotoUrl = await _storageService.uploadUserAvatar(
          uid: uid,
          bytes: avatar.bytes,
          fileName: avatar.fileName,
          contentType: avatar.contentType,
        );
      }

      return await _authService.saveUserProfile(
        uid: uid,
        displayName: displayName,
        username: username,
        birthday: birthday,
        clearBirthday: clearBirthday,
        photoUrl: uploadedPhotoUrl,
        clearPhotoUrl: clearPhotoUrl && uploadedPhotoUrl == null,
      );
    } catch (error) {
      throw mapAuthError(error);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    } catch (error) {
      throw mapAuthError(error);
    }
  }

  Future<void> signOut() async {
    try {
      await _authService.signOut();
    } catch (error) {
      throw mapAuthError(error);
    }
  }

  Future<void> deleteAccount() async {
    try {
      await _authService.deleteAccount();
    } catch (error) {
      throw mapAuthError(error);
    }
  }
}
