import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Attachment choice returned by [showChatAttachmentSheet].
enum ChatAttachmentChoice {
  imageGallery,
  imageCamera,
  videoGallery,
  createPoll,
}

/// Opens the attachment action sheet for chat media and group polls (`CHAT-2`, `CHAT-5`).
Future<ChatAttachmentChoice?> showChatAttachmentSheet(
  BuildContext context, {
  required bool isGroupChat,
}) {
  final l10n = context.l10n;
  return showModalBottomSheet<ChatAttachmentChoice>(
    context: context,
    useSafeArea: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: KafuSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              key: const Key('attach-image-gallery'),
              minTileHeight: AppConstants.minTouchTargetSize,
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.chatAttachImageGallery),
              onTap: () =>
                  Navigator.of(sheetContext)
                      .pop(ChatAttachmentChoice.imageGallery),
            ),
            ListTile(
              key: const Key('attach-image-camera'),
              minTileHeight: AppConstants.minTouchTargetSize,
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.chatAttachImageCamera),
              onTap: () =>
                  Navigator.of(sheetContext)
                      .pop(ChatAttachmentChoice.imageCamera),
            ),
            ListTile(
              key: const Key('attach-video-gallery'),
              minTileHeight: AppConstants.minTouchTargetSize,
              leading: const Icon(Icons.videocam_outlined),
              title: Text(l10n.chatAttachVideoGallery),
              onTap: () =>
                  Navigator.of(sheetContext)
                      .pop(ChatAttachmentChoice.videoGallery),
            ),
            if (isGroupChat)
              ListTile(
                key: const Key('attach-create-poll'),
                minTileHeight: AppConstants.minTouchTargetSize,
                leading: const Icon(Icons.poll_outlined),
                title: Text(l10n.chatCreatePollAction),
                onTap: () =>
                    Navigator.of(sheetContext)
                        .pop(ChatAttachmentChoice.createPoll),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Reply / Edit preview banner shown above the chat input (`CHAT-3`).
class ChatComposerContextBar extends StatelessWidget {
  const ChatComposerContextBar({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onCancel,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KafuSpacing.md,
        vertical: KafuSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        border: Border(
          bottom: BorderSide(
            color: colors.textSecondary.withValues(alpha: 0.14),
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: colors.accent),
          const SizedBox(width: KafuSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.commonCancel,
            constraints: const BoxConstraints(
              minWidth: AppConstants.minTouchTargetSize,
              minHeight: AppConstants.minTouchTargetSize,
            ),
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: colors.textSecondary,
            ),
            onPressed: onCancel,
          ),
        ],
      ),
    );
  }
}

/// Horizontal quick-emoji tray toggled from the chat composer (`CHAT-2`).
class ChatComposerEmojiTray extends StatelessWidget {
  const ChatComposerEmojiTray({super.key, required this.onEmojiSelected});

  final ValueChanged<String> onEmojiSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      key: const Key('composer-emoji-tray'),
      height: AppConstants.minTouchTargetSize,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: KafuSpacing.sm),
        itemCount: kChatComposerQuickEmojis.length,
        separatorBuilder: (_, _) => const SizedBox(width: KafuSpacing.xs),
        itemBuilder: (context, index) {
          final emoji = kChatComposerQuickEmojis[index];
          return InkWell(
            borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
            onTap: () => onEmojiSelected(emoji),
            child: SizedBox(
              width: AppConstants.minTouchTargetSize,
              height: AppConstants.minTouchTargetSize,
              child: Center(child: Text(emoji, style: textTheme.titleLarge)),
            ),
          );
        },
      ),
    );
  }
}

/// Voice recording status bar with 5-minute countdown, cancel, and send (`CHAT-2`).
class ChatVoiceRecordingBar extends StatelessWidget {
  const ChatVoiceRecordingBar({
    super.key,
    required this.elapsed,
    required this.onCancel,
    required this.onStopAndSend,
  });

  final Duration elapsed;
  final VoidCallback onCancel;
  final VoidCallback onStopAndSend;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      key: const Key('composer-recording-bar'),
      children: <Widget>[
        IconButton(
          key: const Key('voice-cancel-button'),
          tooltip: l10n.chatCancelRecordingAction,
          constraints: const BoxConstraints(
            minWidth: AppConstants.minTouchTargetSize,
            minHeight: AppConstants.minTouchTargetSize,
          ),
          icon: Icon(Icons.delete_outline_rounded, color: colors.error),
          onPressed: onCancel,
        ),
        Icon(Icons.fiber_manual_record_rounded, size: 14, color: colors.error),
        const SizedBox(width: KafuSpacing.xs),
        Expanded(
          child: Text(
            l10n.chatRecordingLabel(formatVoiceCountdown(elapsed)),
            style: textTheme.bodyMedium?.copyWith(color: colors.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        IconButton(
          key: const Key('voice-stop-button'),
          tooltip: l10n.chatStopRecordingAction,
          constraints: const BoxConstraints(
            minWidth: AppConstants.minTouchTargetSize,
            minHeight: AppConstants.minTouchTargetSize,
          ),
          style: IconButton.styleFrom(
            backgroundColor: colors.accent,
            foregroundColor: colors.backgroundPrimary,
          ),
          icon: const Icon(Icons.send_rounded),
          onPressed: onStopAndSend,
        ),
      ],
    );
  }
}
