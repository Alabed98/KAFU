import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_formatters.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Home overview card for the soonest upcoming group event (`HOME-2`).
class HomeNextEventCard extends StatelessWidget {
  const HomeNextEventCard({
    super.key,
    required this.nextEventAsync,
    required this.onRetry,
  });

  final AsyncValue<GroupEvent?> nextEventAsync;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return nextEventAsync.when(
      loading: () => KafuCard(
        key: const Key('home-next-event-loading'),
        child: _CardHeaderWrapper(
          icon: Icons.event_rounded,
          title: l10n.homeNextEventTitle,
          child: Row(
            children: <Widget>[
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: KafuSpacing.sm),
              Expanded(
                child: Text(
                  l10n.commonLoading,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      error: (error, _) {
        final message = error is AppFailure
            ? error.localizedMessage(l10n)
            : l10n.commonErrorGeneric;
        return KafuCard(
          key: const Key('home-next-event-error'),
          borderColor: colors.error.withValues(alpha: 0.4),
          child: _CardHeaderWrapper(
            icon: Icons.event_rounded,
            title: l10n.homeNextEventTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  message,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: KafuSpacing.sm),
                KafuButton(
                  key: const Key('home-next-event-retry-button'),
                  label: l10n.commonRetry,
                  variant: KafuButtonVariant.secondary,
                  icon: Icons.refresh_rounded,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        );
      },
      data: (event) {
        if (event == null) {
          return KafuCard(
            key: const Key('home-next-event-empty'),
            onTap: () => navigateToHomeTarget(context, AppRoutes.eventCreate),
            semanticLabel:
                '${l10n.homeNextEventEmptyTitle}. ${l10n.homeQuickActionCreateEvent}',
            child: _CardHeaderWrapper(
              icon: Icons.event_outlined,
              title: l10n.homeNextEventTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.homeNextEventEmptyTitle,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    l10n.homeNextEventEmptyBody,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final categoryLabel = localizedEventCategory(event.category, l10n);
        final formattedTime = formatHomeLocalDateTime(event.startAt);

        return KafuCard(
          key: const Key('home-next-event-card'),
          onTap: () =>
              navigateToHomeTarget(context, AppRoutes.eventDetail(event.id)),
          semanticLabel:
              '${l10n.homeNextEventTitle}: ${event.title}, $formattedTime, ${event.location}',
          child: _CardHeaderWrapper(
            icon: Icons.event_rounded,
            title: l10n.homeNextEventTitle,
            trailing: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: KafuSpacing.sm,
                vertical: KafuSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
              ),
              child: Text(
                categoryLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: colors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  event.title,
                  style: textTheme.titleLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: KafuSpacing.sm),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.schedule_rounded,
                      size: 16,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: KafuSpacing.xs),
                    Expanded(
                      child: Text(
                        formattedTime,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KafuSpacing.xs),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: KafuSpacing.xs),
                    Expanded(
                      child: Text(
                        event.location,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KafuSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      l10n.homeNextEventOpenAction,
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.accent,
                      ),
                    ),
                    const SizedBox(width: KafuSpacing.xs),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.accent,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CardHeaderWrapper extends StatelessWidget {
  const _CardHeaderWrapper({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(icon, size: 20, color: colors.accent),
            const SizedBox(width: KafuSpacing.sm),
            Expanded(
              child: Text(
                title,
                style: textTheme.labelLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: KafuSpacing.sm),
              trailing!,
            ],
          ],
        ),
        const SizedBox(height: KafuSpacing.sm),
        child,
      ],
    );
  }
}
