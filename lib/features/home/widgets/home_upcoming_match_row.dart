import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_formatters.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Interactive row representing a single upcoming match on Home (`HOME-2`).
class HomeUpcomingMatchRow extends StatelessWidget {
  const HomeUpcomingMatchRow({super.key, required this.match});

  final FootballMatch match;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final meta =
        '${localizedFootballCompetition(match, l10n)} · ${l10n.footballMatchdayLabel(match.matchday)}';

    return InkWell(
      key: Key('home-upcoming-match-${match.id}'),
      borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
      onTap: () => navigateToHomeTarget(
        context,
        AppRoutes.footballMatchDetail(match.id),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppConstants.minTouchTargetSize,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: KafuSpacing.sm),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      meta,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: KafuSpacing.xs),
                    Text(
                      '${match.homeTeam} – ${match.awayTeam}',
                      style: textTheme.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: KafuSpacing.xs),
                    Text(
                      formatHomeLocalDateTime(match.kickoffAt),
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: KafuSpacing.sm),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
