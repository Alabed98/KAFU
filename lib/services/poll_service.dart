import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/models/group_poll.dart';

/// Low-level Firestore service for group polls and live votes (`CHAT-5`).
class PollService {
  PollService({this.firestore});

  @visibleForTesting
  final FirebaseFirestore? firestore;

  FirebaseFirestore _db() {
    if (firestore != null) {
      return firestore!;
    }
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }
    return FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> _pollsCol(String groupId) =>
      _db().collection('groups').doc(groupId).collection('polls');

  DocumentReference<Map<String, dynamic>> _pollDoc(
    String groupId,
    String pollId,
  ) => _pollsCol(groupId).doc(pollId);

  CollectionReference<Map<String, dynamic>> _votesCol(
    String groupId,
    String pollId,
  ) => _pollDoc(groupId, pollId).collection('votes');

  /// Streams polls in [groupId], newest first.
  Stream<List<GroupPoll>> watchGroupPolls(
    String groupId, {
    bool openOnly = false,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<GroupPoll>>.error(error);
    }
    Query<Map<String, dynamic>> query = db
        .collection('groups')
        .doc(groupId)
        .collection('polls')
        .orderBy('createdAt', descending: true);
    if (openOnly) {
      query = query.where('isClosed', isEqualTo: false);
    }
    return query.snapshots().map((snapshot) {
      final polls = snapshot.docs
          .map(
            (doc) => GroupPoll.fromMap(
              doc.data(),
              fallbackId: doc.id,
              fallbackGroupId: groupId,
            ),
          )
          .toList(growable: false);
      return List<GroupPoll>.unmodifiable(polls);
    });
  }

  /// Streams a single poll document.
  Stream<GroupPoll?> watchPoll({
    required String groupId,
    required String pollId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<GroupPoll?>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('polls')
        .doc(pollId)
        .snapshots()
        .map((snap) {
          final data = snap.data();
          if (!snap.exists || data == null) {
            return null;
          }
          return GroupPoll.fromMap(
            data,
            fallbackId: snap.id,
            fallbackGroupId: groupId,
          );
        });
  }

  /// Streams all votes of a poll for live results (`CHAT-5`).
  Stream<List<PollVote>> watchPollVotes({
    required String groupId,
    required String pollId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<PollVote>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('polls')
        .doc(pollId)
        .collection('votes')
        .snapshots()
        .map((snapshot) {
          final votes = snapshot.docs
              .map((doc) => PollVote.fromMap(doc.data(), fallbackUid: doc.id))
              .toList(growable: false);
          return List<PollVote>.unmodifiable(votes);
        });
  }

  Future<GroupPoll> createPoll({
    required String groupId,
    required String chatId,
    required String question,
    required List<PollOption> options,
    required String createdBy,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final docRef = _pollsCol(groupId).doc();
    await docRef.set(<String, dynamic>{
      'id': docRef.id,
      'groupId': groupId,
      'chatId': chatId,
      'question': question,
      'options': options.map((o) => o.toMap()).toList(growable: false),
      'createdBy': createdBy,
      'isClosed': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return GroupPoll(
      id: docRef.id,
      groupId: groupId,
      chatId: chatId,
      question: question,
      options: options,
      createdBy: createdBy,
      isClosed: false,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
  }

  /// Sets or updates the user's single vote at `votes/{uid}` (changeable until
  /// poll closure).
  Future<void> castVote({
    required String groupId,
    required String pollId,
    required String uid,
    required String optionId,
  }) {
    return _votesCol(groupId, pollId).doc(uid).set(<String, dynamic>{
      'uid': uid,
      'optionId': optionId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> closePoll({required String groupId, required String pollId}) {
    return _pollDoc(groupId, pollId).update(<String, dynamic>{
      'isClosed': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
