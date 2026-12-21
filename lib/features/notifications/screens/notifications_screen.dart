import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/notifications/widgets/notification_feedback_banner.dart';
import 'package:kafu/features/notifications/widgets/notification_tile.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:material_ui/material_ui.dart';

/// Notifications Center inbox screen (`/notifications`, `PRD §4.9`).
///
/// Displays the current user's own notifications (`recipientUid == uid`),
/// supports mark-read / mark-all-read, pagination, and safe deep-link taps.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key, this.onNavigateTarget});

  /// Optional navigation override for isolated widget tests; defaults to
  /// `context.go(route)`.
  final void Function(String route)? onNavigateTarget;

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  String? _bannerMessage;
  NotificationBannerTone _bannerTone = NotificationBannerTone.error;

  void _setBanner(String message, NotificationBannerTone tone) {
    if (!mounted) {
      return;
    }
    setState(() {
      _bannerMessage = message;
      _bannerTone = tone;
    });
  }

  Future<void> _markRead(AppNotification notification) async {
    if (notification.isRead) {
      return;
    }
    final groupId = ref.read(appSessionProvider).activeGroupId;
    if (groupId == null || groupId.isEmpty) {
      return;
    }
    setState(() => _bannerMessage = null);
    try {
      await ref
          .read(notificationActionsProvider.notifier)
          .markNotificationRead(
            groupId: groupId,
            notificationId: notification.id,
          );
    } on AppFailure catch (failure) {
      if (mounted) {
        _setBanner(
          failure.localizedMessage(context.l10n),
          NotificationBannerTone.error,
        );
      }
    } catch (_) {
      if (mounted) {
        _setBanner(
          context.l10n.commonErrorGeneric,
          NotificationBannerTone.error,
        );
      }
    }
  }

  Future<void> _markAllRead(List<AppNotification> notifications) async {
    final groupId = ref.read(appSessionProvider).activeGroupId;
    if (groupId == null || groupId.isEmpty) {
      return;
    }
    setState(() => _bannerMessage = null);
    try {
      await ref
          .read(notificationActionsProvider.notifier)
          .markAllRead(groupId: groupId, notifications: notifications);
      if (mounted) {
        _setBanner(
          context.l10n.notificationsAllMarkedReadMessage,
          NotificationBannerTone.success,
        );
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        _setBanner(
          failure.localizedMessage(context.l10n),
          NotificationBannerTone.error,
        );
      }
    } catch (_) {
      if (mounted) {
        _setBanner(
          context.l10n.commonErrorGeneric,
          NotificationBannerTone.error,
        );
      }
    }
  }

  Future<void> _handleTapNotification(AppNotification notification) async {
    if (!notification.isRead) {
      await _markRead(notification);
    }
    if (!mounted) {
      return;
    }
    final resolvedRoute = AppRoutes.resolveDeepLinkRoute(
      notification.targetRoute,
    );
    if (resolvedRoute == null) {
      _setBanner(
        context.l10n.notificationsDeepLinkError,
        NotificationBannerTone.warning,
      );
      return;
    }
    final customNavigate = widget.onNavigateTarget;
    if (customNavigate != null) {
      customNavigate(resolvedRoute);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      _setBanner(
        context.l10n.notificationsDeepLinkError,
        NotificationBannerTone.warning,
      );
      return;
    }
    router.go(resolvedRoute);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final notificationsAsync = ref.watch(activeUserNotificationsProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final currentLimit = ref.watch(notificationsPageLimitProvider);
    final isBusy = ref.watch(notificationActionsProvider).isLoading;
    final loadedItems =
        notificationsAsync.asData?.value ?? const <AppNotification>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notificationsInboxTitle),
        actions: <Widget>[
          if (unreadCount > 0)
            TextButton(
              key: const Key('notifications-mark-all-read-button'),
              onPressed: isBusy ? null : () => _markAllRead(loadedItems),
              child: Text(l10n.notificationsMarkAllReadAction),
            ),
          IconButton(
            key: const Key('notifications-open-settings-button'),
            tooltip: l10n.notificationsOpenSettingsAction,
            constraints: const BoxConstraints(
              minWidth: AppConstants.minTouchTargetSize,
              minHeight: AppConstants.minTouchTargetSize,
            ),
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.push(AppRoutes.settingsNotifications),
          ),
        ],
      ),
      body: SafeArea(
        child: AsyncStateView.fromAsyncValue<List<AppNotification>>(
          value: notificationsAsync,
          isEmpty: (items) => items.isEmpty,
          emptyIcon: Icons.notifications_none_rounded,
          emptyTitle: l10n.notificationsInboxEmptyTitle,
          emptySubtitle: l10n.notificationsInboxEmptyBody,
          onRetry: () => ref.invalidate(activeUserNotificationsProvider),
          dataBuilder: (context, notifications) {
            final canLoadMore =
                notifications.length >= currentLimit &&
                currentLimit < NotificationsPageLimitNotifier.maxLimit;

            return ListView(
              key: const Key('notifications-inbox-list'),
              padding: KafuSpacing.pagePadding,
              children: <Widget>[
                if (_bannerMessage != null) ...<Widget>[
                  NotificationFeedbackBanner(
                    key: const Key('notifications-inbox-banner'),
                    message: _bannerMessage!,
                    tone: _bannerTone,
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                if (unreadCount > 0) ...<Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      key: const Key('notifications-unread-badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: KafuSpacing.sm + KafuSpacing.xs,
                        vertical: KafuSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(
                          KafuSpacing.radiusFull,
                        ),
                      ),
                      child: Text(
                        l10n.notificationsUnreadBadge(unreadCount),
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                for (final notification in notifications) ...<Widget>[
                  NotificationTile(
                    notification: notification,
                    onTap: () => _handleTapNotification(notification),
                    onMarkRead: notification.isRead || isBusy
                        ? null
                        : () => _markRead(notification),
                  ),
                  const SizedBox(height: KafuSpacing.sm),
                ],
                if (canLoadMore) ...<Widget>[
                  const SizedBox(height: KafuSpacing.sm),
                  KafuButton(
                    key: const Key('notifications-load-more-button'),
                    label: l10n.notificationsLoadMoreAction,
                    variant: KafuButtonVariant.secondary,
                    expand: true,
                    onPressed: () => ref
                        .read(notificationsPageLimitProvider.notifier)
                        .loadMore(),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
