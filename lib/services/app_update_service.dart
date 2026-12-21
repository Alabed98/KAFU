import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/app_update_info.dart';
import 'package:kafu/services/app_update_platform.dart';

export 'package:kafu/services/app_update_platform.dart';

/// Discovers, downloads and hands over signed APKs from GitHub Releases.
///
/// Only HTTPS URLs on [trustedHosts] are contacted, every redirect hop is
/// re-validated, and no token or secret is ever sent (`ADR-021`).
class AppUpdateService {
  AppUpdateService({
    required UpdateHttpClient httpClient,
    required AppUpdatePlatform platform,
  }) : _http = httpClient,
       _platform = platform;

  final UpdateHttpClient _http;
  final AppUpdatePlatform _platform;

  static const Set<String> trustedHosts = <String>{
    'api.github.com',
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  static const int maxRedirects = 5;
  static const int maxApiResponseBytes = 2 * 1024 * 1024;
  static const int maxApkBytes = 300 * 1024 * 1024;
  static const String preferredApkName = 'app-release.apk';
  static const Duration idleTimeout = Duration(seconds: 30);

  static final RegExp _repoPattern = RegExp(
    r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})/[A-Za-z0-9._-]{1,100}$',
  );
  static final RegExp _bodyShaPattern = RegExp(
    r'SHA-?256\s*:\s*`?([a-fA-F0-9]{64})\b',
    caseSensitive: false,
  );
  static final RegExp _digestPattern = RegExp(r'^sha256:([a-fA-F0-9]{64})$');

  static const Map<String, String> _apiHeaders = <String, String>{
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'KAFU-App',
  };

  /// `true` for HTTPS URLs on a trusted GitHub host without credentials.
  static bool isTrustedUrl(Uri uri) {
    return uri.scheme == 'https' &&
        uri.userInfo.isEmpty &&
        (!uri.hasPort || uri.port == 443) &&
        trustedHosts.contains(uri.host.toLowerCase());
  }

  /// `true` for a syntactically valid `owner/repo` slug.
  static bool isValidRepo(String repo) => _repoPattern.hasMatch(repo.trim());

  Future<AppVersion> getInstalledVersion() => _platform.getInstalledVersion();

  Future<bool> canInstallPackages() => _platform.canInstallPackages();

  Future<void> openInstallSettings() => _platform.openInstallSettings();

  Future<void> installApk(String filePath) => _platform.installApk(filePath);

  /// Fetches `GET /repos/{repo}/releases/latest` and parses its APK asset.
  Future<AppReleaseInfo> fetchLatestRelease(String repo) async {
    if (!isValidRepo(repo)) {
      throw const AppUpdateServiceException(
        AppUpdateFailureReason.notConfigured,
      );
    }
    final uri = Uri.https('api.github.com', '/repos/${repo.trim()}/releases/latest');
    final response = await _getFollowingRedirects(uri, _apiHeaders);
    if (response.statusCode != HttpStatus.ok) {
      await _drain(response);
      throw switch (response.statusCode) {
        HttpStatus.notFound => const AppUpdateServiceException(
          AppUpdateFailureReason.noRelease,
        ),
        HttpStatus.forbidden || HttpStatus.tooManyRequests =>
          const AppUpdateServiceException(AppUpdateFailureReason.rateLimited),
        _ => HttpException('GitHub API status ${response.statusCode}'),
      };
    }
    final bytes = <int>[];
    await for (final chunk in response.body.timeout(idleTimeout)) {
      bytes.addAll(chunk);
      if (bytes.length > maxApiResponseBytes) {
        throw const AppUpdateServiceException(
          AppUpdateFailureReason.invalidRelease,
        );
      }
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const AppUpdateServiceException(
        AppUpdateFailureReason.invalidRelease,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const AppUpdateServiceException(
        AppUpdateFailureReason.invalidRelease,
      );
    }
    return parseRelease(decoded);
  }

  /// Parses a GitHub release JSON object into [AppReleaseInfo].
  static AppReleaseInfo parseRelease(Map<String, dynamic> json) {
    const invalid = AppUpdateServiceException(
      AppUpdateFailureReason.invalidRelease,
    );
    if (json['draft'] == true || json['prerelease'] == true) {
      throw const AppUpdateServiceException(AppUpdateFailureReason.noRelease);
    }
    final tagName = json['tag_name'];
    final version = tagName is String ? AppVersion.tryParse(tagName) : null;
    if (tagName is! String || version == null) {
      throw invalid;
    }
    final rawAssets = json['assets'];
    final apkAssets = (rawAssets is List ? rawAssets : const <Object?>[])
        .whereType<Map<String, dynamic>>()
        .where((asset) {
          final name = asset['name'];
          return name is String && name.toLowerCase().endsWith('.apk');
        })
        .toList();
    if (apkAssets.isEmpty) {
      throw const AppUpdateServiceException(AppUpdateFailureReason.noApkAsset);
    }
    final asset = apkAssets.firstWhere(
      (asset) => asset['name'] == preferredApkName,
      orElse: () => apkAssets.first,
    );
    final rawUrl = asset['browser_download_url'];
    final url = rawUrl is String ? Uri.tryParse(rawUrl) : null;
    if (url == null || !isTrustedUrl(url)) {
      throw const AppUpdateServiceException(
        AppUpdateFailureReason.untrustedSource,
      );
    }
    final size = asset['size'];
    final body = json['body'] is String ? json['body'] as String : '';
    final releaseName = json['name'] is String ? json['name'] as String : '';
    final digest = asset['digest'];
    final digestHash = digest is String
        ? _digestPattern.firstMatch(digest.trim())?.group(1)
        : null;
    final sha = digestHash ?? _bodyShaPattern.firstMatch(body)?.group(1);
    return AppReleaseInfo(
      version: version,
      tagName: tagName,
      releaseName: releaseName.trim().isEmpty ? tagName : releaseName.trim(),
      notes: body.trim(),
      apkDownloadUrl: url,
      apkFileName: asset['name'] as String,
      apkSizeBytes: size is int && size > 0 ? size : 0,
      expectedSha256: sha?.toLowerCase(),
    );
  }

  /// Streams the APK into `cacheDir/updates`, verifying size and SHA-256.
  ///
  /// Old and partial files are removed before and on failure.
  Future<String> downloadApk(
    AppReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = Directory(await _platform.getUpdateCacheDir());
    await dir.create(recursive: true);
    await _cleanDirectory(dir);
    final v = release.version;
    final fileName =
        'kafu-${v.major}.${v.minor}.${v.patch}-${v.buildNumber}.apk';
    final target = File('${dir.path}${Platform.pathSeparator}$fileName');
    final part = File('${target.path}.part');
    IOSink? sink;
    try {
      final response = await _getFollowingRedirects(
        release.apkDownloadUrl,
        const <String, String>{
          'Accept': 'application/octet-stream',
          'User-Agent': 'KAFU-App',
        },
      );
      if (response.statusCode != HttpStatus.ok) {
        await _drain(response);
        throw const AppUpdateServiceException(
          AppUpdateFailureReason.downloadFailed,
        );
      }
      final expected = release.apkSizeBytes > 0
          ? release.apkSizeBytes
          : response.contentLength ?? 0;
      if (expected > maxApkBytes) {
        await _drain(response);
        throw const AppUpdateServiceException(
          AppUpdateFailureReason.downloadFailed,
        );
      }
      sink = part.openWrite();
      var received = 0;
      var reported = 0.0;
      onProgress?.call(0);
      await for (final chunk in response.body.timeout(idleTimeout)) {
        received += chunk.length;
        if (received > maxApkBytes) {
          throw const AppUpdateServiceException(
            AppUpdateFailureReason.downloadFailed,
          );
        }
        sink.add(chunk);
        if (expected > 0) {
          final progress = (received / expected).clamp(0.0, 1.0);
          if (progress - reported >= 0.01 || progress == 1.0) {
            reported = progress;
            onProgress?.call(progress);
          }
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (received == 0 ||
          (release.apkSizeBytes > 0 && received != release.apkSizeBytes)) {
        throw const AppUpdateServiceException(
          AppUpdateFailureReason.downloadFailed,
        );
      }
      await part.rename(target.path);
      final sha = release.expectedSha256;
      if (sha != null) {
        final actual = await _platform.computeSha256(target.path);
        if (actual.trim().toLowerCase() != sha) {
          throw const AppUpdateServiceException(
            AppUpdateFailureReason.checksumMismatch,
          );
        }
      }
      onProgress?.call(1);
      return target.path;
    } catch (_) {
      try {
        await sink?.close();
      } on Object {
        // The sink may already be broken; cleanup continues below.
      }
      await _deleteIfExists(part);
      await _deleteIfExists(target);
      rethrow;
    }
  }

  Future<UpdateHttpResponse> _getFollowingRedirects(
    Uri uri,
    Map<String, String> headers,
  ) async {
    var current = uri;
    for (var hop = 0; hop <= maxRedirects; hop++) {
      if (!isTrustedUrl(current)) {
        throw const AppUpdateServiceException(
          AppUpdateFailureReason.untrustedSource,
        );
      }
      final response = await _http.get(current, headers: headers);
      if (!_isRedirect(response.statusCode)) {
        return response;
      }
      await _drain(response);
      final location = response.location;
      if (location == null || location.isEmpty) {
        throw const AppUpdateServiceException(
          AppUpdateFailureReason.downloadFailed,
        );
      }
      current = current.resolve(location);
    }
    throw const AppUpdateServiceException(AppUpdateFailureReason.downloadFailed);
  }

  static bool _isRedirect(int status) =>
      status == 301 ||
      status == 302 ||
      status == 303 ||
      status == 307 ||
      status == 308;

  static Future<void> _drain(UpdateHttpResponse response) async {
    try {
      await response.body.drain<void>();
    } on Object {
      // Draining is best effort only.
    }
  }

  static Future<void> _cleanDirectory(Directory dir) async {
    await for (final entity in dir.list(followLinks: false)) {
      final name = entity.path.toLowerCase();
      if (entity is File && (name.endsWith('.apk') || name.endsWith('.part'))) {
        await _deleteIfExists(entity);
      }
    }
  }

  static Future<void> _deleteIfExists(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // Cache cleanup is best effort; Android may also purge cacheDir.
    }
  }
}
