import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Main 5-tab application shell (PRD §3: Home · Chat · Events · Fußball · KAFU).
///
/// Each tab preserves its own navigation stack via [StatefulNavigationShell].
/// Notifications are reachable via the top-right bell icon with unread badge,
/// and Settings are reached via the top-right profile avatar.
class KafuAppShell extends ConsumerWidget {
  const KafuAppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final session = ref.watch(appSessionProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    final String tabTitle = switch (navigationShell.currentIndex) {
      0 => l10n.navHome,
      1 => l10n.navChat,
      2 => l10n.navEvents,
      3 => l10n.navFootball,
      _ => l10n.navKafu,
    };

    return Scaffold(
      appBar: AppBar(
        title: navigationShell.currentIndex == 0
            ? const KafuLogo(size: KafuLogoSize.compact)
            : Text(tabTitle),
        actions: <Widget>[
          _NotificationsBellButton(
            unreadCount: unreadCount,
            tooltip: unreadCount > 0
                ? '${l10n.homeOpenNotificationsAction} (${l10n.notificationsUnreadBadge(unreadCount)})'
                : l10n.homeOpenNotificationsAction,
            onPressed: () => context.push(AppRoutes.notifications),
          ),
          Padding(
            padding: const EdgeInsets.only(right: KafuSpacing.sm),
            child: _ProfileSettingsButton(
              displayName: session.profile?.displayName,
              photoUrl: session.profile?.photoUrl,
              tooltip: l10n.navOpenSettings,
              onPressed: () => context.push(AppRoutes.settings),
            ),
          ),
        ],
      ),
      body: SafeArea(top: false, bottom: false, child: navigationShell),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.backgroundSecondary,
          border: Border(
            top: BorderSide(
              color: colors.textSecondary.withValues(alpha: 0.14),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onDestinationSelected,
            destinations: <NavigationDestination>[
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home_rounded),
                label: l10n.navHome,
              ),
              NavigationDestination(
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                selectedIcon: const Icon(Icons.chat_bubble_rounded),
                label: l10n.navChat,
              ),
              NavigationDestination(
                icon: const Icon(Icons.event_outlined),
                selectedIcon: const Icon(Icons.event_rounded),
                label: l10n.navEvents,
              ),
              NavigationDestination(
                icon: const Icon(Icons.sports_soccer_outlined),
                selectedIcon: const Icon(Icons.sports_soccer_rounded),
                label: l10n.navFootball,
              ),
              NavigationDestination(
                icon: const Icon(Icons.groups_outlined),
                selectedIcon: const Icon(Icons.groups_rounded),
                label: l10n.navKafu,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationsBellButton extends StatelessWidget {
  const _NotificationsBellButton({
    required this.unreadCount,
    required this.tooltip,
    required this.onPressed,
  });

  final int unreadCount;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final badgeText = unreadCount > 99 ? '99+' : '$unreadCount';

    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          key: const Key('shell-notifications-button'),
          onTap: onPressed,
          radius: AppConstants.minTouchTargetSize / 2,
          child: SizedBox(
            width: AppConstants.minTouchTargetSize,
            height: AppConstants.minTouchTargetSize,
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Icon(
                    unreadCount > 0
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_outlined,
                    size: 24,
                    color: colors.textPrimary,
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: -6,
                      top: -4,
                      child: Container(
                        key: const Key('shell-notifications-unread-badge'),
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(
                            KafuSpacing.radiusFull,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          badgeText,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.backgroundPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileSettingsButton extends StatelessWidget {
  const _ProfileSettingsButton({
    required this.displayName,
    required this.photoUrl,
    required this.tooltip,
    required this.onPressed,
  });

  final String? displayName;
  final String? photoUrl;
  final String tooltip;
  final VoidCallback onPressed;

  String _initials() {
    final trimmed = displayName?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'K';
    }
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;

    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          key: const Key('shell-settings-avatar-button'),
          onTap: onPressed,
          radius: AppConstants.minTouchTargetSize / 2,
          child: SizedBox(
            width: AppConstants.minTouchTargetSize,
            height: AppConstants.minTouchTargetSize,
            child: Center(
              child: CircleAvatar(
                radius: 17,
                backgroundColor: colors.surfaceCard,
                backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
                child: hasPhoto
                    ? null
                    : Text(
                        _initials(),
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
