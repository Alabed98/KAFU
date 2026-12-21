import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/repositories/auth_repository.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/storage_service.dart';

/// High-level session states driving navigation guards in `appRouterProvider`.
enum AppSessionStatus {
  loading,
  unauthenticated,
  needsProfile,
  needsGroup,
  authenticated,
}

/// Immutable representation of the signed-in user and active group session.
@immutable
class AppSessionState {
  const AppSessionState._({
    required this.status,
    this.uid,
    this.profile,
    this.activeGroupId,
  });

  const AppSessionState.loading() : this._(status: AppSessionStatus.loading);

  const AppSessionState.unauthenticated()
    : this._(status: AppSessionStatus.unauthenticated);

  const AppSessionState.needsProfile({
    required String uid,
    UserProfile? profile,
  }) : this._(
         status: AppSessionStatus.needsProfile,
         uid: uid,
         profile: profile,
       );

  const AppSessionState.needsGroup({
    required String uid,
    required UserProfile profile,
  }) : this._(status: AppSessionStatus.needsGroup, uid: uid, profile: profile);

  const AppSessionState.authenticated({
    required String uid,
    required UserProfile profile,
    required String activeGroupId,
  }) : this._(
         status: AppSessionStatus.authenticated,
         uid: uid,
         profile: profile,
         activeGroupId: activeGroupId,
       );

  final AppSessionStatus status;
  final String? uid;
  final UserProfile? profile;
  final String? activeGroupId;

  bool get isAuthenticated => uid != null && uid!.isNotEmpty;
  bool get hasCompleteProfile => profile?.isComplete ?? false;
  bool get hasActiveGroup => activeGroupId != null && activeGroupId!.isNotEmpty;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AppSessionState &&
            status == other.status &&
            uid == other.uid &&
            profile == other.profile &&
            activeGroupId == other.activeGroupId;
  }

  @override
  int get hashCode => Object.hash(status, uid, profile, activeGroupId);
}

/// Lazy Firebase Auth/Firestore/Functions service provider.
final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// Lazy Firebase Storage service provider.
final storageServiceProvider = Provider<StorageService>(
  (ref) => StorageService(),
);

/// Shared repository provider for authentication and profile streams.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    authService: ref.watch(authServiceProvider),
    storageService: ref.watch(storageServiceProvider),
  );
});

/// Stream of the currently authenticated user's UID (`null` when signed out).
final authUidStreamProvider = StreamProvider<String?>((ref) {
  return ref.watch(authRepositoryProvider).authStateUidChanges();
});

/// Live Firestore profile stream for a specific `uid`.
final userProfileStreamProvider = StreamProvider.family<UserProfile?, String>((
  ref,
  uid,
) {
  return ref.watch(authRepositoryProvider).watchUserProfile(uid);
});

/// Convenience stream combining [authUidStreamProvider] and `users/{uid}`.
final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(authUidStreamProvider).asData?.value;
  if (uid == null || uid.isEmpty) {
    return Stream<UserProfile?>.value(null);
  }
  return ref.watch(authRepositoryProvider).watchUserProfile(uid);
});

/// Global session provider observed by the GoRouter redirect guard and shell.
///
/// Streams live Firebase Auth + Firestore profile state in runtime and can be
/// cleanly overridden in unit/widget tests without initializing Firebase.
final appSessionProvider = Provider<AppSessionState>((ref) {
  final authUidAsync = ref.watch(authUidStreamProvider);
  return authUidAsync.when(
    loading: () => const AppSessionState.loading(),
    error: (_, _) => const AppSessionState.unauthenticated(),
    data: (uid) {
      if (uid == null || uid.isEmpty) {
        return const AppSessionState.unauthenticated();
      }
      final profileAsync = ref.watch(userProfileStreamProvider(uid));
      return profileAsync.when(
        loading: () => const AppSessionState.loading(),
        error: (_, _) => AppSessionState.needsProfile(uid: uid),
        data: (profile) {
          if (profile == null || !profile.isComplete) {
            return AppSessionState.needsProfile(uid: uid, profile: profile);
          }
          final activeGroupId = profile.activeGroupId;
          if (activeGroupId == null || activeGroupId.isEmpty) {
            return AppSessionState.needsGroup(uid: uid, profile: profile);
          }
          return AppSessionState.authenticated(
            uid: uid,
            profile: profile,
            activeGroupId: activeGroupId,
          );
        },
      );
    },
  );
});
