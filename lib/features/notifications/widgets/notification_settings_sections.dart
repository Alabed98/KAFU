import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/notifications/widgets/notification_category_meta.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Card displaying this device's push registration status and register/unregister
/// actions (`PRD §4.9`, `PRD §4.10`).
class NotificationDevicePushCard extends StatelessWidget {
  const NotificationDevicePushCard({
    super.key,
    required this.notificationsEnabled,
    required this.hasRegisteredToken,
    required this.isBusy,
    required this.onRegister,
    required this.onUnregister,
  });

  final bool notificationsEnabled;
  final bool hasRegisteredToken;
  final bool isBusy;
  final VoidCallback onRegister;
  final VoidCallback onUnregister;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final String statusText;
    final Color statusColor;
    if (!notificationsEnabled) {
      statusText = l10n.notificationsDevicePushDisabled;
      statusColor = colors.textSecondary;
    } else if (hasRegisteredToken) {
      statusText = l10n.notificationsDevicePushRegistered;
      statusColor = colors.success;
    } else {
      statusText = l10n.notificationsDevicePushUnavailable;
      statusColor = colors.warning;
    }

    return KafuCard(
      key: const Key('notification-device-push-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.notifications_active_outlined,
                color: statusColor,
                size: 20,
              ),
              const SizedBox(width: KafuSpacing.sm),
              Expanded(
                child: Text(
                  l10n.notificationsDevicePushTitle,
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.xs),
          Text(
            statusText,
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
          if (notificationsEnabled) ...<Widget>[
            const SizedBox(height: KafuSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: KafuButton(
                    key: const Key('notification-register-device-button'),
                    label: l10n.notificationsDevicePushEnableAction,
                    variant: hasRegisteredToken
                        ? KafuButtonVariant.secondary
                        : KafuButtonVariant.primary,
                    isLoading: isBusy,
                    expand: true,
                    onPressed: onRegister,
                  ),
                ),
                if (hasRegisteredToken) ...<Widget>[
                  const SizedBox(width: KafuSpacing.sm),
                  KafuButton(
                    key: const Key('notification-unregister-device-button'),
                    label: l10n.notificationsDevicePushDisableAction,
                    variant: KafuButtonVariant.ghost,
                    onPressed: isBusy ? null : onUnregister,
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Toggle row for one of the 7 individually controllable notification categories.
class NotificationCategorySwitchTile extends StatelessWidget {
  const NotificationCategorySwitchTile({
    super.key,
    required this.category,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final NotificationCategory category;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final meta = NotificationCategoryMeta.resolve(
      category,
      l10n: context.l10n,
      colors: colors,
    );

    return SwitchListTile(
      key: Key('notification-category-switch-${category.value}'),
      secondary: Icon(
        meta.icon,
        color: enabled ? meta.color : colors.textSecondary,
      ),
      title: Text(meta.title),
      subtitle: Text(
        meta.subtitle,
        style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
      ),
      value: value,
      onChanged: enabled ? onChanged : null,
    );
  }
}
