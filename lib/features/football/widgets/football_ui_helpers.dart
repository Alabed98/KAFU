import 'package:intl/intl.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Formats a UTC kickoff timestamp into local `dd.MM.yyyy, HH:mm`.
String formatFootballKickoff(DateTime utcDateTime) {
  return DateFormat('dd.MM.yyyy, HH:mm').format(utcDateTime.toLocal());
}

/// Returns the localized German display name for a competition ID.
String localizedCompetitionName(
  String competitionId,
  String fallbackName,
  AppLocalizations l10n,
) {
  return switch (competitionId) {
    AppConstants.footballCompetitionBundesliga =>
      l10n.footballCompetitionBundesliga,
    AppConstants.footballCompetitionChampionsLeague =>
      l10n.footballCompetitionChampionsLeague,
    _ => fallbackName.trim().isEmpty ? competitionId : fallbackName,
  };
}

/// Returns the localized German status label for [FootballMatchStatus].
String localizedMatchStatus(FootballMatchStatus status, AppLocalizations l10n) {
  return switch (status) {
    FootballMatchStatus.scheduled => l10n.footballStatusScheduled,
    FootballMatchStatus.live => l10n.footballStatusLive,
    FootballMatchStatus.finished => l10n.footballStatusFinished,
    FootballMatchStatus.postponed => l10n.footballStatusPostponed,
    FootballMatchStatus.cancelled => l10n.footballStatusCancelled,
  };
}

/// Returns the semantic theme color for a [FootballMatchStatus].
Color matchStatusColor(FootballMatchStatus status, KafuColorTokens colors) {
  return switch (status) {
    FootballMatchStatus.scheduled => colors.textSecondary,
    FootballMatchStatus.live => colors.accent,
    FootballMatchStatus.finished => colors.success,
    FootballMatchStatus.postponed => colors.warning,
    FootballMatchStatus.cancelled => colors.error,
  };
}

/// Returns the localized points tier badge for a scored [FootballPrediction].
String localizedPredictionPointsBadge(
  FootballPrediction prediction,
  AppLocalizations l10n,
) {
  final points = prediction.points;
  if (points == null) {
    return '';
  }
  if (prediction.isExact == true ||
      points >= AppConstants.footballExactPoints) {
    return l10n.footballPointsExactBadge;
  }
  if (points == AppConstants.footballGoalDiffPoints) {
    return l10n.footballPointsGoalDiffBadge;
  }
  if (points == AppConstants.footballTendencyPoints) {
    return l10n.footballPointsTendencyBadge;
  }
  if (points == 0) {
    return l10n.footballPointsZeroBadge;
  }
  return l10n.footballPointsBadge(points);
}

/// Returns the semantic color for a scored [FootballPrediction].
Color predictionPointsColor(
  FootballPrediction prediction,
  KafuColorTokens colors,
) {
  final points = prediction.points ?? 0;
  if (prediction.isExact == true ||
      points >= AppConstants.footballExactPoints) {
    return colors.success;
  }
  if (points >= AppConstants.footballGoalDiffPoints) {
    return colors.accent;
  }
  if (points > 0) {
    return colors.warning;
  }
  return colors.textSecondary;
}

/// Computes up to two uppercase initials for avatar fallbacks.
String footballInitials(String? displayName) {
  final trimmed = displayName?.trim() ?? '';
  if (trimmed.isEmpty) {
    return 'K';
  }
  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}

/// Compact pill badge used for match status, points, or Demo Mode labels.
class FootballPillBadge extends StatelessWidget {
  const FootballPillBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(KafuSpacing.radiusFull),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: KafuSpacing.sm,
          vertical: KafuSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 14, color: color),
              const SizedBox(width: KafuSpacing.xs),
            ],
            Flexible(
              child: Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clearly marked Demo Mode badge (`FB-3`).
class FootballDemoBadge extends StatelessWidget {
  const FootballDemoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final l10n = context.l10n;
    return FootballPillBadge(
      key: const Key('football-demo-badge'),
      label: l10n.footballDemoBadge,
      color: colors.warning,
      icon: Icons.science_outlined,
    );
  }
}

/// Reusable circular avatar for leaderboard entries, challenges, and predictions.
class FootballMemberAvatar extends StatelessWidget {
  const FootballMemberAvatar({
    super.key,
    required this.displayName,
    this.photoUrl,
    this.radius = 18,
    this.highlight = false,
  });

  final String displayName;
  final String? photoUrl;
  final double radius;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = photoUrl != null && photoUrl!.trim().isNotEmpty;

    return CircleAvatar(
      radius: radius,
      backgroundColor: highlight
          ? colors.accent.withValues(alpha: 0.22)
          : colors.backgroundSecondary,
      backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
      child: hasPhoto
          ? null
          : Text(
              footballInitials(displayName),
              style: textTheme.labelMedium?.copyWith(
                color: highlight ? colors.accent : colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

/// Concise reference card explaining PRD §4.6 scoring rules (5/3/1/0, 90 min).
class FootballScoringRulesCard extends StatelessWidget {
  const FootballScoringRulesCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return KafuCard(
      key: const Key('football-scoring-rules-card'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 20, color: colors.accent),
          const SizedBox(width: KafuSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.footballScoringRulesTitle,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: KafuSpacing.xs),
                Text(
                  l10n.footballScoringRulesBody,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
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
