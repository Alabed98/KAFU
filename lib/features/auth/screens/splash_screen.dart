import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Neutral startup screen shown while the auth session is still resolving.
///
/// Intentionally contains no navigation shell, tabs, or settings entry so
/// unauthenticated users never see protected UI before the guard decides.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      key: const Key('splash-screen'),
      backgroundColor: colors.backgroundPrimary,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: KafuSpacing.pagePadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const KafuLogo(size: KafuLogoSize.large, showTagline: true),
                const SizedBox(height: KafuSpacing.xxl),
                Semantics(
                  label: l10n.commonLoading,
                  liveRegion: true,
                  child: SizedBox.square(
                    dimension: KafuSpacing.lg,
                    child: CircularProgressIndicator(
                      key: const Key('splash-loading-indicator'),
                      strokeWidth: 2.5,
                      color: colors.accent,
                    ),
                  ),
                ),
                const SizedBox(height: KafuSpacing.md),
                ExcludeSemantics(
                  child: Text(
                    l10n.commonLoading,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
