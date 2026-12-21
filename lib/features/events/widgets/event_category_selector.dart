import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Selector displaying all 7 PRD §4.4 event categories with German labels and
/// icons (`EVT-2`).
class EventCategorySelector extends StatelessWidget {
  const EventCategorySelector({
    super.key,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
  });

  final EventCategory selected;
  final ValueChanged<EventCategory> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: KafuSpacing.sm,
      runSpacing: KafuSpacing.sm,
      children: EventCategory.values
          .map((category) {
            final isSelected = category == selected;
            return ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppConstants.minTouchTargetSize,
              ),
              child: Material(
                color: isSelected
                    ? colors.accent.withValues(alpha: 0.2)
                    : colors.backgroundSecondary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
                  side: BorderSide(
                    color: isSelected
                        ? colors.accent
                        : colors.textSecondary.withValues(alpha: 0.25),
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: Key('event-category-${category.value}'),
                  onTap: enabled ? () => onSelected(category) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: KafuSpacing.md,
                      vertical: KafuSpacing.sm,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          eventCategoryIcon(category),
                          size: 18,
                          color: isSelected
                              ? colors.accent
                              : colors.textSecondary,
                        ),
                        const SizedBox(width: KafuSpacing.sm),
                        Text(
                          eventCategoryLabel(category, l10n),
                          style: textTheme.labelLarge?.copyWith(
                            color: isSelected
                                ? colors.accent
                                : colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }
}
