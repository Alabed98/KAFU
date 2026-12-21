import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Event detail summary card showing category, title, local date/time from UTC,
/// location, optional budget, creator, and description (`EVT-1`, `EVT-2`).
class EventDetailHeaderCard extends StatelessWidget {
  const EventDetailHeaderCard({super.key, required this.event});

  final GroupEvent event;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final budgetText = event.budgetCents != null
        ? l10n.eventBudgetValue(formatBudgetCents(event.budgetCents!))
        : l10n.eventBudgetNone;

    return KafuCard(
      key: const Key('event-detail-header-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          EventCategoryBadge(category: event.category),
          const SizedBox(height: KafuSpacing.md),
          Text(event.title, style: textTheme.headlineSmall),
          if (event.createdByName.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: KafuSpacing.xs),
            Text(
              l10n.eventCreatedBy(event.createdByName),
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          ],
          const SizedBox(height: KafuSpacing.md),
          _MetadataRow(
            icon: Icons.calendar_today_rounded,
            label: formatEventLocalDate(event.startAt),
            trailing: formatEventLocalTime(event.startAt),
          ),
          const SizedBox(height: KafuSpacing.sm),
          _MetadataRow(icon: Icons.place_outlined, label: event.location),
          const SizedBox(height: KafuSpacing.sm),
          _MetadataRow(icon: Icons.euro_rounded, label: budgetText),
          if (event.description.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: KafuSpacing.md),
            const Divider(),
            const SizedBox(height: KafuSpacing.md),
            Text(event.description.trim(), style: textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({required this.icon, required this.label, this.trailing});

  final IconData icon;
  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: colors.accent),
        const SizedBox(width: KafuSpacing.sm),
        Expanded(
          child: Text(
            trailing == null ? label : '$label · $trailing',
            style: textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
