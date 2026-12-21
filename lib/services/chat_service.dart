import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/paged_result.dart';

/// Low-level Firebase service for group & private chats (`CHAT-1..CHAT-6`).
class ChatService {
  ChatService({this.firestore, this.functions});

  @visibleForTesting
  final FirebaseFirestore? firestore;
  @visibleForTesting
  final FirebaseFunctions? functions;

  T _requireInstance<T>(T? override, T Function() defaultResolver) {
    if (override != null) {
      return override;
    }
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }
    return defaultResolver();
  }

  FirebaseFirestore _db() =>
      _requireInstance(firestore, () => FirebaseFirestore.instance);

  FirebaseFunctions _fns() => _requireInstance(
    functions,
    () => FirebaseFunctions.instanceFor(region: AppConstants.firebaseRegion),
  );

  CollectionReference<Map<String, dynamic>> _chatsCol(String groupId) =>
      _db().collection('groups').doc(groupId).collection('chats');

  DocumentReference<Map<String, dynamic>> _chatDoc(
    String groupId,
    String chatId,
  ) => _chatsCol(groupId).doc(chatId);

  CollectionReference<Map<String, dynamic>> _messagesCol(
    String groupId,
    String chatId,
  ) => _chatDoc(groupId, chatId).collection('messages');

  /// Generates a fresh Firestore document ID for a message before media upload.
  String newMessageId({required String groupId, required String chatId}) =>
      _messagesCol(groupId, chatId).doc().id;

  /// Ensures `groups/{groupId}/chats/group_main` exists via EU callable
  /// `ensureGroupChat` and returns its chat ID.
  Future<String> ensureGroupChat(String groupId) async {
    final result = await _fns().httpsCallable('ensureGroupChat').call<dynamic>(
      <String, dynamic>{'groupId': groupId},
    );
    final data = _asMap(result.data);
    final chatId = data['chatId'];
    if (chatId is String && chatId.isNotEmpty) {
      return chatId;
    }
    return AppConstants.groupMainChatId;
  }

  /// Creates or returns the deterministic 1:1 private chat via EU callable
  /// `createOrGetPrivateChat`.
  Future<String> createOrGetPrivateChat({
    required String groupId,
    required String peerUid,
  }) async {
    final result = await _fns()
        .httpsCallable('createOrGetPrivateChat')
        .call<dynamic>(<String, dynamic>{
          'groupId': groupId,
          'peerUid': peerUid,
        });
    final data = _asMap(result.data);
    final chatId = data['chatId'];
    if (chatId is! String || chatId.isEmpty) {
      throw const FormatException(
        'createOrGetPrivateChat returned no valid chatId.',
      );
    }
    return chatId;
  }

  /// Streams metadata of a single chat room (`group_main` or `dm_*`).
  Stream<ChatRoom?> watchChatRoom({
    required String groupId,
    required String chatId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<ChatRoom?>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('chats')
        .doc(chatId)
        .snapshots()
        .map((snap) {
          final data = snap.data();
          if (!snap.exists || data == null) {
            return null;
          }
          return ChatRoom.fromMap(
            data,
            fallbackId: snap.id,
            fallbackGroupId: groupId,
          );
        });
  }

  /// Streams private 1:1 chats of [currentUid] within [groupId], newest first.
  Stream<List<ChatRoom>> watchPrivateChats({
    required String groupId,
    required String currentUid,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<ChatRoom>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('chats')
        .where('participantIds', arrayContains: currentUid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
          final rooms = snapshot.docs
              .map(
                (doc) => ChatRoom.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<ChatRoom>.unmodifiable(rooms);
        });
  }

  /// Streams the newest [limit] messages of a chat room, newest first.
  Stream<PagedResult<ChatMessage>> watchLatestMessages({
    required String groupId,
    required String chatId,
    int limit = AppConstants.defaultChatPageSize,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<PagedResult<ChatMessage>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map(
                (doc) => ChatMessage.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackChatId: chatId,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          final cursor = snapshot.docs.isEmpty ? null : snapshot.docs.last;
          return PagedResult<ChatMessage>(
            items: List<ChatMessage>.unmodifiable(items),
            nextCursor: cursor,
            hasMore: snapshot.docs.length >= limit,
          );
        });
  }

  /// Loads older messages strictly after [cursor] (Firestore document snapshot
  /// or UTC [DateTime]/[Timestamp]) for infinite scroll pagination (`CHAT-6`).
  Future<PagedResult<ChatMessage>> fetchOlderMessages({
    required String groupId,
    required String chatId,
    required Object cursor,
    int limit = AppConstants.defaultChatPageSize,
  }) async {
    var query = _messagesCol(
      groupId,
      chatId,
    ).orderBy('createdAt', descending: true);

    if (cursor is DocumentSnapshot<Object?>) {
      query = query.startAfterDocument(cursor);
    } else if (cursor is Timestamp) {
      query = query.startAfter(<Object?>[cursor]);
    } else if (cursor is DateTime) {
      query = query.startAfter(<Object?>[Timestamp.fromDate(cursor.toUtc())]);
    } else {
      throw const FormatException('Unsupported pagination cursor type.');
    }

    final snapshot = await query.limit(limit).get();
    final items = snapshot.docs
        .map(
          (doc) => ChatMessage.fromMap(
            doc.data(),
            fallbackId: doc.id,
            fallbackChatId: chatId,
            fallbackGroupId: groupId,
          ),
        )
        .toList(growable: false);
    final nextCursor = snapshot.docs.isEmpty ? null : snapshot.docs.last;
    return PagedResult<ChatMessage>(
      items: List<ChatMessage>.unmodifiable(items),
      nextCursor: nextCursor,
      hasMore: snapshot.docs.length >= limit,
    );
  }

  /// Atomically writes a chat message and updates parent chat metadata.
  Future<ChatMessage> sendMessage({
    required String groupId,
    required String chatId,
    required String messageId,
    required String senderId,
    required String senderDisplayName,
    required ChatMessageType type,
    required String text,
    String? mediaUrl,
    String? mediaStoragePath,
    String? mediaMimeType,
    int? mediaSizeBytes,
    int? audioDurationSeconds,
    String? pollId,
    String? replyToMessageId,
    String? replyToPreview,
    String? replyToSenderName,
    required String chatPreview,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final msgRef = _messagesCol(groupId, chatId).doc(messageId);
    final chatRef = _chatDoc(groupId, chatId);

    final batch = _db().batch();
    batch.set(msgRef, <String, dynamic>{
      'id': messageId,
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
      'reactions': const <String, List<String>>{},
      'readBy': <String, Object>{senderId: FieldValue.serverTimestamp()},
      'isPinned': false,
      'isEdited': false,
      'isDeleted': false,
      'isAnonymized': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(chatRef, <String, dynamic>{
      'lastMessagePreview': chatPreview,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessageSenderId': senderId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();

    return ChatMessage(
      id: messageId,
      chatId: chatId,
      groupId: groupId,
      senderId: senderId,
      senderDisplayName: senderDisplayName,
      type: type,
      text: text,
      mediaUrl: mediaUrl,
      mediaStoragePath: mediaStoragePath,
      mediaMimeType: mediaMimeType,
      mediaSizeBytes: mediaSizeBytes,
      audioDurationSeconds: audioDurationSeconds,
      pollId: pollId,
      replyToMessageId: replyToMessageId,
      replyToPreview: replyToPreview,
      replyToSenderName: replyToSenderName,
      readBy: <String, DateTime>{senderId: nowUtc},
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
  }

  Future<void> editMessage({
    required String groupId,
    required String chatId,
    required String messageId,
    required String newText,
  }) {
    return _messagesCol(groupId, chatId).doc(messageId).update(
      <String, dynamic>{
        'text': newText,
        'isEdited': true,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  Future<void> softDeleteMessage({
    required String groupId,
    required String chatId,
    required String messageId,
  }) {
    return _messagesCol(groupId, chatId).doc(messageId).update(
      <String, dynamic>{
        'isDeleted': true,
        'text': '',
        'mediaUrl': null,
        'mediaStoragePath': null,
        'mediaMimeType': null,
        'mediaSizeBytes': null,
        'audioDurationSeconds': null,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  Future<void> toggleReaction({
    required String groupId,
    required String chatId,
    required String messageId,
    required String emoji,
    required String uid,
    required bool add,
  }) {
    return _messagesCol(groupId, chatId).doc(messageId).update(
      <Object, Object?>{
        FieldPath(<String>['reactions', emoji]): add
            ? FieldValue.arrayUnion(<String>[uid])
            : FieldValue.arrayRemove(<String>[uid]),
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  Future<void> markMessageRead({
    required String groupId,
    required String chatId,
    required String messageId,
    required String uid,
  }) {
    return _messagesCol(groupId, chatId).doc(messageId).update(
      <Object, Object?>{
        FieldPath(<String>['readBy', uid]): FieldValue.serverTimestamp(),
      },
    );
  }

  Future<void> setPinnedMessage({
    required String groupId,
    required String chatId,
    required String? messageId,
    String? previousPinnedMessageId,
  }) {
    final batch = _db().batch();
    batch.update(_chatDoc(groupId, chatId), <String, dynamic>{
      'pinnedMessageId': messageId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (previousPinnedMessageId != null &&
        previousPinnedMessageId.isNotEmpty &&
        previousPinnedMessageId != messageId) {
      batch.update(
        _messagesCol(groupId, chatId).doc(previousPinnedMessageId),
        <String, dynamic>{
          'isPinned': false,
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );
    }
    if (messageId != null && messageId.isNotEmpty) {
      batch.update(
        _messagesCol(groupId, chatId).doc(messageId),
        <String, dynamic>{
          'isPinned': true,
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );
    }
    return batch.commit();
  }

  Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<Object?, Object?>) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    throw const FormatException('Expected map response from Cloud Function.');
  }
}
