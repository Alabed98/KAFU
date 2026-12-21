import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// User selection returned from [showChatMessageActionsSheet] (`CHAT-3`).
sealed class ChatMessageAction {
  const ChatMessageAction();
}

final class ChatMessageReactAction extends ChatMessageAction {
  const ChatMessageReactAction(this.emoji);

  final String emoji;
}

final class ChatMessageReplyAction extends ChatMessageAction {
  const ChatMessageReplyAction();
}

final class ChatMessageEditAction extends ChatMessageAction {
  const ChatMessageEditAction();
}

final class ChatMessageDeleteAction extends ChatMessageAction {
  const ChatMessageDeleteAction();
}

final class ChatMessagePinToggleAction extends ChatMessageAction {
  const ChatMessagePinToggleAction();
}

/// Opens the contextual action sheet for a non-deleted [ChatMessage] (`CHAT-3`).
///
/// Strictly enforces role permissions (`PRD §4.3`):
/// - Edit: author only, non-deleted text messages.
/// - Delete: author in group & private chats; group admin ONLY in `type == group`
///   (never for another user's message in `type == private`).
Future<ChatMessageAction?> showChatMessageActionsSheet(
  BuildContext context, {
  required ChatMessage message,
  required ChatRoom? room,
  required String currentUid,
  required bool isGroupAdmin,
  required bool isPinned,
}) {
  if (message.isDeleted) {
    return Future<ChatMessageAction?>.value(null);
  }
  return showModalBottomSheet<ChatMessageAction>(
    context: context,
    useSafeArea: true,
    builder: (_) => _ChatMessageActionsSheet(
      message: message,
      room: room,
      currentUid: currentUid,
      isGroupAdmin: isGroupAdmin,
      isPinned: isPinned,
    ),
  );
}

class _ChatMessageActionsSheet extends StatelessWidget {
  const _ChatMessageActionsSheet({
    required this.message,
    required this.room,
    required this.currentUid,
    required this.isGroupAdmin,
    required this.isPinned,
  });

  final ChatMessage message;
  final ChatRoom? room;
  final String currentUid;
  final bool isGroupAdmin;
  final bool isPinned;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final canEdit = canEditChatMessage(
      message: message,
      currentUid: currentUid,
    );
    final canDelete = canDeleteChatMessage(
      message: message,
      room: room,
      currentUid: currentUid,
      isGroupAdmin: isGroupAdmin,
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          KafuSpacing.md,
          KafuSpacing.md,
          KafuSpacing.md,
          KafuSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.chatMessageReactAction,
              style: textTheme.labelLarge?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: KafuSpacing.sm),
            Wrap(
              spacing: KafuSpacing.xs,
              runSpacing: KafuSpacing.xs,
              children: kChatQuickReactionEmojis
                  .map((emoji) {
                    final reacted = message.hasReacted(emoji, currentUid);
                    return Material(
                      color: reacted
                          ? colors.accent.withValues(alpha: 0.22)
                          : colors.surfaceCard,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          KafuSpacing.radiusFull,
                        ),
                        side: BorderSide(
                          color: reacted
                              ? colors.accent
                              : colors.textSecondary.withValues(alpha: 0.2),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: Key('message-action-react-$emoji'),
                        onTap: () =>
                            Navigator.of(context)
                                .pop(ChatMessageReactAction(emoji)),
                        child: SizedBox(
                          width: AppConstants.minTouchTargetSize,
                          height: AppConstants.minTouchTargetSize,
                          child: Center(
                            child: Text(emoji, style: textTheme.titleLarge),
                          ),
                        ),
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
            const SizedBox(height: KafuSpacing.md),
            const Divider(height: 1),
            ListTile(
              key: const Key('message-action-reply'),
              minTileHeight: AppConstants.minTouchTargetSize,
              leading: const Icon(Icons.reply_rounded),
              title: Text(l10n.chatMessageReplyAction),
              onTap: () =>
                  Navigator.of(context).pop(const ChatMessageReplyAction()),
            ),
            ListTile(
              key: const Key('message-action-pin'),
              minTileHeight: AppConstants.minTouchTargetSize,
              leading: const Icon(Icons.push_pin_outlined),
              title: Text(
                isPinned
                    ? l10n.chatMessageUnpinAction
                    : l10n.chatMessagePinAction,
              ),
              onTap: () =>
                  Navigator.of(context).pop(const ChatMessagePinToggleAction()),
            ),
            if (canEdit)
              ListTile(
                key: const Key('message-action-edit'),
                minTileHeight: AppConstants.minTouchTargetSize,
                leading: const Icon(Icons.edit_outlined),
                title: Text(l10n.chatMessageEditAction),
                onTap: () =>
                    Navigator.of(context).pop(const ChatMessageEditAction()),
              ),
            if (canDelete)
              ListTile(
                key: const Key('message-action-delete'),
                minTileHeight: AppConstants.minTouchTargetSize,
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: colors.error,
                ),
                title: Text(
                  l10n.chatMessageDeleteAction,
                  style: textTheme.bodyLarge?.copyWith(color: colors.error),
                ),
                onTap: () =>
                    Navigator.of(context).pop(const ChatMessageDeleteAction()),
              ),
          ],
        ),
      ),
    );
  }
}
