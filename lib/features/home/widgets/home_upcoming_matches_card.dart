import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_formatters.dart';
import 'package:kafu/features/home/widgets/home_upcoming_match_row.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Home overview card for upcoming football matches (`HOME-2`, `FB-1`, `FB-3`).
///
/// Displays up to 3 soonest upcoming matches with a clearly visible Demo-Mode
/// badge whenever [isDemoMode] is active.
class HomeUpcomingMatchesCard extends StatelessWidget {
  const HomeUpcomingMatchesCard({
    super.key,
    required this.upcomingMatchesAsync,
    required this.isDemoMode,
    required this.onRetry,
  });

  final AsyncValue<List<FootballMatch>> upcomingMatchesAsync;
  final bool isDemoMode;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return upcomingMatchesAsync.when(
      loading: () => KafuCard(
        key: const Key('home-upcoming-matches-loading'),
        child: _MatchesCardFrame(
          icon: Icons.sports_soccer_rounded,
          title: l10n.homeUpcomingMatchesTitle,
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
          key: const Key('home-upcoming-matches-error'),
          borderColor: colors.error.withValues(alpha: 0.4),
          child: _MatchesCardFrame(
            icon: Icons.sports_soccer_rounded,
            title: l10n.homeUpcomingMatchesTitle,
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
                  key: const Key('home-upcoming-matches-retry-button'),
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
      data: (matches) => _buildDataCard(context, matches),
    );
  }

  Widget _buildDataCard(BuildContext context, List<FootballMatch> matches) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final demoBadge = isDemoMode
        ? Container(
            key: const Key('home-upcoming-matches-demo-badge'),
            padding: const EdgeInsets.symmetric(
              horizontal: KafuSpacing.sm,
              vertical: KafuSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: colors.warning.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
            ),
            child: Text(
              l10n.footballDemoBadge,
              style: textTheme.labelSmall?.copyWith(
                color: colors.warning,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        : null;

    if (matches.isEmpty) {
      return KafuCard(
        key: const Key('home-upcoming-matches-empty'),
        onTap: () => navigateToHomeTarget(context, AppRoutes.football),
        semanticLabel:
            '${l10n.homeUpcomingMatchesEmptyTitle}. ${l10n.homeOpenFootballAction}',
        child: _MatchesCardFrame(
          icon: Icons.sports_soccer_outlined,
          title: l10n.homeUpcomingMatchesTitle,
          trailing: demoBadge,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.homeUpcomingMatchesEmptyTitle,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: KafuSpacing.xs),
              Text(
                l10n.homeUpcomingMatchesEmptyBody,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final preview = matches.take(3).toList(growable: false);
    return KafuCard(
      key: const Key('home-upcoming-matches-card'),
      child: _MatchesCardFrame(
        icon: Icons.sports_soccer_rounded,
        title: l10n.homeUpcomingMatchesTitle,
        trailing: demoBadge,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (var i = 0; i < preview.length; i++) ...<Widget>[
              HomeUpcomingMatchRow(match: preview[i]),
              if (i < preview.length - 1) const Divider(height: 1),
            ],
            const SizedBox(height: KafuSpacing.xs),
            InkWell(
              key: const Key('home-open-football-action'),
              borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
              onTap: () => navigateToHomeTarget(context, AppRoutes.football),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppConstants.minTouchTargetSize,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      l10n.homeOpenFootballAction,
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchesCardFrame extends StatelessWidget {
  const _MatchesCardFrame({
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
