import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_composer.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/features/chat/widgets/chat_message_actions_sheet.dart';
import 'package:kafu/features/chat/widgets/chat_pinned_banner.dart';
import 'package:kafu/features/chat/widgets/chat_timeline_view.dart';
import 'package:kafu/features/chat/widgets/create_poll_sheet.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/services/media_service.dart';
import 'package:material_ui/material_ui.dart';

/// Real-time chat room screen for group and 1:1 private chats (`CHAT-1..CHAT-6`).
class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Set<String> _markedReadMessageIds = <String>{};

  ChatMessage? _replyingTo;
  ChatMessage? _editingMessage;
  AppFailure? _actionError;

  @override
  void dispose() {
    _composerController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _navigateBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.chat);
      }
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _runMutation(
    Future<void> Function() action, {
    required String debugCode,
  }) async {
    setState(() => _actionError = null);
    try {
      await action();
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _actionError = failure);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _actionError = UnknownFailure(debugCode: debugCode));
      }
    }
  }

  void _scheduleMarkUnread({
    required List<ChatMessage> messages,
    required String groupId,
    required String currentUid,
  }) {
    if (groupId.isEmpty || currentUid.isEmpty) {
      return;
    }
    final unread = messages
        .where(
          (m) =>
              m.senderId != currentUid &&
              !m.isReadBy(currentUid) &&
              !_markedReadMessageIds.contains(m.id),
        )
        .toList(growable: false);
    if (unread.isEmpty) {
      return;
    }
    for (final msg in unread) {
      _markedReadMessageIds.add(msg.id);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final actions = ref.read(chatActionsProvider.notifier);
      for (final msg in unread) {
        unawaited(
          actions
              .markMessageRead(
                groupId: groupId,
                chatId: widget.chatId,
                messageId: msg.id,
                uid: currentUid,
              )
              .catchError((_) {}),
        );
      }
    });
  }

  Future<void> _sendText(
    String text,
    Map<String, GroupMember> membersByUid,
  ) async {
    final session = ref.read(appSessionProvider);
    final groupId = session.activeGroupId;
    final uid = session.uid;
    if (groupId == null || uid == null) {
      return;
    }
    final replying = _replyingTo;
    final l10n = context.l10n;
    setState(() {
      _replyingTo = null;
      _actionError = null;
    });
    await ref
        .read(chatTimelineProvider(widget.chatId).notifier)
        .sendTextWithStatus(
          groupId: groupId,
          senderId: uid,
          senderDisplayName: session.profile?.displayName ?? '',
          text: text,
          replyToMessageId: replying?.id,
          replyToPreview: replying == null
              ? null
              : buildMessageSnippet(replying, l10n),
          replyToSenderName: replying == null
              ? null
              : resolveMessageSenderName(replying, membersByUid, l10n),
        );
  }

  Future<void> _sendMedia(
    PickedMediaFile media,
    Map<String, GroupMember> membersByUid,
  ) async {
    final session = ref.read(appSessionProvider);
    final groupId = session.activeGroupId;
    final uid = session.uid;
    if (groupId == null || uid == null) {
      return;
    }
    final replying = _replyingTo;
    final l10n = context.l10n;
    setState(() {
      _replyingTo = null;
      _actionError = null;
    });
    await ref
        .read(chatTimelineProvider(widget.chatId).notifier)
        .sendMediaWithStatus(
          groupId: groupId,
          senderId: uid,
          senderDisplayName: session.profile?.displayName ?? '',
          media: media,
          replyToMessageId: replying?.id,
          replyToPreview: replying == null
              ? null
              : buildMessageSnippet(replying, l10n),
          replyToSenderName: replying == null
              ? null
              : resolveMessageSenderName(replying, membersByUid, l10n),
        );
  }

  Future<void> _saveEdit(ChatMessage message, String newText) {
    final groupId = ref.read(appSessionProvider).activeGroupId;
    if (groupId == null) {
      return Future<void>.value();
    }
    return _runMutation(() async {
      await ref
          .read(chatActionsProvider.notifier)
          .editMessage(
            groupId: groupId,
            chatId: widget.chatId,
            messageId: message.id,
            newText: newText,
          );
      if (mounted) {
        _composerController.clear();
        setState(() => _editingMessage = null);
      }
    }, debugCode: 'edit-message');
  }

  Future<void> _toggleReaction(
    ChatMessage message,
    String emoji,
    bool currentlyReacted,
  ) {
    final session = ref.read(appSessionProvider);
    final groupId = session.activeGroupId;
    final uid = session.uid;
    if (groupId == null || uid == null) {
      return Future<void>.value();
    }
    return _runMutation(
      () => ref
          .read(chatActionsProvider.notifier)
          .toggleReaction(
            groupId: groupId,
            chatId: widget.chatId,
            messageId: message.id,
            emoji: emoji,
            uid: uid,
            add: !currentlyReacted,
          ),
      debugCode: 'react-message',
    );
  }

  Future<void> _confirmAndDelete(ChatMessage message) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.chatMessageDeleteConfirmTitle),
        content: Text(l10n.chatMessageDeleteConfirmBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const Key('chat-delete-confirm-button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final groupId = ref.read(appSessionProvider).activeGroupId;
    if (groupId == null) {
      return;
    }
    await _runMutation(
      () => ref
          .read(chatActionsProvider.notifier)
          .deleteMessage(
            groupId: groupId,
            chatId: widget.chatId,
            messageId: message.id,
            mediaStoragePath: message.mediaStoragePath,
          ),
      debugCode: 'delete-message',
    );
  }

  Future<void> _setPinnedMessage({
    required String? nextMessageId,
    required String? previousPinnedMessageId,
  }) {
    final groupId = ref.read(appSessionProvider).activeGroupId;
    if (groupId == null) {
      return Future<void>.value();
    }
    return _runMutation(
      () => ref
          .read(chatActionsProvider.notifier)
          .setPinnedMessage(
            groupId: groupId,
            chatId: widget.chatId,
            messageId: nextMessageId,
            previousPinnedMessageId: previousPinnedMessageId,
          ),
      debugCode: 'pin-message',
    );
  }

  Future<void> _handleMessageActions({
    required ChatMessage message,
    required ChatRoom? room,
    required String currentUid,
    required bool isGroupAdmin,
  }) async {
    final isPinned = room?.pinnedMessageId == message.id || message.isPinned;
    final action = await showChatMessageActionsSheet(
      context,
      message: message,
      room: room,
      currentUid: currentUid,
      isGroupAdmin: isGroupAdmin,
      isPinned: isPinned,
    );
    if (!mounted || action == null) {
      return;
    }
    switch (action) {
      case ChatMessageReactAction(:final emoji):
        await _toggleReaction(
          message,
          emoji,
          message.hasReacted(emoji, currentUid),
        );
      case ChatMessageReplyAction():
        setState(() {
          _editingMessage = null;
          _replyingTo = message;
        });
      case ChatMessageEditAction():
        _composerController.text = message.text;
        _composerController.selection = TextSelection.collapsed(
          offset: message.text.length,
        );
        setState(() {
          _replyingTo = null;
          _editingMessage = message;
        });
      case ChatMessageDeleteAction():
        await _confirmAndDelete(message);
      case ChatMessagePinToggleAction():
        await _setPinnedMessage(
          nextMessageId: isPinned ? null : message.id,
          previousPinnedMessageId: room?.pinnedMessageId,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final session = ref.watch(appSessionProvider);
    final currentUid = session.uid ?? '';
    final groupId = session.activeGroupId ?? '';
    final room = ref.watch(chatRoomStreamProvider(widget.chatId)).asData?.value;
    final messagesAsync = ref.watch(chatLatestMessagesProvider(widget.chatId));
    final timelineState = ref.watch(chatTimelineProvider(widget.chatId));
    final members =
        ref.watch(activeGroupMembersProvider).asData?.value ??
        const <GroupMember>[];
    final group = ref.watch(activeGroupProvider).asData?.value;

    final membersByUid = <String, GroupMember>{
      for (final member in members) member.uid: member,
    };
    final isGroupAdmin = membersByUid[currentUid]?.isAdmin ?? false;
    final isGroupChat =
        room?.isGroup ?? (widget.chatId == AppConstants.groupMainChatId);
    final peerUid = room?.peerUidFor(currentUid);
    final peerMember = peerUid == null ? null : membersByUid[peerUid];
    final headerTitle = isGroupChat
        ? ((group?.name.trim().isNotEmpty ?? false)
              ? group!.name
              : l10n.chatGroupMainTitle)
        : ((peerMember?.displayName.trim().isNotEmpty ?? false)
              ? peerMember!.displayName
              : (room?.title?.trim().isNotEmpty ?? false)
              ? room!.title!
              : l10n.chatPrivateSectionTitle);

    final latestPage = messagesAsync.asData?.value;
    final mergedMessages = latestPage == null
        ? const <ChatMessage>[]
        : timelineState.mergeMessages(latestPage.items);

    if (mergedMessages.isNotEmpty) {
      _scheduleMarkUnread(
        messages: mergedMessages,
        groupId: groupId,
        currentUid: currentUid,
      );
    }

    final pinnedId = room?.pinnedMessageId;
    final pinnedMessage = (pinnedId == null || pinnedId.isEmpty)
        ? null
        : mergedMessages.where((m) => m.id == pinnedId).firstOrNull;
    final hasMoreOlder = timelineState.olderMessages.isEmpty
        ? (latestPage?.hasMore ?? false)
        : timelineState.hasMoreOlder;
    final canLoadOlder =
        hasMoreOlder &&
        (timelineState.olderCursor ?? latestPage?.nextCursor) != null;

    final content = Column(
      children: <Widget>[
        ChatRoomHeader(
          title: headerTitle,
          photoUrl: isGroupChat ? group?.photoUrl : peerMember?.photoUrl,
          isGroup: isGroupChat,
          onBack: _navigateBack,
        ),
        if (pinnedId != null && pinnedId.isNotEmpty)
          ChatPinnedBanner(
            pinnedMessageId: pinnedId,
            pinnedMessage: pinnedMessage,
            membersByUid: membersByUid,
            onUnpin: () => unawaited(
              _setPinnedMessage(
                nextMessageId: null,
                previousPinnedMessageId: pinnedId,
              ),
            ),
          ),
        if (_actionError != null)
          ChatRoomErrorBanner(
            failure: _actionError!,
            onDismiss: () => setState(() => _actionError = null),
          ),
        Expanded(
          child: ChatTimelineView(
            scrollController: _scrollController,
            messagesAsync: messagesAsync,
            timelineState: timelineState,
            mergedMessages: mergedMessages,
            canLoadOlder: canLoadOlder,
            currentUid: currentUid,
            isGroupChat: isGroupChat,
            isGroupAdmin: isGroupAdmin,
            membersByUid: membersByUid,
            onRetryStream: () {
              ref.invalidate(chatLatestMessagesProvider(widget.chatId));
              ref.invalidate(chatRoomStreamProvider(widget.chatId));
            },
            onLoadOlder: () => unawaited(
              ref
                  .read(chatTimelineProvider(widget.chatId).notifier)
                  .loadOlderMessages(
                    groupId: groupId,
                    initialCursor: latestPage?.nextCursor,
                  ),
            ),
            onRetryPending: (localId) => unawaited(
              ref
                  .read(chatTimelineProvider(widget.chatId).notifier)
                  .retryPendingMessage(localId),
            ),
            onDismissPending: (localId) => ref
                .read(chatTimelineProvider(widget.chatId).notifier)
                .dismissPendingMessage(localId),
            onMessageLongPress: (msg) => unawaited(
              _handleMessageActions(
                message: msg,
                room: room,
                currentUid: currentUid,
                isGroupAdmin: isGroupAdmin,
              ),
            ),
            onToggleReaction: (msg, emoji, reacted) =>
                unawaited(_toggleReaction(msg, emoji, reacted)),
          ),
        ),
        ChatComposer(
          controller: _composerController,
          isGroupChat: isGroupChat,
          replyingTo: _replyingTo,
          replyingSenderName: _replyingTo == null
              ? null
              : resolveMessageSenderName(_replyingTo!, membersByUid, l10n),
          editingMessage: _editingMessage,
          onCancelReply: () => setState(() => _replyingTo = null),
          onCancelEdit: () {
            _composerController.clear();
            setState(() => _editingMessage = null);
          },
          onSendText: (text) => _sendText(text, membersByUid),
          onSaveEdit: _saveEdit,
          onMediaPicked: (media) => _sendMedia(media, membersByUid),
          onOpenCreatePoll: () =>
              unawaited(showCreatePollSheet(context, chatId: widget.chatId)),
          onError: (failure) {
            if (mounted) {
              setState(() => _actionError = failure);
            }
          },
        ),
      ],
    );

    if (Scaffold.maybeOf(context) == null) {
      return Scaffold(body: SafeArea(child: content));
    }
    return content;
  }
}
