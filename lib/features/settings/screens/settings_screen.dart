import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/settings/providers/settings_providers.dart';
import 'package:kafu/features/settings/widgets/profile_summary_card.dart';
import 'package:kafu/features/settings/widgets/settings_feedback_banner.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/app_update_settings_card.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Settings entrypoint reached from the top-right profile avatar
/// (`PRD §3`, `PRD §4.10`, `AUTH-1`, `AUTH-3`).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final ScrollController _scrollController = ScrollController();
  String? _errorMessage;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    setState(() => _errorMessage = message);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _signOut() async {
    setState(() => _errorMessage = null);
    final failure = await ref
        .read(settingsControllerProvider.notifier)
        .signOut();
    if (!mounted) {
      return;
    }
    if (failure != null) {
      _showError(failure.localizedMessage(context.l10n));
    }
  }

  Future<void> _confirmAndDeleteAccount() async {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.settingsDeleteAccountAction),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.settingsDeleteAccountWarning,
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: KafuSpacing.md),
              Text(
                l10n.errorLastAdmin,
                style: textTheme.bodySmall?.copyWith(color: colors.warning),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('delete-account-cancel-button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            KafuButton(
              key: const Key('delete-account-confirm-button'),
              label: l10n.commonDelete,
              variant: KafuButtonVariant.destructive,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _errorMessage = null);
    final failure = await ref
        .read(settingsControllerProvider.notifier)
        .deleteAccount();
    if (!mounted) {
      return;
    }
    if (failure != null) {
      _showError(failure.localizedMessage(context.l10n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final session = ref.watch(appSessionProvider);
    final isLoading = ref.watch(settingsControllerProvider).isLoading;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: SafeArea(
        child: ListView(
          controller: _scrollController,
          padding: KafuSpacing.pagePadding,
          children: <Widget>[
            if (_errorMessage != null) ...<Widget>[
              SettingsFeedbackBanner(
                key: const Key('settings-error-banner'),
                message: _errorMessage!,
              ),
              const SizedBox(height: KafuSpacing.md),
            ],
            SettingsProfileSummaryCard(profile: session.profile),
            const SizedBox(height: KafuSpacing.md),
            KafuCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  ListTile(
                    key: const Key('settings-profile-tile'),
                    minTileHeight: 56,
                    leading: Icon(Icons.person_outline, color: colors.accent),
                    title: Text(l10n.settingsProfileTitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: isLoading
                        ? null
                        : () => context.push(AppRoutes.settingsProfile),
                  ),
                  const Divider(),
                  ListTile(
                    key: const Key('settings-notifications-tile'),
                    minTileHeight: 56,
                    leading: Icon(
                      Icons.notifications_outlined,
                      color: colors.accent,
                    ),
                    title: Text(l10n.settingsNotificationsTitle),
                    subtitle: Text(
                      l10n.settingsNotificationsSubtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: isLoading
                        ? null
                        : () => context.push(AppRoutes.settingsNotifications),
                  ),
                  const Divider(),
                  ListTile(
                    key: const Key('settings-password-tile'),
                    minTileHeight: 56,
                    leading: Icon(Icons.lock_outline, color: colors.accent),
                    title: Text(l10n.settingsPasswordTitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: isLoading
                        ? null
                        : () => context.push(AppRoutes.settingsPassword),
                  ),
                ],
              ),
            ),
            const SizedBox(height: KafuSpacing.md),
            KafuCard(
              key: const Key('settings-privacy-card'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.verified_user_outlined,
                        color: colors.accent,
                        size: 20,
                      ),
                      const SizedBox(width: KafuSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.settingsPrivacyTitle,
                          style: textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    l10n.settingsPrivacySubtitle,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: KafuSpacing.sm),
                  Text(
                    l10n.settingsPrivacyDraftBody,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: KafuSpacing.lg),
            KafuButton(
              key: const Key('settings-logout-button'),
              label: l10n.settingsLogoutAction,
              variant: KafuButtonVariant.secondary,
              icon: Icons.logout_rounded,
              isLoading: isLoading,
              expand: true,
              onPressed: _signOut,
            ),
            const SizedBox(height: KafuSpacing.sm),
            KafuButton(
              key: const Key('settings-delete-account-button'),
              label: l10n.settingsDeleteAccountAction,
              variant: KafuButtonVariant.destructive,
              icon: Icons.delete_forever_outlined,
              expand: true,
              onPressed: isLoading ? null : _confirmAndDeleteAccount,
            ),
            const SizedBox(height: KafuSpacing.lg),
            const AppUpdateSettingsCard(),
          ],
        ),
      ),
    );
  }
}
