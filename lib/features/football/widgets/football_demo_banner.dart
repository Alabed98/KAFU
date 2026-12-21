import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Prominent warning banner displayed whenever Football Demo Mode is active
/// (`FB-3`), keeping demo data unmistakably separated from real group rankings.
class FootballDemoBanner extends StatelessWidget {
  const FootballDemoBanner({
    super.key,
    this.onResetDemo,
    this.onSyncData,
    this.onExitDemoPreview,
    this.isSyncing = false,
    this.compact = false,
  });

  final VoidCallback? onResetDemo;
  final VoidCallback? onSyncData;
  final VoidCallback? onExitDemoPreview;
  final bool isSyncing;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return KafuCard(
      key: const Key('football-demo-banner'),
      borderColor: colors.warning.withValues(alpha: 0.65),
      padding: EdgeInsets.all(compact ? KafuSpacing.sm : KafuSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: KafuSpacing.sm,
            runSpacing: KafuSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const FootballDemoBadge(),
              Text(
                l10n.footballDemoBannerTitle,
                style: textTheme.titleSmall?.copyWith(
                  color: colors.warning,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (!compact) ...<Widget>[
            const SizedBox(height: KafuSpacing.sm),
            Text(
              l10n.footballDemoBannerBody,
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          ],
          if (onResetDemo != null ||
              onSyncData != null ||
              onExitDemoPreview != null) ...<Widget>[
            const SizedBox(height: KafuSpacing.sm),
            Wrap(
              spacing: KafuSpacing.sm,
              runSpacing: KafuSpacing.sm,
              children: <Widget>[
                if (onSyncData != null)
                  KafuButton(
                    key: const Key('football-demo-sync-button'),
                    label: l10n.footballSyncAction,
                    icon: Icons.sync_rounded,
                    variant: KafuButtonVariant.secondary,
                    isLoading: isSyncing,
                    onPressed: onSyncData,
                  ),
                if (onResetDemo != null)
                  KafuButton(
                    key: const Key('football-demo-reset-button'),
                    label: l10n.footballDemoResetAction,
                    icon: Icons.restart_alt_rounded,
                    variant: KafuButtonVariant.ghost,
                    onPressed: onResetDemo,
                  ),
                if (onExitDemoPreview != null)
                  KafuButton(
                    key: const Key('football-demo-exit-preview-button'),
                    label: l10n.commonClose,
                    icon: Icons.close_rounded,
                    variant: KafuButtonVariant.ghost,
                    onPressed: onExitDemoPreview,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
