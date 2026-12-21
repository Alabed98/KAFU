import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:record/record.dart';

/// Immutable locally picked or recorded media payload ready for chat upload.
@immutable
class PickedMediaFile {
  const PickedMediaFile({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.mediaType,
    this.durationSeconds,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
  final ChatMessageType mediaType;
  final int? durationSeconds;

  int get sizeBytes => bytes.length;
}

/// Injectable image/video picker interface for Chat UI and widget tests.
abstract interface class ChatMediaPicker {
  Future<PickedMediaFile?> pickImage({
    ImageSource source = ImageSource.gallery,
  });

  Future<PickedMediaFile?> pickVideo({
    ImageSource source = ImageSource.gallery,
  });
}

/// Production [ChatMediaPicker] backed by `image_picker` with client-side
/// image compression and PRD §6 size/MIME enforcement.
class ImagePickerChatMediaPicker implements ChatMediaPicker {
  ImagePickerChatMediaPicker({ImagePicker? picker}) : _pickerOverride = picker;

  final ImagePicker? _pickerOverride;
  ImagePicker? _lazyPicker;

  ImagePicker get _picker => _pickerOverride ?? (_lazyPicker ??= ImagePicker());

  @override
  Future<PickedMediaFile?> pickImage({
    ImageSource source = ImageSource.gallery,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 82,
    );
    if (file == null) {
      return null;
    }
    final bytes = await file.readAsBytes();
    final mimeType = StorageService.validateChatMedia(
      mediaType: ChatMessageType.image,
      bytes: bytes,
      fileName: file.name,
      contentType: file.mimeType,
    );
    return PickedMediaFile(
      bytes: bytes,
      fileName: file.name,
      mimeType: mimeType,
      mediaType: ChatMessageType.image,
    );
  }

  @override
  Future<PickedMediaFile?> pickVideo({
    ImageSource source = ImageSource.gallery,
  }) async {
    final file = await _picker.pickVideo(
      source: source,
      maxDuration: const Duration(
        seconds: AppConstants.maxVoiceDurationSeconds,
      ),
    );
    if (file == null) {
      return null;
    }
    final bytes = await file.readAsBytes();
    final mimeType = StorageService.validateChatMedia(
      mediaType: ChatMessageType.video,
      bytes: bytes,
      fileName: file.name,
      contentType: file.mimeType,
    );
    return PickedMediaFile(
      bytes: bytes,
      fileName: file.name,
      mimeType: mimeType,
      mediaType: ChatMessageType.video,
    );
  }
}

/// Injectable voice message recorder interface (CHAT-2, max 5 min / 15 MB).
abstract interface class VoiceMessageRecorder {
  bool get isRecording;
  Stream<Duration> get durationStream;

  Future<bool> hasPermission();
  Future<void> startRecording();
  Future<PickedMediaFile?> stopRecording();
  Future<void> cancelRecording();
  Future<void> dispose();
}

/// Production [VoiceMessageRecorder] backed by `record` with lazy platform
/// initialization so constructing it never triggers platform channels in tests.
class RecordVoiceMessageRecorder implements VoiceMessageRecorder {
  AudioRecorder? _recorder;
  final StreamController<Duration> _durationController =
      StreamController<Duration>.broadcast();
  Timer? _ticker;
  DateTime? _startedAt;
  String? _activeFilePath;
  bool _isRecording = false;

  AudioRecorder get _engine => _recorder ??= AudioRecorder();

  @override
  bool get isRecording => _isRecording;

  @override
  Stream<Duration> get durationStream => _durationController.stream;

  @override
  Future<bool> hasPermission() => _engine.hasPermission();

  @override
  Future<void> startRecording() async {
    if (_isRecording) {
      return;
    }
    final permitted = await _engine.hasPermission();
    if (!permitted) {
      throw const ForbiddenFailure(debugCode: 'microphone-permission-denied');
    }

    final fileName =
        'voice_${DateTime.now().toUtc().millisecondsSinceEpoch}.m4a';
    final path =
        '${Directory.systemTemp.path}${Platform.pathSeparator}$fileName';
    _activeFilePath = path;
    _startedAt = DateTime.now().toUtc();

    await _engine.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 96000,
        sampleRate: 44100,
      ),
      path: path,
    );
    _isRecording = true;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final started = _startedAt;
      if (started == null || !_isRecording) {
        return;
      }
      final elapsed = DateTime.now().toUtc().difference(started);
      if (!_durationController.isClosed) {
        _durationController.add(elapsed);
      }
      if (elapsed.inSeconds >= AppConstants.maxVoiceDurationSeconds) {
        _ticker?.cancel();
      }
    });
  }

  @override
  Future<PickedMediaFile?> stopRecording() async {
    if (!_isRecording) {
      return null;
    }
    _ticker?.cancel();
    _ticker = null;
    _isRecording = false;

    final elapsedSeconds = _startedAt == null
        ? 1
        : DateTime.now()
              .toUtc()
              .difference(_startedAt!)
              .inSeconds
              .clamp(1, 3600);
    _startedAt = null;

    final recordedPath = await _engine.stop() ?? _activeFilePath;
    _activeFilePath = null;
    if (recordedPath == null || recordedPath.isEmpty) {
      return null;
    }

    final file = File(recordedPath);
    if (!await file.exists()) {
      return null;
    }
    try {
      final bytes = await file.readAsBytes();
      final fileName = file.uri.pathSegments.isEmpty
          ? 'voice.m4a'
          : file.uri.pathSegments.last;
      final mimeType = StorageService.validateChatMedia(
        mediaType: ChatMessageType.audio,
        bytes: bytes,
        fileName: fileName,
        contentType: 'audio/m4a',
        audioDurationSeconds: elapsedSeconds,
      );
      return PickedMediaFile(
        bytes: bytes,
        fileName: fileName,
        mimeType: mimeType,
        mediaType: ChatMessageType.audio,
        durationSeconds: elapsedSeconds,
      );
    } finally {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  @override
  Future<void> cancelRecording() async {
    _ticker?.cancel();
    _ticker = null;
    _isRecording = false;
    _startedAt = null;
    final path = _activeFilePath;
    _activeFilePath = null;
    if (_recorder != null) {
      await _recorder!.cancel();
    }
    if (path != null) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  @override
  Future<void> dispose() async {
    _ticker?.cancel();
    _ticker = null;
    _isRecording = false;
    if (_recorder != null) {
      await _recorder!.dispose();
      _recorder = null;
    }
    await _durationController.close();
  }
}

/// Immutable state snapshot for voice message playback.
@immutable
class AudioPlaybackState {
  const AudioPlaybackState({
    this.activeTrackId,
    this.isPlaying = false,
    this.isLoading = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  final String? activeTrackId;
  final bool isPlaying;
  final bool isLoading;
  final Duration position;
  final Duration duration;

  AudioPlaybackState copyWith({
    String? activeTrackId,
    bool clearActiveTrackId = false,
    bool? isPlaying,
    bool? isLoading,
    Duration? position,
    Duration? duration,
  }) {
    return AudioPlaybackState(
      activeTrackId: clearActiveTrackId
          ? null
          : (activeTrackId ?? this.activeTrackId),
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      position: position ?? this.position,
      duration: duration ?? this.duration,
    );
  }
}

/// Injectable audio playback interface for voice messages in Chat UI & tests.
abstract interface class AudioPlaybackController {
  Stream<AudioPlaybackState> get stateStream;
  AudioPlaybackState get currentState;

  Future<void> playUrl(String url, {required String trackId});
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> dispose();
}

/// Production [AudioPlaybackController] backed by `audioplayers` with lazy
/// engine initialization so widget tests never invoke platform channels.
class AudioPlayersPlaybackController implements AudioPlaybackController {
  AudioPlayer? _player;
  final List<StreamSubscription<Object?>> _subscriptions =
      <StreamSubscription<Object?>>[];
  final StreamController<AudioPlaybackState> _stateController =
      StreamController<AudioPlaybackState>.broadcast();
  AudioPlaybackState _state = const AudioPlaybackState();

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) {
      return existing;
    }
    final created = AudioPlayer();
    _player = created;
    _subscriptions.add(
      created.onPositionChanged.listen(
        (pos) => _emit(_state.copyWith(position: pos)),
      ),
    );
    _subscriptions.add(
      created.onDurationChanged.listen(
        (dur) => _emit(_state.copyWith(duration: dur)),
      ),
    );
    _subscriptions.add(
      created.onPlayerStateChanged.listen((playerState) {
        _emit(
          _state.copyWith(
            isPlaying: playerState == PlayerState.playing,
            isLoading: false,
          ),
        );
      }),
    );
    _subscriptions.add(
      created.onPlayerComplete.listen((_) {
        _emit(
          _state.copyWith(
            isPlaying: false,
            isLoading: false,
            position: Duration.zero,
          ),
        );
      }),
    );
    return created;
  }

  void _emit(AudioPlaybackState next) {
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  @override
  Stream<AudioPlaybackState> get stateStream => _stateController.stream;

  @override
  AudioPlaybackState get currentState => _state;

  @override
  Future<void> playUrl(String url, {required String trackId}) async {
    final player = _ensurePlayer();
    _emit(
      AudioPlaybackState(
        activeTrackId: trackId,
        isPlaying: false,
        isLoading: true,
      ),
    );
    await player.play(UrlSource(url));
  }

  @override
  Future<void> pause() async {
    if (_player == null) {
      return;
    }
    await _player!.pause();
  }

  @override
  Future<void> resume() async {
    if (_player == null) {
      return;
    }
    await _player!.resume();
  }

  @override
  Future<void> stop() async {
    if (_player != null) {
      await _player!.stop();
    }
    _emit(const AudioPlaybackState());
  }

  @override
  Future<void> seek(Duration position) async {
    if (_player == null) {
      return;
    }
    await _player!.seek(position);
  }

  @override
  Future<void> dispose() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    if (_player != null) {
      await _player!.dispose();
      _player = null;
    }
    await _stateController.close();
  }
}
