import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_avatar.dart';
import 'package:kafu/features/chat/widgets/chat_message_bubble.dart';
import 'package:kafu/features/chat/widgets/chat_pending_bubble.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Compact header bar displayed at the top of [ChatRoomScreen].
class ChatRoomHeader extends StatelessWidget {
  const ChatRoomHeader({
    super.key,
    required this.title,
    required this.photoUrl,
    required this.isGroup,
    required this.onBack,
  });

  final String title;
  final String? photoUrl;
  final bool isGroup;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundSecondary,
        border: Border(
          bottom: BorderSide(
            color: colors.textSecondary.withValues(alpha: 0.14),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: KafuSpacing.xs,
          vertical: KafuSpacing.xs,
        ),
        child: Row(
          children: <Widget>[
            IconButton(
              key: const Key('chat-room-back-button'),
              tooltip: l10n.commonBack,
              constraints: const BoxConstraints(
                minWidth: AppConstants.minTouchTargetSize,
                minHeight: AppConstants.minTouchTargetSize,
              ),
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: onBack,
            ),
            ChatAvatar(
              label: title,
              photoUrl: photoUrl,
              radius: 18,
              isGroup: isGroup,
            ),
            const SizedBox(width: KafuSpacing.sm),
            Expanded(
              child: Text(
                title,
                style: textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dismissible inline error banner for transient chat room action errors.
class ChatRoomErrorBanner extends StatelessWidget {
  const ChatRoomErrorBanner({
    super.key,
    required this.failure,
    required this.onDismiss,
  });

  final AppFailure failure;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        KafuSpacing.md,
        KafuSpacing.sm,
        KafuSpacing.md,
        0,
      ),
      child: KafuCard(
        key: const Key('chat-room-error-banner'),
        borderColor: colors.error.withValues(alpha: 0.5),
        padding: const EdgeInsets.symmetric(
          horizontal: KafuSpacing.sm,
          vertical: KafuSpacing.xs,
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.error_outline_rounded, color: colors.error, size: 18),
            const SizedBox(width: KafuSpacing.sm),
            Expanded(
              child: Text(
                failure.localizedMessage(l10n),
                style: textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
            IconButton(
              tooltip: l10n.commonClose,
              constraints: const BoxConstraints(
                minWidth: AppConstants.minTouchTargetSize,
                minHeight: AppConstants.minTouchTargetSize,
              ),
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}

/// Message timeline view rendering all 4 UI states, pending messages, and
/// older-message pagination (`CHAT-1..CHAT-6`).
class ChatTimelineView extends StatelessWidget {
  const ChatTimelineView({
    super.key,
    required this.scrollController,
    required this.messagesAsync,
    required this.timelineState,
    required this.mergedMessages,
    required this.canLoadOlder,
    required this.currentUid,
    required this.isGroupChat,
    required this.isGroupAdmin,
    required this.membersByUid,
    required this.onRetryStream,
    required this.onLoadOlder,
    required this.onRetryPending,
    required this.onDismissPending,
    required this.onMessageLongPress,
    required this.onToggleReaction,
  });

  final ScrollController scrollController;
  final AsyncValue<PagedResult<ChatMessage>> messagesAsync;
  final ChatTimelineState timelineState;
  final List<ChatMessage> mergedMessages;
  final bool canLoadOlder;
  final String currentUid;
  final bool isGroupChat;
  final bool isGroupAdmin;
  final Map<String, GroupMember> membersByUid;
  final VoidCallback onRetryStream;
  final VoidCallback onLoadOlder;
  final ValueChanged<String> onRetryPending;
  final ValueChanged<String> onDismissPending;
  final ValueChanged<ChatMessage> onMessageLongPress;
  final void Function(ChatMessage message, String emoji, bool currentlyReacted)
  onToggleReaction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return messagesAsync.when(
      loading: () => const AsyncStateView(
        status: AsyncViewStatus.loading,
        builder: _noopBuilder,
      ),
      error: (error, _) => AsyncStateView(
        status: AsyncViewStatus.error,
        errorMessage: error is AppFailure
            ? error.localizedMessage(l10n)
            : l10n.commonErrorGeneric,
        onRetry: onRetryStream,
        builder: _noopBuilder,
      ),
      data: (_) {
        final pending = timelineState.pendingMessages;
        if (mergedMessages.isEmpty && pending.isEmpty) {
          return AsyncStateView(
            status: AsyncViewStatus.empty,
            emptyIcon: Icons.chat_bubble_outline_rounded,
            emptyTitle: l10n.chatEmptyRoomTitle,
            emptySubtitle: l10n.chatEmptyRoomBody,
            builder: _noopBuilder,
          );
        }

        final showPaginationFooter =
            canLoadOlder ||
            timelineState.isLoadingOlder ||
            timelineState.olderLoadError != null;
        final totalItems =
            pending.length +
            mergedMessages.length +
            (showPaginationFooter ? 1 : 0);

        return ListView.builder(
          key: const Key('chat-messages-list'),
          controller: scrollController,
          reverse: true,
          padding: KafuSpacing.pagePadding,
          itemCount: totalItems,
          itemBuilder: (context, index) {
            if (index < pending.length) {
              final item = pending[index];
              return ChatPendingBubble(
                pending: item,
                onRetry: () => onRetryPending(item.localId),
                onDismiss: () => onDismissPending(item.localId),
              );
            }
            final messageIndex = index - pending.length;
            if (messageIndex < mergedMessages.length) {
              final msg = mergedMessages[messageIndex];
              return ChatMessageBubble(
                message: msg,
                currentUid: currentUid,
                isGroupChat: isGroupChat,
                isGroupAdmin: isGroupAdmin,
                membersByUid: membersByUid,
                onLongPress: () => onMessageLongPress(msg),
                onToggleReaction: (emoji, reacted) =>
                    onToggleReaction(msg, emoji, reacted),
              );
            }
            return _OlderMessagesFooter(
              isLoading: timelineState.isLoadingOlder,
              error: timelineState.olderLoadError,
              onLoadOlder: onLoadOlder,
            );
          },
        );
      },
    );
  }
}

Widget _noopBuilder(BuildContext _) => const SizedBox.shrink();

class _OlderMessagesFooter extends StatelessWidget {
  const _OlderMessagesFooter({
    required this.isLoading,
    required this.error,
    required this.onLoadOlder,
  });

  final bool isLoading;
  final AppFailure? error;
  final VoidCallback onLoadOlder;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: KafuSpacing.md),
      child: Center(
        child: isLoading
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: KafuSpacing.sm),
                  Text(
                    l10n.chatLoadingOlder,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (error != null) ...<Widget>[
                    Text(
                      error!.localizedMessage(l10n),
                      style: textTheme.bodySmall?.copyWith(color: colors.error),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: KafuSpacing.xs),
                  ],
                  KafuButton(
                    key: const Key('chat-load-older-button'),
                    label: error != null
                        ? l10n.commonRetry
                        : l10n.chatLoadOlderAction,
                    variant: KafuButtonVariant.secondary,
                    icon: Icons.history_rounded,
                    onPressed: onLoadOlder,
                  ),
                ],
              ),
      ),
    );
  }
}
