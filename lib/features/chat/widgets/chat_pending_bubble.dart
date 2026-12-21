import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Optimistic bubble for sending and failed chat messages with Retry/Discard (`CHAT-6`).
class ChatPendingBubble extends StatelessWidget {
  const ChatPendingBubble({
    super.key,
    required this.pending,
    required this.onRetry,
    required this.onDismiss,
  });

  final PendingChatMessage pending;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  String _contentLabel(BuildContext context) {
    final l10n = context.l10n;
    final trimmed = pending.text.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
    return switch (pending.type) {
      ChatMessageType.image => l10n.chatMediaImageLabel,
      ChatMessageType.video => l10n.chatMediaVideoLabel,
      ChatMessageType.audio =>
        '${l10n.chatMediaAudioLabel} (${formatDurationSeconds(pending.audioDurationSeconds)})',
      ChatMessageType.poll => l10n.pollTitle,
      ChatMessageType.text => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final isFailed = pending.isFailed;
    final borderColor = isFailed
        ? colors.error.withValues(alpha: 0.7)
        : colors.accent.withValues(alpha: 0.35);

    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        child: Container(
          key: Key('pending-message-${pending.localId}'),
          margin: const EdgeInsets.only(bottom: KafuSpacing.sm),
          padding: const EdgeInsets.all(KafuSpacing.sm + 4),
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: isFailed ? 0.1 : 0.16),
            borderRadius: BorderRadius.circular(KafuSpacing.radiusLg),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (pending.replyToMessageId != null &&
                  pending.replyToMessageId!.isNotEmpty) ...<Widget>[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: KafuSpacing.xs),
                  padding: const EdgeInsets.symmetric(
                    horizontal: KafuSpacing.sm,
                    vertical: KafuSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.backgroundSecondary.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
                    border: Border(
                      left: BorderSide(color: colors.accent, width: 3),
                    ),
                  ),
                  child: Text(
                    pending.replyToPreview ?? '',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _contentLabel(context),
                  style: textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: KafuSpacing.xs),
              if (pending.isSending)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: KafuSpacing.xs),
                    Text(
                      l10n.chatMessageSending,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                )
              else if (isFailed) ...<Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: colors.error,
                    ),
                    const SizedBox(width: KafuSpacing.xs),
                    Flexible(
                      child: Text(
                        pending.failure?.localizedMessage(l10n) ??
                            l10n.chatMessageFailed,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.error,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KafuSpacing.xs),
                Wrap(
                  spacing: KafuSpacing.xs,
                  runSpacing: KafuSpacing.xs,
                  alignment: WrapAlignment.end,
                  children: <Widget>[
                    TextButton.icon(
                      key: Key('pending-retry-${pending.localId}'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          AppConstants.minTouchTargetSize,
                          AppConstants.minTouchTargetSize,
                        ),
                        foregroundColor: colors.accent,
                      ),
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(l10n.chatMessageRetryAction),
                    ),
                    TextButton(
                      key: Key('pending-dismiss-${pending.localId}'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          AppConstants.minTouchTargetSize,
                          AppConstants.minTouchTargetSize,
                        ),
                        foregroundColor: colors.textSecondary,
                      ),
                      onPressed: onDismiss,
                      child: Text(l10n.chatMessageDiscardAction),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
