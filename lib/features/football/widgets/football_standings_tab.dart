import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Competition standings tab supporting Bundesliga, Champions League, and
/// additional synced competitions (`FB-1`, `FB-3`).
class FootballStandingsTab extends ConsumerStatefulWidget {
  const FootballStandingsTab({super.key, this.headerBanner});

  final Widget? headerBanner;

  @override
  ConsumerState<FootballStandingsTab> createState() =>
      _FootballStandingsTabState();
}

class _FootballStandingsTabState extends ConsumerState<FootballStandingsTab> {
  String? _selectedCompetitionId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDemo = ref.watch(isFootballDemoModeProvider);
    final standingsAsync = ref.watch(effectiveFootballStandingsProvider);

    return AsyncStateView.fromAsyncValue<List<FootballStandingTable>>(
      value: standingsAsync,
      isEmpty: (tables) => tables.isEmpty,
      emptyIcon: Icons.table_chart_outlined,
      emptyTitle: l10n.footballStandingsEmptyTitle,
      emptySubtitle: l10n.footballStandingsEmptyBody,
      onRetry: () => ref.invalidate(footballStandingsStreamProvider),
      dataBuilder: (context, tables) {
        final effectiveId =
            tables.any((t) => t.competitionId == _selectedCompetitionId)
            ? _selectedCompetitionId!
            : tables.first.competitionId;
        final activeTable = tables.firstWhere(
          (t) => t.competitionId == effectiveId,
        );

        return ListView(
          key: const Key('football-standings-list'),
          padding: const EdgeInsets.fromLTRB(
            KafuSpacing.md,
            KafuSpacing.sm,
            KafuSpacing.md,
            KafuSpacing.lg,
          ),
          children: <Widget>[
            if (widget.headerBanner != null) ...<Widget>[
              widget.headerBanner!,
              const SizedBox(height: KafuSpacing.sm),
            ],
            if (tables.length > 1) ...<Widget>[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < tables.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: KafuSpacing.sm),
                      ChoiceChip(
                        key: Key(
                          'football-standings-filter-${tables[i].competitionId}',
                        ),
                        label: Text(
                          localizedCompetitionName(
                            tables[i].competitionId,
                            tables[i].competitionName,
                            l10n,
                          ),
                        ),
                        selected: tables[i].competitionId == effectiveId,
                        onSelected: (_) {
                          setState(
                            () => _selectedCompetitionId =
                                tables[i].competitionId,
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: KafuSpacing.md),
            ],
            _StandingsTableCard(table: activeTable, isDemoMode: isDemo),
          ],
        );
      },
    );
  }
}

class _StandingsTableCard extends StatelessWidget {
  const _StandingsTableCard({required this.table, required this.isDemoMode});

  final FootballStandingTable table;
  final bool isDemoMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final competitionLabel = localizedCompetitionName(
      table.competitionId,
      table.competitionName,
      l10n,
    );

    return KafuCard(
      key: Key('football-standings-card-${table.competitionId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(competitionLabel, style: textTheme.titleMedium),
                    const SizedBox(height: KafuSpacing.xs),
                    Text(
                      table.season,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isDemoMode) const FootballDemoBadge(),
            ],
          ),
          const SizedBox(height: KafuSpacing.md),
          _HeaderRow(colors: colors, textTheme: textTheme),
          Divider(
            height: KafuSpacing.md,
            color: colors.textSecondary.withValues(alpha: 0.2),
          ),
          for (var i = 0; i < table.rows.length; i++) ...<Widget>[
            if (i > 0)
              Divider(
                height: KafuSpacing.sm,
                color: colors.textSecondary.withValues(alpha: 0.1),
              ),
            _TeamRow(row: table.rows[i]),
          ],
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.colors, required this.textTheme});

  final KafuColorTokens colors;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = textTheme.labelSmall?.copyWith(
      color: colors.textSecondary,
      fontWeight: FontWeight.w700,
    );
    return Row(
      children: <Widget>[
        SizedBox(
          width: 28,
          child: Text(l10n.footballStandingsColRank, style: style),
        ),
        Expanded(child: Text(l10n.footballStandingsColTeam, style: style)),
        SizedBox(
          width: 34,
          child: Text(
            l10n.footballStandingsColPlayed,
            textAlign: TextAlign.end,
            style: style,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            l10n.footballStandingsColGoalDiff,
            textAlign: TextAlign.end,
            style: style,
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            l10n.footballStandingsColPoints,
            textAlign: TextAlign.end,
            style: style,
          ),
        ),
      ],
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({required this.row});

  final FootballStandingRow row;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final diffText = row.goalDifference > 0
        ? '+${row.goalDifference}'
        : '${row.goalDifference}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: KafuSpacing.xs),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 28,
            child: Text(
              '${row.position}',
              style: textTheme.bodySmall?.copyWith(
                color: row.position <= 4 ? colors.accent : colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              row.teamName,
              style: textTheme.bodyMedium?.copyWith(color: colors.textPrimary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 34,
            child: Text(
              '${row.played}',
              textAlign: TextAlign.end,
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          ),
          SizedBox(
            width: 42,
            child: Text(
              diffText,
              textAlign: TextAlign.end,
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(
              '${row.points}',
              textAlign: TextAlign.end,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
