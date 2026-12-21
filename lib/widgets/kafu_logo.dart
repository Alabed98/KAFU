import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Visual size variants for [KafuLogo].
enum KafuLogoSize { compact, regular, large }

/// Custom KAFU brand emblem with the `KAFU` wordmark (PRD §5).
class KafuLogo extends StatelessWidget {
  const KafuLogo({
    super.key,
    this.size = KafuLogoSize.regular,
    this.showTagline = false,
  });

  final KafuLogoSize size;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    final double markSize = switch (size) {
      KafuLogoSize.compact => 28,
      KafuLogoSize.regular => 36,
      KafuLogoSize.large => 48,
    };

    final double gap = switch (size) {
      KafuLogoSize.compact => KafuSpacing.sm,
      KafuLogoSize.regular => KafuSpacing.sm,
      KafuLogoSize.large => KafuSpacing.md,
    };

    final TextStyle? wordmarkStyle = switch (size) {
      KafuLogoSize.compact => textTheme.titleLarge?.copyWith(
        letterSpacing: 2.0,
        fontWeight: FontWeight.w800,
      ),
      KafuLogoSize.regular => textTheme.headlineSmall?.copyWith(
        letterSpacing: 2.5,
        fontWeight: FontWeight.w800,
      ),
      KafuLogoSize.large => textTheme.displaySmall?.copyWith(
        letterSpacing: 3.0,
        fontWeight: FontWeight.w800,
      ),
    };

    final logoRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _KafuEmblem(size: markSize),
        SizedBox(width: gap),
        Text(
          l10n.appName,
          style: wordmarkStyle?.copyWith(color: colors.textPrimary),
        ),
      ],
    );

    if (!showTagline) {
      return Semantics(label: l10n.appName, child: logoRow);
    }

    return Semantics(
      label: '${l10n.appName} – ${l10n.appTagline}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          logoRow,
          const SizedBox(height: KafuSpacing.sm),
          Text(
            l10n.appTagline,
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _KafuEmblem extends StatelessWidget {
  const _KafuEmblem({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.accent,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: CustomPaint(
          painter: _KafuMarkPainter(strokeColor: colors.backgroundPrimary),
        ),
      ),
    );
  }
}

class _KafuMarkPainter extends CustomPainter {
  const _KafuMarkPainter({required this.strokeColor});

  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = strokeColor
      ..strokeWidth = size.width * 0.13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final leftX = size.width * 0.30;
    final topY = size.height * 0.24;
    final bottomY = size.height * 0.76;
    final midY = size.height * 0.50;
    final rightX = size.width * 0.72;

    // Stylized geometric "K" mark representing a close circle of friends.
    canvas.drawLine(Offset(leftX, topY), Offset(leftX, bottomY), paint);
    canvas.drawLine(Offset(rightX, topY), Offset(leftX, midY), paint);
    canvas.drawLine(Offset(leftX, midY), Offset(rightX, bottomY), paint);
  }

  @override
  bool shouldRepaint(covariant _KafuMarkPainter oldDelegate) {
    return oldDelegate.strokeColor != strokeColor;
  }
}
