import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/app_update_info.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/app_update_providers.dart';
import 'package:kafu/repositories/app_update_repository.dart';
import 'package:kafu/services/app_update_service.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:kafu/widgets/app_update_listener.dart';
import 'package:kafu/widgets/app_update_settings_card.dart';
import 'package:material_ui/material_ui.dart';

import 'app_update_fakes.dart';

Widget _wrapUpdateApp({
  required Widget home,
  required FakeAppUpdateRepository repository,
  String repoConfig = 'kafu/kafu',
  bool supported = true,
  AppSessionState session = const AppSessionState.unauthenticated(),
  bool wrapListener = false,
}) {
  return ProviderScope(
    overrides: [
      appUpdateSupportedProvider.overrideWithValue(supported),
      appUpdateRepoConfigProvider.overrideWithValue(repoConfig),
      appUpdateRepositoryProvider.overrideWithValue(repository),
      appSessionProvider.overrideWithValue(session),
    ],
    child: MaterialApp(
      theme: KafuTheme.dark(),
      darkTheme: KafuTheme.dark(),
      themeMode: ThemeMode.dark,
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: wrapListener
          ? AppUpdateListener(child: Scaffold(body: home))
          : Scaffold(body: home),
    ),
  );
}

void main() {
  group('AppVersion', () {
    test('parses supported tag formats and compares build & semver', () {
      final v100b3 = AppVersion.parse('1.0.0+3');
      final v100b3Tag = AppVersion.parse('v1.0.0+3');
      final v100b4 = AppVersion.parse('v1.0.0+4');
      final v100Build4 = AppVersion.parse('1.0.0-build.4');
      final v110 = AppVersion.parse('v1.1.0');

      expect(v100b3Tag, v100b3);
      expect(v100b3.compareTo(v100b3Tag), 0);
      expect(v100b4, v100Build4);
      expect(v100b4.isNewerThan(v100b3), isTrue);
      expect(v100b3.isNewerThan(v100b4), isFalse);
      expect(v110.isNewerThan(v100b3), isTrue);
      expect(v110.isNewerThan(v100b4), isTrue);
      expect(v100b3.displayLabel, 'v1.0.0+3');
      expect(AppVersion.tryParse('not-a-version'), isNull);
      expect(AppVersion.tryParse('v1.0.0-beta.1'), isNull);
      expect(() => AppVersion.parse('bad'), throwsFormatException);
    });
  });

  group('AppUpdateService', () {
    test('parses GitHub release JSON, prefers app-release.apk & SHA-256', () {
      const sha =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final info = AppUpdateService.parseRelease(
        releaseJson(
          tag: 'v1.2.0+7',
          body: 'Bugfixes\nSHA-256: $sha',
          assets: <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'kafu-arm64.apk',
              'size': 100,
              'browser_download_url': 'https://github.com/kafu/kafu/releases/download/v1.2.0+7/kafu-arm64.apk',
            },
            <String, dynamic>{
              'name': 'app-release.apk',
              'size': 2048,
              'browser_download_url': 'https://github.com/kafu/kafu/releases/download/v1.2.0+7/app-release.apk',
            },
          ],
        ),
      );

      expect(
        info.version,
        const AppVersion(major: 1, minor: 2, patch: 0, buildNumber: 7),
      );
      expect(info.apkFileName, 'app-release.apk');
      expect(info.apkSizeBytes, 2048);
      expect(info.expectedSha256, sha);
    });

    test(
      'rejects untrusted hosts, HTTP URLs and untrusted redirects',
      () async {
        expect(
          AppUpdateService.isTrustedUrl(Uri.parse('http://github.com/a.apk')),
          isFalse,
        );
        expect(
          AppUpdateService.isTrustedUrl(
            Uri.parse('https://evil.example/a.apk'),
          ),
          isFalse,
        );
        expect(
          AppUpdateService.isTrustedUrl(
            Uri.parse('https://user@github.com/a.apk'),
          ),
          isFalse,
        );
        expect(
          AppUpdateService.isTrustedUrl(
            Uri.parse('https://objects.githubusercontent.com/file.apk'),
          ),
          isTrue,
        );

        expect(
          () => AppUpdateService.parseRelease(
            releaseJson(
              assets: <Map<String, dynamic>>[
                <String, dynamic>{
                  'name': 'app-release.apk',
                  'size': 10,
                  'browser_download_url':
                      'https://evil.example/app-release.apk',
                },
              ],
            ),
          ),
          throwsA(
            isA<AppUpdateServiceException>().having(
              (e) => e.reason,
              'reason',
              AppUpdateFailureReason.untrustedSource,
            ),
          ),
        );

        final tempDir = await Directory.systemTemp.createTemp(
          'kafu_upd_redir_',
        );
        addTearDown(() => tempDir.delete(recursive: true));
        final http = FakeUpdateHttpClient(
          <String, UpdateHttpResponse Function()>{
            apkUrl: () => redirectResponse('https://evil.example/malware.apk'),
          },
        );
        final service = AppUpdateService(
          httpClient: http,
          platform: FakeUpdatePlatform(cacheDir: tempDir.path),
        );

        await expectLater(
          service.downloadApk(sampleRelease()),
          throwsA(
            isA<AppUpdateServiceException>().having(
              (e) => e.reason,
              'reason',
              AppUpdateFailureReason.untrustedSource,
            ),
          ),
        );
        expect(await tempDir.list().toList(), isEmpty);
      },
    );

    test('streams APK via trusted redirect, reports progress, checks SHA-256 & cleans on mismatch', () async {
      final tempDir = await Directory.systemTemp.createTemp('kafu_upd_dl_');
      addTearDown(() => tempDir.delete(recursive: true));
      final stale = File('${tempDir.path}${Platform.pathSeparator}old.apk');
      await stale.writeAsBytes(const <int>[1, 2, 3]);

      const cdnUrl =
          'https://objects.githubusercontent.com/kafu/app-release.apk';
      const sha =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      final http = FakeUpdateHttpClient(<String, UpdateHttpResponse Function()>{
        apkUrl: () => redirectResponse(cdnUrl),
        cdnUrl: () => bytesResponse(<List<int>>[
          const <int>[1, 2, 3],
          const <int>[4, 5, 6],
        ]),
      });
      final platform = FakeUpdatePlatform(cacheDir: tempDir.path, sha: sha);
      final service = AppUpdateService(httpClient: http, platform: platform);

      final progressEvents = <double>[];
      final path = await service.downloadApk(
        sampleRelease(sizeBytes: 6, sha: sha),
        onProgress: progressEvents.add,
      );

      expect(await stale.exists(), isFalse);
      expect(await File(path).readAsBytes(), const <int>[1, 2, 3, 4, 5, 6]);
      expect(progressEvents.first, 0);
      expect(progressEvents.last, 1);

      // Checksum mismatch deletes the downloaded file.
      platform.sha =
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      await expectLater(
        service.downloadApk(sampleRelease(sizeBytes: 6, sha: sha)),
        throwsA(
          isA<AppUpdateServiceException>().having(
            (e) => e.reason,
            'reason',
            AppUpdateFailureReason.checksumMismatch,
          ),
        ),
      );
      expect(await tempDir.list().toList(), isEmpty);
    });

    test(
      'repository maps network and permission errors to AppFailure',
      () async {
        final failingHttp = FakeUpdateHttpClient(
          <String, UpdateHttpResponse Function()>{
            'https://api.github.com/repos/kafu/kafu/releases/latest': () =>
                throw const SocketException('offline'),
          },
        );
        final repo = AppUpdateRepository(
          AppUpdateService(
            httpClient: failingHttp,
            platform: FakeUpdatePlatform(),
          ),
        );
        await expectLater(
          repo.checkForUpdate('kafu/kafu'),
          throwsA(isA<NetworkFailure>()),
        );

        final missingPermPlatform = _ThrowingInstallPlatform();
        final repo2 = AppUpdateRepository(
          AppUpdateService(
            httpClient: FakeUpdateHttpClient(),
            platform: missingPermPlatform,
          ),
        );
        await expectLater(
          repo2.installApk('/cache/updates/a.apk'),
          throwsA(
            isA<AppUpdateFailure>().having(
              (e) => e.reason,
              'reason',
              AppUpdateFailureReason.installPermissionMissing,
            ),
          ),
        );
      },
    );
  });

  group('Updater UI & Flows', () {
    testWidgets(
      'not-configured skips auto-check and shows honest state in Settings card',
      (tester) async {
        final repo = FakeAppUpdateRepository();
        await tester.pumpWidget(
          _wrapUpdateApp(
            home: const AppUpdateSettingsCard(),
            repository: repo,
            repoConfig: '',
            wrapListener: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(repo.checkCalls, 0);
        expect(find.byKey(const Key('app-update-dialog')), findsNothing);
        expect(find.text('Installierte Version: v1.0.0+3'), findsOneWidget);
        expect(find.text('Update-Quelle nicht konfiguriert'), findsOneWidget);
        expect(
          find.byKey(const Key('settings-app-update-button')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'up-to-date stays silent on startup and shows up-to-date on manual check',
      (tester) async {
        final repo = FakeAppUpdateRepository(
          installed: const AppVersion(
            major: 1,
            minor: 0,
            patch: 0,
            buildNumber: 4,
          ),
          latest: sampleRelease(),
        );
        await tester.pumpWidget(
          _wrapUpdateApp(
            home: const AppUpdateSettingsCard(),
            repository: repo,
            wrapListener: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(repo.checkCalls, 1);
        expect(find.byKey(const Key('app-update-dialog')), findsNothing);
        expect(find.text('Du nutzt die neueste Version.'), findsOneWidget);

        await tester.tap(find.byKey(const Key('settings-app-update-button')));
        await tester.pumpAndSettle();

        expect(repo.checkCalls, 2);
        expect(find.byKey(const Key('app-update-dialog')), findsOneWidget);
        expect(find.text('Du nutzt die neueste Version.'), findsAtLeast(1));
      },
    );

    testWidgets(
      'auto-check opens dialog, shows download progress, permission prompt & installs',
      (tester) async {
        final completer = Completer<String>();
        final repo = FakeAppUpdateRepository(canInstall: false)
          ..downloadCompleter = completer;

        await tester.pumpWidget(
          _wrapUpdateApp(
            home: const AppUpdateSettingsCard(),
            repository: repo,
            wrapListener: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('app-update-dialog')), findsOneWidget);
        expect(find.text('Neue Version: v1.0.0+4'), findsOneWidget);
        expect(find.text('Neue Features'), findsOneWidget);

        await tester.tap(find.byKey(const Key('app-update-now-button')));
        await tester.pump();
        repo.lastProgressCallback?.call(0.5);
        await tester.pump();

        expect(find.byKey(const Key('app-update-progress')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('app-update-dialog')),
            matching: find.text('Wird heruntergeladen … 50 %'),
          ),
          findsOneWidget,
        );

        completer.complete('/cache/updates/kafu-1.0.0-4.apk');
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('app-update-permission-text')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('app-update-open-settings-button')),
        );
        await tester.pump();
        expect(repo.openSettingsCalls, 1);

        repo.canInstall = true;
        await tester.tap(find.byKey(const Key('app-update-install-button')));
        await tester.pumpAndSettle();

        expect(repo.installedPaths, <String>[
          '/cache/updates/kafu-1.0.0-4.apk',
        ]);
        expect(
          find.textContaining('Der Android-Installer wurde geöffnet'),
          findsAtLeast(1),
        );
      },
    );

    testWidgets('shows error and retries download successfully', (
      tester,
    ) async {
      final repo = FakeAppUpdateRepository()
        ..downloadFailure = const AppUpdateFailure(
          AppUpdateFailureReason.downloadFailed,
        );

      await tester.pumpWidget(
        _wrapUpdateApp(
          home: const AppUpdateSettingsCard(),
          repository: repo,
          wrapListener: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('app-update-now-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app-update-error-text')), findsOneWidget);
      expect(
        find.text('Der Download ist fehlgeschlagen. Bitte erneut versuchen.'),
        findsAtLeast(1),
      );

      repo.downloadFailure = null;
      await tester.tap(find.byKey(const Key('app-update-retry-button')));
      await tester.pumpAndSettle();

      expect(repo.downloadCalls, 2);
      expect(repo.installedPaths, hasLength(1));
    });

    testWidgets(
      'dismisses update dialog for the rest of the session via Später',
      (tester) async {
        final repo = FakeAppUpdateRepository();
        await tester.pumpWidget(
          _wrapUpdateApp(
            home: const AppUpdateSettingsCard(),
            repository: repo,
            wrapListener: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('app-update-dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('app-update-later-button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('app-update-dialog')), findsNothing);
        expect(find.text('Neue Version v1.0.0+4 verfügbar'), findsOneWidget);
        expect(find.text('Update anzeigen'), findsOneWidget);
      },
    );
  });
}

class _ThrowingInstallPlatform extends FakeUpdatePlatform {
  @override
  Future<void> installApk(String filePath) {
    throw PlatformException(code: 'install_permission_missing');
  }
}
