import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Displays the computed 24 h and 2 h local reminder timestamps for an event
/// together with the honest Phase 3 push notice (`EVT-6`, ADR-003).
class EventReminderCard extends StatelessWidget {
  const EventReminderCard({super.key, required this.startAtUtc, this.nowUtc});

  final DateTime startAtUtc;
  final DateTime? nowUtc;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final schedule = computeEventReminderTimes(startAtUtc, nowUtc: nowUtc);

    return KafuCard(
      key: const Key('event-reminder-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.notifications_active_outlined,
                size: 20,
                color: colors.accent,
              ),
              const SizedBox(width: KafuSpacing.sm),
              Expanded(
                child: Text(
                  l10n.eventRemindersTitle,
                  style: textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.xs),
          Text(
            l10n.eventRemindersScheduleHint,
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: KafuSpacing.sm),
          _ReminderRow(
            label: l10n.eventReminder24hLabel(
              formatEventLocalDateTime(schedule.localH24At),
            ),
            isUpcoming: schedule.h24IsUpcoming,
          ),
          const SizedBox(height: KafuSpacing.xs),
          _ReminderRow(
            label: l10n.eventReminder2hLabel(
              formatEventLocalDateTime(schedule.localH2At),
            ),
            isUpcoming: schedule.h2IsUpcoming,
          ),
          const SizedBox(height: KafuSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(KafuSpacing.sm),
            decoration: BoxDecoration(
              color: colors.backgroundSecondary,
              borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: KafuSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.eventRemindersPushPhase3Note,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({required this.label, required this.isUpcoming});

  final String label;
  final bool isUpcoming;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: <Widget>[
        Icon(
          isUpcoming ? Icons.alarm_rounded : Icons.history_rounded,
          size: 16,
          color: isUpcoming ? colors.accent : colors.textSecondary,
        ),
        const SizedBox(width: KafuSpacing.sm),
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium?.copyWith(
              color: isUpcoming ? colors.textPrimary : colors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
