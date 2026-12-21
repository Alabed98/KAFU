import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';

/// Runtime Firebase configuration resolved from compile-time `--dart-define`s.
@immutable
class FirebaseRuntimeConfig {
  const FirebaseRuntimeConfig({
    required this.useEmulators,
    required this.emulatorHost,
    required this.region,
    required this.projectId,
  });

  factory FirebaseRuntimeConfig.fromEnvironment({
    TargetPlatform? platformOverride,
    bool? isWebOverride,
  }) {
    const useEmulators = bool.fromEnvironment(
      'USE_FIREBASE_EMULATORS',
      defaultValue: false,
    );
    const configuredHost = String.fromEnvironment(
      'FIREBASE_EMULATOR_HOST',
      defaultValue: '',
    );
    const projectId = String.fromEnvironment(
      'FIREBASE_PROJECT_ID',
      defaultValue: AppConstants.localEmulatorProjectId,
    );
    const region = String.fromEnvironment(
      'FIREBASE_REGION',
      defaultValue: AppConstants.firebaseRegion,
    );

    final platform = platformOverride ?? defaultTargetPlatform;
    final isWeb = isWebOverride ?? kIsWeb;
    final defaultHost = !isWeb && platform == TargetPlatform.android
        ? '10.0.2.2'
        : 'localhost';

    return FirebaseRuntimeConfig(
      useEmulators: useEmulators,
      emulatorHost: configuredHost.isEmpty ? defaultHost : configuredHost,
      region: region,
      projectId: projectId,
    );
  }

  final bool useEmulators;
  final String emulatorHost;
  final String region;
  final String projectId;
}

/// Initializes Firebase and optionally binds local Firebase Emulator Suite ports.
///
/// Local emulator runs use non-secret placeholder [FirebaseOptions] targeting
/// `demo-kafu-local` until project-specific `firebase_options.dart` is generated
/// with FlutterFire CLI.
abstract final class FirebaseInitializer {
  static FirebaseOptions localEmulatorOptions({
    String projectId = AppConstants.localEmulatorProjectId,
  }) {
    return FirebaseOptions(
      apiKey: 'demo-kafu-local-api-key',
      appId: '1:000000000000:android:demokafulocal',
      messagingSenderId: '000000000000',
      projectId: projectId,
      storageBucket: '$projectId.appspot.com',
    );
  }

  /// Initializes [FirebaseApp] and connects Auth, Firestore, Storage, and
  /// EU-region Cloud Functions emulators when [config.useEmulators] is true.
  static Future<FirebaseApp> initialize({
    FirebaseRuntimeConfig? config,
    FirebaseOptions? options,
  }) async {
    final resolvedConfig = config ?? FirebaseRuntimeConfig.fromEnvironment();
    final resolvedOptions =
        options ??
        (resolvedConfig.useEmulators
            ? localEmulatorOptions(projectId: resolvedConfig.projectId)
            : null);

    final app = Firebase.apps.isNotEmpty
        ? Firebase.app()
        : await Firebase.initializeApp(options: resolvedOptions);

    if (resolvedConfig.useEmulators) {
      await _connectEmulators(resolvedConfig);
    }

    return app;
  }

  static Future<void> _connectEmulators(FirebaseRuntimeConfig config) async {
    final host = config.emulatorHost;

    await FirebaseAuth.instance.useAuthEmulator(
      host,
      AppConstants.authEmulatorPort,
    );

    FirebaseFirestore.instance.useFirestoreEmulator(
      host,
      AppConstants.firestoreEmulatorPort,
    );

    await FirebaseStorage.instance.useStorageEmulator(
      host,
      AppConstants.storageEmulatorPort,
    );

    FirebaseFunctions.instanceFor(region: config.region)
        .useFunctionsEmulator(host, AppConstants.functionsEmulatorPort);
  }
}
