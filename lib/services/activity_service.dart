import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/paged_result.dart';

/// Read-only Firestore service for server-generated group activity items
/// (`groups/{groupId}/activities`, `HOME-4`).
class ActivityService {
  ActivityService({this.firestore});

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

  CollectionReference<Map<String, dynamic>> _activitiesCol(String groupId) =>
      _db().collection('groups').doc(groupId).collection('activities');

  /// Streams the newest [limit] activity items of [groupId], newest first.
  Stream<PagedResult<ActivityItem>> watchLatestActivities(
    String groupId, {
    int limit = AppConstants.defaultActivityPageSize,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<PagedResult<ActivityItem>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('activities')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map(
                (doc) => ActivityItem.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          final cursor = snapshot.docs.isEmpty ? null : snapshot.docs.last;
          return PagedResult<ActivityItem>(
            items: List<ActivityItem>.unmodifiable(items),
            nextCursor: cursor,
            hasMore: snapshot.docs.length >= limit,
          );
        });
  }

  /// Loads older activities strictly after [cursor] for paginated feeds.
  Future<PagedResult<ActivityItem>> fetchOlderActivities({
    required String groupId,
    required Object cursor,
    int limit = AppConstants.defaultActivityPageSize,
  }) async {
    var query = _activitiesCol(groupId).orderBy('createdAt', descending: true);
    if (cursor is DocumentSnapshot<Object?>) {
      query = query.startAfterDocument(cursor);
    } else if (cursor is Timestamp) {
      query = query.startAfter(<Object?>[cursor]);
    } else if (cursor is DateTime) {
      query = query.startAfter(<Object?>[Timestamp.fromDate(cursor.toUtc())]);
    } else {
      throw const FormatException('Unsupported activity pagination cursor.');
    }

    final snapshot = await query.limit(limit).get();
    final items = snapshot.docs
        .map(
          (doc) => ActivityItem.fromMap(
            doc.data(),
            fallbackId: doc.id,
            fallbackGroupId: groupId,
          ),
        )
        .toList(growable: false);
    final nextCursor = snapshot.docs.isEmpty ? null : snapshot.docs.last;
    return PagedResult<ActivityItem>(
      items: List<ActivityItem>.unmodifiable(items),
      nextCursor: nextCursor,
      hasMore: snapshot.docs.length >= limit,
    );
  }
}
