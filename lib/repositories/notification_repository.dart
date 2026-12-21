import 'package:firebase_core/firebase_core.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/app_notification.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/services/notification_service.dart';

/// Shared repository for notification preferences, FCM token lifecycle, and
/// per-user in-app notifications (`PRD §4.9`, `PRD §4.10`, `EVT-6`, ADR-013).
class NotificationRepository {
  const NotificationRepository(this._service);

  final NotificationService _service;

  static AppFailure mapError(Object error) {
    if (error is AppFailure) {
      return error;
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' ||
        'unauthorized' => ForbiddenFailure(debugCode: code),
        'unavailable' ||
        'network-request-failed' ||
        'deadline-exceeded' => NetworkFailure(debugCode: code),
        _ => UnknownFailure(debugCode: code),
      };
    }
    return const UnknownFailure(debugCode: 'notification-unexpected');
  }

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } catch (error) {
      throw mapError(error);
    }
  }

  Stream<NotificationSettings> watchSettings(String uid) {
    return _service.watchSettings(uid).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Future<void> setNotificationsEnabled({
    required String uid,
    required bool enabled,
  }) {
    if (uid.trim().isEmpty) {
      return Future<void>.error(
        const UnauthorizedFailure(debugCode: 'missing-uid'),
      );
    }
    return _guard(
      () => _service.setNotificationsEnabled(uid: uid.trim(), enabled: enabled),
    );
  }

  Future<void> setCategoryEnabled({
    required String uid,
    required NotificationCategory category,
    required bool enabled,
  }) {
    if (uid.trim().isEmpty) {
      return Future<void>.error(
        const UnauthorizedFailure(debugCode: 'missing-uid'),
      );
    }
    return _guard(
      () => _service.setCategoryEnabled(
        uid: uid.trim(),
        category: category,
        enabled: enabled,
      ),
    );
  }

  Future<bool> hasDevicePushPermission() =>
      _guard(_service.hasDevicePushPermission);

  /// Requests permission (optional), obtains the device FCM token lazily, and
  /// stores it in `users/{uid}/private/settings`. Returns `true` when a token
  /// was registered, `false` when unsupported or permission was declined.
  Future<bool> registerCurrentFcmToken({
    required String uid,
    bool requestPermission = true,
  }) {
    if (uid.trim().isEmpty) {
      return Future<bool>.error(
        const UnauthorizedFailure(debugCode: 'missing-uid'),
      );
    }
    return _guard(() async {
      final token = await _service.fetchDeviceFcmToken(
        requestPermission: requestPermission,
      );
      if (token == null || token.trim().isEmpty) {
        return false;
      }
      await _service.addFcmToken(uid: uid.trim(), token: token.trim());
      return true;
    });
  }

  /// Persists an already-obtained/refreshed FCM token for [uid].
  Future<void> saveFcmToken({required String uid, required String token}) {
    if (uid.trim().isEmpty) {
      return Future<void>.error(
        const UnauthorizedFailure(debugCode: 'missing-uid'),
      );
    }
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      return Future<void>.value();
    }
    return _guard(() => _service.addFcmToken(uid: uid.trim(), token: trimmed));
  }

  /// Removes [token] (or the current device's FCM token if omitted) from
  /// `users/{uid}/private/settings` (e.g., on sign-out or master toggle off).
  Future<void> removeCurrentFcmToken({required String uid, String? token}) {
    if (uid.trim().isEmpty) {
      return Future<void>.error(
        const UnauthorizedFailure(debugCode: 'missing-uid'),
      );
    }
    return _guard(() async {
      final resolvedToken =
          token?.trim() ??
          await _service.fetchDeviceFcmToken(requestPermission: false);
      if (resolvedToken == null || resolvedToken.isEmpty) {
        return;
      }
      await _service.removeFcmToken(uid: uid.trim(), token: resolvedToken);
    });
  }

  Stream<String> get onTokenRefresh => _service.onTokenRefresh;

  Future<String?> getInitialSafeTargetRoute() =>
      _service.getInitialSafeTargetRoute();

  Stream<String> get onSafeNotificationTapRoute =>
      _service.onSafeNotificationTapRoute;

  Stream<ForegroundPushMessage> get onForegroundMessage =>
      _service.onForegroundMessage;

  Stream<List<AppNotification>> watchUserNotifications({
    required String groupId,
    required String uid,
    int limit = AppConstants.defaultNotificationsPageSize,
  }) {
    return _service
        .watchUserNotifications(groupId: groupId, uid: uid, limit: limit)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Future<void> markNotificationRead({
    required String groupId,
    required String notificationId,
  }) => _guard(
    () => _service.markNotificationRead(
      groupId: groupId,
      notificationId: notificationId,
    ),
  );

  Future<void> markAllRead({
    required String groupId,
    required List<AppNotification> notifications,
  }) {
    final unreadIds = notifications
        .where((item) => !item.isRead)
        .map((item) => item.id)
        .toList(growable: false);
    if (unreadIds.isEmpty) {
      return Future<void>.value();
    }
    return _guard(
      () => _service.markAllNotificationsRead(
        groupId: groupId,
        notificationIds: unreadIds,
      ),
    );
  }
}
