import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Accessible goal count stepper enforcing 48px touch targets (`FB-4`, PRD §6).
class FootballGoalStepper extends StatelessWidget {
  const FootballGoalStepper({
    super.key,
    required this.keyPrefix,
    required this.label,
    required this.teamName,
    required this.value,
    required this.enabled,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String keyPrefix;
  final String label;
  final String teamName;
  final int value;
  final bool enabled;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundSecondary,
        borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
      ),
      child: Padding(
        padding: const EdgeInsets.all(KafuSpacing.sm),
        child: Column(
          children: <Widget>[
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: colors.textSecondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: KafuSpacing.xs),
            Text(
              teamName,
              style: textTheme.labelMedium?.copyWith(color: colors.textPrimary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: KafuSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                IconButton(
                  key: Key('football-$keyPrefix-decrement'),
                  constraints: const BoxConstraints(
                    minWidth: AppConstants.minTouchTargetSize,
                    minHeight: AppConstants.minTouchTargetSize,
                  ),
                  onPressed: enabled && value > AppConstants.minPredictedGoals
                      ? onDecrement
                      : null,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
                Text(
                  '$value',
                  key: Key('football-$keyPrefix-value'),
                  style: textTheme.headlineSmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  key: Key('football-$keyPrefix-increment'),
                  constraints: const BoxConstraints(
                    minWidth: AppConstants.minTouchTargetSize,
                    minHeight: AppConstants.minTouchTargetSize,
                  ),
                  onPressed: enabled && value < AppConstants.maxPredictedGoals
                      ? onIncrement
                      : null,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
