import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Chat room visibility type under `groups/{groupId}/chats/{chatId}` (CHAT-1).
enum ChatRoomType {
  group('group'),
  private('private');

  const ChatRoomType(this.value);

  final String value;

  static ChatRoomType fromValue(String? raw) {
    return switch (raw) {
      'group' => ChatRoomType.group,
      'private' => ChatRoomType.private,
      _ => throw FormatException('Invalid ChatRoomType "$raw".'),
    };
  }
}

/// Returns the deterministically sorted two-element participant list for a 1:1
/// private chat between [uidA] and [uidB].
List<String> sortedPrivateChatParticipants(String uidA, String uidB) {
  final a = uidA.trim();
  final b = uidB.trim();
  if (a.isEmpty || b.isEmpty) {
    throw const FormatException(
      'Private chat participant UIDs cannot be empty.',
    );
  }
  if (a == b) {
    throw const FormatException('Private chat requires two distinct members.');
  }
  return a.compareTo(b) <= 0 ? <String>[a, b] : <String>[b, a];
}

/// Builds the deterministic document ID `dm_<sortedUid1>_<sortedUid2>` for a
/// private 1:1 chat (aligned with Cloud Functions and Firestore Security Rules).
String buildPrivateChatId(String uidA, String uidB) {
  final sorted = sortedPrivateChatParticipants(uidA, uidB);
  return 'dm_${sorted[0]}_${sorted[1]}';
}

/// Immutable chat room metadata stored at `groups/{groupId}/chats/{chatId}`.
@immutable
class ChatRoom {
  ChatRoom({
    required this.id,
    required this.groupId,
    required this.type,
    required List<String> participantIds,
    this.title,
    this.lastMessagePreview,
    this.lastMessageAt,
    this.lastMessageSenderId,
    this.pinnedMessageId,
    required this.createdAt,
    required this.updatedAt,
  }) : participantIds = List<String>.unmodifiable(participantIds);

  factory ChatRoom.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    if (id == null || id.isEmpty || groupId == null || groupId.isEmpty) {
      throw const FormatException(
        'ChatRoom requires non-empty "id" and "groupId".',
      );
    }

    final rawParticipants = map['participantIds'];
    final participants = rawParticipants is List<Object?>
        ? rawParticipants.whereType<String>().toList(growable: false)
        : const <String>[];

    return ChatRoom(
      id: id,
      groupId: groupId,
      type: ChatRoomType.fromValue(map['type'] as String?),
      participantIds: participants,
      title: map['title'] as String?,
      lastMessagePreview: map['lastMessagePreview'] as String?,
      lastMessageAt: tryParseUtcDateTime(map['lastMessageAt']),
      lastMessageSenderId: map['lastMessageSenderId'] as String?,
      pinnedMessageId: map['pinnedMessageId'] as String?,
      createdAt: parseUtcDateTime(map['createdAt'], fieldName: 'createdAt'),
      updatedAt: parseUtcDateTime(map['updatedAt'], fieldName: 'updatedAt'),
    );
  }

  final String id;
  final String groupId;
  final ChatRoomType type;
  final List<String> participantIds;
  final String? title;
  final String? lastMessagePreview;
  final DateTime? lastMessageAt;
  final String? lastMessageSenderId;
  final String? pinnedMessageId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isGroup => type == ChatRoomType.group;
  bool get isPrivate => type == ChatRoomType.private;

  /// Returns the other participant's UID for private 1:1 chats, or `null`.
  String? peerUidFor(String currentUid) {
    if (!isPrivate) {
      return null;
    }
    for (final uid in participantIds) {
      if (uid != currentUid) {
        return uid;
      }
    }
    return null;
  }

  DateTime? get localLastMessageAt => lastMessageAt?.toLocal();

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'groupId': groupId,
      'type': type.value,
      'participantIds': participantIds,
      'title': title,
      'lastMessagePreview': lastMessagePreview,
      'lastMessageAt': lastMessageAt == null
          ? null
          : toUtcTimestamp(lastMessageAt!),
      'lastMessageSenderId': lastMessageSenderId,
      'pinnedMessageId': pinnedMessageId,
      'createdAt': toUtcTimestamp(createdAt),
      'updatedAt': toUtcTimestamp(updatedAt),
    };
  }

  ChatRoom copyWith({
    String? id,
    String? groupId,
    ChatRoomType? type,
    List<String>? participantIds,
    String? title,
    bool clearTitle = false,
    String? lastMessagePreview,
    bool clearLastMessagePreview = false,
    DateTime? lastMessageAt,
    bool clearLastMessageAt = false,
    String? lastMessageSenderId,
    bool clearLastMessageSenderId = false,
    String? pinnedMessageId,
    bool clearPinnedMessageId = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChatRoom(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      type: type ?? this.type,
      participantIds: participantIds ?? this.participantIds,
      title: clearTitle ? null : (title ?? this.title),
      lastMessagePreview: clearLastMessagePreview
          ? null
          : (lastMessagePreview ?? this.lastMessagePreview),
      lastMessageAt: clearLastMessageAt
          ? null
          : (lastMessageAt ?? this.lastMessageAt),
      lastMessageSenderId: clearLastMessageSenderId
          ? null
          : (lastMessageSenderId ?? this.lastMessageSenderId),
      pinnedMessageId: clearPinnedMessageId
          ? null
          : (pinnedMessageId ?? this.pinnedMessageId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ChatRoom &&
            id == other.id &&
            groupId == other.groupId &&
            type == other.type &&
            listEquals(participantIds, other.participantIds) &&
            title == other.title &&
            lastMessagePreview == other.lastMessagePreview &&
            lastMessageAt == other.lastMessageAt &&
            lastMessageSenderId == other.lastMessageSenderId &&
            pinnedMessageId == other.pinnedMessageId &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    type,
    Object.hashAll(participantIds),
    title,
    lastMessagePreview,
    lastMessageAt,
    lastMessageSenderId,
    pinnedMessageId,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'ChatRoom(id: $id, type: ${type.value}, participants: ${participantIds.length})';
}
