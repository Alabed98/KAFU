import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/services/media_service.dart';

/// Injectable chat media picker provider (`CHAT-2`, overridable in widget tests).
final chatMediaPickerProvider = Provider<ChatMediaPicker>(
  (ref) => ImagePickerChatMediaPicker(),
);

/// Injectable voice message recorder provider (`CHAT-2`, overridable in tests).
final voiceMessageRecorderProvider = Provider.autoDispose<VoiceMessageRecorder>(
  (ref) {
    final recorder = RecordVoiceMessageRecorder();
    ref.onDispose(() {
      unawaited(recorder.dispose());
    });
    return recorder;
  },
);

/// Injectable audio playback controller provider (`CHAT-2`, overridable in tests).
final audioPlaybackControllerProvider =
    Provider.autoDispose<AudioPlaybackController>((ref) {
      final controller = AudioPlayersPlaybackController();
      ref.onDispose(() {
        unawaited(controller.dispose());
      });
      return controller;
    });

/// Broadcast stream of the active voice message playback state.
final audioPlaybackStateProvider =
    StreamProvider.autoDispose<AudioPlaybackState>((ref) {
      final controller = ref.watch(audioPlaybackControllerProvider);
      return controller.stateStream;
    });
