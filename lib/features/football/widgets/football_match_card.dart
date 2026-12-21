import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Card displaying a single football match, score or kickoff time, match status,
/// Demo Mode badge if applicable, and the current user's prediction (`FB-1..4`).
class FootballMatchCard extends StatelessWidget {
  const FootballMatchCard({
    super.key,
    required this.match,
    this.ownPrediction,
    required this.onTap,
  });

  final FootballMatch match;
  final FootballPrediction? ownPrediction;
  final VoidCallback onTap;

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
    final statusColor = matchStatusColor(match.status, colors);
    final statusLabel = localizedMatchStatus(match.status, l10n);

    return KafuCard(
      key: Key('football-match-card-${match.id}'),
      onTap: onTap,
      borderColor: match.status == FootballMatchStatus.live
          ? colors.accent.withValues(alpha: 0.55)
          : null,
      semanticLabel: '${match.homeTeam} – ${match.awayTeam}, $statusLabel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '$competitionLabel · ${l10n.footballMatchdayLabel(match.matchday)}',
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: KafuSpacing.sm),
              if (match.isDemo) ...<Widget>[
                const FootballDemoBadge(),
                const SizedBox(width: KafuSpacing.xs),
              ],
              FootballPillBadge(label: statusLabel, color: statusColor),
            ],
          ),
          const SizedBox(height: KafuSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Text(
                  match.homeTeam,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: KafuSpacing.sm),
              _ScoreBox(match: match),
              const SizedBox(width: KafuSpacing.sm),
              Expanded(
                child: Text(
                  match.awayTeam,
                  textAlign: TextAlign.end,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.md),
          Wrap(
            spacing: KafuSpacing.sm,
            runSpacing: KafuSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: KafuSpacing.xs),
                  Text(
                    l10n.footballKickoffLabel(
                      formatFootballKickoff(match.kickoffAt),
                    ),
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
              _OwnPredictionChip(prediction: ownPrediction),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScoreBox extends StatelessWidget {
  const _ScoreBox({required this.match});

  final FootballMatch match;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final scoreText = match.hasScore
        ? '${match.homeGoals90} : ${match.awayGoals90}'
        : '– : –';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundSecondary,
        borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: KafuSpacing.md,
          vertical: KafuSpacing.sm,
        ),
        child: Text(
          scoreText,
          style: textTheme.titleMedium?.copyWith(
            color: match.hasScore ? colors.textPrimary : colors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _OwnPredictionChip extends StatelessWidget {
  const _OwnPredictionChip({this.prediction});

  final FootballPrediction? prediction;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    if (prediction == null) {
      return Text(
        l10n.footballPredictionNoneYet,
        style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
      );
    }

    final tipLabel = l10n.footballPredictionValue(
      prediction!.predictedHomeGoals,
      prediction!.predictedAwayGoals,
    );

    return Wrap(
      spacing: KafuSpacing.xs,
      runSpacing: KafuSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        FootballPillBadge(
          label: tipLabel,
          color: colors.accent,
          icon: Icons.edit_note_rounded,
        ),
        if (prediction!.isScored)
          FootballPillBadge(
            label: localizedPredictionPointsBadge(prediction!, l10n),
            color: predictionPointsColor(prediction!, colors),
          ),
      ],
    );
  }
}
