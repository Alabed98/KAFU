import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// KAFU 8-point grid spacing and shape radius tokens (PRD §5).
abstract final class KafuSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusFull = 999;

  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: md,
    vertical: md,
  );

  static const EdgeInsets cardPadding = EdgeInsets.all(md);
}

/// Theme extension exposing spacing and corner radius tokens.
@immutable
class KafuSpacingTokens extends ThemeExtension<KafuSpacingTokens> {
  const KafuSpacingTokens({
    required this.xs,
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
  });

  static const KafuSpacingTokens standard = KafuSpacingTokens(
    xs: KafuSpacing.xs,
    sm: KafuSpacing.sm,
    md: KafuSpacing.md,
    lg: KafuSpacing.lg,
    xl: KafuSpacing.xl,
    radiusSm: KafuSpacing.radiusSm,
    radiusMd: KafuSpacing.radiusMd,
    radiusLg: KafuSpacing.radiusLg,
  );

  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;
  final double radiusSm;
  final double radiusMd;
  final double radiusLg;

  @override
  KafuSpacingTokens copyWith({
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
    double? radiusSm,
    double? radiusMd,
    double? radiusLg,
  }) {
    return KafuSpacingTokens(
      xs: xs ?? this.xs,
      sm: sm ?? this.sm,
      md: md ?? this.md,
      lg: lg ?? this.lg,
      xl: xl ?? this.xl,
      radiusSm: radiusSm ?? this.radiusSm,
      radiusMd: radiusMd ?? this.radiusMd,
      radiusLg: radiusLg ?? this.radiusLg,
    );
  }

  @override
  KafuSpacingTokens lerp(
    covariant ThemeExtension<KafuSpacingTokens>? other,
    double t,
  ) {
    if (other is! KafuSpacingTokens) {
      return this;
    }
    return KafuSpacingTokens(
      xs: lerpDouble(xs, other.xs, t) ?? xs,
      sm: lerpDouble(sm, other.sm, t) ?? sm,
      md: lerpDouble(md, other.md, t) ?? md,
      lg: lerpDouble(lg, other.lg, t) ?? lg,
      xl: lerpDouble(xl, other.xl, t) ?? xl,
      radiusSm: lerpDouble(radiusSm, other.radiusSm, t) ?? radiusSm,
      radiusMd: lerpDouble(radiusMd, other.radiusMd, t) ?? radiusMd,
      radiusLg: lerpDouble(radiusLg, other.radiusLg, t) ?? radiusLg,
    );
  }
}

/// Convenience accessor for KAFU spacing tokens via [BuildContext].
extension KafuSpacingContext on BuildContext {
  KafuSpacingTokens get kafuSpacing =>
      Theme.of(this).extension<KafuSpacingTokens>() ??
      KafuSpacingTokens.standard;
}
