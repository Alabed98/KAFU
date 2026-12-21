import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Timestamp, edited/pinned flags, and read status footer inside a bubble (`CHAT-4`).
class ChatMessageMetaRow extends StatelessWidget {
  const ChatMessageMetaRow({
    super.key,
    required this.message,
    required this.isOwn,
  });

  final ChatMessage message;
  final bool isOwn;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final readOthers = message.readByOthersCount;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (message.isPinned) ...<Widget>[
          Icon(Icons.push_pin_rounded, size: 12, color: colors.accent),
          const SizedBox(width: KafuSpacing.xs),
        ],
        if (message.isEdited && !message.isDeleted) ...<Widget>[
          Text(
            l10n.chatMessageEdited,
            style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(width: KafuSpacing.xs),
        ],
        Text(
          formatChatTimestamp(message.createdAt),
          style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
        ),
        if (isOwn && !message.isDeleted) ...<Widget>[
          const SizedBox(width: KafuSpacing.xs),
          Icon(
            readOthers > 0 ? Icons.done_all_rounded : Icons.done_rounded,
            size: 14,
            color: readOthers > 0 ? colors.accent : colors.textSecondary,
          ),
          const SizedBox(width: 2),
          Text(
            readOthers > 0
                ? l10n.chatReadByCount(readOthers)
                : l10n.chatReadStatusSent,
            style: textTheme.labelSmall?.copyWith(
              color: readOthers > 0 ? colors.accent : colors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// Interactive reaction chips displayed below a chat bubble (`CHAT-3`).
class ChatMessageReactionsBar extends StatelessWidget {
  const ChatMessageReactionsBar({
    super.key,
    required this.message,
    required this.currentUid,
    required this.isOwn,
    required this.onToggleReaction,
  });

  final ChatMessage message;
  final String currentUid;
  final bool isOwn;
  final void Function(String emoji, bool currentlyReacted) onToggleReaction;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Wrap(
      alignment: isOwn ? WrapAlignment.end : WrapAlignment.start,
      spacing: KafuSpacing.xs,
      runSpacing: KafuSpacing.xs,
      children: message.reactions.entries
          .where((entry) => entry.value.isNotEmpty)
          .map((entry) {
            final emoji = entry.key;
            final count = entry.value.length;
            final reacted = entry.value.contains(currentUid);
            return Material(
              color: reacted
                  ? colors.accent.withValues(alpha: 0.2)
                  : colors.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(KafuSpacing.radiusFull),
                side: BorderSide(
                  color: reacted
                      ? colors.accent
                      : colors.textSecondary.withValues(alpha: 0.2),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('reaction-chip-${message.id}-$emoji'),
                onTap: () => onToggleReaction(emoji, reacted),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppConstants.minTouchTargetSize - 16,
                    minWidth: AppConstants.minTouchTargetSize,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: KafuSpacing.sm,
                      vertical: KafuSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(emoji, style: textTheme.bodySmall),
                        const SizedBox(width: KafuSpacing.xs),
                        Text(
                          '$count',
                          style: textTheme.labelSmall?.copyWith(
                            color: reacted
                                ? colors.accent
                                : colors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }
}
