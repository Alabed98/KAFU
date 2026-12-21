import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Semantic severity for inline status banners in Notifications screens.
enum NotificationBannerTone { error, warning, success }

/// Accessible dark-mode status banner for feedback in Notifications UI.
class NotificationFeedbackBanner extends StatelessWidget {
  const NotificationFeedbackBanner({
    super.key,
    required this.message,
    this.tone = NotificationBannerTone.error,
  });

  final String message;
  final NotificationBannerTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final (Color accent, IconData icon) = switch (tone) {
      NotificationBannerTone.error => (
        colors.error,
        Icons.error_outline_rounded,
      ),
      NotificationBannerTone.warning => (
        colors.warning,
        Icons.info_outline_rounded,
      ),
      NotificationBannerTone.success => (
        colors.success,
        Icons.check_circle_outline_rounded,
      ),
    };

    return Semantics(
      liveRegion: true,
      child: KafuCard(
        borderColor: accent.withValues(alpha: 0.45),
        padding: const EdgeInsets.all(KafuSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: accent, size: 22),
            const SizedBox(width: KafuSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
