import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/model_timestamp.dart';
import 'package:kafu/models/user_profile.dart';

/// Maps Firebase Auth, Firestore, Storage, and Functions exceptions to typed,
/// user-safe [AppFailure] instances without leaking PII, tokens, or credentials.
AppFailure mapAuthError(Object error) {
  if (error is AppFailure) {
    return error;
  }

  if (error is FirebaseAuthException) {
    final code = error.code;
    return switch (code) {
      'network-request-failed' => NetworkFailure(debugCode: code),
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'INVALID_LOGIN_CREDENTIALS' => ValidationFailure(
        'E-Mail oder Passwort ist nicht korrekt.',
        debugCode: code,
      ),
      'invalid-email' => ValidationFailure(
        'Bitte gib eine gültige E-Mail-Adresse ein.',
        debugCode: code,
      ),
      'email-already-in-use' => ValidationFailure(
        'Für diese E-Mail-Adresse existiert bereits ein Konto.',
        debugCode: code,
      ),
      'weak-password' => ValidationFailure(
        'Das Passwort ist zu schwach. Verwende mindestens 8 Zeichen.',
        debugCode: code,
      ),
      'too-many-requests' => ValidationFailure(
        'Zu viele Versuche. Bitte warte kurz und versuche es erneut.',
        debugCode: code,
      ),
      'requires-recent-login' => UnauthorizedFailure(debugCode: code),
      'user-disabled' ||
      'operation-not-allowed' => ForbiddenFailure(debugCode: code),
      _ => UnknownFailure(debugCode: code),
    };
  }

  if (error is FirebaseFunctionsException) {
    final code = error.code;
    return switch (code) {
      'failed-precondition' => LastAdminFailure(debugCode: code),
      'unauthenticated' => UnauthorizedFailure(debugCode: code),
      'permission-denied' => ForbiddenFailure(debugCode: code),
      'unavailable' || 'deadline-exceeded' => NetworkFailure(debugCode: code),
      'invalid-argument' => ValidationFailure(
        'Ungültige Eingabe. Bitte prüfe deine Angaben.',
        debugCode: code,
      ),
      _ => UnknownFailure(debugCode: code),
    };
  }

  if (error is FirebaseException) {
    final code = error.code;
    return switch (code) {
      'unavailable' ||
      'network-request-failed' => NetworkFailure(debugCode: code),
      'unauthenticated' => UnauthorizedFailure(debugCode: code),
      'permission-denied' ||
      'unauthorized' => ForbiddenFailure(debugCode: code),
      _ => UnknownFailure(debugCode: code),
    };
  }

  return const UnknownFailure();
}

/// Low-level Firebase Auth, Firestore user profile, and EU Cloud Functions
/// service (`AUTH-1`, `AUTH-2`, `AUTH-3`).
class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _authOverride = auth,
       _firestoreOverride = firestore,
       _functionsOverride = functions;

  final FirebaseAuth? _authOverride;
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: AppConstants.firebaseRegion);

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _privateSettingsDoc(String uid) =>
      _userDoc(uid).collection('private').doc('settings');

  /// Emits the authenticated user's UID or `null` when signed out.
  Stream<String?> authStateUidChanges() {
    return _auth.authStateChanges().map((user) => user?.uid);
  }

  String? get currentUid => _auth.currentUser?.uid;

  /// Watches `users/{uid}` and yields a typed [UserProfile] or `null`.
  Stream<UserProfile?> watchUserProfile(String uid) {
    return _userDoc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        return null;
      }
      return UserProfile.fromMap(data, fallbackUid: snapshot.id);
    });
  }

  /// Loads `users/{uid}` once.
  Future<UserProfile?> getUserProfile(String uid) async {
    final snapshot = await _userDoc(uid).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      return null;
    }
    return UserProfile.fromMap(data, fallbackUid: snapshot.id);
  }

  Future<String> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = credential.user?.uid;
    if (uid == null || uid.isEmpty) {
      throw const UnauthorizedFailure(debugCode: 'missing-auth-user');
    }
    return uid;
  }

  /// Creates the Firebase Auth account plus `users/{uid}` and
  /// `users/{uid}/private/settings` matching `firestore.rules`.
  Future<UserProfile> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
    required String username,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw const UnauthorizedFailure(debugCode: 'missing-auth-user');
    }

    final now = DateTime.now().toUtc();
    final profile = UserProfile(
      uid: user.uid,
      username: username.trim(),
      displayName: displayName.trim(),
      createdAt: now,
      updatedAt: now,
    );

    final batch = _firestore.batch();
    batch.set(_userDoc(user.uid), profile.toMap());
    batch.set(_privateSettingsDoc(user.uid), _initialPrivateSettingsMap(now));
    await batch.commit();

    try {
      await user.updateDisplayName(profile.displayName);
    } on FirebaseException {
      // Display name is authoritative in Firestore `users/{uid}`.
    }

    return profile;
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Re-authenticates the signed-in user with [currentPassword] before
  /// updating to [newPassword].
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw const UnauthorizedFailure(debugCode: 'no-current-user');
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  /// Creates or updates `users/{uid}` while preserving immutable fields
  /// (`uid`, `createdAt`, `activeGroupId`) enforced by `firestore.rules`.
  Future<UserProfile> saveUserProfile({
    required String uid,
    required String displayName,
    required String username,
    DateTime? birthday,
    bool clearBirthday = false,
    String? photoUrl,
    bool clearPhotoUrl = false,
  }) async {
    final trimmedUid = uid.trim();
    if (trimmedUid.isEmpty) {
      throw const UnauthorizedFailure(debugCode: 'missing-uid');
    }

    final now = DateTime.now().toUtc();
    final existing = await getUserProfile(trimmedUid);

    final UserProfile updated;
    if (existing != null) {
      updated = existing.copyWith(
        displayName: displayName.trim(),
        username: username.trim(),
        birthday: birthday?.toUtc(),
        clearBirthday: clearBirthday,
        photoUrl: photoUrl,
        clearPhotoUrl: clearPhotoUrl,
        updatedAt: now,
      );
      await _userDoc(trimmedUid).set(updated.toMap());
    } else {
      updated = UserProfile(
        uid: trimmedUid,
        username: username.trim(),
        displayName: displayName.trim(),
        photoUrl: clearPhotoUrl ? null : photoUrl,
        birthday: clearBirthday ? null : birthday?.toUtc(),
        createdAt: now,
        updatedAt: now,
      );
      final batch = _firestore.batch();
      batch.set(_userDoc(trimmedUid), updated.toMap());
      batch.set(
        _privateSettingsDoc(trimmedUid),
        _initialPrivateSettingsMap(now),
      );
      await batch.commit();
    }

    final currentUser = _auth.currentUser;
    if (currentUser != null && currentUser.uid == trimmedUid) {
      try {
        await currentUser.updateDisplayName(updated.displayName);
      } on FirebaseException {
        // Firestore profile remains the source of truth.
      }
    }

    return updated;
  }

  Future<void> signOut() => _auth.signOut();

  /// Invokes the EU (`europe-west3`) `deleteAccount` Callable Function and
  /// clears the local Firebase Auth session afterwards.
  Future<void> deleteAccount() async {
    await _functions
        .httpsCallable('deleteAccount')
        .call<Map<String, dynamic>>();

    try {
      await _auth.signOut();
    } on FirebaseException {
      // Server already deleted the Auth user; ignore local sign-out race.
    }
  }

  Map<String, dynamic> _initialPrivateSettingsMap(DateTime now) =>
      <String, dynamic>{
        'notificationsEnabled': true,
        'fcmTokens': <String>[],
        'createdAt': toUtcTimestamp(now),
        'updatedAt': toUtcTimestamp(now),
      };
}
