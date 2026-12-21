import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/notifications/widgets/notification_category_meta.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Card item representing a single user notification in the inbox (`PRD §4.9`).
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
    this.onMarkRead,
    this.now,
  });

  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback? onMarkRead;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final meta = NotificationCategoryMeta.resolve(
      notification.category,
      l10n: l10n,
      colors: colors,
    );
    final isUnread = !notification.isRead;
    final hasTarget =
        AppRoutes.resolveDeepLinkRoute(notification.targetRoute) != null;
    final statusLabel = isUnread
        ? l10n.notificationsUnreadLabel
        : l10n.notificationsReadLabel;

    return Semantics(
      button: true,
      label: '${notification.title}, $statusLabel',
      child: KafuCard(
        key: Key('notification-tile-${notification.id}'),
        onTap: onTap,
        borderColor: isUnread ? colors.accent.withValues(alpha: 0.55) : null,
        padding: const EdgeInsets.all(KafuSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _CategoryIconBadge(
              icon: meta.icon,
              color: meta.color,
              isUnread: isUnread,
            ),
            const SizedBox(width: KafuSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          notification.title,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: isUnread
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: KafuSpacing.sm),
                      Text(
                        formatNotificationTimestamp(
                          notification.createdAt,
                          now: now,
                        ),
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  if (notification.body.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: KafuSpacing.xs),
                    Text(
                      notification.body,
                      style: textTheme.bodyMedium?.copyWith(
                        color: isUnread
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: KafuSpacing.sm),
                  Row(
                    children: <Widget>[
                      if (isUnread) ...<Widget>[
                        Container(
                          key: Key(
                            'notification-unread-dot-${notification.id}',
                          ),
                          width: KafuSpacing.sm,
                          height: KafuSpacing.sm,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: KafuSpacing.xs),
                      ],
                      Expanded(
                        child: Text(
                          '${meta.title} · $statusLabel',
                          style: textTheme.labelSmall?.copyWith(
                            color: isUnread
                                ? colors.accent
                                : colors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isUnread && onMarkRead != null)
                        IconButton(
                          key: Key('notification-mark-read-${notification.id}'),
                          tooltip: l10n.notificationsMarkReadAction,
                          constraints: const BoxConstraints(
                            minWidth: AppConstants.minTouchTargetSize,
                            minHeight: AppConstants.minTouchTargetSize,
                          ),
                          icon: Icon(
                            Icons.done_rounded,
                            size: 20,
                            color: colors.accent,
                          ),
                          onPressed: onMarkRead,
                        ),
                      if (hasTarget)
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textSecondary,
                          size: 20,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryIconBadge extends StatelessWidget {
  const _CategoryIconBadge({
    required this.icon,
    required this.color,
    required this.isUnread,
  });

  final IconData icon;
  final Color color;
  final bool isUnread;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: isUnread
            ? color.withValues(alpha: 0.16)
            : colors.backgroundSecondary,
        borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
      ),
      child: Icon(
        icon,
        color: isUnread ? color : colors.textSecondary,
        size: 20,
      ),
    );
  }
}
