import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Low-level Firestore service for group events, RSVPs, and comments (`EVT-1..6`).
class EventService {
  EventService({this.firestore});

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

  CollectionReference<Map<String, dynamic>> _eventsCol(String groupId) =>
      _db().collection('groups').doc(groupId).collection('events');

  DocumentReference<Map<String, dynamic>> _eventDoc(
    String groupId,
    String eventId,
  ) => _eventsCol(groupId).doc(eventId);

  /// Streams all events in [groupId], ordered chronologically by UTC `startAt`.
  Stream<List<GroupEvent>> watchGroupEvents(String groupId) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<GroupEvent>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('events')
        .orderBy('startAt', descending: false)
        .snapshots()
        .map((snapshot) {
          final events = snapshot.docs
              .map(
                (doc) => GroupEvent.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<GroupEvent>.unmodifiable(events);
        });
  }

  /// Streams a single event document by [eventId].
  Stream<GroupEvent?> watchEvent({
    required String groupId,
    required String eventId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<GroupEvent?>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('events')
        .doc(eventId)
        .snapshots()
        .map((snap) {
          final data = snap.data();
          if (!snap.exists || data == null) {
            return null;
          }
          return GroupEvent.fromMap(
            data,
            fallbackId: snap.id,
            fallbackGroupId: groupId,
          );
        });
  }

  Future<GroupEvent> createEvent({
    required String groupId,
    required String title,
    required String description,
    required EventCategory category,
    required DateTime startAtUtc,
    required String location,
    int? budgetCents,
    required String createdBy,
    required String createdByName,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final utcStart = startAtUtc.toUtc();
    final docRef = _eventsCol(groupId).doc();
    await docRef.set(<String, dynamic>{
      'id': docRef.id,
      'groupId': groupId,
      'title': title,
      'description': description,
      'category': category.value,
      'startAt': toUtcTimestamp(utcStart),
      'location': location,
      'budgetCents': budgetCents,
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return GroupEvent(
      id: docRef.id,
      groupId: groupId,
      title: title,
      description: description,
      category: category,
      startAt: utcStart,
      location: location,
      budgetCents: budgetCents,
      createdBy: createdBy,
      createdByName: createdByName,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
  }

  Future<void> updateEvent({
    required String groupId,
    required String eventId,
    required String title,
    required String description,
    required EventCategory category,
    required DateTime startAtUtc,
    required String location,
    int? budgetCents,
  }) {
    return _eventDoc(groupId, eventId).update(<String, dynamic>{
      'title': title,
      'description': description,
      'category': category.value,
      'startAt': toUtcTimestamp(startAtUtc.toUtc()),
      'location': location,
      'budgetCents': budgetCents,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteEvent({required String groupId, required String eventId}) {
    return _eventDoc(groupId, eventId).delete();
  }

  /// Streams all RSVP responses for an event (`EVT-3`).
  Stream<List<EventRsvp>> watchEventResponses({
    required String groupId,
    required String eventId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<EventRsvp>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('events')
        .doc(eventId)
        .collection('responses')
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map((doc) => EventRsvp.fromMap(doc.data(), fallbackUid: doc.id))
              .toList(growable: false);
          return List<EventRsvp>.unmodifiable(items);
        });
  }

  Future<void> setEventRsvp({
    required String groupId,
    required String eventId,
    required String uid,
    required EventRsvpStatus status,
  }) {
    return _eventDoc(groupId, eventId).collection('responses').doc(uid).set(
      <String, dynamic>{
        'uid': uid,
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  /// Streams comments on an event ordered oldest first (`EVT-4`).
  Stream<List<EventComment>> watchEventComments({
    required String groupId,
    required String eventId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<EventComment>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('events')
        .doc(eventId)
        .collection('comments')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map(
                (doc) => EventComment.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackEventId: eventId,
                ),
              )
              .toList(growable: false);
          return List<EventComment>.unmodifiable(items);
        });
  }

  Future<EventComment> addEventComment({
    required String groupId,
    required String eventId,
    required String authorId,
    required String authorDisplayName,
    required String text,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final docRef = _eventDoc(groupId, eventId).collection('comments').doc();
    await docRef.set(<String, dynamic>{
      'id': docRef.id,
      'eventId': eventId,
      'authorId': authorId,
      'authorDisplayName': authorDisplayName,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return EventComment(
      id: docRef.id,
      eventId: eventId,
      authorId: authorId,
      authorDisplayName: authorDisplayName,
      text: text,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
  }

  Future<void> deleteEventComment({
    required String groupId,
    required String eventId,
    required String commentId,
  }) {
    return _eventDoc(
      groupId,
      eventId,
    ).collection('comments').doc(commentId).delete();
  }
}
