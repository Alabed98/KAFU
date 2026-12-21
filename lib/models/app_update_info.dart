import 'package:flutter/foundation.dart';
import 'package:kafu/core/errors/app_failure.dart';

/// Comparable semantic app version incl. Android build number (`versionCode`).
///
/// Accepts tags such as `v1.0.0+4`, `1.0.0+4`, `v1.1.0`, `1.0.0-build.4`.
/// A missing build number is treated as `0`.
@immutable
class AppVersion implements Comparable<AppVersion> {
  const AppVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.buildNumber = 0,
  });

  static final RegExp _pattern = RegExp(
    r'^[vV]?(\d{1,6})\.(\d{1,6})(?:\.(\d{1,6}))?(?:(?:\+|-build\.?)(\d{1,9}))?$',
  );

  final int major;
  final int minor;
  final int patch;
  final int buildNumber;

  /// Parses [input] or returns `null` for unsupported formats.
  static AppVersion? tryParse(String? input) {
    final match = _pattern.firstMatch(input?.trim() ?? '');
    if (match == null) {
      return null;
    }
    return AppVersion(
      major: int.parse(match.group(1)!),
      minor: int.parse(match.group(2)!),
      patch: int.parse(match.group(3) ?? '0'),
      buildNumber: int.parse(match.group(4) ?? '0'),
    );
  }

  /// Parses [input] and throws a [FormatException] for unsupported formats.
  static AppVersion parse(String input) {
    final version = tryParse(input);
    if (version == null) {
      throw FormatException('Unsupported version format', input);
    }
    return version;
  }

  bool isNewerThan(AppVersion other) => compareTo(other) > 0;

  @override
  int compareTo(AppVersion other) {
    for (final diff in <int>[
      major - other.major,
      minor - other.minor,
      patch - other.patch,
      buildNumber - other.buildNumber,
    ]) {
      if (diff != 0) {
        return diff.sign;
      }
    }
    return 0;
  }

  /// Human-readable label, e.g. `v1.0.0+3`.
  String get displayLabel => 'v$this';

  @override
  String toString() => '$major.$minor.$patch+$buildNumber';

  @override
  bool operator ==(Object other) =>
      other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch, buildNumber);
}

/// Latest published GitHub release carrying a signed Android APK asset.
@immutable
class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.tagName,
    required this.releaseName,
    required this.notes,
    required this.apkDownloadUrl,
    required this.apkFileName,
    required this.apkSizeBytes,
    this.expectedSha256,
  });

  final AppVersion version;
  final String tagName;
  final String releaseName;
  final String notes;
  final Uri apkDownloadUrl;
  final String apkFileName;
  final int apkSizeBytes;

  /// Lower-case hex SHA-256 from the asset digest or release notes, if any.
  final String? expectedSha256;

  @override
  bool operator ==(Object other) =>
      other is AppReleaseInfo &&
      other.version == version &&
      other.tagName == tagName &&
      other.releaseName == releaseName &&
      other.notes == notes &&
      other.apkDownloadUrl == apkDownloadUrl &&
      other.apkFileName == apkFileName &&
      other.apkSizeBytes == apkSizeBytes &&
      other.expectedSha256 == expectedSha256;

  @override
  int get hashCode => Object.hash(
    version,
    tagName,
    releaseName,
    notes,
    apkDownloadUrl,
    apkFileName,
    apkSizeBytes,
    expectedSha256,
  );
}

/// Result of comparing the installed app with the latest GitHub release.
@immutable
class AppUpdateCheckResult {
  const AppUpdateCheckResult({required this.installed, required this.latest});

  final AppVersion installed;
  final AppReleaseInfo latest;

  bool get isUpdateAvailable => latest.version.isNewerThan(installed);
}

/// Lifecycle of the in-app updater.
enum AppUpdateStatus {
  idle,
  unsupported,
  notConfigured,
  checking,
  upToDate,
  available,
  downloading,
  needsInstallPermission,
  readyToInstall,
  error,
}

/// Immutable UI state of the in-app updater.
@immutable
class AppUpdateState {
  const AppUpdateState({
    required this.status,
    this.currentVersion,
    this.release,
    this.progress = 0,
    this.downloadedFilePath,
    this.failure,
  });

  final AppUpdateStatus status;
  final AppVersion? currentVersion;
  final AppReleaseInfo? release;

  /// Download progress between `0` and `1`.
  final double progress;
  final String? downloadedFilePath;
  final AppFailure? failure;

  bool get isBusy =>
      status == AppUpdateStatus.checking ||
      status == AppUpdateStatus.downloading;

  AppUpdateState copyWith({
    AppUpdateStatus? status,
    AppVersion? currentVersion,
    AppReleaseInfo? release,
    double? progress,
    String? downloadedFilePath,
    AppFailure? failure,
    bool clearFailure = false,
    bool clearDownload = false,
  }) {
    return AppUpdateState(
      status: status ?? this.status,
      currentVersion: currentVersion ?? this.currentVersion,
      release: release ?? this.release,
      progress: (progress ?? this.progress).clamp(0.0, 1.0),
      downloadedFilePath: clearDownload
          ? null
          : downloadedFilePath ?? this.downloadedFilePath,
      failure: clearFailure ? null : failure ?? this.failure,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppUpdateState &&
      other.status == status &&
      other.currentVersion == currentVersion &&
      other.release == release &&
      other.progress == progress &&
      other.downloadedFilePath == downloadedFilePath &&
      other.failure == failure;

  @override
  int get hashCode => Object.hash(
    status,
    currentVersion,
    release,
    progress,
    downloadedFilePath,
    failure,
  );
}
