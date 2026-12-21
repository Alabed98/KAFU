import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Banner shown at the top of a chat room when a message is pinned (`CHAT-3`).
class ChatPinnedBanner extends StatelessWidget {
  const ChatPinnedBanner({
    super.key,
    required this.pinnedMessageId,
    required this.pinnedMessage,
    required this.membersByUid,
    required this.onUnpin,
  });

  final String pinnedMessageId;
  final ChatMessage? pinnedMessage;
  final Map<String, GroupMember> membersByUid;
  final VoidCallback onUnpin;

  Future<void> _showPinnedDetails(BuildContext context) async {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final message = pinnedMessage;
    final senderName = message == null
        ? null
        : resolveMessageSenderName(message, membersByUid, l10n);
    final snippet = message == null
        ? l10n.chatMessagePinnedBanner
        : buildMessageSnippet(message, l10n);

    final shouldUnpin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: <Widget>[
            Icon(Icons.push_pin_rounded, color: colors.accent, size: 20),
            const SizedBox(width: KafuSpacing.sm),
            Expanded(child: Text(l10n.chatMessagePinnedBanner)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (senderName != null) ...<Widget>[
              Text(
                senderName,
                style: textTheme.labelLarge?.copyWith(color: colors.accent),
              ),
              const SizedBox(height: KafuSpacing.xs),
            ],
            Text(snippet, style: textTheme.bodyMedium),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonClose),
          ),
          TextButton(
            key: const Key('pinned-dialog-unpin-button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.chatMessageUnpinAction),
          ),
        ],
      ),
    );
    if (shouldUnpin == true) {
      onUnpin();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final preview = pinnedMessage == null
        ? l10n.chatMessagePinnedBanner
        : buildMessageSnippet(pinnedMessage!, l10n);

    return Material(
      key: const Key('chat-pinned-banner'),
      color: colors.surfaceCard,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.accent.withValues(alpha: 0.3)),
          ),
        ),
        child: InkWell(
          key: const Key('chat-pinned-banner-tap'),
          onTap: () => _showPinnedDetails(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppConstants.minTouchTargetSize,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: KafuSpacing.md,
                vertical: KafuSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.push_pin_rounded, size: 18, color: colors.accent),
                  const SizedBox(width: KafuSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          l10n.chatMessagePinnedBanner,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          preview,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('chat-pinned-banner-unpin-button'),
                    tooltip: l10n.chatMessageUnpinAction,
                    constraints: const BoxConstraints(
                      minWidth: AppConstants.minTouchTargetSize,
                      minHeight: AppConstants.minTouchTargetSize,
                    ),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    onPressed: onUnpin,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
