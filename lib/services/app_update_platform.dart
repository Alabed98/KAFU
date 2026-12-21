import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/app_update_info.dart';

/// Typed, non-sensitive exception raised by the in-app update service layer.
class AppUpdateServiceException implements Exception {
  const AppUpdateServiceException(this.reason);

  final AppUpdateFailureReason reason;

  @override
  String toString() => 'AppUpdateServiceException(${reason.name})';
}

/// Native Android capabilities needed by the in-app updater.
///
/// Injectable so the update logic is fully unit-testable without Android.
abstract interface class AppUpdatePlatform {
  Future<AppVersion> getInstalledVersion();

  /// Absolute path of `cacheDir/updates` (shared via `FileProvider`).
  Future<String> getUpdateCacheDir();

  Future<bool> canInstallPackages();

  Future<void> openInstallSettings();

  Future<void> installApk(String filePath);

  /// Lower-case hex SHA-256 of an APK inside the update cache directory.
  Future<String> computeSha256(String filePath);
}

/// [AppUpdatePlatform] backed by the `com.kafu.kafu/app_update` channel
/// implemented in `MainActivity.kt`.
class MethodChannelAppUpdatePlatform implements AppUpdatePlatform {
  const MethodChannelAppUpdatePlatform();

  static const MethodChannel channel = MethodChannel(
    'com.kafu.kafu/app_update',
  );

  @override
  Future<AppVersion> getInstalledVersion() async {
    final map = await channel.invokeMapMethod<String, Object?>('getAppVersion');
    final name = map?['versionName'];
    final code = map?['versionCode'];
    final version = name is String && code is int
        ? AppVersion.tryParse('${name.split('+').first}+$code')
        : null;
    if (version == null) {
      throw const AppUpdateServiceException(
        AppUpdateFailureReason.versionUnavailable,
      );
    }
    return version;
  }

  @override
  Future<String> getUpdateCacheDir() async {
    final path = await channel.invokeMethod<String>('getUpdateCacheDir');
    if (path == null || path.isEmpty) {
      throw const AppUpdateServiceException(
        AppUpdateFailureReason.downloadFailed,
      );
    }
    return path;
  }

  @override
  Future<bool> canInstallPackages() async =>
      await channel.invokeMethod<bool>('canInstallPackages') ?? false;

  @override
  Future<void> openInstallSettings() =>
      channel.invokeMethod<void>('openInstallSettings');

  @override
  Future<void> installApk(String filePath) => channel.invokeMethod<void>(
    'installApk',
    <String, Object?>{'filePath': filePath},
  );

  @override
  Future<String> computeSha256(String filePath) async {
    final hash = await channel.invokeMethod<String>(
      'computeSha256',
      <String, Object?>{'filePath': filePath},
    );
    if (hash == null) {
      throw const AppUpdateServiceException(
        AppUpdateFailureReason.checksumMismatch,
      );
    }
    return hash;
  }
}

/// Minimal HTTP response used by the updater (redirects are NOT followed
/// automatically so every hop can be validated against trusted hosts).
class UpdateHttpResponse {
  const UpdateHttpResponse({
    required this.statusCode,
    required this.body,
    this.location,
    this.contentLength,
  });

  final int statusCode;
  final Stream<List<int>> body;

  /// Raw `Location` header of redirect responses.
  final String? location;

  /// `Content-Length`, or `null` when unknown.
  final int? contentLength;
}

/// Injectable HTTP GET abstraction for the updater.
abstract interface class UpdateHttpClient {
  Future<UpdateHttpResponse> get(Uri uri, {Map<String, String> headers});
}

/// `dart:io` implementation of [UpdateHttpClient] (no extra dependency).
class IoUpdateHttpClient implements UpdateHttpClient {
  IoUpdateHttpClient({HttpClient? client})
    : _client = (client ?? HttpClient())
        ..connectionTimeout = const Duration(seconds: 15);

  final HttpClient _client;

  static const Duration _responseTimeout = Duration(seconds: 30);

  @override
  Future<UpdateHttpResponse> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    final request = await _client.getUrl(uri).timeout(_responseTimeout);
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    final response = await request.close().timeout(_responseTimeout);
    return UpdateHttpResponse(
      statusCode: response.statusCode,
      body: response,
      location: response.headers.value(HttpHeaders.locationHeader),
      contentLength: response.contentLength >= 0
          ? response.contentLength
          : null,
    );
  }
}
