import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_audio_content.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/features/chat/widgets/chat_media_widgets.dart';
import 'package:kafu/features/chat/widgets/chat_message_reactions.dart';
import 'package:kafu/features/chat/widgets/chat_poll_card.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Chat message bubble supporting text, media, live polls, replies, reactions,
/// timestamps, read status, soft-deleted, and anonymized states (`CHAT-2..5`).
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.currentUid,
    required this.isGroupChat,
    required this.isGroupAdmin,
    required this.membersByUid,
    required this.onLongPress,
    required this.onToggleReaction,
  });

  final ChatMessage message;
  final String currentUid;
  final bool isGroupChat;
  final bool isGroupAdmin;
  final Map<String, GroupMember> membersByUid;
  final VoidCallback onLongPress;
  final void Function(String emoji, bool currentlyReacted) onToggleReaction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final isOwn = !message.isAnonymized && message.senderId == currentUid;
    final senderName = resolveMessageSenderName(message, membersByUid, l10n);
    final bubbleColor = message.isDeleted
        ? colors.backgroundSecondary
        : isOwn
        ? colors.accent.withValues(alpha: 0.16)
        : colors.surfaceCard;
    final borderColor = message.isDeleted
        ? colors.textSecondary.withValues(alpha: 0.16)
        : isOwn
        ? colors.accent.withValues(alpha: 0.35)
        : colors.textSecondary.withValues(alpha: 0.14);

    return Align(
      alignment: isOwn ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: KafuSpacing.sm),
          child: Column(
            crossAxisAlignment: isOwn
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Material(
                key: Key('chat-message-${message.id}'),
                color: bubbleColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(KafuSpacing.radiusLg),
                  side: BorderSide(color: borderColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onLongPress: message.isDeleted ? null : onLongPress,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: KafuSpacing.sm + 4,
                      vertical: KafuSpacing.sm + 2,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (!isOwn &&
                            (isGroupChat || message.isAnonymized)) ...<Widget>[
                          Text(
                            senderName,
                            style: textTheme.labelMedium?.copyWith(
                              color: message.isAnonymized
                                  ? colors.textSecondary
                                  : colors.accent,
                              fontStyle: message.isAnonymized
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: KafuSpacing.xs),
                        ],
                        if (message.isDeleted)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.block_rounded,
                                size: 15,
                                color: colors.textSecondary,
                              ),
                              const SizedBox(width: KafuSpacing.xs),
                              Flexible(
                                child: Text(
                                  l10n.chatMessageDeleted,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.textSecondary,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                          )
                        else ...<Widget>[
                          if (message.hasReply) _ReplyQuote(message: message),
                          _MessageBody(
                            message: message,
                            isGroupAdmin: isGroupAdmin,
                          ),
                        ],
                        const SizedBox(height: KafuSpacing.xs),
                        ChatMessageMetaRow(message: message, isOwn: isOwn),
                      ],
                    ),
                  ),
                ),
              ),
              if (!message.isDeleted &&
                  message.reactions.isNotEmpty) ...<Widget>[
                const SizedBox(height: KafuSpacing.xs),
                ChatMessageReactionsBar(
                  message: message,
                  currentUid: currentUid,
                  isOwn: isOwn,
                  onToggleReaction: onToggleReaction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplyQuote extends StatelessWidget {
  const _ReplyQuote({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final sender = message.replyToSenderName?.trim() ?? '';
    final preview = message.replyToPreview?.trim() ?? '';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: KafuSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: KafuSpacing.sm,
        vertical: KafuSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.backgroundSecondary.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
        border: Border(left: BorderSide(color: colors.accent, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (sender.isNotEmpty)
            Text(
              sender,
              style: textTheme.labelSmall?.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (preview.isNotEmpty)
            Text(
              preview,
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

class _MessageBody extends StatelessWidget {
  const _MessageBody({required this.message, required this.isGroupAdmin});

  final ChatMessage message;
  final bool isGroupAdmin;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasCaption = message.text.trim().isNotEmpty;

    return switch (message.type) {
      ChatMessageType.text => Text(message.text, style: textTheme.bodyMedium),
      ChatMessageType.image => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ChatImageContent(message: message),
          if (hasCaption) ...<Widget>[
            const SizedBox(height: KafuSpacing.xs),
            Text(message.text, style: textTheme.bodyMedium),
          ],
        ],
      ),
      ChatMessageType.video => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ChatVideoContent(message: message),
          if (hasCaption) ...<Widget>[
            const SizedBox(height: KafuSpacing.xs),
            Text(message.text, style: textTheme.bodyMedium),
          ],
        ],
      ),
      ChatMessageType.audio => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ChatAudioContent(message: message),
          if (hasCaption) ...<Widget>[
            const SizedBox(height: KafuSpacing.xs),
            Text(message.text, style: textTheme.bodyMedium),
          ],
        ],
      ),
      ChatMessageType.poll =>
        message.pollId != null && message.pollId!.isNotEmpty
            ? ChatPollCard(
                pollId: message.pollId!,
                fallbackQuestion: message.text,
                isGroupAdmin: isGroupAdmin,
              )
            : Text(message.text, style: textTheme.bodyMedium),
    };
  }
}
