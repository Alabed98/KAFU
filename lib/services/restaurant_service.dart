import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';
import 'package:kafu/models/restaurant.dart';

/// Low-level Firestore service for restaurant proposals, voting rounds,
/// and live votes (`RES-1..3`).
class RestaurantService {
  RestaurantService({this.firestore});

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

  CollectionReference<Map<String, dynamic>> _restaurantsCol(String groupId) =>
      _db().collection('groups').doc(groupId).collection('restaurants');

  DocumentReference<Map<String, dynamic>> _restaurantDoc(
    String groupId,
    String restaurantId,
  ) => _restaurantsCol(groupId).doc(restaurantId);

  CollectionReference<Map<String, dynamic>> _roundsCol(String groupId) =>
      _db().collection('groups').doc(groupId).collection('restaurantRounds');

  DocumentReference<Map<String, dynamic>> _roundDoc(
    String groupId,
    String roundId,
  ) => _roundsCol(groupId).doc(roundId);

  CollectionReference<Map<String, dynamic>> _votesCol(
    String groupId,
    String roundId,
  ) => _roundDoc(groupId, roundId).collection('restaurantVotes');

  /// Generates a new Firestore document ID for a restaurant proposal so images
  /// can be uploaded under `groups/{groupId}/restaurants/{restaurantId}/...`
  /// before persisting the Firestore document.
  String newRestaurantId(String groupId) => _restaurantsCol(groupId).doc().id;

  /// Streams all proposed restaurants in [groupId], newest first.
  Stream<List<Restaurant>> watchGroupRestaurants(String groupId) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<Restaurant>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('restaurants')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map(
                (doc) => Restaurant.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<Restaurant>.unmodifiable(items);
        });
  }

  /// Streams all restaurant voting rounds in [groupId], sorted by `closesAt`
  /// descending.
  Stream<List<RestaurantRound>> watchRestaurantRounds(String groupId) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<RestaurantRound>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('restaurantRounds')
        .orderBy('closesAt', descending: true)
        .snapshots()
        .map((snapshot) {
          final rounds = snapshot.docs
              .map(
                (doc) => RestaurantRound.fromMap(
                  doc.data(),
                  fallbackId: doc.id,
                  fallbackGroupId: groupId,
                ),
              )
              .toList(growable: false);
          return List<RestaurantRound>.unmodifiable(rounds);
        });
  }

  /// Streams a single [RestaurantRound] document.
  Stream<RestaurantRound?> watchRestaurantRound({
    required String groupId,
    required String roundId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<RestaurantRound?>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('restaurantRounds')
        .doc(roundId)
        .snapshots()
        .map((snap) {
          final data = snap.data();
          if (!snap.exists || data == null) {
            return null;
          }
          return RestaurantRound.fromMap(
            data,
            fallbackId: snap.id,
            fallbackGroupId: groupId,
          );
        });
  }

  /// Streams all [RestaurantVote] documents for [roundId].
  Stream<List<RestaurantVote>> watchRestaurantVotes({
    required String groupId,
    required String roundId,
  }) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<RestaurantVote>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('restaurantRounds')
        .doc(roundId)
        .collection('restaurantVotes')
        .snapshots()
        .map((snapshot) {
          final votes = snapshot.docs
              .map(
                (doc) =>
                    RestaurantVote.fromMap(doc.data(), fallbackUid: doc.id),
              )
              .toList(growable: false);
          return List<RestaurantVote>.unmodifiable(votes);
        });
  }

  Future<Restaurant> createRestaurant({
    required String groupId,
    String? restaurantId,
    required String name,
    required String address,
    required int priceLevel,
    String notes = '',
    List<String> imageUrls = const <String>[],
    List<String> imageStoragePaths = const <String>[],
    required String createdBy,
    required String createdByName,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final docRef = restaurantId == null || restaurantId.isEmpty
        ? _restaurantsCol(groupId).doc()
        : _restaurantDoc(groupId, restaurantId);
    await docRef.set(<String, dynamic>{
      'id': docRef.id,
      'groupId': groupId,
      'name': name,
      'address': address,
      'priceLevel': priceLevel,
      'notes': notes,
      'imageUrls': imageUrls,
      'imageStoragePaths': imageStoragePaths,
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return Restaurant(
      id: docRef.id,
      groupId: groupId,
      name: name,
      address: address,
      priceLevel: priceLevel,
      notes: notes,
      imageUrls: imageUrls,
      imageStoragePaths: imageStoragePaths,
      createdBy: createdBy,
      createdByName: createdByName,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
  }

  Future<void> updateRestaurant({
    required String groupId,
    required String restaurantId,
    required String name,
    required String address,
    required int priceLevel,
    String notes = '',
    List<String>? imageUrls,
    List<String>? imageStoragePaths,
  }) {
    return _restaurantDoc(groupId, restaurantId).update(<String, dynamic>{
      'name': name,
      'address': address,
      'priceLevel': priceLevel,
      'notes': notes,
      'imageUrls': ?imageUrls,
      'imageStoragePaths': ?imageStoragePaths,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteRestaurant({
    required String groupId,
    required String restaurantId,
  }) => _restaurantDoc(groupId, restaurantId).delete();

  Future<RestaurantRound> createRound({
    required String groupId,
    required String title,
    required List<String> restaurantIds,
    required DateTime closesAtUtc,
    required String createdBy,
    required String createdByName,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final docRef = _roundsCol(groupId).doc();
    await docRef.set(<String, dynamic>{
      'id': docRef.id,
      'groupId': groupId,
      'title': title,
      'restaurantIds': restaurantIds,
      'closesAt': toUtcTimestamp(closesAtUtc),
      'isClosed': false,
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return RestaurantRound(
      id: docRef.id,
      groupId: groupId,
      title: title,
      restaurantIds: restaurantIds,
      closesAt: closesAtUtc,
      isClosed: false,
      createdBy: createdBy,
      createdByName: createdByName,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
  }

  Future<void> closeRound({required String groupId, required String roundId}) {
    return _roundDoc(groupId, roundId).update(<String, dynamic>{
      'isClosed': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Sets or replaces the user's single vote at `restaurantVotes/{uid}` (`RES-3`).
  Future<void> castVote({
    required String groupId,
    required String roundId,
    required String uid,
    required String restaurantId,
  }) {
    return _votesCol(groupId, roundId).doc(uid).set(<String, dynamic>{
      'uid': uid,
      'restaurantId': restaurantId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
