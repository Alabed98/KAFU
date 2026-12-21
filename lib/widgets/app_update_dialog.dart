import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/models/app_update_info.dart';
import 'package:kafu/providers/app_update_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:material_ui/material_ui.dart';

/// Dark-Mode modal guiding through a GitHub Releases in-app update:
/// version comparison, release notes, download progress, install permission
/// guidance and retry (`ADR-020`).
class AppUpdateDialog extends ConsumerWidget {
  const AppUpdateDialog({super.key});

  /// Opens the dialog on [context]'s navigator.
  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AppUpdateDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(appUpdateControllerProvider);
    final controller = ref.read(appUpdateControllerProvider.notifier);

    void close({bool dismiss = false}) {
      if (dismiss) {
        controller.dismissForSession();
      }
      Navigator.of(context).pop();
    }

    final String title = switch (state.status) {
      AppUpdateStatus.needsInstallPermission => l10n.appUpdatePermissionTitle,
      AppUpdateStatus.notConfigured => l10n.appUpdateNotConfigured,
      AppUpdateStatus.upToDate ||
      AppUpdateStatus.checking ||
      AppUpdateStatus.idle ||
      AppUpdateStatus.unsupported => l10n.appUpdateSectionTitle,
      _ => l10n.appUpdateDialogTitle,
    };

    final List<Widget> actions = switch (state.status) {
      AppUpdateStatus.available => <Widget>[
        TextButton(
          key: const Key('app-update-later-button'),
          onPressed: () => close(dismiss: true),
          child: Text(l10n.appUpdateLaterAction),
        ),
        KafuButton(
          key: const Key('app-update-now-button'),
          label: l10n.appUpdateNowAction,
          icon: Icons.system_update_rounded,
          onPressed: controller.startUpdate,
        ),
      ],
      AppUpdateStatus.downloading || AppUpdateStatus.checking => <Widget>[
        TextButton(
          key: const Key('app-update-close-button'),
          onPressed: close,
          child: Text(l10n.appUpdateCloseAction),
        ),
      ],
      AppUpdateStatus.needsInstallPermission => <Widget>[
        TextButton(
          key: const Key('app-update-open-settings-button'),
          onPressed: controller.openInstallSettings,
          child: Text(l10n.appUpdateOpenSettingsAction),
        ),
        KafuButton(
          key: const Key('app-update-install-button'),
          label: l10n.appUpdateInstallAction,
          onPressed: controller.install,
        ),
      ],
      AppUpdateStatus.error => <Widget>[
        TextButton(
          key: const Key('app-update-later-button'),
          onPressed: () => close(dismiss: true),
          child: Text(l10n.appUpdateLaterAction),
        ),
        KafuButton(
          key: const Key('app-update-retry-button'),
          label: l10n.appUpdateRetryAction,
          icon: Icons.refresh_rounded,
          onPressed: controller.retry,
        ),
      ],
      AppUpdateStatus.readyToInstall => <Widget>[
        TextButton(
          key: const Key('app-update-reinstall-button'),
          onPressed: controller.install,
          child: Text(l10n.appUpdateInstallAction),
        ),
        TextButton(
          key: const Key('app-update-close-button'),
          onPressed: close,
          child: Text(l10n.appUpdateCloseAction),
        ),
      ],
      _ => <Widget>[
        TextButton(
          key: const Key('app-update-close-button'),
          onPressed: close,
          child: Text(l10n.appUpdateCloseAction),
        ),
      ],
    };

    return AlertDialog(
      key: const Key('app-update-dialog'),
      title: Text(title),
      scrollable: true,
      content: _AppUpdateDialogBody(state: state),
      actions: actions,
    );
  }
}

class _AppUpdateDialogBody extends StatelessWidget {
  const _AppUpdateDialogBody({required this.state});

  final AppUpdateState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final release = state.release;
    final secondary = textTheme.bodyMedium?.copyWith(
      color: colors.textSecondary,
    );

    final List<Widget> details = switch (state.status) {
      AppUpdateStatus.checking => <Widget>[
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: KafuSpacing.sm),
        Text(l10n.appUpdateChecking, style: secondary),
      ],
      AppUpdateStatus.upToDate => <Widget>[
        Text(l10n.appUpdateUpToDate, style: textTheme.bodyMedium),
      ],
      AppUpdateStatus.notConfigured => <Widget>[
        Text(l10n.appUpdateNotConfiguredHint, style: secondary),
      ],
      AppUpdateStatus.unsupported => <Widget>[
        Text(l10n.appUpdateUnsupported, style: secondary),
      ],
      AppUpdateStatus.downloading => <Widget>[
        LinearProgressIndicator(
          key: const Key('app-update-progress'),
          value: state.progress,
          color: colors.accent,
          backgroundColor: colors.backgroundSecondary,
        ),
        const SizedBox(height: KafuSpacing.sm),
        Text(
          l10n.appUpdateDownloading((state.progress * 100).round()),
          style: secondary,
        ),
      ],
      AppUpdateStatus.needsInstallPermission => <Widget>[
        Text(
          l10n.appUpdatePermissionBody,
          key: const Key('app-update-permission-text'),
          style: textTheme.bodyMedium?.copyWith(color: colors.warning),
        ),
      ],
      AppUpdateStatus.readyToInstall => <Widget>[
        Text(
          l10n.appUpdateInstallStarted,
          style: textTheme.bodyMedium?.copyWith(color: colors.success),
        ),
      ],
      AppUpdateStatus.error => <Widget>[
        Text(
          state.failure?.localizedMessage(l10n) ?? l10n.commonErrorGeneric,
          key: const Key('app-update-error-text'),
          style: textTheme.bodyMedium?.copyWith(color: colors.error),
        ),
      ],
      _ => const <Widget>[],
    };

    final showNotes =
        release != null &&
        (state.status == AppUpdateStatus.available ||
            state.status == AppUpdateStatus.downloading);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (state.currentVersion != null)
          Text(
            l10n.appUpdateCurrentVersion(state.currentVersion!.displayLabel),
            style: secondary,
          ),
        if (release != null &&
            state.status != AppUpdateStatus.upToDate) ...<Widget>[
          const SizedBox(height: KafuSpacing.xs),
          Text(
            l10n.appUpdateNewVersion(release.version.displayLabel),
            key: const Key('app-update-new-version'),
            style: textTheme.titleMedium?.copyWith(color: colors.accent),
          ),
          if (release.apkSizeBytes > 0)
            Text(
              l10n.appUpdateDownloadSize(
                (release.apkSizeBytes / (1024 * 1024)).toStringAsFixed(1),
              ),
              style: textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
              ),
            ),
        ],
        if (showNotes) ...<Widget>[
          const SizedBox(height: KafuSpacing.md),
          Text(l10n.appUpdateReleaseNotesTitle, style: textTheme.titleSmall),
          const SizedBox(height: KafuSpacing.xs),
          Text(
            release.notes.isEmpty ? l10n.appUpdateNoReleaseNotes : release.notes,
            key: const Key('app-update-notes'),
            style: textTheme.bodySmall,
          ),
        ],
        if (details.isNotEmpty) ...<Widget>[
          const SizedBox(height: KafuSpacing.md),
          ...details,
        ],
      ],
    );
  }
}
