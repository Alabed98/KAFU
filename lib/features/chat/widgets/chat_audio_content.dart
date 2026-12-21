import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/providers/media_providers.dart';
import 'package:kafu/services/media_service.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Voice message player widget backed by [audioPlaybackControllerProvider] (`CHAT-2`).
class ChatAudioContent extends ConsumerWidget {
  const ChatAudioContent({super.key, required this.message});

  final ChatMessage message;

  Future<void> _onTogglePlay(
    BuildContext context,
    WidgetRef ref,
    AudioPlaybackState playback,
  ) async {
    final url = message.mediaUrl;
    if (url == null || url.isEmpty) {
      return;
    }
    final controller = ref.read(audioPlaybackControllerProvider);
    final isActive = playback.activeTrackId == message.id;
    try {
      if (isActive && playback.isPlaying) {
        await controller.pause();
      } else if (isActive &&
          !playback.isPlaying &&
          playback.position > Duration.zero) {
        await controller.resume();
      } else {
        await controller.playUrl(url, trackId: message.id);
      }
    } catch (_) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(context.l10n.commonErrorGeneric)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final controller = ref.watch(audioPlaybackControllerProvider);
    final playback =
        ref.watch(audioPlaybackStateProvider).asData?.value ??
        controller.currentState;
    final isActive = playback.activeTrackId == message.id;
    final isPlaying = isActive && playback.isPlaying;
    final isLoading = isActive && playback.isLoading;

    final totalDuration = isActive && playback.duration > Duration.zero
        ? playback.duration
        : Duration(seconds: message.audioDurationSeconds ?? 0);
    final position = isActive ? playback.position : Duration.zero;
    final progress = totalDuration.inMilliseconds <= 0
        ? 0.0
        : (position.inMilliseconds / totalDuration.inMilliseconds).clamp(
            0.0,
            1.0,
          );

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KafuSpacing.sm,
        vertical: KafuSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.backgroundSecondary,
        borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            key: Key('chat-audio-toggle-${message.id}'),
            tooltip: isPlaying
                ? l10n.chatAudioPauseAction
                : l10n.chatAudioPlayAction,
            constraints: const BoxConstraints(
              minWidth: AppConstants.minTouchTargetSize,
              minHeight: AppConstants.minTouchTargetSize,
            ),
            icon: isLoading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                    ),
                  )
                : Icon(
                    isPlaying
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_filled_rounded,
                    color: colors.accent,
                    size: 32,
                  ),
            onPressed: message.hasMedia
                ? () => _onTogglePlay(context, ref, playback)
                : null,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  l10n.chatMediaAudioLabel,
                  style: textTheme.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: KafuSpacing.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(KafuSpacing.radiusFull),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: colors.surfaceCard,
                    valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                  ),
                ),
                const SizedBox(height: KafuSpacing.xs),
                Text(
                  isActive && position > Duration.zero
                      ? '${formatDuration(position)} / ${formatDuration(totalDuration)}'
                      : formatDuration(totalDuration),
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
