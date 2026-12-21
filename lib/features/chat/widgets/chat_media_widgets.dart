import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/features/chat/widgets/chat_video_player_sheet.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Image attachment inside a chat bubble with tap-to-fullscreen preview (`CHAT-2`).
class ChatImageContent extends StatelessWidget {
  const ChatImageContent({super.key, required this.message});

  final ChatMessage message;

  Future<void> _openFullscreen(BuildContext context, String imageUrl) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: colors.backgroundPrimary,
        child: SafeArea(
          child: Stack(
            children: <Widget>[
              Center(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Icon(
                      Icons.broken_image_outlined,
                      size: 48,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: KafuSpacing.sm,
                right: KafuSpacing.sm,
                child: IconButton(
                  key: const Key('fullscreen-image-close-button'),
                  tooltip: l10n.commonClose,
                  constraints: const BoxConstraints(
                    minWidth: AppConstants.minTouchTargetSize,
                    minHeight: AppConstants.minTouchTargetSize,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: colors.surfaceCard,
                  ),
                  icon: Icon(Icons.close_rounded, color: colors.textPrimary),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final url = message.mediaUrl;

    if (url == null || url.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(KafuSpacing.sm),
        decoration: BoxDecoration(
          color: colors.backgroundSecondary,
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.image_outlined, size: 20, color: colors.textSecondary),
            const SizedBox(width: KafuSpacing.sm),
            Text(
              l10n.chatMediaImageLabel,
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      );
    }

    return Semantics(
      button: true,
      label: l10n.chatMediaImageLabel,
      child: InkWell(
        key: Key('chat-image-${message.id}'),
        borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
        onTap: () => _openFullscreen(context, url),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220, minHeight: 120),
            child: Image.network(
              url,
              width: double.infinity,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) {
                if (progress == null) {
                  return child;
                }
                return Container(
                  height: 150,
                  color: colors.backgroundSecondary,
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(strokeWidth: 2.2),
                );
              },
              errorBuilder: (_, _, _) => Container(
                height: 120,
                padding: const EdgeInsets.all(KafuSpacing.md),
                color: colors.backgroundSecondary,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.image_outlined,
                      color: colors.textSecondary,
                      size: 22,
                    ),
                    const SizedBox(width: KafuSpacing.sm),
                    Text(
                      l10n.chatMediaImageLabel,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Video attachment card inside a chat bubble opening an isolated video sheet (`CHAT-2`).
class ChatVideoContent extends StatelessWidget {
  const ChatVideoContent({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final sizeLabel = formatFileSize(message.mediaSizeBytes);
    final url = message.mediaUrl;

    return Material(
      color: colors.backgroundSecondary,
      borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('chat-video-${message.id}'),
        onTap: (url == null || url.isEmpty)
            ? null
            : () => showChatVideoPlayerSheet(context, videoUrl: url),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppConstants.minTouchTargetSize + 24,
          ),
          child: Padding(
            padding: const EdgeInsets.all(KafuSpacing.sm + 4),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: colors.accent,
                    size: 28,
                  ),
                ),
                const SizedBox(width: KafuSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        l10n.chatVideoOpenAction,
                        style: textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        sizeLabel.isEmpty
                            ? l10n.chatMediaVideoLabel
                            : '${l10n.chatMediaVideoLabel} · $sizeLabel',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
