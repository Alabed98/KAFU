import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/app.dart';
import 'package:kafu/services/firebase_initializer.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = FirebaseRuntimeConfig.fromEnvironment();
  if (config.useEmulators) {
    await FirebaseInitializer.initialize(config: config);
  } else {
    // Attempt default platform Firebase initialization when platform config
    // files (google-services.json / GoogleService-Info.plist) are present.
    try {
      await FirebaseInitializer.initialize(config: config);
    } catch (_) {
      // Allow local cold-start without native Firebase config during Phase 1
      // UI/emulator scaffolding; Wave 2 surfaces explicit connection state.
    }
  }

  runApp(const ProviderScope(child: KafuApp()));
}
