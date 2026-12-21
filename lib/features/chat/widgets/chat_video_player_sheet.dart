import 'dart:async';

import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

/// Opens a modal video player sheet for a chat video URL (`CHAT-2`).
///
/// Isolated in its own file/widget so `VideoPlayerController` is never
/// constructed during normal chat timeline rendering or Windows widget tests.
Future<void> showChatVideoPlayerSheet(
  BuildContext context, {
  required String videoUrl,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ChatVideoPlayerSheet(videoUrl: videoUrl),
  );
}

class _ChatVideoPlayerSheet extends StatefulWidget {
  const _ChatVideoPlayerSheet({required this.videoUrl});

  final String videoUrl;

  @override
  State<_ChatVideoPlayerSheet> createState() => _ChatVideoPlayerSheetState();
}

class _ChatVideoPlayerSheetState extends State<_ChatVideoPlayerSheet> {
  VideoPlayerController? _controller;
  bool _isInitializing = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initPlayer());
  }

  Future<void> _initPlayer() async {
    try {
      final uri = Uri.tryParse(widget.videoUrl);
      if (uri == null || !uri.hasScheme) {
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _hasError = true;
          });
        }
        return;
      }
      final controller = VideoPlayerController.networkUrl(uri);
      _controller = controller;
      await controller.initialize();
      controller.addListener(_onPlayerTick);
      await controller.play();
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = true;
        });
      }
    }
  }

  void _onPlayerTick() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _togglePlayPause() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onPlayerTick);
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final controller = _controller;

    return SafeArea(
      top: false,
      child: Padding(
        padding: KafuSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.chatMediaVideoLabel,
                    style: textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
                  constraints: const BoxConstraints(
                    minWidth: AppConstants.minTouchTargetSize,
                    minHeight: AppConstants.minTouchTargetSize,
                  ),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: KafuSpacing.md),
            if (_isInitializing)
              const SizedBox(
                height: 220,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_hasError ||
                controller == null ||
                !controller.value.isInitialized)
              Container(
                height: 180,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surfaceCard,
                  borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.videocam_off_rounded,
                      size: 36,
                      color: colors.error,
                    ),
                    const SizedBox(height: KafuSpacing.sm),
                    Text(
                      l10n.commonErrorGeneric,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else ...<Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
                child: AspectRatio(
                  aspectRatio: controller.value.aspectRatio <= 0
                      ? 16 / 9
                      : controller.value.aspectRatio,
                  child: VideoPlayer(controller),
                ),
              ),
              const SizedBox(height: KafuSpacing.sm),
              Row(
                children: <Widget>[
                  IconButton(
                    tooltip: controller.value.isPlaying
                        ? l10n.chatAudioPauseAction
                        : l10n.chatAudioPlayAction,
                    constraints: const BoxConstraints(
                      minWidth: AppConstants.minTouchTargetSize,
                      minHeight: AppConstants.minTouchTargetSize,
                    ),
                    icon: Icon(
                      controller.value.isPlaying
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_filled_rounded,
                      color: colors.accent,
                      size: 32,
                    ),
                    onPressed: _togglePlayPause,
                  ),
                  Expanded(
                    child: VideoProgressIndicator(
                      controller,
                      allowScrubbing: true,
                      colors: VideoProgressColors(
                        playedColor: colors.accent,
                        bufferedColor: colors.textSecondary.withValues(
                          alpha: 0.35,
                        ),
                        backgroundColor: colors.surfaceCard,
                      ),
                    ),
                  ),
                  const SizedBox(width: KafuSpacing.sm),
                  Text(
                    '${formatDuration(controller.value.position)} / ${formatDuration(controller.value.duration)}',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
