import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/notifications/providers/push_bootstrap_provider.dart';
import 'package:kafu/features/notifications/widgets/notification_feedback_banner.dart';
import 'package:kafu/features/notifications/widgets/notification_settings_sections.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Granular push & in-app notification preferences screen
/// (`/settings/notifications`, `PRD §4.9`, `PRD §4.10`, `EVT-6`).
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  String? _feedbackMessage;
  NotificationBannerTone _feedbackTone = NotificationBannerTone.success;

  void _showFeedback(String message, NotificationBannerTone tone) {
    if (!mounted) {
      return;
    }
    setState(() {
      _feedbackMessage = message;
      _feedbackTone = tone;
    });
  }

  String? _currentUid() => ref.read(appSessionProvider).uid;

  Future<void> _runGuarded(Future<void> Function(String uid) action) async {
    final uid = _currentUid();
    if (uid == null || uid.isEmpty) {
      return;
    }
    setState(() => _feedbackMessage = null);
    try {
      await action(uid);
    } on AppFailure catch (failure) {
      if (mounted) {
        _showFeedback(
          failure.localizedMessage(context.l10n),
          NotificationBannerTone.error,
        );
      }
    } catch (_) {
      if (mounted) {
        _showFeedback(
          context.l10n.commonErrorGeneric,
          NotificationBannerTone.error,
        );
      }
    }
  }

  Future<void> _toggleMaster(bool enabled) => _runGuarded((uid) async {
    await ref
        .read(notificationActionsProvider.notifier)
        .setNotificationsEnabled(uid: uid, enabled: enabled);
    if (enabled) {
      final registered = await ref
          .read(pushBootstrapProvider.notifier)
          .registerDevice(uid: uid);
      if (!mounted) {
        return;
      }
      _showFeedback(
        registered
            ? context.l10n.notificationsSettingsSavedMessage
            : context.l10n.notificationsDevicePushUnavailable,
        registered
            ? NotificationBannerTone.success
            : NotificationBannerTone.warning,
      );
      return;
    }
    try {
      await ref.read(pushBootstrapProvider.notifier).unregisterDevice(uid: uid);
    } catch (_) {
      // Master flag is already saved; device token removal is best-effort.
    }
    if (mounted) {
      _showFeedback(
        context.l10n.notificationsDevicePushDisabled,
        NotificationBannerTone.success,
      );
    }
  });

  Future<void> _toggleCategory(NotificationCategory category, bool enabled) =>
      _runGuarded((uid) async {
        await ref
            .read(notificationActionsProvider.notifier)
            .setCategoryEnabled(uid: uid, category: category, enabled: enabled);
        if (mounted) {
          _showFeedback(
            context.l10n.notificationsSettingsSavedMessage,
            NotificationBannerTone.success,
          );
        }
      });

  Future<void> _registerDevicePush() => _runGuarded((uid) async {
    final registered = await ref
        .read(pushBootstrapProvider.notifier)
        .registerDevice(uid: uid);
    if (!mounted) {
      return;
    }
    _showFeedback(
      registered
          ? context.l10n.notificationsDevicePushRegistered
          : context.l10n.notificationsDevicePushUnavailable,
      registered
          ? NotificationBannerTone.success
          : NotificationBannerTone.warning,
    );
  });

  Future<void> _unregisterDevicePush() => _runGuarded((uid) async {
    await ref.read(pushBootstrapProvider.notifier).unregisterDevice(uid: uid);
    if (mounted) {
      _showFeedback(
        context.l10n.notificationsDevicePushDisabled,
        NotificationBannerTone.success,
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final settingsAsync = ref.watch(notificationSettingsStreamProvider);
    final isActionBusy = ref.watch(notificationActionsProvider).isLoading;
    final pushState = ref.watch(pushBootstrapProvider);
    final isBusy = isActionBusy || pushState.isRegistering;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationsSettingsTitle)),
      body: SafeArea(
        child: AsyncStateView.fromAsyncValue<NotificationSettings>(
          value: settingsAsync,
          onRetry: () => ref.invalidate(notificationSettingsStreamProvider),
          dataBuilder: (context, settings) {
            final hasTokens =
                settings.fcmTokens.isNotEmpty || pushState.hasRegisteredToken;

            return ListView(
              key: const Key('notification-settings-list'),
              padding: KafuSpacing.pagePadding,
              children: <Widget>[
                if (_feedbackMessage != null) ...<Widget>[
                  NotificationFeedbackBanner(
                    key: const Key('notification-settings-feedback-banner'),
                    message: _feedbackMessage!,
                    tone: _feedbackTone,
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                KafuCard(
                  padding: EdgeInsets.zero,
                  child: SwitchListTile(
                    key: const Key('notification-master-switch'),
                    value: settings.notificationsEnabled,
                    onChanged: isBusy ? null : _toggleMaster,
                    title: Text(l10n.notificationsMasterToggleTitle),
                    subtitle: Text(
                      l10n.notificationsMasterToggleSubtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: KafuSpacing.md),
                NotificationDevicePushCard(
                  notificationsEnabled: settings.notificationsEnabled,
                  hasRegisteredToken: hasTokens,
                  isBusy: isBusy,
                  onRegister: _registerDevicePush,
                  onUnregister: _unregisterDevicePush,
                ),
                const SizedBox(height: KafuSpacing.lg),
                Text(
                  l10n.notificationsCategoriesHeader,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: KafuSpacing.sm),
                KafuCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      for (
                        var i = 0;
                        i < NotificationCategory.values.length;
                        i++
                      ) ...<Widget>[
                        if (i > 0) const Divider(),
                        NotificationCategorySwitchTile(
                          category: NotificationCategory.values[i],
                          value: settings.isCategoryToggleOn(
                            NotificationCategory.values[i],
                          ),
                          enabled: settings.notificationsEnabled && !isBusy,
                          onChanged: (value) => _toggleCategory(
                            NotificationCategory.values[i],
                            value,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: KafuSpacing.md),
                KafuCard(
                  key: const Key('notification-self-mute-note'),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.info_outline_rounded,
                        size: 20,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: KafuSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.notificationsSelfMuteNote,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
