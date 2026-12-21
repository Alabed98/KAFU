import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/models/app_update_info.dart';
import 'package:kafu/providers/app_update_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/app_update_dialog.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// "App & Updates" settings card: installed version, honest updater status
/// and the manual "Nach Updates suchen" entry point (`ADR-020`).
class AppUpdateSettingsCard extends ConsumerWidget {
  const AppUpdateSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(appUpdateControllerProvider);
    final versionAsync = ref.watch(installedAppVersionProvider);
    final controller = ref.read(appUpdateControllerProvider.notifier);
    final secondary = textTheme.bodyMedium?.copyWith(
      color: colors.textSecondary,
    );

    final String? versionText = state.status == AppUpdateStatus.unsupported
        ? null
        : versionAsync.when(
            data: (version) => version == null
                ? null
                : l10n.appUpdateCurrentVersion(version.displayLabel),
            loading: () => l10n.appUpdateChecking,
            error: (_, _) => l10n.appUpdateVersionUnknown,
          );

    final (String statusText, Color statusColor) = switch (state.status) {
      AppUpdateStatus.unsupported => (
        l10n.appUpdateUnsupported,
        colors.textSecondary,
      ),
      AppUpdateStatus.notConfigured => (
        l10n.appUpdateNotConfigured,
        colors.warning,
      ),
      AppUpdateStatus.idle => (l10n.appUpdateIdle, colors.textSecondary),
      AppUpdateStatus.checking => (
        l10n.appUpdateChecking,
        colors.textSecondary,
      ),
      AppUpdateStatus.upToDate => (l10n.appUpdateUpToDate, colors.success),
      AppUpdateStatus.available => (
        l10n.appUpdateAvailableStatus(
          state.release?.version.displayLabel ?? '',
        ),
        colors.accent,
      ),
      AppUpdateStatus.downloading => (
        l10n.appUpdateDownloading((state.progress * 100).round()),
        colors.accent,
      ),
      AppUpdateStatus.needsInstallPermission => (
        l10n.appUpdatePermissionTitle,
        colors.warning,
      ),
      AppUpdateStatus.readyToInstall => (
        l10n.appUpdateInstallStarted,
        colors.success,
      ),
      AppUpdateStatus.error => (
        state.failure?.localizedMessage(l10n) ?? l10n.commonErrorGeneric,
        colors.error,
      ),
    };

    final hasPendingUpdate =
        state.release != null &&
        const <AppUpdateStatus>{
          AppUpdateStatus.available,
          AppUpdateStatus.downloading,
          AppUpdateStatus.needsInstallPermission,
          AppUpdateStatus.readyToInstall,
        }.contains(state.status);

    return KafuCard(
      key: const Key('settings-app-update-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.system_update_outlined,
                color: colors.accent,
                size: 20,
              ),
              const SizedBox(width: KafuSpacing.sm),
              Expanded(
                child: Text(
                  l10n.appUpdateSectionTitle,
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          if (versionText != null) ...<Widget>[
            const SizedBox(height: KafuSpacing.xs),
            Text(
              versionText,
              key: const Key('settings-app-version-text'),
              style: secondary,
            ),
          ],
          const SizedBox(height: KafuSpacing.xs),
          Text(
            statusText,
            key: const Key('settings-app-update-status'),
            style: textTheme.bodyMedium?.copyWith(color: statusColor),
          ),
          if (state.status == AppUpdateStatus.notConfigured) ...<Widget>[
            const SizedBox(height: KafuSpacing.xs),
            Text(l10n.appUpdateNotConfiguredHint, style: textTheme.bodySmall),
          ],
          if (controller.isUsable) ...<Widget>[
            const SizedBox(height: KafuSpacing.md),
            KafuButton(
              key: const Key('settings-app-update-button'),
              label: hasPendingUpdate
                  ? l10n.appUpdateShowAction
                  : l10n.appUpdateCheckAction,
              icon: hasPendingUpdate
                  ? Icons.system_update_rounded
                  : Icons.refresh_rounded,
              variant: KafuButtonVariant.secondary,
              isLoading: state.status == AppUpdateStatus.checking,
              expand: true,
              onPressed: () {
                if (!hasPendingUpdate) {
                  unawaited(controller.checkForUpdates());
                }
                unawaited(AppUpdateDialog.show(context));
              },
            ),
          ],
        ],
      ),
    );
  }
}
