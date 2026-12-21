import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: KafuTheme.dark(),
    darkTheme: KafuTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('de'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  group('AsyncStateView', () {
    testWidgets('renders loading state with spinner and German label', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          AsyncStateView(
            status: AsyncViewStatus.loading,
            builder: (_) => const Text('Erfolg'),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Wird geladen…'), findsOneWidget);
      expect(find.text('Erfolg'), findsNothing);
    });

    testWidgets('renders empty state and triggers optional empty action', (
      tester,
    ) async {
      var actionPressed = false;

      await tester.pumpWidget(
        _wrap(
          AsyncStateView(
            status: AsyncViewStatus.empty,
            emptyTitle: 'Keine Mitglieder',
            emptySubtitle: 'Erstelle einen Einladungscode.',
            emptyActionLabel: 'Einladen',
            onEmptyAction: () => actionPressed = true,
            builder: (_) => const Text('Erfolg'),
          ),
        ),
      );

      expect(find.text('Keine Mitglieder'), findsOneWidget);
      expect(find.text('Erstelle einen Einladungscode.'), findsOneWidget);
      await tester.tap(find.text('Einladen'));
      expect(actionPressed, isTrue);
    });

    testWidgets('renders error state and invokes retry callback', (
      tester,
    ) async {
      var retried = false;

      await tester.pumpWidget(
        _wrap(
          AsyncStateView(
            status: AsyncViewStatus.error,
            errorMessage: 'Laden fehlgeschlagen.',
            onRetry: () => retried = true,
            builder: (_) => const Text('Erfolg'),
          ),
        ),
      );

      expect(find.text('Etwas ist schiefgelaufen'), findsOneWidget);
      expect(find.text('Laden fehlgeschlagen.'), findsOneWidget);
      await tester.tap(find.text('Erneut versuchen'));
      expect(retried, isTrue);
    });

    testWidgets('renders success builder content', (tester) async {
      await tester.pumpWidget(
        _wrap(
          AsyncStateView(
            status: AsyncViewStatus.success,
            builder: (_) => const Text('Echte Gruppendaten'),
          ),
        ),
      );

      expect(find.text('Echte Gruppendaten'), findsOneWidget);
    });

    testWidgets(
      'fromAsyncValue maps AppFailure errors to localized German copy',
      (tester) async {
        var retried = false;

        await tester.pumpWidget(
          _wrap(
            AsyncStateView.fromAsyncValue<List<String>>(
              value: const AsyncValue<List<String>>.error(
                GroupFullFailure(),
                StackTrace.empty,
              ),
              onRetry: () => retried = true,
              dataBuilder: (_, items) => Text('${items.length}'),
            ),
          ),
        );

        expect(
          find.text('Diese Gruppe ist voll (maximal 10 Mitglieder).'),
          findsOneWidget,
        );
        await tester.tap(find.text('Erneut versuchen'));
        expect(retried, isTrue);
      },
    );

    testWidgets('fromAsyncValue detects empty data via isEmpty predicate', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          AsyncStateView.fromAsyncValue<List<String>>(
            value: const AsyncValue<List<String>>.data(<String>[]),
            isEmpty: (items) => items.isEmpty,
            emptyTitle: 'Leere Liste',
            dataBuilder: (_, items) => Text('${items.length}'),
          ),
        ),
      );

      expect(find.text('Leere Liste'), findsOneWidget);
    });
  });
}
