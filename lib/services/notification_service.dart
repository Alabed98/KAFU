import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart' as fcm;
import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/app_notification.dart';
import 'package:kafu/models/notification_settings.dart';

/// Injectable push-messaging client encapsulating `firebase_messaging` (ADR-016).
///
/// Kept lazily initialized so Windows unit/widget tests never invoke native
/// platform channels.
abstract interface class PushMessagingClient {
  Future<bool> hasPermission();

  Future<bool> requestPermission();

  /// Returns the current device FCM registration token, or `null` when
  /// unavailable/unsupported. Never log the returned token.
  Future<String?> getToken();

  Stream<String> get onTokenRefresh;

  Future<String?> getInitialTargetRoute();

  Stream<String> get onNotificationTapRoute;

  Stream<ForegroundPushMessage> get onForegroundMessage;
}

/// Production [PushMessagingClient] backed lazily by `FirebaseMessaging`.
class FirebasePushMessagingClient implements PushMessagingClient {
  FirebasePushMessagingClient({fcm.FirebaseMessaging? messaging})
    : _messagingOverride = messaging;

  final fcm.FirebaseMessaging? _messagingOverride;
  fcm.FirebaseMessaging? _lazyMessaging;
  String? _cachedToken;

  bool get _isPlatformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  fcm.FirebaseMessaging? _tryMessaging() {
    if (_messagingOverride != null) {
      return _messagingOverride;
    }
    if (!_isPlatformSupported || Firebase.apps.isEmpty) {
      return null;
    }
    return _lazyMessaging ??= fcm.FirebaseMessaging.instance;
  }

  static bool _isAuthorized(fcm.AuthorizationStatus status) =>
      status == fcm.AuthorizationStatus.authorized ||
      status == fcm.AuthorizationStatus.provisional;

  @override
  Future<bool> hasPermission() async {
    final messaging = _tryMessaging();
    if (messaging == null) {
      return false;
    }
    final settings = await messaging.getNotificationSettings();
    return _isAuthorized(settings.authorizationStatus);
  }

  @override
  Future<bool> requestPermission() async {
    final messaging = _tryMessaging();
    if (messaging == null) {
      return false;
    }
    final settings = await messaging.requestPermission();
    return _isAuthorized(settings.authorizationStatus);
  }

  @override
  Future<String?> getToken() async {
    final messaging = _tryMessaging();
    if (messaging == null) {
      return null;
    }
    if (_cachedToken != null && _cachedToken!.isNotEmpty) {
      return _cachedToken;
    }
    final nextTokenFuture = messaging.onRegistered
        .map((token) => token.trim())
        .where((token) => token.isNotEmpty)
        .first
        .timeout(const Duration(seconds: 5), onTimeout: () => '');
    await messaging.register();
    final token = await nextTokenFuture;
    if (token.isEmpty) {
      return null;
    }
    _cachedToken = token;
    return token;
  }

  @override
  Stream<String> get onTokenRefresh {
    final messaging = _tryMessaging();
    if (messaging == null) {
      return const Stream<String>.empty();
    }
    return messaging.onRegistered
        .map((token) => token.trim())
        .where((token) => token.isNotEmpty)
        .map((token) {
          _cachedToken = token;
          return token;
        });
  }

  @override
  Future<String?> getInitialTargetRoute() async {
    final messaging = _tryMessaging();
    if (messaging == null) {
      return null;
    }
    final message = await messaging.getInitialMessage();
    final route = message?.data['targetRoute'] as String?;
    return isSafeNotificationTargetRoute(route) ? route : null;
  }

  @override
  Stream<String> get onNotificationTapRoute {
    if (_messagingOverride == null &&
        (!_isPlatformSupported || Firebase.apps.isEmpty)) {
      return const Stream<String>.empty();
    }
    return fcm.FirebaseMessaging.onMessageOpenedApp
        .map((message) => message.data['targetRoute'] as String?)
        .where(isSafeNotificationTargetRoute)
        .cast<String>();
  }

  @override
  Stream<ForegroundPushMessage> get onForegroundMessage {
    if (_messagingOverride == null &&
        (!_isPlatformSupported || Firebase.apps.isEmpty)) {
      return const Stream<ForegroundPushMessage>.empty();
    }
    return fcm.FirebaseMessaging.onMessage
        .map(
          (message) => ForegroundPushMessage.fromPayload(
            title: message.notification?.title,
            body: message.notification?.body,
            data: message.data,
          ),
        )
        .where((msg) => msg.title.isNotEmpty || msg.body.isNotEmpty);
  }
}

/// Low-level service for user notification preferences
/// (`users/{uid}/private/settings`), FCM tokens, and group notification inbox
/// (`groups/{groupId}/notifications`) (`PRD §4.9`, `PRD §4.10`, `EVT-6`).
class NotificationService {
  NotificationService({this.firestore, PushMessagingClient? messagingClient})
    : _messagingClient = messagingClient ?? FirebasePushMessagingClient();

  @visibleForTesting
  final FirebaseFirestore? firestore;
  final PushMessagingClient _messagingClient;

  FirebaseFirestore _db() {
    if (firestore != null) {
      return firestore!;
    }
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }
    return FirebaseFirestore.instance;
  }

  DocumentReference<Map<String, dynamic>> _settingsDoc(String uid) =>
      _db().collection('users').doc(uid).collection('private').doc('settings');

  CollectionReference<Map<String, dynamic>> _notificationsCol(String groupId) =>
      _db().collection('groups').doc(groupId).collection('notifications');

  Stream<NotificationSettings> watchSettings(String uid) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<NotificationSettings>.error(error);
    }
    return db
        .collection('users')
        .doc(uid)
        .collection('private')
        .doc('settings')
        .snapshots()
        .map((snap) {
          final data = snap.data();
          if (!snap.exists || data == null) {
            return NotificationSettings.defaults();
          }
          return NotificationSettings.fromMap(data);
        });
  }

  Future<void> setNotificationsEnabled({
    required String uid,
    required bool enabled,
  }) {
    return _settingsDoc(uid).set(<String, dynamic>{
      'notificationsEnabled': enabled,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> setCategoryEnabled({
    required String uid,
    required NotificationCategory category,
    required bool enabled,
  }) {
    return _settingsDoc(uid).set(<String, dynamic>{
      'preferences': <String, bool>{category.value: enabled},
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> addFcmToken({required String uid, required String token}) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final docRef = _settingsDoc(uid);
    final snapshot = await docRef.get();
    final existing = snapshot.exists && snapshot.data() != null
        ? NotificationSettings.fromMap(snapshot.data()!).fcmTokens
        : const <String>[];

    final deduped = <String>[
      for (final existingToken in existing)
        if (existingToken != trimmed) existingToken,
      trimmed,
    ];
    final bounded = deduped.length > AppConstants.maxFcmTokensPerUser
        ? deduped.sublist(deduped.length - AppConstants.maxFcmTokensPerUser)
        : deduped;

    await docRef.set(<String, dynamic>{
      'fcmTokens': bounded,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> removeFcmToken({required String uid, required String token}) {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      return Future<void>.value();
    }
    return _settingsDoc(uid).set(<String, dynamic>{
      'fcmTokens': FieldValue.arrayRemove(<String>[trimmed]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<bool> hasDevicePushPermission() => _messagingClient.hasPermission();

  Future<String?> fetchDeviceFcmToken({bool requestPermission = true}) async {
    if (requestPermission) {
      final granted = await _messagingClient.requestPermission();
      if (!granted) {
        return null;
      }
    }
    return _messagingClient.getToken();
  }

  Stream<String> get onTokenRefresh => _messagingClient.onTokenRefresh;

  Future<String?> getInitialSafeTargetRoute() async {
    final route = await _messagingClient.getInitialTargetRoute();
    return isSafeNotificationTargetRoute(route) ? route : null;
  }

  Stream<String> get onSafeNotificationTapRoute => _messagingClient
      .onNotificationTapRoute
      .where(isSafeNotificationTargetRoute);

  Stream<ForegroundPushMessage> get onForegroundMessage =>
      _messagingClient.onForegroundMessage;

  Stream<List<AppNotification>> watchUserNotifications({
    required String groupId,
    required String uid,
    int limit = AppConstants.defaultNotificationsPageSize,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<AppNotification>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('notifications')
        .where('recipientUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map(
                (doc) => AppNotification.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<AppNotification>.unmodifiable(items);
        });
  }

  Future<void> markNotificationRead({
    required String groupId,
    required String notificationId,
  }) {
    return _notificationsCol(groupId)
        .doc(notificationId)
        .update(<String, dynamic>{
          'isRead': true,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  Future<void> markAllNotificationsRead({
    required String groupId,
    required List<String> notificationIds,
  }) async {
    final uniqueIds = notificationIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (uniqueIds.isEmpty) {
      return;
    }
    final batch = _db().batch();
    final col = _notificationsCol(groupId);
    for (final id in uniqueIds) {
      batch.update(col.doc(id), <String, dynamic>{
        'isRead': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}
