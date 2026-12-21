import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/storage_service.dart';

/// Shared repository encapsulating authentication, user profile management,
/// avatar upload, and account deletion with typed [AppFailure] error mapping.
class AuthRepository {
  AuthRepository({required this._authService, required this._storageService});

  final AuthService _authService;
  final StorageService _storageService;

  Stream<String?> authStateUidChanges() {
    return _authService.authStateUidChanges().handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapAuthError(error), stackTrace);
    });
  }

  String? get currentUid => _authService.currentUid;

  Stream<UserProfile?> watchUserProfile(String uid) {
    return _authService.watchUserProfile(uid).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapAuthError(error), stackTrace);
    });
  }

  Future<String> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _authService.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (error) {
      throw mapAuthError(error);
    }
  }

  Future<UserProfile> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
    required String username,
  }) async {
    try {
      return await _authService.registerWithEmailAndPassword(
        email: email,
        password: password,
        displayName: displayName,
        username: username,
      );
    } catch (error) {
      throw mapAuthError(error);
    }
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _authService.sendPasswordResetEmail(email: email);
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

  /// Updates the user's profile and optionally uploads a validated avatar first.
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
