import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/repositories/notification_repository.dart';
import 'package:kafu/services/notification_service.dart';

/// Injectable push-messaging client (overridable in tests so native platform
/// channels are never invoked on Windows).
final pushMessagingClientProvider = Provider<PushMessagingClient>(
  (ref) => FirebasePushMessagingClient(),
);

/// Low-level notification Firestore & FCM service provider.
final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(
    messagingClient: ref.watch(pushMessagingClientProvider),
  ),
);

/// Shared repository for notification settings, tokens, and inbox (ADR-013).
final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(ref.watch(notificationServiceProvider)),
);

/// Streams the signed-in user's notification preferences from
/// `users/{uid}/private/settings` (`PRD §4.9`, `PRD §4.10`).
final notificationSettingsStreamProvider =
    StreamProvider.autoDispose<NotificationSettings>((ref) {
      final uid = ref.watch(
        appSessionProvider.select((session) => session.uid),
      );
      if (uid == null || uid.isEmpty) {
        return Stream<NotificationSettings>.value(
          NotificationSettings.defaults(),
        );
      }
      return ref.watch(notificationRepositoryProvider).watchSettings(uid);
    });

/// Paginated limit for the active user's notification inbox (`PRD §4.9`).
class NotificationsPageLimitNotifier extends Notifier<int> {
  static const int maxLimit = 500;

  @override
  int build() {
    ref.watch(appSessionProvider.select((session) => session.activeGroupId));
    ref.watch(appSessionProvider.select((session) => session.uid));
    return AppConstants.defaultNotificationsPageSize;
  }

  void loadMore() {
    final next = state + AppConstants.defaultNotificationsPageSize;
    state = next > maxLimit ? maxLimit : next;
  }
}

final notificationsPageLimitProvider =
    NotifierProvider.autoDispose<NotificationsPageLimitNotifier, int>(
      NotificationsPageLimitNotifier.new,
    );

/// Streams the active group's notifications addressed to the current user
/// (`recipientUid == uid`, newest first, paginated via
/// [notificationsPageLimitProvider]).
final activeUserNotificationsProvider =
    StreamProvider.autoDispose<List<AppNotification>>((ref) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      final uid = ref.watch(
        appSessionProvider.select((session) => session.uid),
      );
      final limit = ref.watch(notificationsPageLimitProvider);
      if (groupId == null || groupId.isEmpty || uid == null || uid.isEmpty) {
        return Stream<List<AppNotification>>.value(const <AppNotification>[]);
      }
      return ref
          .watch(notificationRepositoryProvider)
          .watchUserNotifications(groupId: groupId, uid: uid, limit: limit);
    });

/// Count of unread notifications for the current user in the active group.
final unreadNotificationsCountProvider = Provider.autoDispose<int>((ref) {
  final notifications =
      ref.watch(activeUserNotificationsProvider).asData?.value ??
      const <AppNotification>[];
  return notifications.where((item) => !item.isRead).length;
});

/// Controller handling notification preference toggles, FCM token registration
/// & removal, and read-state mutations (`PRD §4.9`, `PRD §4.10`).
class NotificationActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  NotificationRepository get _repository =>
      ref.read(notificationRepositoryProvider);

  Future<T> _run<T>(Future<T> Function() action) async {
    state = const AsyncLoading<void>();
    try {
      final result = await action();
      if (ref.mounted) {
        state = const AsyncData<void>(null);
      }
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<void>(error, stackTrace);
      }
      rethrow;
    }
  }

  Future<void> setNotificationsEnabled({
    required String uid,
    required bool enabled,
  }) => _run(
    () => _repository.setNotificationsEnabled(uid: uid, enabled: enabled),
  );

  Future<void> setCategoryEnabled({
    required String uid,
    required NotificationCategory category,
    required bool enabled,
  }) => _run(
    () => _repository.setCategoryEnabled(
      uid: uid,
      category: category,
      enabled: enabled,
    ),
  );

  Future<bool> registerCurrentFcmToken({
    required String uid,
    bool requestPermission = true,
  }) => _run(
    () => _repository.registerCurrentFcmToken(
      uid: uid,
      requestPermission: requestPermission,
    ),
  );

  Future<void> removeCurrentFcmToken({required String uid, String? token}) =>
      _run(() => _repository.removeCurrentFcmToken(uid: uid, token: token));

  Future<void> markNotificationRead({
    required String groupId,
    required String notificationId,
  }) => _run(
    () => _repository.markNotificationRead(
      groupId: groupId,
      notificationId: notificationId,
    ),
  );

  Future<void> markAllRead({
    required String groupId,
    required List<AppNotification> notifications,
  }) => _run(
    () =>
        _repository.markAllRead(groupId: groupId, notifications: notifications),
  );
}

/// Shared provider for [NotificationActionsController].
final notificationActionsProvider =
    NotifierProvider<NotificationActionsController, AsyncValue<void>>(
      NotificationActionsController.new,
    );
