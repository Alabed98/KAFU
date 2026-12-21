import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/services/chat_service.dart';
import 'package:kafu/services/media_service.dart';
import 'package:kafu/services/storage_service.dart';

/// Shared repository for group and private chats (`CHAT-1..CHAT-6`, ADR-013).
class ChatRepository {
  const ChatRepository({
    required this._chatService,
    required this._storageService,
  });

  final ChatService _chatService;
  final StorageService _storageService;

  /// Validates a chat text message against length and emptiness rules.
  static String? validateMessageText(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Bitte gib eine Nachricht ein.';
    }
    if (trimmed.length > AppConstants.maxChatMessageLength) {
      return 'Eine Nachricht darf maximal ${AppConstants.maxChatMessageLength} Zeichen lang sein.';
    }
    return null;
  }

  /// Builds a concise single-line preview for `chats/{chatId}.lastMessagePreview`.
  static String buildChatPreview({
    required ChatMessageType type,
    String text = '',
  }) {
    final normalized = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final fallback = switch (type) {
      ChatMessageType.image => 'Bild',
      ChatMessageType.video => 'Video',
      ChatMessageType.audio => 'Sprachnachricht',
      ChatMessageType.poll => 'Umfrage',
      ChatMessageType.text => '',
    };
    final candidate = normalized.isEmpty ? fallback : normalized;
    if (candidate.length <= 120) {
      return candidate;
    }
    return '${candidate.substring(0, 117)}...';
  }

  /// Maps Firebase exceptions to typed, user-safe [AppFailure] instances.
  static AppFailure mapError(Object error) {
    if (error is AppFailure) {
      return error;
    }
    if (error is FirebaseFunctionsException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' => ForbiddenFailure(debugCode: code),
        'unavailable' || 'deadline-exceeded' => NetworkFailure(debugCode: code),
        'invalid-argument' => ValidationFailure(
          'Bitte prüfe deine Eingabe und versuche es erneut.',
          debugCode: code,
        ),
        _ => UnknownFailure(debugCode: code),
      };
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' ||
        'unauthorized' => ForbiddenFailure(debugCode: code),
        'unavailable' ||
        'network-request-failed' ||
        'deadline-exceeded' => NetworkFailure(debugCode: code),
        _ => UnknownFailure(debugCode: code),
      };
    }
    return const UnknownFailure(debugCode: 'chat-unexpected');
  }

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } catch (error) {
      throw mapError(error);
    }
  }

  Future<String> ensureGroupChat(String groupId) =>
      _guard(() => _chatService.ensureGroupChat(groupId));

  Future<String> createOrGetPrivateChat({
    required String groupId,
    required String peerUid,
  }) {
    if (peerUid.trim().isEmpty) {
      return Future<String>.error(
        const ValidationFailure(
          'Bitte wähle ein Gruppenmitglied für den Privatchat.',
          debugCode: 'empty-peer-uid',
        ),
      );
    }
    return _guard(
      () => _chatService.createOrGetPrivateChat(
        groupId: groupId,
        peerUid: peerUid.trim(),
      ),
    );
  }

  Stream<ChatRoom?> watchChatRoom({
    required String groupId,
    required String chatId,
  }) {
    return _chatService
        .watchChatRoom(groupId: groupId, chatId: chatId)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Stream<List<ChatRoom>> watchPrivateChats({
    required String groupId,
    required String currentUid,
  }) {
    return _chatService
        .watchPrivateChats(groupId: groupId, currentUid: currentUid)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Stream<PagedResult<ChatMessage>> watchLatestMessages({
    required String groupId,
    required String chatId,
    int limit = AppConstants.defaultChatPageSize,
  }) {
    return _chatService
        .watchLatestMessages(groupId: groupId, chatId: chatId, limit: limit)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Future<PagedResult<ChatMessage>> fetchOlderMessages({
    required String groupId,
    required String chatId,
    required Object cursor,
    int limit = AppConstants.defaultChatPageSize,
  }) {
    return _guard(
      () => _chatService.fetchOlderMessages(
        groupId: groupId,
        chatId: chatId,
        cursor: cursor,
        limit: limit,
      ),
    );
  }

  Future<ChatMessage> sendTextMessage({
    required String groupId,
    required String chatId,
    required String senderId,
    required String senderDisplayName,
    required String text,
    String? replyToMessageId,
    String? replyToPreview,
    String? replyToSenderName,
  }) {
    final validationError = validateMessageText(text);
    if (validationError != null) {
      return Future<ChatMessage>.error(
        ValidationFailure(validationError, debugCode: 'invalid-message-text'),
      );
    }
    final trimmed = text.trim();
    return _guard(() async {
      final messageId = _chatService.newMessageId(
        groupId: groupId,
        chatId: chatId,
      );
      return _chatService.sendMessage(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
        senderId: senderId,
        senderDisplayName: senderDisplayName,
        type: ChatMessageType.text,
        text: trimmed,
        replyToMessageId: replyToMessageId,
        replyToPreview: replyToPreview,
        replyToSenderName: replyToSenderName,
        chatPreview: buildChatPreview(
          type: ChatMessageType.text,
          text: trimmed,
        ),
      );
    });
  }

  /// Validates and uploads chat image/video/audio media, then writes the
  /// corresponding chat message document.
  Future<ChatMessage> sendMediaMessage({
    required String groupId,
    required String chatId,
    required String senderId,
    required String senderDisplayName,
    required PickedMediaFile media,
    String caption = '',
    String? replyToMessageId,
    String? replyToPreview,
    String? replyToSenderName,
  }) {
    final trimmedCaption = caption.trim();
    if (trimmedCaption.length > AppConstants.maxChatMessageLength) {
      return Future<ChatMessage>.error(
        const ValidationFailure(
          'Eine Nachricht darf maximal ${AppConstants.maxChatMessageLength} Zeichen lang sein.',
          debugCode: 'caption-too-long',
        ),
      );
    }
    return _guard(() async {
      final messageId = _chatService.newMessageId(
        groupId: groupId,
        chatId: chatId,
      );
      final uploaded = await _storageService.uploadChatMedia(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
        uploaderUid: senderId,
        mediaType: media.mediaType,
        bytes: media.bytes,
        fileName: media.fileName,
        contentType: media.mimeType,
        audioDurationSeconds: media.durationSeconds,
      );
      return _chatService.sendMessage(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
        senderId: senderId,
        senderDisplayName: senderDisplayName,
        type: media.mediaType,
        text: trimmedCaption,
        mediaUrl: uploaded.downloadUrl,
        mediaStoragePath: uploaded.storagePath,
        mediaMimeType: uploaded.mimeType,
        mediaSizeBytes: uploaded.sizeBytes,
        audioDurationSeconds: media.durationSeconds,
        replyToMessageId: replyToMessageId,
        replyToPreview: replyToPreview,
        replyToSenderName: replyToSenderName,
        chatPreview: buildChatPreview(
          type: media.mediaType,
          text: trimmedCaption,
        ),
      );
    });
  }

  /// Posts a chat message referencing a newly created [pollId].
  Future<ChatMessage> sendPollMessage({
    required String groupId,
    required String chatId,
    required String senderId,
    required String senderDisplayName,
    required String pollId,
    required String question,
  }) {
    final trimmedQuestion = question.trim();
    return _guard(() {
      final messageId = _chatService.newMessageId(
        groupId: groupId,
        chatId: chatId,
      );
      return _chatService.sendMessage(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
        senderId: senderId,
        senderDisplayName: senderDisplayName,
        type: ChatMessageType.poll,
        text: trimmedQuestion,
        pollId: pollId,
        chatPreview: buildChatPreview(
          type: ChatMessageType.poll,
          text: 'Umfrage: $trimmedQuestion',
        ),
      );
    });
  }

  Future<void> editMessage({
    required String groupId,
    required String chatId,
    required String messageId,
    required String newText,
  }) {
    final validationError = validateMessageText(newText);
    if (validationError != null) {
      return Future<void>.error(
        ValidationFailure(validationError, debugCode: 'invalid-message-text'),
      );
    }
    return _guard(
      () => _chatService.editMessage(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
        newText: newText.trim(),
      ),
    );
  }

  /// Soft-deletes a message and cleans up its Storage attachment when present.
  Future<void> deleteMessage({
    required String groupId,
    required String chatId,
    required String messageId,
    String? mediaStoragePath,
  }) {
    return _guard(() async {
      await _chatService.softDeleteMessage(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
      );
      if (mediaStoragePath != null && mediaStoragePath.trim().isNotEmpty) {
        await _storageService.deleteStoragePath(mediaStoragePath);
      }
    });
  }

  Future<void> toggleReaction({
    required String groupId,
    required String chatId,
    required String messageId,
    required String emoji,
    required String uid,
    required bool add,
  }) {
    final trimmedEmoji = emoji.trim();
    if (trimmedEmoji.isEmpty) {
      return Future<void>.error(
        const ValidationFailure(
          'Ungültige Reaktion.',
          debugCode: 'empty-reaction',
        ),
      );
    }
    return _guard(
      () => _chatService.toggleReaction(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
        emoji: trimmedEmoji,
        uid: uid,
        add: add,
      ),
    );
  }

  Future<void> markMessageRead({
    required String groupId,
    required String chatId,
    required String messageId,
    required String uid,
  }) {
    return _guard(
      () => _chatService.markMessageRead(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
        uid: uid,
      ),
    );
  }

  Future<void> setPinnedMessage({
    required String groupId,
    required String chatId,
    required String? messageId,
    String? previousPinnedMessageId,
  }) {
    return _guard(
      () => _chatService.setPinnedMessage(
        groupId: groupId,
        chatId: chatId,
        messageId: messageId,
        previousPinnedMessageId: previousPinnedMessageId,
      ),
    );
  }
}
