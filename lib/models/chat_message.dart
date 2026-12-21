import 'package:flutter/foundation.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Content type of a message under `groups/{groupId}/chats/{chatId}/messages`.
enum ChatMessageType {
  text('text'),
  image('image'),
  video('video'),
  audio('audio'),
  poll('poll');

  const ChatMessageType(this.value);

  final String value;

  static ChatMessageType fromValue(String? raw) {
    return switch (raw) {
      'text' => ChatMessageType.text,
      'image' => ChatMessageType.image,
      'video' => ChatMessageType.video,
      'audio' => ChatMessageType.audio,
      'poll' => ChatMessageType.poll,
      _ => throw FormatException('Invalid ChatMessageType "$raw".'),
    };
  }
}

/// Client-side delivery state for optimistic messages and retry (CHAT-6).
enum MessageSendStatus { sending, sent, failed }

/// Immutable chat message stored at
/// `groups/{groupId}/chats/{chatId}/messages/{messageId}` (CHAT-2..CHAT-6).
@immutable
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.chatId,
    required this.groupId,
    required this.senderId,
    required this.senderDisplayName,
    required this.type,
    this.text = '',
    this.mediaUrl,
    this.mediaStoragePath,
    this.mediaMimeType,
    this.mediaSizeBytes,
    this.audioDurationSeconds,
    this.pollId,
    this.replyToMessageId,
    this.replyToPreview,
    this.replyToSenderName,
    Map<String, List<String>> reactions = const <String, List<String>>{},
    Map<String, DateTime> readBy = const <String, DateTime>{},
    this.isPinned = false,
    this.isEdited = false,
    this.isDeleted = false,
    this.isAnonymized = false,
    required this.createdAt,
    required this.updatedAt,
  }) : reactions = Map<String, List<String>>.unmodifiable(
         reactions.map(
           (emoji, uids) => MapEntry(emoji, List<String>.unmodifiable(uids)),
         ),
       ),
       readBy = Map<String, DateTime>.unmodifiable(
         readBy.map((uid, at) => MapEntry(uid, at.toUtc())),
       );

  factory ChatMessage.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackChatId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final chatId = (map['chatId'] as String?) ?? fallbackChatId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final senderId = map['senderId'] as String?;
    if (id == null ||
        id.isEmpty ||
        chatId == null ||
        chatId.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        senderId == null ||
        senderId.isEmpty) {
      throw const FormatException(
        'ChatMessage is missing required identifier fields.',
      );
    }

    final parsedReactions = <String, List<String>>{};
    final rawReactions = map['reactions'];
    if (rawReactions is Map<Object?, Object?>) {
      for (final entry in rawReactions.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String && key.isNotEmpty && value is List<Object?>) {
          final uids = value.whereType<String>().toList(growable: false);
          if (uids.isNotEmpty) {
            parsedReactions[key] = uids;
          }
        }
      }
    }

    final parsedReadBy = <String, DateTime>{};
    final rawReadBy = map['readBy'];
    if (rawReadBy is Map<Object?, Object?>) {
      for (final entry in rawReadBy.entries) {
        final key = entry.key;
        final parsedAt = tryParseUtcDateTime(entry.value);
        if (key is String && key.isNotEmpty && parsedAt != null) {
          parsedReadBy[key] = parsedAt;
        }
      }
    }

    final createdAt = parseUtcDateTime(
      map['createdAt'],
      fieldName: 'createdAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? createdAt;

    return ChatMessage(
      id: id,
      chatId: chatId,
      groupId: groupId,
      senderId: senderId,
      senderDisplayName: map['senderDisplayName'] as String? ?? '',
      type: ChatMessageType.fromValue(map['type'] as String?),
      text: map['text'] as String? ?? '',
      mediaUrl: map['mediaUrl'] as String?,
      mediaStoragePath: map['mediaStoragePath'] as String?,
      mediaMimeType: map['mediaMimeType'] as String?,
      mediaSizeBytes: (map['mediaSizeBytes'] as num?)?.toInt(),
      audioDurationSeconds: (map['audioDurationSeconds'] as num?)?.toInt(),
      pollId: map['pollId'] as String?,
      replyToMessageId: map['replyToMessageId'] as String?,
      replyToPreview: map['replyToPreview'] as String?,
      replyToSenderName: map['replyToSenderName'] as String?,
      reactions: parsedReactions,
      readBy: parsedReadBy,
      isPinned: map['isPinned'] == true,
      isEdited: map['isEdited'] == true,
      isDeleted: map['isDeleted'] == true,
      isAnonymized: map['isAnonymized'] == true,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String chatId;
  final String groupId;
  final String senderId;
  final String senderDisplayName;
  final ChatMessageType type;
  final String text;
  final String? mediaUrl;
  final String? mediaStoragePath;
  final String? mediaMimeType;
  final int? mediaSizeBytes;
  final int? audioDurationSeconds;
  final String? pollId;
  final String? replyToMessageId;
  final String? replyToPreview;
  final String? replyToSenderName;
  final Map<String, List<String>> reactions;
  final Map<String, DateTime> readBy;
  final bool isPinned;
  final bool isEdited;
  final bool isDeleted;
  final bool isAnonymized;
  final DateTime createdAt;
  final DateTime updatedAt;

  DateTime get localCreatedAt => createdAt.toLocal();
  DateTime get localUpdatedAt => updatedAt.toLocal();
  bool get hasReply => replyToMessageId != null && replyToMessageId!.isNotEmpty;
  bool get hasMedia => mediaUrl != null && mediaUrl!.isNotEmpty;
  bool isReadBy(String uid) => readBy.containsKey(uid);
  int get readByOthersCount =>
      readBy.keys.where((uid) => uid != senderId).length;
  bool hasReacted(String emoji, String uid) =>
      reactions[emoji]?.contains(uid) ?? false;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'chatId': chatId,
      'groupId': groupId,
      'senderId': senderId,
      'senderDisplayName': senderDisplayName,
      'type': type.value,
      'text': text,
      'mediaUrl': mediaUrl,
      'mediaStoragePath': mediaStoragePath,
      'mediaMimeType': mediaMimeType,
      'mediaSizeBytes': mediaSizeBytes,
      'audioDurationSeconds': audioDurationSeconds,
      'pollId': pollId,
      'replyToMessageId': replyToMessageId,
      'replyToPreview': replyToPreview,
      'replyToSenderName': replyToSenderName,
      'reactions': reactions,
      'readBy': readBy.map((uid, at) => MapEntry(uid, toUtcTimestamp(at))),
      'isPinned': isPinned,
      'isEdited': isEdited,
      'isDeleted': isDeleted,
      'isAnonymized': isAnonymized,
      'createdAt': toUtcTimestamp(createdAt),
      'updatedAt': toUtcTimestamp(updatedAt),
    };
  }

  ChatMessage copyWith({
    String? id,
    String? chatId,
    String? groupId,
    String? senderId,
    String? senderDisplayName,
    ChatMessageType? type,
    String? text,
    String? mediaUrl,
    bool clearMedia = false,
    String? mediaStoragePath,
    String? mediaMimeType,
    int? mediaSizeBytes,
    int? audioDurationSeconds,
    String? pollId,
    String? replyToMessageId,
    String? replyToPreview,
    String? replyToSenderName,
    Map<String, List<String>>? reactions,
    Map<String, DateTime>? readBy,
    bool? isPinned,
    bool? isEdited,
    bool? isDeleted,
    bool? isAnonymized,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      groupId: groupId ?? this.groupId,
      senderId: senderId ?? this.senderId,
      senderDisplayName: senderDisplayName ?? this.senderDisplayName,
      type: type ?? this.type,
      text: text ?? this.text,
      mediaUrl: clearMedia ? null : (mediaUrl ?? this.mediaUrl),
      mediaStoragePath: clearMedia
          ? null
          : (mediaStoragePath ?? this.mediaStoragePath),
      mediaMimeType: clearMedia ? null : (mediaMimeType ?? this.mediaMimeType),
      mediaSizeBytes: clearMedia
          ? null
          : (mediaSizeBytes ?? this.mediaSizeBytes),
      audioDurationSeconds: clearMedia
          ? null
          : (audioDurationSeconds ?? this.audioDurationSeconds),
      pollId: pollId ?? this.pollId,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      replyToPreview: replyToPreview ?? this.replyToPreview,
      replyToSenderName: replyToSenderName ?? this.replyToSenderName,
      reactions: reactions ?? this.reactions,
      readBy: readBy ?? this.readBy,
      isPinned: isPinned ?? this.isPinned,
      isEdited: isEdited ?? this.isEdited,
      isDeleted: isDeleted ?? this.isDeleted,
      isAnonymized: isAnonymized ?? this.isAnonymized,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ChatMessage &&
            id == other.id &&
            chatId == other.chatId &&
            groupId == other.groupId &&
            senderId == other.senderId &&
            senderDisplayName == other.senderDisplayName &&
            type == other.type &&
            text == other.text &&
            mediaUrl == other.mediaUrl &&
            mediaStoragePath == other.mediaStoragePath &&
            mediaMimeType == other.mediaMimeType &&
            mediaSizeBytes == other.mediaSizeBytes &&
            audioDurationSeconds == other.audioDurationSeconds &&
            pollId == other.pollId &&
            replyToMessageId == other.replyToMessageId &&
            replyToPreview == other.replyToPreview &&
            replyToSenderName == other.replyToSenderName &&
            _reactionsEqual(reactions, other.reactions) &&
            mapEquals(readBy, other.readBy) &&
            isPinned == other.isPinned &&
            isEdited == other.isEdited &&
            isDeleted == other.isDeleted &&
            isAnonymized == other.isAnonymized &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    id,
    chatId,
    groupId,
    senderId,
    senderDisplayName,
    type,
    text,
    mediaUrl,
    mediaStoragePath,
    mediaMimeType,
    mediaSizeBytes,
    audioDurationSeconds,
    pollId,
    replyToMessageId,
    replyToPreview,
    replyToSenderName,
    Object.hashAll(
      reactions.entries.map((e) => Object.hash(e.key, Object.hashAll(e.value))),
    ),
    Object.hashAll(readBy.entries.map((e) => Object.hash(e.key, e.value))),
    isPinned,
    isEdited,
    isDeleted,
    isAnonymized,
    createdAt,
    updatedAt,
  ]);

  @override
  String toString() =>
      'ChatMessage(id: $id, chatId: $chatId, type: ${type.value}, deleted: $isDeleted)';

  static bool _reactionsEqual(
    Map<String, List<String>> a,
    Map<String, List<String>> b,
  ) {
    if (a.length != b.length) {
      return false;
    }
    for (final entry in a.entries) {
      final otherList = b[entry.key];
      if (otherList == null || !listEquals(entry.value, otherList)) {
        return false;
      }
    }
    return true;
  }
}

/// Client-local pending/failed message used to render send status and retry
/// failed sends cleanly (CHAT-6).
@immutable
class PendingChatMessage {
  const PendingChatMessage({
    required this.localId,
    required this.chatId,
    required this.groupId,
    required this.senderId,
    required this.senderDisplayName,
    required this.type,
    this.text = '',
    this.replyToMessageId,
    this.replyToPreview,
    this.replyToSenderName,
    this.mediaBytes,
    this.mediaFileName,
    this.mediaMimeType,
    this.audioDurationSeconds,
    required this.status,
    this.failure,
    required this.createdAt,
  });

  final String localId;
  final String chatId;
  final String groupId;
  final String senderId;
  final String senderDisplayName;
  final ChatMessageType type;
  final String text;
  final String? replyToMessageId;
  final String? replyToPreview;
  final String? replyToSenderName;
  final Uint8List? mediaBytes;
  final String? mediaFileName;
  final String? mediaMimeType;
  final int? audioDurationSeconds;
  final MessageSendStatus status;
  final AppFailure? failure;
  final DateTime createdAt;

  bool get isSending => status == MessageSendStatus.sending;
  bool get isFailed => status == MessageSendStatus.failed;
  bool get isSent => status == MessageSendStatus.sent;

  PendingChatMessage copyWith({
    MessageSendStatus? status,
    AppFailure? failure,
    bool clearFailure = false,
  }) {
    return PendingChatMessage(
      localId: localId,
      chatId: chatId,
      groupId: groupId,
      senderId: senderId,
      senderDisplayName: senderDisplayName,
      type: type,
      text: text,
      replyToMessageId: replyToMessageId,
      replyToPreview: replyToPreview,
      replyToSenderName: replyToSenderName,
      mediaBytes: mediaBytes,
      mediaFileName: mediaFileName,
      mediaMimeType: mediaMimeType,
      audioDurationSeconds: audioDurationSeconds,
      status: status ?? this.status,
      failure: clearFailure ? null : (failure ?? this.failure),
      createdAt: createdAt,
    );
  }

  /// Converts this optimistic entry into a [ChatMessage] for unified timeline
  /// rendering while upload/write is in flight or failed.
  ChatMessage toOptimisticMessage() {
    return ChatMessage(
      id: localId,
      chatId: chatId,
      groupId: groupId,
      senderId: senderId,
      senderDisplayName: senderDisplayName,
      type: type,
      text: text,
      mediaMimeType: mediaMimeType,
      mediaSizeBytes: mediaBytes?.length,
      audioDurationSeconds: audioDurationSeconds,
      replyToMessageId: replyToMessageId,
      replyToPreview: replyToPreview,
      replyToSenderName: replyToSenderName,
      createdAt: createdAt.toUtc(),
      updatedAt: createdAt.toUtc(),
    );
  }

  @override
  String toString() =>
      'PendingChatMessage(localId: $localId, type: ${type.value}, status: $status)';
}
