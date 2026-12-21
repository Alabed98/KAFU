import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/app_update_providers.dart';
import 'package:kafu/widgets/app_update_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Runs one silent GitHub Releases update check per app session (Android
/// only, and only when `GITHUB_UPDATE_REPO` is configured) and offers the
/// [AppUpdateDialog] when a newer signed APK is published (`ADR-020`).
///
/// The check waits until the session left the splash/loading state so the
/// dialog is not removed by the initial auth redirect.
class AppUpdateListener extends ConsumerStatefulWidget {
  const AppUpdateListener({
    super.key,
    required this.child,
    this.navigatorContext,
  });

  final Widget child;

  /// Resolves a context below the app [Navigator] (e.g. the router's
  /// navigator key). Falls back to the nearest navigator of this widget.
  final BuildContext? Function()? navigatorContext;

  @override
  ConsumerState<AppUpdateListener> createState() => _AppUpdateListenerState();
}

class _AppUpdateListenerState extends ConsumerState<AppUpdateListener> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _maybeStart(ref.read(appSessionProvider));
      }
    });
  }

  void _maybeStart(AppSessionState session) {
    if (_started || session.status == AppSessionStatus.loading) {
      return;
    }
    _started = true;
    final controller = ref.read(appUpdateControllerProvider.notifier);
    if (!controller.isUsable) {
      return;
    }
    unawaited(_runAutoCheck(controller));
  }

  Future<void> _runAutoCheck(AppUpdateController controller) async {
    final shouldPrompt = await controller.autoCheckOnce();
    if (!shouldPrompt || !mounted) {
      return;
    }
    final resolved = widget.navigatorContext?.call();
    final BuildContext? dialogContext = resolved != null && resolved.mounted
        ? resolved
        : Navigator.maybeOf(context)?.context;
    if (dialogContext == null || !dialogContext.mounted) {
      return;
    }
    await AppUpdateDialog.show(dialogContext);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppSessionState>(appSessionProvider, (_, next) {
      _maybeStart(next);
    });
    return widget.child;
  }
}
