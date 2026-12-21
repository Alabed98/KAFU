import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/theme/kafu_typography.dart';
import 'package:material_ui/material_ui.dart';

/// KAFU theme builder.
///
/// KAFU is strictly Dark Mode only (PRD §5). No light theme is exposed.
abstract final class KafuTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: KafuColors.accent,
      onPrimary: KafuColors.backgroundPrimary,
      secondary: KafuColors.accent,
      onSecondary: KafuColors.backgroundPrimary,
      error: KafuColors.error,
      onError: KafuColors.textPrimary,
      surface: KafuColors.backgroundSecondary,
      onSurface: KafuColors.textPrimary,
      surfaceContainerLowest: KafuColors.backgroundPrimary,
      surfaceContainerLow: KafuColors.backgroundSecondary,
      surfaceContainer: KafuColors.surfaceCard,
      surfaceContainerHigh: KafuColors.surfaceCard,
      surfaceContainerHighest: KafuColors.surfaceCard,
      onSurfaceVariant: KafuColors.textSecondary,
      outline: KafuColors.textSecondary,
      outlineVariant: KafuColors.surfaceCard,
    );

    final textTheme = KafuTypography.darkTextTheme();
    final roundedButtonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
    );
    const minButtonSize = Size(
      AppConstants.minTouchTargetSize,
      AppConstants.minTouchTargetSize,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: KafuColors.backgroundPrimary,
      canvasColor: KafuColors.backgroundPrimary,
      cardColor: KafuColors.surfaceCard,
      textTheme: textTheme,
      extensions: const <ThemeExtension<dynamic>>[
        KafuColorTokens.dark,
        KafuSpacingTokens.standard,
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: KafuColors.backgroundPrimary,
        foregroundColor: KafuColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: KafuColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusLg),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: KafuColors.backgroundSecondary,
        surfaceTintColor: Colors.transparent,
        indicatorColor: KafuColors.accent.withValues(alpha: 0.16),
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            color: isSelected ? KafuColors.accent : KafuColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: isSelected ? KafuColors.accent : KafuColors.textSecondary,
          );
        }),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: KafuColors.accent,
          foregroundColor: KafuColors.backgroundPrimary,
          disabledBackgroundColor: KafuColors.surfaceCard,
          disabledForegroundColor: KafuColors.textSecondary,
          minimumSize: minButtonSize,
          padding: const EdgeInsets.symmetric(
            horizontal: KafuSpacing.lg,
            vertical: KafuSpacing.sm,
          ),
          shape: roundedButtonShape,
          elevation: 0,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: KafuColors.textPrimary,
          minimumSize: minButtonSize,
          padding: const EdgeInsets.symmetric(
            horizontal: KafuSpacing.lg,
            vertical: KafuSpacing.sm,
          ),
          side: BorderSide(
            color: KafuColors.textSecondary.withValues(alpha: 0.35),
          ),
          shape: roundedButtonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: KafuColors.accent,
          minimumSize: minButtonSize,
          padding: const EdgeInsets.symmetric(
            horizontal: KafuSpacing.md,
            vertical: KafuSpacing.sm,
          ),
          shape: roundedButtonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: minButtonSize,
          foregroundColor: KafuColors.textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: KafuColors.backgroundSecondary,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: KafuColors.textSecondary,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: KafuColors.textSecondary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: KafuSpacing.md,
          vertical: KafuSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
          borderSide: BorderSide(
            color: KafuColors.textSecondary.withValues(alpha: 0.25),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
          borderSide: BorderSide(
            color: KafuColors.textSecondary.withValues(alpha: 0.25),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
          borderSide: const BorderSide(color: KafuColors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
          borderSide: const BorderSide(color: KafuColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
          borderSide: const BorderSide(color: KafuColors.error, width: 1.5),
        ),
        errorStyle: textTheme.bodySmall?.copyWith(color: KafuColors.error),
      ),
      dividerTheme: DividerThemeData(
        color: KafuColors.textSecondary.withValues(alpha: 0.16),
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: KafuColors.surfaceCard,
        contentTextStyle: textTheme.bodyMedium,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: KafuColors.backgroundSecondary,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusLg),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: KafuColors.backgroundSecondary,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(KafuSpacing.radiusLg),
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: KafuColors.accent,
      ),
    );
  }
}
