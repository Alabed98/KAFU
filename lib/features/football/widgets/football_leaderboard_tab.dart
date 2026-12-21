import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_leaderboard_card.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:material_ui/material_ui.dart';

/// Group leaderboards per matchday and overall (`FB-6`), strictly separating
/// isolated Demo Mode rankings from real server-computed leaderboards (`FB-3`).
class FootballLeaderboardTab extends ConsumerStatefulWidget {
  const FootballLeaderboardTab({super.key, this.headerBanner});

  final Widget? headerBanner;

  @override
  ConsumerState<FootballLeaderboardTab> createState() =>
      _FootballLeaderboardTabState();
}

class _FootballLeaderboardTabState
    extends ConsumerState<FootballLeaderboardTab> {
  LeaderboardScopeType _scope = LeaderboardScopeType.overall;
  String? _selectedMatchdayScopeId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDemo = ref.watch(isFootballDemoModeProvider);
    final currentUid = ref.watch(
      appSessionProvider.select((session) => session.uid),
    );

    final AsyncValue<List<FootballLeaderboard>> boardsAsync;
    if (isDemo) {
      final demo = ref.watch(footballDemoStateProvider);
      boardsAsync = AsyncData<List<FootballLeaderboard>>(<FootballLeaderboard>[
        demo.overallLeaderboard,
        ...demo.matchdayLeaderboards.values,
      ]);
    } else {
      boardsAsync = ref.watch(activeFootballLeaderboardsProvider);
    }

    return AsyncStateView.fromAsyncValue<List<FootballLeaderboard>>(
      value: boardsAsync,
      isEmpty: (boards) => boards.isEmpty,
      emptyIcon: Icons.leaderboard_outlined,
      emptyTitle: l10n.footballLeaderboardEmptyTitle,
      emptySubtitle: l10n.footballLeaderboardEmptyBody,
      onRetry: () => ref.invalidate(activeFootballLeaderboardsProvider),
      dataBuilder: (context, boards) {
        final overall = boards.where(
          (b) => b.scopeType == LeaderboardScopeType.overall,
        );
        final matchdayBoards =
            boards
                .where((b) => b.scopeType == LeaderboardScopeType.matchday)
                .toList()
              ..sort((a, b) {
                final byComp = (a.competitionId ?? '').compareTo(
                  b.competitionId ?? '',
                );
                if (byComp != 0) {
                  return byComp;
                }
                return (b.matchday ?? 0).compareTo(a.matchday ?? 0);
              });

        FootballLeaderboard? activeBoard;
        if (_scope == LeaderboardScopeType.overall) {
          activeBoard = overall.isNotEmpty ? overall.first : null;
        } else if (matchdayBoards.isNotEmpty) {
          final hasSelected = matchdayBoards.any(
            (b) => b.scopeId == _selectedMatchdayScopeId,
          );
          activeBoard = hasSelected
              ? matchdayBoards.firstWhere(
                  (b) => b.scopeId == _selectedMatchdayScopeId,
                )
              : matchdayBoards.first;
        }

        return ListView(
          key: const Key('football-leaderboard-list'),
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
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<LeaderboardScopeType>(
                key: const Key('football-leaderboard-scope-switch'),
                showSelectedIcon: false,
                segments: <ButtonSegment<LeaderboardScopeType>>[
                  ButtonSegment<LeaderboardScopeType>(
                    value: LeaderboardScopeType.overall,
                    label: Text(l10n.footballLeaderboardOverall),
                  ),
                  ButtonSegment<LeaderboardScopeType>(
                    value: LeaderboardScopeType.matchday,
                    label: Text(l10n.footballLeaderboardMatchday),
                  ),
                ],
                selected: <LeaderboardScopeType>{_scope},
                onSelectionChanged: (selection) {
                  if (selection.isNotEmpty) {
                    setState(() => _scope = selection.first);
                  }
                },
              ),
            ),
            if (_scope == LeaderboardScopeType.matchday &&
                matchdayBoards.isNotEmpty) ...<Widget>[
              const SizedBox(height: KafuSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < matchdayBoards.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: KafuSpacing.sm),
                      ChoiceChip(
                        key: Key(
                          'football-matchday-scope-${matchdayBoards[i].scopeId}',
                        ),
                        label: Text(_formatScopeLabel(matchdayBoards[i])),
                        selected:
                            matchdayBoards[i].scopeId == activeBoard?.scopeId,
                        onSelected: (_) {
                          setState(
                            () => _selectedMatchdayScopeId =
                                matchdayBoards[i].scopeId,
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: KafuSpacing.md),
            if (activeBoard == null || activeBoard.entries.isEmpty)
              AsyncStateView(
                status: AsyncViewStatus.empty,
                emptyIcon: Icons.leaderboard_outlined,
                emptyTitle: l10n.footballLeaderboardEmptyTitle,
                emptySubtitle: _scope == LeaderboardScopeType.matchday
                    ? l10n.footballLeaderboardNoMatchdays
                    : l10n.footballLeaderboardEmptyBody,
                builder: (_) => const SizedBox.shrink(),
              )
            else
              FootballLeaderboardCard(
                board: activeBoard,
                currentUid: currentUid,
                isDemoMode: isDemo,
              ),
            const SizedBox(height: KafuSpacing.md),
            const FootballScoringRulesCard(),
          ],
        );
      },
    );
  }

  String _formatScopeLabel(FootballLeaderboard board) {
    final l10n = context.l10n;
    final comp = localizedCompetitionName(
      board.competitionId ?? '',
      board.competitionId ?? '',
      l10n,
    );
    final md = board.matchday;
    if (md == null) {
      return comp;
    }
    return '$comp · ${l10n.footballMatchdayLabel(md)}';
  }
}
