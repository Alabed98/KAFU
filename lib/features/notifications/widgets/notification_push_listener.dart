import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/notifications/providers/push_bootstrap_provider.dart';
import 'package:kafu/models/app_notification.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Mountable lifecycle coordinator connecting FCM push bootstrap, foreground
/// push banners, and safe deep-link navigation (`PRD §4.9`).
///
/// Mount once inside `KafuApp` (with [onNavigateRoute] bound to `router.go`)
/// or inside `KafuAppShell` (defaults to `GoRouter.maybeOf(context)?.go`).
class NotificationPushListener extends ConsumerStatefulWidget {
  const NotificationPushListener({
    super.key,
    required this.child,
    this.onNavigateRoute,
  });

  final Widget child;
  final void Function(String route)? onNavigateRoute;

  @override
  ConsumerState<NotificationPushListener> createState() =>
      _NotificationPushListenerState();
}

class _NotificationPushListenerState
    extends ConsumerState<NotificationPushListener> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _syncBootstrap(
        ref.read(appSessionProvider),
        ref.read(notificationSettingsStreamProvider),
      );
    });
  }

  void _syncBootstrap(
    AppSessionState session,
    AsyncValue<NotificationSettings> settingsAsync,
  ) {
    // Wait until persisted notification preferences resolve before requesting
    // push permission or registering an FCM token, while keeping sign-out
    // cleanup immediate.
    if (session.status == AppSessionStatus.authenticated &&
        settingsAsync.isLoading) {
      return;
    }
    final enabled = settingsAsync.asData?.value.notificationsEnabled ?? true;
    unawaited(
      ref
          .read(pushBootstrapProvider.notifier)
          .syncForSession(session: session, notificationsEnabled: enabled),
    );
  }

  void _navigateToRoute(String route) {
    final resolved = AppRoutes.resolveDeepLinkRoute(route);
    if (resolved == null) {
      _showDeepLinkError();
      return;
    }
    final customHandler = widget.onNavigateRoute;
    if (customHandler != null) {
      customHandler(resolved);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(resolved);
      return;
    }
    _showDeepLinkError();
  }

  void _showDeepLinkError() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    final l10n = context.l10n;
    final colors = context.kafuColors;
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.notificationsDeepLinkError),
        backgroundColor: colors.surfaceCard,
      ),
    );
  }

  void _showForegroundSnackBar(ForegroundPushMessage message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final route = message.resolvedTargetRoute;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        key: const Key('foreground-push-snackbar'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.surfaceCard,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (message.title.isNotEmpty)
              Text(
                message.title,
                style: textTheme.titleSmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (message.body.isNotEmpty) ...<Widget>[
              const SizedBox(height: KafuSpacing.xs),
              Text(
                message.body,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
        action: route != null
            ? SnackBarAction(
                label: l10n.commonContinue,
                textColor: colors.accent,
                onPressed: () => _navigateToRoute(route),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppSessionState>(appSessionProvider, (_, next) {
      _syncBootstrap(next, ref.read(notificationSettingsStreamProvider));
    });

    ref.listen<AsyncValue<NotificationSettings>>(
      notificationSettingsStreamProvider,
      (_, next) {
        _syncBootstrap(ref.read(appSessionProvider), next);
      },
    );

    ref.listen<String?>(
      pushBootstrapProvider.select((state) => state.pendingDeepLinkRoute),
      (_, route) {
        if (route == null || !mounted) {
          return;
        }
        ref.read(pushBootstrapProvider.notifier).consumePendingDeepLinkRoute();
        _navigateToRoute(route);
      },
    );

    ref.listen<int>(
      pushBootstrapProvider.select((state) => state.foregroundMessageSequence),
      (previous, next) {
        if (next == 0 || previous == next || !mounted) {
          return;
        }
        final message = ref.read(pushBootstrapProvider).latestForegroundMessage;
        if (message == null) {
          return;
        }
        ref.read(pushBootstrapProvider.notifier).dismissForegroundMessage();
        _showForegroundSnackBar(message);
      },
    );

    return widget.child;
  }
}
