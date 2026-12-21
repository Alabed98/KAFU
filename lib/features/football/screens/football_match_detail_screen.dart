import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_demo_banner.dart';
import 'package:kafu/features/football/widgets/football_group_predictions_section.dart';
import 'package:kafu/features/football/widgets/football_match_header_card.dart';
import 'package:kafu/features/football/widgets/football_prediction_editor_card.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:material_ui/material_ui.dart';

/// Detail & prediction screen for a single football match (`FB-3`..`FB-5`).
///
/// Route: `AppRoutes.footballMatchDetailPattern` (`/football/matches/:matchId`).
class FootballMatchDetailScreen extends ConsumerStatefulWidget {
  const FootballMatchDetailScreen({
    super.key,
    required this.matchId,
    this.nowUtcOverride,
  });

  final String matchId;

  /// Optional fixed UTC timestamp for deterministic widget tests.
  final DateTime? nowUtcOverride;

  @override
  ConsumerState<FootballMatchDetailScreen> createState() =>
      _FootballMatchDetailScreenState();
}

class _FootballMatchDetailScreenState
    extends ConsumerState<FootballMatchDetailScreen> {
  bool _isSaving = false;
  String? _submitError;

  DateTime get _nowUtc =>
      (widget.nowUtcOverride ?? DateTime.now().toUtc()).toUtc();

  Future<void> _submitPrediction({
    required FootballMatch match,
    required bool isDemoMode,
    required int homeGoals,
    required int awayGoals,
  }) async {
    if (_isSaving) {
      return;
    }
    final session = ref.read(appSessionProvider);
    final uid = session.uid;
    final groupId = session.activeGroupId;
    if (uid == null || uid.isEmpty) {
      return;
    }

    setState(() {
      _isSaving = true;
      _submitError = null;
    });

    try {
      if (isDemoMode || match.isDemo) {
        ref
            .read(footballDemoStateProvider.notifier)
            .submitDemoPrediction(
              matchId: match.id,
              uid: uid,
              displayName: session.profile?.displayName ?? uid,
              predictedHomeGoals: homeGoals,
              predictedAwayGoals: awayGoals,
              nowUtc: _nowUtc,
            );
      } else {
        if (groupId == null || groupId.isEmpty) {
          return;
        }
        await ref
            .read(footballActionsProvider.notifier)
            .submitPrediction(
              groupId: groupId,
              matchId: match.id,
              predictedHomeGoals: homeGoals,
              predictedAwayGoals: awayGoals,
              match: match,
            );
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.footballPredictionSavedMessage)),
      );
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _submitError = failure.localizedMessage(context.l10n));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitError = context.l10n.commonErrorGeneric);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final isDemo = ref.watch(isFootballDemoModeProvider);
    final currentUid = ref.watch(
      appSessionProvider.select((session) => session.uid),
    );

    final AsyncValue<FootballMatch?> matchAsync;
    if (isDemo) {
      final demoMatches = ref.watch(footballDemoStateProvider).matches;
      FootballMatch? found;
      for (final m in demoMatches) {
        if (m.id == widget.matchId) {
          found = m;
          break;
        }
      }
      matchAsync = AsyncData<FootballMatch?>(found);
    } else {
      matchAsync = ref.watch(footballMatchStreamProvider(widget.matchId));
    }

    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      appBar: AppBar(title: Text(l10n.footballMatchDetailTitle)),
      body: SafeArea(
        top: false,
        child: AsyncStateView.fromAsyncValue<FootballMatch?>(
          value: matchAsync,
          isEmpty: (match) => match == null,
          emptyIcon: Icons.sports_soccer_outlined,
          emptyTitle: l10n.footballMatchNotFound,
          emptySubtitle: l10n.footballMatchesEmptyBody,
          onRetry: () =>
              ref.invalidate(footballMatchStreamProvider(widget.matchId)),
          dataBuilder: (context, match) {
            final resolved = match!;
            final FootballPrediction? ownPrediction = _resolveOwnPrediction(
              isDemo: isDemo || resolved.isDemo,
              matchId: resolved.id,
              currentUid: currentUid,
            );
            final nowUtc = _nowUtc;
            final canPredict = resolved.canPredictAt(nowUtc);

            return ListView(
              key: const Key('football-match-detail-list'),
              padding: KafuSpacing.pagePadding,
              children: <Widget>[
                if (isDemo || resolved.isDemo) ...<Widget>[
                  const FootballDemoBanner(compact: true),
                  const SizedBox(height: KafuSpacing.md),
                ],
                FootballMatchHeaderCard(match: resolved),
                const SizedBox(height: KafuSpacing.md),
                FootballPredictionEditorCard(
                  match: resolved,
                  existingPrediction: ownPrediction,
                  canPredict: canPredict,
                  isSaving: _isSaving,
                  errorMessage: _submitError,
                  onSubmit: (home, away) => _submitPrediction(
                    match: resolved,
                    isDemoMode: isDemo || resolved.isDemo,
                    homeGoals: home,
                    awayGoals: away,
                  ),
                ),
                const SizedBox(height: KafuSpacing.md),
                FootballGroupPredictionsSection(
                  match: resolved,
                  isDemoMode: isDemo || resolved.isDemo,
                  nowUtc: nowUtc,
                ),
                const SizedBox(height: KafuSpacing.md),
                const FootballScoringRulesCard(),
              ],
            );
          },
        ),
      ),
    );
  }

  FootballPrediction? _resolveOwnPrediction({
    required bool isDemo,
    required String matchId,
    required String? currentUid,
  }) {
    if (currentUid == null || currentUid.isEmpty) {
      return null;
    }
    if (isDemo) {
      return ref
          .watch(footballDemoStateProvider)
          .predictionForUserAndMatch(uid: currentUid, matchId: matchId);
    }
    final ownList =
        ref.watch(activeOwnPredictionsProvider).asData?.value ??
        const <FootballPrediction>[];
    for (final p in ownList) {
      if (p.matchId == matchId) {
        return p;
      }
    }
    return null;
  }
}
