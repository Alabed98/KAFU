import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_formatters.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Single row inside the Home activity feed (`HOME-4`).
class HomeActivityRow extends StatelessWidget {
  const HomeActivityRow({super.key, required this.item});

  final ActivityItem item;

  IconData _iconForType(ActivityType type) {
    return switch (type) {
      ActivityType.eventCreated => Icons.event_available_rounded,
      ActivityType.eventRsvp => Icons.how_to_reg_rounded,
      ActivityType.pollCreated => Icons.poll_rounded,
      ActivityType.chatMedia => Icons.perm_media_rounded,
      ActivityType.chatMessage => Icons.chat_bubble_outline_rounded,
      ActivityType.predictionSubmitted => Icons.sports_soccer_rounded,
      ActivityType.footballResult => Icons.emoji_events_rounded,
      ActivityType.other => Icons.bolt_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final canNavigate = isValidActivityTargetRoute(item.targetRoute);
    final timestamp = formatHomeLocalDateTime(item.createdAt);
    final subtitle = item.subtitle?.trim() ?? '';
    final actor = item.actorDisplayName.trim();
    final metaLine = actor.isEmpty ? timestamp : '$actor · $timestamp';
    final badgeLabel = localizedActivityBadge(item.type, l10n);

    final rowContent = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppConstants.minTouchTargetSize,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: KafuSpacing.md,
          vertical: KafuSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.backgroundSecondary,
                borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
              ),
              child: Icon(
                _iconForType(item.type),
                size: 18,
                color: colors.accent,
              ),
            ),
            const SizedBox(width: KafuSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (badgeLabel != null) ...<Widget>[
                    Container(
                      margin: const EdgeInsets.only(bottom: KafuSpacing.xs),
                      padding: const EdgeInsets.symmetric(
                        horizontal: KafuSpacing.xs,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(
                          KafuSpacing.radiusSm,
                        ),
                      ),
                      child: Text(
                        badgeLabel,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  Text(
                    item.title,
                    style: textTheme.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle.isNotEmpty) ...<Widget>[
                    const SizedBox(height: KafuSpacing.xs),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    metaLine,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (canNavigate) ...<Widget>[
              const SizedBox(width: KafuSpacing.xs),
              Padding(
                padding: const EdgeInsets.only(top: KafuSpacing.sm),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (!canNavigate) {
      return KeyedSubtree(
        key: Key('home-activity-item-${item.id}'),
        child: rowContent,
      );
    }

    return InkWell(
      key: Key('home-activity-item-${item.id}'),
      onTap: () => navigateToHomeTarget(context, item.targetRoute!),
      child: rowContent,
    );
  }
}
