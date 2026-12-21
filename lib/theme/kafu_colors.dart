import 'package:material_ui/material_ui.dart';

/// Official KAFU Dark-Mode color palette (PRD §5).
///
/// This is the ONLY file in `lib/` that may define literal hex color values.
/// Screens and widgets must read colors via `Theme.of(context)` or
/// `context.kafuColors`.
abstract final class KafuColors {
  /// Primary app & scaffold background (`#101114`).
  static const Color backgroundPrimary = Color(0xFF101114);

  /// Secondary elevated background, navigation bar, sheets, inputs (`#181A20`).
  static const Color backgroundSecondary = Color(0xFF181A20);

  /// Card & container surface (`#20232B`).
  static const Color surfaceCard = Color(0xFF20232B);

  /// Primary brand accent for CTAs & active states (`#FF7138`).
  static const Color accent = Color(0xFFFF7138);

  /// Primary text & high-emphasis content (`#F4F4F5`).
  static const Color textPrimary = Color(0xFFF4F4F5);

  /// Secondary text, metadata, captions (`#A1A1AA`).
  static const Color textSecondary = Color(0xFFA1A1AA);

  /// Positive & confirmation state (`#22C55E`).
  static const Color success = Color(0xFF22C55E);

  /// Warning & demo-mode notice state (`#F59E0B`).
  static const Color warning = Color(0xFFF59E0B);

  /// Error & destructive action state (`#EF4444`).
  static const Color error = Color(0xFFEF4444);
}

/// Theme extension exposing semantic KAFU color tokens on [ThemeData].
@immutable
class KafuColorTokens extends ThemeExtension<KafuColorTokens> {
  const KafuColorTokens({
    required this.backgroundPrimary,
    required this.backgroundSecondary,
    required this.surfaceCard,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.warning,
    required this.error,
  });

  static const KafuColorTokens dark = KafuColorTokens(
    backgroundPrimary: KafuColors.backgroundPrimary,
    backgroundSecondary: KafuColors.backgroundSecondary,
    surfaceCard: KafuColors.surfaceCard,
    accent: KafuColors.accent,
    textPrimary: KafuColors.textPrimary,
    textSecondary: KafuColors.textSecondary,
    success: KafuColors.success,
    warning: KafuColors.warning,
    error: KafuColors.error,
  );

  final Color backgroundPrimary;
  final Color backgroundSecondary;
  final Color surfaceCard;
  final Color accent;
  final Color textPrimary;
  final Color textSecondary;
  final Color success;
  final Color warning;
  final Color error;

  @override
  KafuColorTokens copyWith({
    Color? backgroundPrimary,
    Color? backgroundSecondary,
    Color? surfaceCard,
    Color? accent,
    Color? textPrimary,
    Color? textSecondary,
    Color? success,
    Color? warning,
    Color? error,
  }) {
    return KafuColorTokens(
      backgroundPrimary: backgroundPrimary ?? this.backgroundPrimary,
      backgroundSecondary: backgroundSecondary ?? this.backgroundSecondary,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      accent: accent ?? this.accent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
    );
  }

  @override
  KafuColorTokens lerp(
    covariant ThemeExtension<KafuColorTokens>? other,
    double t,
  ) {
    if (other is! KafuColorTokens) {
      return this;
    }
    return KafuColorTokens(
      backgroundPrimary:
          Color.lerp(backgroundPrimary, other.backgroundPrimary, t) ??
          backgroundPrimary,
      backgroundSecondary:
          Color.lerp(backgroundSecondary, other.backgroundSecondary, t) ??
          backgroundSecondary,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t) ?? surfaceCard,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      error: Color.lerp(error, other.error, t) ?? error,
    );
  }
}

/// Convenience accessor for KAFU color tokens via [BuildContext].
extension KafuColorsContext on BuildContext {
  KafuColorTokens get kafuColors =>
      Theme.of(this).extension<KafuColorTokens>() ?? KafuColorTokens.dark;
}
