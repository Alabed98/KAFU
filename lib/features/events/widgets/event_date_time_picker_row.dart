import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Side-by-side local date and time picker controls for [EventFormScreen].
class EventDateTimePickerRow extends StatelessWidget {
  const EventDateTimePickerRow({
    super.key,
    required this.localDateTime,
    required this.enabled,
    required this.onPickDate,
    required this.onPickTime,
  });

  final DateTime localDateTime;
  final bool enabled;
  final VoidCallback onPickDate;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Row(
      children: <Widget>[
        Expanded(
          child: _PickerTile(
            key: const Key('event-form-date-button'),
            icon: Icons.calendar_today_rounded,
            label: l10n.eventDateLabel,
            value: formatEventLocalDate(localDateTime),
            onTap: enabled ? onPickDate : null,
          ),
        ),
        const SizedBox(width: KafuSpacing.sm),
        Expanded(
          child: _PickerTile(
            key: const Key('event-form-time-button'),
            icon: Icons.schedule_rounded,
            label: l10n.eventTimeLabel,
            value: formatEventLocalTime(localDateTime),
            onTap: enabled ? onPickTime : null,
          ),
        ),
      ],
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppConstants.minTouchTargetSize,
      ),
      child: Material(
        color: colors.backgroundSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
          side: BorderSide(color: colors.textSecondary.withValues(alpha: 0.25)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KafuSpacing.md,
              vertical: KafuSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 20, color: colors.accent),
                const SizedBox(width: KafuSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        label,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: textTheme.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
