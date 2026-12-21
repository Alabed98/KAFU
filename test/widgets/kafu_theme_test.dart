import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/app.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_logo.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapWithTheme(
  Widget child, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    theme: KafuTheme.dark(),
    darkTheme: KafuTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('de'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MediaQuery(
      data: MediaQueryData(textScaler: textScaler),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('KafuTheme & KafuColors', () {
    test('exposes exact 9 PRD §5 dark-mode color tokens', () {
      const tokens = KafuColorTokens.dark;

      expect(tokens.backgroundPrimary, const Color(0xFF101114));
      expect(tokens.backgroundSecondary, const Color(0xFF181A20));
      expect(tokens.surfaceCard, const Color(0xFF20232B));
      expect(tokens.accent, const Color(0xFFFF7138));
      expect(tokens.textPrimary, const Color(0xFFF4F4F5));
      expect(tokens.textSecondary, const Color(0xFFA1A1AA));
      expect(tokens.success, const Color(0xFF22C55E));
      expect(tokens.warning, const Color(0xFFF59E0B));
      expect(tokens.error, const Color(0xFFEF4444));
    });

    test('configures dark-only ThemeData with KAFU extensions', () {
      final theme = KafuTheme.dark();

      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, KafuColors.backgroundPrimary);
      expect(theme.cardColor, KafuColors.surfaceCard);
      expect(theme.colorScheme.primary, KafuColors.accent);
      expect(theme.extension<KafuColorTokens>(), KafuColorTokens.dark);
      expect(theme.extension<KafuSpacingTokens>(), KafuSpacingTokens.standard);
    });

    testWidgets('KafuApp locks ThemeMode to dark', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSessionProvider.overrideWithValue(
              const AppSessionState.unauthenticated(),
            ),
          ],
          child: const KafuApp(),
        ),
      );
      await tester.pumpAndSettle();

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.themeMode, ThemeMode.dark);
      expect(materialApp.theme?.brightness, Brightness.dark);
      expect(materialApp.darkTheme?.brightness, Brightness.dark);
    });
  });

  group('KafuButton & KafuLogo', () {
    testWidgets('enforces minimum 48 px height across all button variants', (
      tester,
    ) async {
      var tapCount = 0;

      await tester.pumpWidget(
        _wrapWithTheme(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              KafuButton(
                key: const Key('btn-primary'),
                label: 'Primär',
                onPressed: () => tapCount++,
              ),
              KafuButton(
                key: const Key('btn-secondary'),
                label: 'Sekundär',
                variant: KafuButtonVariant.secondary,
                onPressed: () => tapCount++,
              ),
              KafuButton(
                key: const Key('btn-ghost'),
                label: 'Text',
                variant: KafuButtonVariant.ghost,
                onPressed: () => tapCount++,
              ),
              KafuButton(
                key: const Key('btn-destructive'),
                label: 'Löschen',
                variant: KafuButtonVariant.destructive,
                onPressed: () => tapCount++,
              ),
            ],
          ),
        ),
      );

      for (final key in const <Key>[
        Key('btn-primary'),
        Key('btn-secondary'),
        Key('btn-ghost'),
        Key('btn-destructive'),
      ]) {
        final size = tester.getSize(find.byKey(key));
        expect(
          size.height,
          greaterThanOrEqualTo(AppConstants.minTouchTargetSize),
        );
        expect(
          size.width,
          greaterThanOrEqualTo(AppConstants.minTouchTargetSize),
        );
        await tester.tap(find.byKey(key));
      }

      expect(tapCount, 4);
    });

    testWidgets('disables tap and shows progress indicator when loading', (
      tester,
    ) async {
      var tapped = false;

      await tester.pumpWidget(
        _wrapWithTheme(
          KafuButton(
            label: 'Speichern',
            isLoading: true,
            onPressed: () => tapped = true,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(KafuButton));
      expect(tapped, isFalse);
    });

    testWidgets(
      'KafuLogo renders wordmark & tagline cleanly at 1.5x text scale',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithTheme(
            const KafuLogo(size: KafuLogoSize.large, showTagline: true),
            textScaler: const TextScaler.linear(1.5),
          ),
        );

        expect(find.text('KAFU'), findsOneWidget);
        expect(find.text('Deine private Freundesgruppe'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
