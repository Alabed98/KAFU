import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Event list item card displaying category, local date/time, location,
/// optional EUR budget, and creator name (`EVT-1`, `EVT-2`, `EVT-5`).
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.event,
    required this.onTap,
    this.isPast = false,
  });

  final GroupEvent event;
  final VoidCallback onTap;
  final bool isPast;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final formattedDateTime = formatEventLocalDateTime(event.startAt);
    final hasCreator = event.createdByName.trim().isNotEmpty;

    return KafuCard(
      key: Key('event-card-${event.id}'),
      onTap: onTap,
      borderColor: isPast
          ? colors.textSecondary.withValues(alpha: 0.16)
          : colors.accent.withValues(alpha: 0.22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Flexible(child: EventCategoryBadge(category: event.category)),
              const SizedBox(width: KafuSpacing.sm),
              Icon(
                Icons.schedule_rounded,
                size: 16,
                color: isPast ? colors.textSecondary : colors.accent,
              ),
              const SizedBox(width: KafuSpacing.xs),
              Text(
                formattedDateTime,
                style: textTheme.labelMedium?.copyWith(
                  color: isPast ? colors.textSecondary : colors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.sm),
          Text(
            event.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              color: isPast ? colors.textSecondary : colors.textPrimary,
            ),
          ),
          const SizedBox(height: KafuSpacing.sm),
          Row(
            children: <Widget>[
              Icon(Icons.place_outlined, size: 16, color: colors.textSecondary),
              const SizedBox(width: KafuSpacing.xs),
              Expanded(
                child: Text(
                  event.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (event.budgetCents != null || hasCreator) ...<Widget>[
            const SizedBox(height: KafuSpacing.sm),
            Wrap(
              spacing: KafuSpacing.md,
              runSpacing: KafuSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (event.budgetCents != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.euro_rounded,
                        size: 15,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: KafuSpacing.xs),
                      Text(
                        l10n.eventBudgetValue(
                          formatBudgetCents(event.budgetCents!),
                        ),
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                if (hasCreator)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.person_outline_rounded,
                        size: 15,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: KafuSpacing.xs),
                      Text(
                        l10n.eventCreatedBy(event.createdByName),
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
