import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Header card for [FootballMatchDetailScreen] displaying competition, matchday,
/// match status, teams, 90-minute score (when available), and local kickoff.
class FootballMatchHeaderCard extends StatelessWidget {
  const FootballMatchHeaderCard({super.key, required this.match});

  final FootballMatch match;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final competitionLabel = localizedCompetitionName(
      match.competitionId,
      match.competitionName,
      l10n,
    );

    return KafuCard(
      key: const Key('football-match-header-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Wrap(
            spacing: KafuSpacing.sm,
            runSpacing: KafuSpacing.xs,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                '$competitionLabel · ${l10n.footballMatchdayLabel(match.matchday)}',
                style: textTheme.labelMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              FootballPillBadge(
                label: localizedMatchStatus(match.status, l10n),
                color: matchStatusColor(match.status, colors),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  match.homeTeam,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: KafuSpacing.sm),
                child: Column(
                  children: <Widget>[
                    Text(
                      match.hasScore
                          ? '${match.homeGoals90} : ${match.awayGoals90}'
                          : '– : –',
                      style: textTheme.headlineMedium?.copyWith(
                        color: match.hasScore
                            ? colors.textPrimary
                            : colors.textSecondary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (match.hasScore)
                      Text(
                        l10n.footballScore90Label,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Text(
                  match.awayTeam,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.md),
          Text(
            l10n.footballKickoffLabel(formatFootballKickoff(match.kickoffAt)),
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
