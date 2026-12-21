import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_goal_stepper.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Card allowing the current user to enter or update their match prediction
/// before kickoff, or displaying a locked/cancelled notice afterwards (`FB-4`).
class FootballPredictionEditorCard extends StatefulWidget {
  const FootballPredictionEditorCard({
    super.key,
    required this.match,
    required this.existingPrediction,
    required this.canPredict,
    required this.isSaving,
    this.errorMessage,
    required this.onSubmit,
  });

  final FootballMatch match;
  final FootballPrediction? existingPrediction;
  final bool canPredict;
  final bool isSaving;
  final String? errorMessage;
  final Future<void> Function(int homeGoals, int awayGoals) onSubmit;

  @override
  State<FootballPredictionEditorCard> createState() =>
      _FootballPredictionEditorCardState();
}

class _FootballPredictionEditorCardState
    extends State<FootballPredictionEditorCard> {
  late int _homeGoals;
  late int _awayGoals;

  @override
  void initState() {
    super.initState();
    _homeGoals = widget.existingPrediction?.predictedHomeGoals ?? 1;
    _awayGoals = widget.existingPrediction?.predictedAwayGoals ?? 1;
  }

  @override
  void didUpdateWidget(covariant FootballPredictionEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldPred = oldWidget.existingPrediction;
    final newPred = widget.existingPrediction;
    if (oldWidget.match.id != widget.match.id ||
        (oldPred?.predictedHomeGoals != newPred?.predictedHomeGoals ||
            oldPred?.predictedAwayGoals != newPred?.predictedAwayGoals)) {
      if (newPred != null) {
        _homeGoals = newPred.predictedHomeGoals;
        _awayGoals = newPred.predictedAwayGoals;
      }
    }
  }

  void _updateHome(int delta) {
    final next = (_homeGoals + delta).clamp(
      AppConstants.minPredictedGoals,
      AppConstants.maxPredictedGoals,
    );
    if (next != _homeGoals) {
      setState(() => _homeGoals = next);
    }
  }

  void _updateAway(int delta) {
    final next = (_awayGoals + delta).clamp(
      AppConstants.minPredictedGoals,
      AppConstants.maxPredictedGoals,
    );
    if (next != _awayGoals) {
      setState(() => _awayGoals = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final existing = widget.existingPrediction;

    return KafuCard(
      key: const Key('football-prediction-editor-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.footballYourPredictionTitle,
                  style: textTheme.titleMedium,
                ),
              ),
              if (existing != null && existing.isScored)
                FootballPillBadge(
                  label: localizedPredictionPointsBadge(existing, l10n),
                  color: predictionPointsColor(existing, colors),
                ),
            ],
          ),
          const SizedBox(height: KafuSpacing.sm),
          Text(
            existing != null
                ? l10n.footballPredictionValue(
                    existing.predictedHomeGoals,
                    existing.predictedAwayGoals,
                  )
                : l10n.footballPredictionNoneYet,
            style: textTheme.bodyMedium?.copyWith(
              color: existing != null ? colors.accent : colors.textSecondary,
              fontWeight: existing != null ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          const SizedBox(height: KafuSpacing.md),
          if (widget.match.isCancelled)
            _NoticeBox(
              key: const Key('football-prediction-cancelled-notice'),
              icon: Icons.cancel_outlined,
              color: colors.error,
              text: l10n.footballPredictionCancelledHint,
            )
          else if (!widget.canPredict)
            _NoticeBox(
              key: const Key('football-prediction-locked-notice'),
              icon: Icons.lock_outline_rounded,
              color: colors.warning,
              text: l10n.footballPredictionLockedHint,
            )
          else ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: FootballGoalStepper(
                    keyPrefix: 'home',
                    label: l10n.footballPredictionHomeLabel,
                    teamName: widget.match.homeTeam,
                    value: _homeGoals,
                    enabled: !widget.isSaving,
                    onDecrement: () => _updateHome(-1),
                    onIncrement: () => _updateHome(1),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: KafuSpacing.sm,
                  ),
                  child: Text(
                    ':',
                    style: textTheme.headlineSmall?.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: FootballGoalStepper(
                    keyPrefix: 'away',
                    label: l10n.footballPredictionAwayLabel,
                    teamName: widget.match.awayTeam,
                    value: _awayGoals,
                    enabled: !widget.isSaving,
                    onDecrement: () => _updateAway(-1),
                    onIncrement: () => _updateAway(1),
                  ),
                ),
              ],
            ),
            if (widget.errorMessage != null) ...<Widget>[
              const SizedBox(height: KafuSpacing.md),
              _NoticeBox(
                key: const Key('football-prediction-error-banner'),
                icon: Icons.error_outline_rounded,
                color: colors.error,
                text: widget.errorMessage!,
              ),
            ],
            const SizedBox(height: KafuSpacing.md),
            KafuButton(
              key: const Key('football-prediction-submit-button'),
              label: existing == null
                  ? l10n.footballPredictionSaveAction
                  : l10n.footballPredictionUpdateAction,
              icon: Icons.check_rounded,
              expand: true,
              isLoading: widget.isSaving,
              onPressed: () => widget.onSubmit(_homeGoals, _awayGoals),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(KafuSpacing.sm),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: color),
            const SizedBox(width: KafuSpacing.sm),
            Expanded(
              child: Text(
                text,
                style: textTheme.bodySmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
