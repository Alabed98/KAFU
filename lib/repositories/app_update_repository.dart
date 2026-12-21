import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/app_update_info.dart';
import 'package:kafu/services/app_update_service.dart';

/// Maps the GitHub Releases updater onto typed [AppFailure]s (`ADR-020`).
class AppUpdateRepository {
  const AppUpdateRepository(this._service);

  final AppUpdateService _service;

  Future<AppVersion> installedVersion() => _guard(
    _service.getInstalledVersion,
    AppUpdateFailureReason.versionUnavailable,
  );

  /// Compares the installed version against the latest release of [repo].
  Future<AppUpdateCheckResult> checkForUpdate(String repo) {
    return _guard(() async {
      if (repo.trim().isEmpty) {
        throw const AppUpdateServiceException(
          AppUpdateFailureReason.notConfigured,
        );
      }
      final installed = await _service.getInstalledVersion();
      final latest = await _service.fetchLatestRelease(repo);
      return AppUpdateCheckResult(installed: installed, latest: latest);
    }, AppUpdateFailureReason.invalidRelease);
  }

  Future<String> downloadUpdate(
    AppReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) => _guard(
    () => _service.downloadApk(release, onProgress: onProgress),
    AppUpdateFailureReason.downloadFailed,
  );

  Future<bool> canInstallPackages() =>
      _guard(_service.canInstallPackages, AppUpdateFailureReason.installFailed);

  Future<void> openInstallSettings() => _guard(
    _service.openInstallSettings,
    AppUpdateFailureReason.installFailed,
  );

  Future<void> installApk(String filePath) => _guard(
    () => _service.installApk(filePath),
    AppUpdateFailureReason.installFailed,
  );

  static Future<T> _guard<T>(
    Future<T> Function() action,
    AppUpdateFailureReason fallback,
  ) async {
    try {
      return await action();
    } on AppFailure {
      rethrow;
    } on AppUpdateServiceException catch (error) {
      throw AppUpdateFailure(error.reason, debugCode: error.reason.name);
    } on PlatformException catch (error) {
      throw AppUpdateFailure(
        error.code == 'install_permission_missing'
            ? AppUpdateFailureReason.installPermissionMissing
            : fallback,
        debugCode: error.code,
      );
    } on MissingPluginException {
      throw AppUpdateFailure(fallback, debugCode: 'missing_plugin');
    } on SocketException {
      throw const NetworkFailure(debugCode: 'update_socket');
    } on HttpException {
      throw const NetworkFailure(debugCode: 'update_http');
    } on TimeoutException {
      throw const NetworkFailure(debugCode: 'update_timeout');
    } on HandshakeException {
      throw const AppUpdateFailure(
        AppUpdateFailureReason.untrustedSource,
        debugCode: 'tls_handshake',
      );
    } on FileSystemException {
      throw const AppUpdateFailure(
        AppUpdateFailureReason.downloadFailed,
        debugCode: 'file_system',
      );
    } on Object {
      throw AppUpdateFailure(fallback, debugCode: 'unexpected');
    }
  }
}
