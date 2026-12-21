import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/app_update_info.dart';
import 'package:kafu/repositories/app_update_repository.dart';
import 'package:kafu/services/app_update_service.dart';

/// GitHub `owner/repo` slug from `--dart-define=GITHUB_UPDATE_REPO=...`.
///
/// Empty by default: the updater then stays honestly "not configured".
final appUpdateRepoConfigProvider = Provider<String>(
  (ref) => const String.fromEnvironment('GITHUB_UPDATE_REPO').trim(),
);

/// In-app APK updates are only supported on Android.
final appUpdateSupportedProvider = Provider<bool>(
  (ref) => !kIsWeb && Platform.isAndroid,
);

final appUpdatePlatformProvider = Provider<AppUpdatePlatform>(
  (ref) => const MethodChannelAppUpdatePlatform(),
);

final appUpdateHttpClientProvider = Provider<UpdateHttpClient>(
  (ref) => IoUpdateHttpClient(),
);

final appUpdateServiceProvider = Provider<AppUpdateService>(
  (ref) => AppUpdateService(
    httpClient: ref.watch(appUpdateHttpClientProvider),
    platform: ref.watch(appUpdatePlatformProvider),
  ),
);

final appUpdateRepositoryProvider = Provider<AppUpdateRepository>(
  (ref) => AppUpdateRepository(ref.watch(appUpdateServiceProvider)),
);

/// Installed app version (`null` on platforms without in-app updates).
final installedAppVersionProvider = FutureProvider<AppVersion?>((ref) async {
  if (!ref.watch(appUpdateSupportedProvider)) {
    return null;
  }
  return ref.watch(appUpdateRepositoryProvider).installedVersion();
});

/// Session-scoped controller of the GitHub Releases in-app updater.
class AppUpdateController extends Notifier<AppUpdateState> {
  bool _autoChecked = false;
  bool _dismissedForSession = false;

  AppUpdateRepository get _repository => ref.read(appUpdateRepositoryProvider);

  String get _repo => ref.read(appUpdateRepoConfigProvider);

  /// Whether the user chose "Später" during this app session.
  bool get isDismissedForSession => _dismissedForSession;

  /// Whether the updater can run at all on this device/build.
  bool get isUsable => ref.read(appUpdateSupportedProvider) && _repo.isNotEmpty;

  @override
  AppUpdateState build() {
    if (!ref.watch(appUpdateSupportedProvider)) {
      return const AppUpdateState(status: AppUpdateStatus.unsupported);
    }
    if (ref.watch(appUpdateRepoConfigProvider).isEmpty) {
      return const AppUpdateState(status: AppUpdateStatus.notConfigured);
    }
    return const AppUpdateState(status: AppUpdateStatus.idle);
  }

  /// Silent startup check, executed at most once per session.
  ///
  /// Returns `true` when an update should be offered in a dialog.
  Future<bool> autoCheckOnce() async {
    if (_autoChecked || !isUsable) {
      return false;
    }
    _autoChecked = true;
    await checkForUpdates();
    return state.status == AppUpdateStatus.available && !_dismissedForSession;
  }

  /// Manual or automatic check against the latest GitHub release.
  Future<void> checkForUpdates() async {
    if (!isUsable || state.isBusy) {
      return;
    }
    state = state.copyWith(
      status: AppUpdateStatus.checking,
      progress: 0,
      clearFailure: true,
    );
    try {
      final result = await _repository.checkForUpdate(_repo);
      state = AppUpdateState(
        status: result.isUpdateAvailable
            ? AppUpdateStatus.available
            : AppUpdateStatus.upToDate,
        currentVersion: result.installed,
        release: result.latest,
      );
    } on AppFailure catch (failure) {
      state = AppUpdateState(
        status: AppUpdateStatus.error,
        currentVersion: state.currentVersion,
        failure: failure,
      );
    }
  }

  /// "Später": hides the automatic prompt for the rest of this session.
  void dismissForSession() {
    _dismissedForSession = true;
  }

  /// Downloads the offered APK (if needed) and launches the installer.
  Future<void> startUpdate() async {
    final release = state.release;
    if (release == null || state.isBusy) {
      return;
    }
    final existing = state.downloadedFilePath;
    if (existing != null && await File(existing).exists()) {
      await install();
      return;
    }
    state = state.copyWith(
      status: AppUpdateStatus.downloading,
      progress: 0,
      clearFailure: true,
      clearDownload: true,
    );
    try {
      final path = await _repository.downloadUpdate(
        release,
        onProgress: (progress) {
          if (state.status == AppUpdateStatus.downloading) {
            state = state.copyWith(progress: progress);
          }
        },
      );
      state = state.copyWith(progress: 1, downloadedFilePath: path);
      await install();
    } on AppFailure catch (failure) {
      state = state.copyWith(
        status: AppUpdateStatus.error,
        failure: failure,
        clearDownload: true,
      );
    }
  }

  /// Launches the system installer, or asks for the install permission.
  Future<void> install() async {
    final path = state.downloadedFilePath;
    if (path == null) {
      return;
    }
    try {
      if (!await _repository.canInstallPackages()) {
        state = state.copyWith(
          status: AppUpdateStatus.needsInstallPermission,
          clearFailure: true,
        );
        return;
      }
      await _repository.installApk(path);
      state = state.copyWith(
        status: AppUpdateStatus.readyToInstall,
        clearFailure: true,
      );
    } on AppFailure catch (failure) {
      final missingPermission =
          failure is AppUpdateFailure &&
          failure.reason == AppUpdateFailureReason.installPermissionMissing;
      state = state.copyWith(
        status: missingPermission
            ? AppUpdateStatus.needsInstallPermission
            : AppUpdateStatus.error,
        failure: missingPermission ? null : failure,
        clearFailure: missingPermission,
      );
    }
  }

  /// Opens the Android "install unknown apps" screen for KAFU.
  Future<void> openInstallSettings() async {
    try {
      await _repository.openInstallSettings();
    } on AppFailure catch (failure) {
      state = state.copyWith(status: AppUpdateStatus.error, failure: failure);
    }
  }

  /// Retries the last failed step (download/install or check).
  Future<void> retry() async {
    if (state.release != null &&
        state.release!.version.isNewerThan(
          state.currentVersion ??
              const AppVersion(major: 0, minor: 0, patch: 0),
        )) {
      await startUpdate();
      return;
    }
    await checkForUpdates();
  }
}

final appUpdateControllerProvider =
    NotifierProvider<AppUpdateController, AppUpdateState>(
      AppUpdateController.new,
    );
