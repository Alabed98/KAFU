import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_challenges_tab.dart';
import 'package:kafu/features/football/widgets/football_demo_banner.dart';
import 'package:kafu/features/football/widgets/football_leaderboard_tab.dart';
import 'package:kafu/features/football/widgets/football_matches_tab.dart';
import 'package:kafu/features/football/widgets/football_standings_tab.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Football & Tippspiel tab screen (`FB-1`..`FB-7`).
///
/// Hosts Matches/Results, Competition Standings, Matchday/Overall Leaderboards,
/// and Group Challenges with honest, isolated Demo Mode when no live API is
/// configured (`FB-3`).
class FootballScreen extends ConsumerStatefulWidget {
  const FootballScreen({super.key, this.onMatchTap});

  /// Optional navigation override used in widget tests without GoRouter.
  final ValueChanged<FootballMatch>? onMatchTap;

  @override
  ConsumerState<FootballScreen> createState() => _FootballScreenState();
}

class _FootballScreenState extends ConsumerState<FootballScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openMatchDetail(FootballMatch match) {
    final override = widget.onMatchTap;
    if (override != null) {
      override(match);
      return;
    }
    GoRouter.maybeOf(context)?.push(AppRoutes.footballMatchDetail(match.id));
  }

  Future<void> _syncFootballData() async {
    if (_isSyncing) {
      return;
    }
    setState(() => _isSyncing = true);
    try {
      final result = await ref
          .read(footballActionsProvider.notifier)
          .syncFootballData();
      if (!mounted) {
        return;
      }
      final l10n = context.l10n;
      final message = result.demoMode
          ? l10n.footballSyncDemoNotice
          : l10n.footballSyncCompletedMessage(result.syncedMatches);
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(message)));
    } on AppFailure catch (failure) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(failure.localizedMessage(context.l10n))),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(context.l10n.commonErrorGeneric)));
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  void _resetDemoState() {
    ref.read(footballDemoStateProvider.notifier).resetDemoState();
  }

  void _exitDemoPreview() {
    ref.read(footballDemoPreviewEnabledProvider.notifier).setEnabled(false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final isDemo = ref.watch(isFootballDemoModeProvider);
    final isDemoPreviewToggleOn = ref.watch(footballDemoPreviewEnabledProvider);
    final hasRealMatches =
        (ref.watch(footballMatchesStreamProvider).asData?.value ??
                const <FootballMatch>[])
            .isNotEmpty;

    final Widget? headerBanner = isDemo
        ? FootballDemoBanner(
            onSyncData: _syncFootballData,
            onResetDemo: _resetDemoState,
            onExitDemoPreview: isDemoPreviewToggleOn && hasRealMatches
                ? _exitDemoPreview
                : null,
            isSyncing: _isSyncing,
          )
        : null;

    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.backgroundSecondary,
                border: Border(
                  bottom: BorderSide(
                    color: colors.textSecondary.withValues(alpha: 0.14),
                  ),
                ),
              ),
              child: TabBar(
                key: const Key('football-tab-bar'),
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: colors.accent,
                labelColor: colors.accent,
                unselectedLabelColor: colors.textSecondary,
                tabs: <Tab>[
                  Tab(
                    key: const Key('football-tab-matches'),
                    text: l10n.footballTabMatches,
                  ),
                  Tab(
                    key: const Key('football-tab-standings'),
                    text: l10n.footballTabStandings,
                  ),
                  Tab(
                    key: const Key('football-tab-leaderboard'),
                    text: l10n.footballTabLeaderboard,
                  ),
                  Tab(
                    key: const Key('football-tab-challenges'),
                    text: l10n.footballTabChallenges,
                  ),
                ],
              ),
            ),
            if (!isDemo && hasRealMatches)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  KafuSpacing.md,
                  KafuSpacing.sm,
                  KafuSpacing.md,
                  0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    ActionChip(
                      key: const Key('football-sync-chip'),
                      avatar: _isSyncing
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.accent,
                              ),
                            )
                          : Icon(
                              Icons.sync_rounded,
                              size: 16,
                              color: colors.accent,
                            ),
                      label: Text(l10n.footballSyncAction),
                      onPressed: _isSyncing ? null : _syncFootballData,
                    ),
                  ],
                ),
              ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: <Widget>[
                  FootballMatchesTab(
                    onMatchTap: _openMatchDetail,
                    headerBanner: headerBanner,
                  ),
                  FootballStandingsTab(headerBanner: headerBanner),
                  FootballLeaderboardTab(headerBanner: headerBanner),
                  FootballChallengesTab(headerBanner: headerBanner),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
