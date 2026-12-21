import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Card rendering a ranked [FootballLeaderboard] with shared ranks, avatars,
/// display names, exact/correct counts, and total points (`FB-6`).
class FootballLeaderboardCard extends StatelessWidget {
  const FootballLeaderboardCard({
    super.key,
    required this.board,
    required this.currentUid,
    required this.isDemoMode,
  });

  final FootballLeaderboard board;
  final String? currentUid;
  final bool isDemoMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return KafuCard(
      key: Key('football-leaderboard-card-${board.scopeId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (isDemoMode) ...<Widget>[
            const FootballDemoBadge(),
            const SizedBox(height: KafuSpacing.sm),
          ],
          for (var i = 0; i < board.entries.length; i++) ...<Widget>[
            if (i > 0)
              Divider(
                height: KafuSpacing.md,
                color: colors.textSecondary.withValues(alpha: 0.14),
              ),
            _LeaderboardEntryRow(
              entry: board.entries[i],
              isSelf: currentUid != null && board.entries[i].uid == currentUid,
              colors: colors,
              textTheme: textTheme,
              pointsLabel: l10n.footballLeaderboardPoints(
                board.entries[i].points,
              ),
              statsLabel: l10n.footballLeaderboardStats(
                board.entries[i].exactCount,
                board.entries[i].correctCount,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LeaderboardEntryRow extends StatelessWidget {
  const _LeaderboardEntryRow({
    required this.entry,
    required this.isSelf,
    required this.colors,
    required this.textTheme,
    required this.pointsLabel,
    required this.statsLabel,
  });

  final LeaderboardEntry entry;
  final bool isSelf;
  final KafuColorTokens colors;
  final TextTheme textTheme;
  final String pointsLabel;
  final String statsLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final displayName = isSelf
        ? l10n.groupMemberSelfLabel(entry.displayName)
        : entry.displayName;
    final rankColor = switch (entry.rank) {
      1 => colors.accent,
      2 => colors.success,
      3 => colors.warning,
      _ => colors.textSecondary,
    };

    return Padding(
      key: Key('football-leaderboard-entry-${entry.uid}'),
      padding: const EdgeInsets.symmetric(vertical: KafuSpacing.xs),
      child: Row(
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 58),
            child: Text(
              l10n.footballRankLabel(entry.rank),
              style: textTheme.titleSmall?.copyWith(
                color: rankColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: KafuSpacing.xs),
          FootballMemberAvatar(
            displayName: entry.displayName,
            photoUrl: entry.photoUrl,
            radius: 18,
            highlight: isSelf || entry.rank == 1,
          ),
          const SizedBox(width: KafuSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  displayName,
                  style: textTheme.bodyMedium?.copyWith(
                    color: isSelf ? colors.accent : colors.textPrimary,
                    fontWeight: isSelf ? FontWeight.w700 : FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: KafuSpacing.xs),
                Text(
                  statsLabel,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: KafuSpacing.sm),
          FootballPillBadge(
            label: pointsLabel,
            color: entry.rank == 1 ? colors.accent : colors.textPrimary,
          ),
        ],
      ),
    );
  }
}
