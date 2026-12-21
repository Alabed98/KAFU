import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/repositories/chat_repository.dart';
import 'package:kafu/services/chat_service.dart';
import 'package:kafu/services/media_service.dart';

/// Low-level chat service provider.
final chatServiceProvider = Provider<ChatService>((ref) => ChatService());

/// Shared chat repository provider (`CHAT-1..CHAT-6`, ADR-013).
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(
    chatService: ref.watch(chatServiceProvider),
    storageService: ref.watch(storageServiceProvider),
  );
});

/// Streams the active group's main chat (`group_main`).
final activeGroupMainChatProvider = StreamProvider.autoDispose<ChatRoom?>((
  ref,
) {
  final groupId = ref.watch(
    appSessionProvider.select((session) => session.activeGroupId),
  );
  if (groupId == null || groupId.isEmpty) {
    return Stream<ChatRoom?>.value(null);
  }
  return ref
      .watch(chatRepositoryProvider)
      .watchChatRoom(groupId: groupId, chatId: AppConstants.groupMainChatId);
});

/// Streams all private 1:1 chats of the signed-in member in the active group.
final activePrivateChatsProvider = StreamProvider.autoDispose<List<ChatRoom>>((
  ref,
) {
  final groupId = ref.watch(
    appSessionProvider.select((session) => session.activeGroupId),
  );
  final uid = ref.watch(appSessionProvider.select((session) => session.uid));
  if (groupId == null || groupId.isEmpty || uid == null || uid.isEmpty) {
    return Stream<List<ChatRoom>>.value(const <ChatRoom>[]);
  }
  return ref
      .watch(chatRepositoryProvider)
      .watchPrivateChats(groupId: groupId, currentUid: uid);
});

/// Streams metadata for a specific [chatId] in the active group.
final chatRoomStreamProvider = StreamProvider.autoDispose
    .family<ChatRoom?, String>((ref, chatId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<ChatRoom?>.value(null);
      }
      return ref
          .watch(chatRepositoryProvider)
          .watchChatRoom(groupId: groupId, chatId: chatId);
    });

/// Streams the latest page of messages for [chatId] in the active group.
final chatLatestMessagesProvider = StreamProvider.autoDispose
    .family<PagedResult<ChatMessage>, String>((ref, chatId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<PagedResult<ChatMessage>>.value(
          const PagedResult<ChatMessage>(
            items: <ChatMessage>[],
            hasMore: false,
          ),
        );
      }
      return ref
          .watch(chatRepositoryProvider)
          .watchLatestMessages(groupId: groupId, chatId: chatId);
    });

/// Client-side state for older paginated chat messages and optimistic
/// sending/failed messages (`CHAT-6`).
@immutable
class ChatTimelineState {
  ChatTimelineState({
    List<ChatMessage> olderMessages = const <ChatMessage>[],
    this.olderCursor,
    this.hasMoreOlder = true,
    this.isLoadingOlder = false,
    this.olderLoadError,
    List<PendingChatMessage> pendingMessages = const <PendingChatMessage>[],
  }) : olderMessages = List<ChatMessage>.unmodifiable(olderMessages),
       pendingMessages = List<PendingChatMessage>.unmodifiable(pendingMessages);

  final List<ChatMessage> olderMessages;
  final Object? olderCursor;
  final bool hasMoreOlder;
  final bool isLoadingOlder;
  final AppFailure? olderLoadError;
  final List<PendingChatMessage> pendingMessages;

  /// Merges the real-time [latestFromStream] page with paginated
  /// [olderMessages], deduplicating by message ID and sorting newest first.
  List<ChatMessage> mergeMessages(List<ChatMessage> latestFromStream) {
    final byId = <String, ChatMessage>{};
    for (final msg in olderMessages) {
      byId[msg.id] = msg;
    }
    for (final msg in latestFromStream) {
      byId[msg.id] = msg;
    }
    final merged = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<ChatMessage>.unmodifiable(merged);
  }

  ChatTimelineState copyWith({
    List<ChatMessage>? olderMessages,
    Object? olderCursor,
    bool clearOlderCursor = false,
    bool? hasMoreOlder,
    bool? isLoadingOlder,
    AppFailure? olderLoadError,
    bool clearOlderLoadError = false,
    List<PendingChatMessage>? pendingMessages,
  }) {
    return ChatTimelineState(
      olderMessages: olderMessages ?? this.olderMessages,
      olderCursor: clearOlderCursor ? null : (olderCursor ?? this.olderCursor),
      hasMoreOlder: hasMoreOlder ?? this.hasMoreOlder,
      isLoadingOlder: isLoadingOlder ?? this.isLoadingOlder,
      olderLoadError: clearOlderLoadError
          ? null
          : (olderLoadError ?? this.olderLoadError),
      pendingMessages: pendingMessages ?? this.pendingMessages,
    );
  }
}

/// Manages cursor pagination for older messages and optimistic send/retry
/// lifecycles for a single chat room (`CHAT-6`).
class ChatTimelineController extends Notifier<ChatTimelineState> {
  ChatTimelineController(this.chatId);

  final String chatId;
  int _localCounter = 0;

  @override
  ChatTimelineState build() => ChatTimelineState();

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  String _nextLocalId() {
    _localCounter += 1;
    return 'pending_${DateTime.now().toUtc().microsecondsSinceEpoch}_$_localCounter';
  }

  /// Loads the next older page using [initialCursor] when no older page has
  /// been fetched yet, or [ChatTimelineState.olderCursor] afterwards.
  Future<void> loadOlderMessages({
    required String groupId,
    Object? initialCursor,
    int limit = AppConstants.defaultChatPageSize,
  }) async {
    if (state.isLoadingOlder || !state.hasMoreOlder) {
      return;
    }
    final cursor = state.olderCursor ?? initialCursor;
    if (cursor == null) {
      state = state.copyWith(hasMoreOlder: false);
      return;
    }

    state = state.copyWith(isLoadingOlder: true, clearOlderLoadError: true);
    try {
      final page = await _repository.fetchOlderMessages(
        groupId: groupId,
        chatId: chatId,
        cursor: cursor,
        limit: limit,
      );
      if (!ref.mounted) {
        return;
      }
      final existingIds = state.olderMessages.map((m) => m.id).toSet();
      final appended = <ChatMessage>[
        ...state.olderMessages,
        ...page.items.where((m) => !existingIds.contains(m.id)),
      ];
      state = state.copyWith(
        olderMessages: appended,
        olderCursor: page.nextCursor,
        hasMoreOlder: page.hasMore,
        isLoadingOlder: false,
      );
    } catch (error) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoadingOlder: false,
        olderLoadError: ChatRepository.mapError(error),
      );
    }
  }

  /// Optimistically adds a pending text message, sends it, and marks it
  /// [MessageSendStatus.failed] for one-tap retry on failure (`CHAT-6`).
  Future<void> sendTextWithStatus({
    required String groupId,
    required String senderId,
    required String senderDisplayName,
    required String text,
    String? replyToMessageId,
    String? replyToPreview,
    String? replyToSenderName,
  }) async {
    final pending = PendingChatMessage(
      localId: _nextLocalId(),
      chatId: chatId,
      groupId: groupId,
      senderId: senderId,
      senderDisplayName: senderDisplayName,
      type: ChatMessageType.text,
      text: text.trim(),
      replyToMessageId: replyToMessageId,
      replyToPreview: replyToPreview,
      replyToSenderName: replyToSenderName,
      status: MessageSendStatus.sending,
      createdAt: DateTime.now().toUtc(),
    );
    state = state.copyWith(
      pendingMessages: <PendingChatMessage>[pending, ...state.pendingMessages],
    );
    await _dispatchPending(pending);
  }

  /// Optimistically tracks a media upload/send with retry support (`CHAT-6`).
  Future<void> sendMediaWithStatus({
    required String groupId,
    required String senderId,
    required String senderDisplayName,
    required PickedMediaFile media,
    String caption = '',
    String? replyToMessageId,
    String? replyToPreview,
    String? replyToSenderName,
  }) async {
    final pending = PendingChatMessage(
      localId: _nextLocalId(),
      chatId: chatId,
      groupId: groupId,
      senderId: senderId,
      senderDisplayName: senderDisplayName,
      type: media.mediaType,
      text: caption.trim(),
      replyToMessageId: replyToMessageId,
      replyToPreview: replyToPreview,
      replyToSenderName: replyToSenderName,
      mediaBytes: media.bytes,
      mediaFileName: media.fileName,
      mediaMimeType: media.mimeType,
      audioDurationSeconds: media.durationSeconds,
      status: MessageSendStatus.sending,
      createdAt: DateTime.now().toUtc(),
    );
    state = state.copyWith(
      pendingMessages: <PendingChatMessage>[pending, ...state.pendingMessages],
    );
    await _dispatchPending(pending);
  }

  /// Retries a previously failed pending message by its [localId].
  Future<void> retryPendingMessage(String localId) async {
    final index = state.pendingMessages.indexWhere((m) => m.localId == localId);
    if (index < 0) {
      return;
    }
    final retrying = state.pendingMessages[index].copyWith(
      status: MessageSendStatus.sending,
      clearFailure: true,
    );
    final updated = List<PendingChatMessage>.of(state.pendingMessages);
    updated[index] = retrying;
    state = state.copyWith(pendingMessages: updated);
    await _dispatchPending(retrying);
  }

  /// Removes a failed pending message from the local queue.
  void dismissPendingMessage(String localId) {
    state = state.copyWith(
      pendingMessages: state.pendingMessages
          .where((m) => m.localId != localId)
          .toList(growable: false),
    );
  }

  Future<void> _dispatchPending(PendingChatMessage pending) async {
    try {
      if (pending.type == ChatMessageType.text) {
        await _repository.sendTextMessage(
          groupId: pending.groupId,
          chatId: pending.chatId,
          senderId: pending.senderId,
          senderDisplayName: pending.senderDisplayName,
          text: pending.text,
          replyToMessageId: pending.replyToMessageId,
          replyToPreview: pending.replyToPreview,
          replyToSenderName: pending.replyToSenderName,
        );
      } else {
        final bytes = pending.mediaBytes;
        final fileName = pending.mediaFileName;
        final mimeType = pending.mediaMimeType;
        if (bytes == null || fileName == null || mimeType == null) {
          throw const ValidationFailure(
            'Mediendaten konnten nicht erneut geladen werden.',
            debugCode: 'missing-pending-media',
          );
        }
        await _repository.sendMediaMessage(
          groupId: pending.groupId,
          chatId: pending.chatId,
          senderId: pending.senderId,
          senderDisplayName: pending.senderDisplayName,
          media: PickedMediaFile(
            bytes: bytes,
            fileName: fileName,
            mimeType: mimeType,
            mediaType: pending.type,
            durationSeconds: pending.audioDurationSeconds,
          ),
          caption: pending.text,
          replyToMessageId: pending.replyToMessageId,
          replyToPreview: pending.replyToPreview,
          replyToSenderName: pending.replyToSenderName,
        );
      }
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        pendingMessages: state.pendingMessages
            .where((m) => m.localId != pending.localId)
            .toList(growable: false),
      );
    } catch (error) {
      if (!ref.mounted) {
        return;
      }
      final failure = ChatRepository.mapError(error);
      state = state.copyWith(
        pendingMessages: state.pendingMessages
            .map(
              (m) => m.localId == pending.localId
                  ? m.copyWith(
                      status: MessageSendStatus.failed,
                      failure: failure,
                    )
                  : m,
            )
            .toList(growable: false),
      );
    }
  }
}

/// Shared timeline controller provider keyed by `chatId`.
final chatTimelineProvider = NotifierProvider.autoDispose
    .family<ChatTimelineController, ChatTimelineState, String>(
      ChatTimelineController.new,
    );

/// Controller handling chat room and message mutations (`CHAT-1..CHAT-6`).
class ChatActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  Future<T> _run<T>(Future<T> Function() action) async {
    state = const AsyncLoading<void>();
    try {
      final result = await action();
      if (ref.mounted) {
        state = const AsyncData<void>(null);
      }
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<void>(error, stackTrace);
      }
      rethrow;
    }
  }

  Future<String> ensureGroupChat(String groupId) =>
      _run(() => _repository.ensureGroupChat(groupId));

  Future<String> createOrGetPrivateChat({
    required String groupId,
    required String peerUid,
  }) => _run(
    () =>
        _repository.createOrGetPrivateChat(groupId: groupId, peerUid: peerUid),
  );

  Future<void> editMessage({
    required String groupId,
    required String chatId,
    required String messageId,
    required String newText,
  }) => _run(
    () => _repository.editMessage(
      groupId: groupId,
      chatId: chatId,
      messageId: messageId,
      newText: newText,
    ),
  );

  Future<void> deleteMessage({
    required String groupId,
    required String chatId,
    required String messageId,
    String? mediaStoragePath,
  }) => _run(
    () => _repository.deleteMessage(
      groupId: groupId,
      chatId: chatId,
      messageId: messageId,
      mediaStoragePath: mediaStoragePath,
    ),
  );

  Future<void> toggleReaction({
    required String groupId,
    required String chatId,
    required String messageId,
    required String emoji,
    required String uid,
    required bool add,
  }) => _run(
    () => _repository.toggleReaction(
      groupId: groupId,
      chatId: chatId,
      messageId: messageId,
      emoji: emoji,
      uid: uid,
      add: add,
    ),
  );

  Future<void> markMessageRead({
    required String groupId,
    required String chatId,
    required String messageId,
    required String uid,
  }) => _repository.markMessageRead(
    groupId: groupId,
    chatId: chatId,
    messageId: messageId,
    uid: uid,
  );

  Future<void> setPinnedMessage({
    required String groupId,
    required String chatId,
    required String? messageId,
    String? previousPinnedMessageId,
  }) => _run(
    () => _repository.setPinnedMessage(
      groupId: groupId,
      chatId: chatId,
      messageId: messageId,
      previousPinnedMessageId: previousPinnedMessageId,
    ),
  );
}

/// Shared provider for [ChatActionsController].
final chatActionsProvider =
    NotifierProvider<ChatActionsController, AsyncValue<void>>(
      ChatActionsController.new,
    );
