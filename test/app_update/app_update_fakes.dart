import 'dart:async';
import 'dart:convert';

import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/app_update_info.dart';
import 'package:kafu/repositories/app_update_repository.dart';
import 'package:kafu/services/app_update_service.dart';

const AppVersion installedV3 = AppVersion(
  major: 1,
  minor: 0,
  patch: 0,
  buildNumber: 3,
);

const String apkUrl =
    'https://github.com/kafu/kafu/releases/download/v1.0.0+4/app-release.apk';

Map<String, dynamic> releaseJson({
  String tag = 'v1.0.0+4',
  String body = 'Neue Features',
  List<Map<String, dynamic>>? assets,
}) {
  return <String, dynamic>{
    'tag_name': tag,
    'name': 'KAFU $tag',
    'body': body,
    'draft': false,
    'prerelease': false,
    'assets':
        assets ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'app-release.apk',
            'size': 6,
            'browser_download_url': apkUrl,
          },
        ],
  };
}

AppReleaseInfo sampleRelease({
  int sizeBytes = 6,
  String? sha,
  String url = apkUrl,
  String notes = 'Neue Features',
}) {
  return AppReleaseInfo(
    version: const AppVersion(major: 1, minor: 0, patch: 0, buildNumber: 4),
    tagName: 'v1.0.0+4',
    releaseName: 'KAFU v1.0.0+4',
    notes: notes,
    apkDownloadUrl: Uri.parse(url),
    apkFileName: 'app-release.apk',
    apkSizeBytes: sizeBytes,
    expectedSha256: sha,
  );
}

UpdateHttpResponse jsonResponse(Object json, {int status = 200}) {
  return UpdateHttpResponse(
    statusCode: status,
    body: Stream<List<int>>.value(utf8.encode(jsonEncode(json))),
  );
}

UpdateHttpResponse bytesResponse(List<List<int>> chunks, {int status = 200}) {
  final total = chunks.fold<int>(0, (sum, chunk) => sum + chunk.length);
  return UpdateHttpResponse(
    statusCode: status,
    body: Stream<List<int>>.fromIterable(chunks),
    contentLength: total,
  );
}

UpdateHttpResponse redirectResponse(String location, {int status = 302}) {
  return UpdateHttpResponse(
    statusCode: status,
    body: const Stream<List<int>>.empty(),
    location: location,
  );
}

/// Routes GET requests to canned responses and records every request.
class FakeUpdateHttpClient implements UpdateHttpClient {
  FakeUpdateHttpClient([Map<String, UpdateHttpResponse Function()>? routes])
    : routes = routes ?? <String, UpdateHttpResponse Function()>{};

  final Map<String, UpdateHttpResponse Function()> routes;
  final List<Uri> requests = <Uri>[];
  final List<Map<String, String>> headers = <Map<String, String>>[];

  @override
  Future<UpdateHttpResponse> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    requests.add(uri);
    this.headers.add(headers);
    final route = routes[uri.toString()];
    if (route == null) {
      return const UpdateHttpResponse(
        statusCode: 404,
        body: Stream<List<int>>.empty(),
      );
    }
    return route();
  }
}

/// In-memory Android platform fake.
class FakeUpdatePlatform implements AppUpdatePlatform {
  FakeUpdatePlatform({
    this.cacheDir = '',
    this.version = installedV3,
    this.canInstall = true,
    this.sha,
  });

  String cacheDir;
  AppVersion version;
  bool canInstall;
  String? sha;
  final List<String> installedPaths = <String>[];
  int openSettingsCalls = 0;

  @override
  Future<AppVersion> getInstalledVersion() async => version;

  @override
  Future<String> getUpdateCacheDir() async => cacheDir;

  @override
  Future<bool> canInstallPackages() async => canInstall;

  @override
  Future<void> openInstallSettings() async => openSettingsCalls++;

  @override
  Future<void> installApk(String filePath) async =>
      installedPaths.add(filePath);

  @override
  Future<String> computeSha256(String filePath) async => sha ?? '';
}

/// Controllable repository fake for controller and widget tests.
class FakeAppUpdateRepository implements AppUpdateRepository {
  FakeAppUpdateRepository({
    this.installed = installedV3,
    AppReleaseInfo? latest,
    this.checkFailure,
    this.canInstall = true,
  }) : latest = latest ?? sampleRelease();

  AppVersion installed;
  AppReleaseInfo latest;
  AppFailure? checkFailure;
  AppFailure? downloadFailure;
  bool canInstall;
  Completer<String>? downloadCompleter;
  void Function(double progress)? lastProgressCallback;
  int checkCalls = 0;
  int downloadCalls = 0;
  int openSettingsCalls = 0;
  final List<String> installedPaths = <String>[];

  @override
  Future<AppVersion> installedVersion() async => installed;

  @override
  Future<AppUpdateCheckResult> checkForUpdate(String repo) async {
    checkCalls++;
    final failure = checkFailure;
    if (failure != null) {
      throw failure;
    }
    return AppUpdateCheckResult(installed: installed, latest: latest);
  }

  @override
  Future<String> downloadUpdate(
    AppReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) async {
    downloadCalls++;
    lastProgressCallback = onProgress;
    final failure = downloadFailure;
    if (failure != null) {
      throw failure;
    }
    final completer = downloadCompleter;
    if (completer != null) {
      return completer.future;
    }
    onProgress?.call(1);
    return '/cache/updates/kafu-1.0.0-4.apk';
  }

  @override
  Future<bool> canInstallPackages() async => canInstall;

  @override
  Future<void> openInstallSettings() async => openSettingsCalls++;

  @override
  Future<void> installApk(String filePath) async =>
      installedPaths.add(filePath);
}
