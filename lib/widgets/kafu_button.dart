import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Visual hierarchy variants for [KafuButton].
enum KafuButtonVariant { primary, secondary, ghost, destructive }

/// Reusable KAFU button enforcing the 48 px minimum touch target (PRD §6).
class KafuButton extends StatelessWidget {
  const KafuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = KafuButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final KafuButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final effectiveOnPressed = isLoading ? null : onPressed;

    final Color spinnerColor = switch (variant) {
      KafuButtonVariant.primary => colors.backgroundPrimary,
      KafuButtonVariant.destructive => colors.textPrimary,
      KafuButtonVariant.secondary || KafuButtonVariant.ghost => colors.accent,
    };

    final Widget content = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(spinnerColor),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 20),
                const SizedBox(width: KafuSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    final Size minSize = Size(
      expand ? double.infinity : AppConstants.minTouchTargetSize,
      AppConstants.minTouchTargetSize,
    );

    final Widget button = switch (variant) {
      KafuButtonVariant.primary => ElevatedButton(
        onPressed: effectiveOnPressed,
        style: ElevatedButton.styleFrom(minimumSize: minSize),
        child: content,
      ),
      KafuButtonVariant.secondary => OutlinedButton(
        onPressed: effectiveOnPressed,
        style: OutlinedButton.styleFrom(minimumSize: minSize),
        child: content,
      ),
      KafuButtonVariant.ghost => TextButton(
        onPressed: effectiveOnPressed,
        style: TextButton.styleFrom(minimumSize: minSize),
        child: content,
      ),
      KafuButtonVariant.destructive => ElevatedButton(
        onPressed: effectiveOnPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.error,
          foregroundColor: colors.textPrimary,
          minimumSize: minSize,
        ),
        child: content,
      ),
    };

    if (!expand) {
      return button;
    }

    return SizedBox(width: double.infinity, child: button);
  }
}
