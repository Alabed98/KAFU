import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Standard rounded dark card for KAFU content sections.
class KafuCard extends StatelessWidget {
  const KafuCard({
    super.key,
    required this.child,
    this.padding = KafuSpacing.cardPadding,
    this.onTap,
    this.semanticLabel,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final spacing = context.kafuSpacing;
    final borderRadius = BorderRadius.circular(spacing.radiusLg);

    final Widget content = Padding(padding: padding, child: child);

    final Widget surface = Material(
      color: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: borderColor == null
            ? BorderSide.none
            : BorderSide(color: borderColor!),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, borderRadius: borderRadius, child: content),
    );

    if (semanticLabel == null) {
      return surface;
    }

    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: surface,
    );
  }
}
