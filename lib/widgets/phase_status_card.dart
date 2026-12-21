import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Honest, non-fake status card explaining upcoming phase functionality.
class PhaseStatusCard extends StatelessWidget {
  const PhaseStatusCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.phaseNumber,
    this.footer,
  });

  final IconData icon;
  final String title;
  final String body;
  final int phaseNumber;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return KafuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.backgroundSecondary,
                  borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
                ),
                child: Icon(icon, color: colors.accent, size: 24),
              ),
              const SizedBox(width: KafuSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: KafuSpacing.sm,
                        vertical: KafuSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(
                          KafuSpacing.radiusSm,
                        ),
                      ),
                      child: Text(
                        l10n.commonPhaseBadge(phaseNumber),
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: KafuSpacing.xs),
                    Text(title, style: textTheme.titleMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.md),
          Text(
            body,
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
          if (footer != null) ...<Widget>[
            const SizedBox(height: KafuSpacing.lg),
            footer!,
          ],
        ],
      ),
    );
  }
}
