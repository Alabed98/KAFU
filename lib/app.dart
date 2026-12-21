import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/features/notifications/widgets/notification_push_listener.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/routing/app_router.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:kafu/widgets/app_update_listener.dart';
import 'package:material_ui/material_ui.dart';

/// Root widget of the KAFU application.
///
/// Strictly Dark Mode only (`ThemeMode.dark`, PRD §5) and localized in German.
class KafuApp extends ConsumerWidget {
  const KafuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: KafuTheme.dark(),
      darkTheme: KafuTheme.dark(),
      themeMode: ThemeMode.dark,
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) => NotificationPushListener(
        onNavigateRoute: router.go,
        child: AppUpdateListener(
          navigatorContext: () =>
              router.routerDelegate.navigatorKey.currentContext,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
