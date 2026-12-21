import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_match_card.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:material_ui/material_ui.dart';

/// Matches & results tab with competition filters (`FB-1`, `FB-3`, `FB-4`).
class FootballMatchesTab extends ConsumerStatefulWidget {
  const FootballMatchesTab({
    super.key,
    required this.onMatchTap,
    this.headerBanner,
  });

  final ValueChanged<FootballMatch> onMatchTap;
  final Widget? headerBanner;

  @override
  ConsumerState<FootballMatchesTab> createState() => _FootballMatchesTabState();
}

class _FootballMatchesTabState extends ConsumerState<FootballMatchesTab> {
  String? _selectedCompetitionId;

  Map<String, String> _discoverCompetitions(List<FootballMatch> matches) {
    final map = <String, String>{
      AppConstants.footballCompetitionBundesliga: '',
      AppConstants.footballCompetitionChampionsLeague: '',
    };
    for (final match in matches) {
      map.putIfAbsent(match.competitionId, () => match.competitionName);
    }
    return map;
  }

  List<FootballMatch> _filterAndSort(List<FootballMatch> matches) {
    final filtered = _selectedCompetitionId == null
        ? List<FootballMatch>.of(matches)
        : matches
              .where((m) => m.competitionId == _selectedCompetitionId)
              .toList();
    filtered.sort((a, b) {
      if (a.isFinished != b.isFinished) {
        return a.isFinished ? 1 : -1;
      }
      if (!a.isFinished) {
        return a.kickoffAt.compareTo(b.kickoffAt);
      }
      return b.kickoffAt.compareTo(a.kickoffAt);
    });
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDemo = ref.watch(isFootballDemoModeProvider);
    final matchesAsync = ref.watch(effectiveFootballMatchesProvider);
    final currentUid = ref.watch(
      appSessionProvider.select((session) => session.uid),
    );

    final Map<String, FootballPrediction> ownPredictionsByMatch;
    if (isDemo) {
      final demoPreds = ref.watch(footballDemoStateProvider).predictions;
      ownPredictionsByMatch = <String, FootballPrediction>{
        for (final p in demoPreds)
          if (currentUid != null && p.uid == currentUid) p.matchId: p,
      };
    } else {
      final realPreds =
          ref.watch(activeOwnPredictionsProvider).asData?.value ??
          const <FootballPrediction>[];
      ownPredictionsByMatch = <String, FootballPrediction>{
        for (final p in realPreds) p.matchId: p,
      };
    }

    return AsyncStateView.fromAsyncValue<List<FootballMatch>>(
      value: matchesAsync,
      onRetry: () => ref.invalidate(footballMatchesStreamProvider),
      dataBuilder: (context, allMatches) {
        final competitions = _discoverCompetitions(allMatches);
        final visibleMatches = _filterAndSort(allMatches);

        return Column(
          children: <Widget>[
            _CompetitionFilterBar(
              competitions: competitions,
              selectedCompetitionId: _selectedCompetitionId,
              onSelected: (compId) {
                setState(() => _selectedCompetitionId = compId);
              },
            ),
            Expanded(
              child: visibleMatches.isEmpty
                  ? AsyncStateView(
                      status: AsyncViewStatus.empty,
                      emptyIcon: Icons.sports_soccer_outlined,
                      emptyTitle: l10n.footballMatchesEmptyTitle,
                      emptySubtitle: l10n.footballMatchesEmptyBody,
                      builder: (_) => const SizedBox.shrink(),
                    )
                  : ListView.separated(
                      key: const Key('football-matches-list'),
                      padding: const EdgeInsets.fromLTRB(
                        KafuSpacing.md,
                        KafuSpacing.sm,
                        KafuSpacing.md,
                        KafuSpacing.lg,
                      ),
                      itemCount:
                          visibleMatches.length +
                          (widget.headerBanner != null ? 1 : 0),
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: KafuSpacing.sm),
                      itemBuilder: (context, index) {
                        if (widget.headerBanner != null && index == 0) {
                          return widget.headerBanner!;
                        }
                        final matchIndex = widget.headerBanner != null
                            ? index - 1
                            : index;
                        final match = visibleMatches[matchIndex];
                        return FootballMatchCard(
                          match: match,
                          ownPrediction: ownPredictionsByMatch[match.id],
                          onTap: () => widget.onMatchTap(match),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _CompetitionFilterBar extends StatelessWidget {
  const _CompetitionFilterBar({
    required this.competitions,
    required this.selectedCompetitionId,
    required this.onSelected,
  });

  final Map<String, String> competitions;
  final String? selectedCompetitionId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        KafuSpacing.md,
        KafuSpacing.sm,
        KafuSpacing.md,
        KafuSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          ChoiceChip(
            key: const Key('football-filter-all'),
            label: Text(l10n.footballCompetitionAll),
            selected: selectedCompetitionId == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final entry in competitions.entries) ...<Widget>[
            const SizedBox(width: KafuSpacing.sm),
            ChoiceChip(
              key: Key('football-filter-${entry.key}'),
              label: Text(
                localizedCompetitionName(entry.key, entry.value, l10n),
              ),
              selected: selectedCompetitionId == entry.key,
              onSelected: (_) => onSelected(entry.key),
            ),
          ],
        ],
      ),
    );
  }
}
