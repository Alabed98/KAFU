import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_invitation.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Low-level Firebase service for groups, members, invitations, and avatars.
class GroupService {
  GroupService({this.firestore, this.functions, this.storage});

  @visibleForTesting
  final FirebaseFirestore? firestore;
  @visibleForTesting
  final FirebaseFunctions? functions;
  @visibleForTesting
  final FirebaseStorage? storage;

  /// Allowed raster MIME types matching `storage.rules`.
  static const Set<String> allowedAvatarMimeTypes = <String>{
    'image/jpeg',
    'image/jpg',
    'image/png',
    'image/webp',
    'image/heic',
    'image/heif',
  };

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

  FirebaseStorage _store() =>
      _requireInstance(storage, () => FirebaseStorage.instance);

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, dynamic> payload,
  ) async {
    final result = await _fns().httpsCallable(name).call<dynamic>(payload);
    return _asMap(result.data);
  }

  /// Streams `groups/{groupId}`.
  Stream<Group?> watchGroup(String groupId) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<Group?>.error(error);
    }
    return db.collection('groups').doc(groupId).snapshots().map((snap) {
      final data = snap.data();
      return !snap.exists || data == null
          ? null
          : Group.fromMap(data, fallbackId: snap.id);
    });
  }

  /// Streams `groups/{groupId}/groupMembers` sorted with admins first.
  Stream<List<GroupMember>> watchGroupMembers(String groupId) {
    final FirebaseFirestore db;
    try {
      db = _db();
    } catch (error) {
      return Stream<List<GroupMember>>.error(error);
    }
    return db
        .collection('groups')
        .doc(groupId)
        .collection('groupMembers')
        .orderBy('joinedAt')
        .snapshots()
        .map((snapshot) {
          final sorted =
              snapshot.docs
                  .map(
                    (doc) =>
                        GroupMember.fromMap(doc.data(), fallbackUid: doc.id),
                  )
                  .toList()
                ..sort((a, b) {
                  if (a.isAdmin != b.isAdmin) {
                    return a.isAdmin ? -1 : 1;
                  }
                  final cmp = a.joinedAt.compareTo(b.joinedAt);
                  return cmp != 0
                      ? cmp
                      : a.displayName.toLowerCase().compareTo(
                          b.displayName.toLowerCase(),
                        );
                });
          return List<GroupMember>.unmodifiable(sorted);
        });
  }

  /// Creates a private group via `europe-west3` callable `createGroup`.
  Future<String> createGroup({required String name, String? photoUrl}) async {
    final data = await _call('createGroup', <String, dynamic>{
      'name': name,
      if (photoUrl != null && photoUrl.trim().isNotEmpty) 'photoUrl': photoUrl,
    });
    final groupId = data['groupId'];
    if (groupId is! String || groupId.isEmpty) {
      throw const FormatException('createGroup returned no valid groupId.');
    }
    return groupId;
  }

  /// Admin-only metadata update (`name`, optional `photoUrl`, `updatedAt`).
  Future<void> updateGroupMetadata({
    required String groupId,
    required String name,
    String? photoUrl,
    bool clearPhotoUrl = false,
  }) {
    return _db().collection('groups').doc(groupId).update(<String, dynamic>{
      'name': name,
      'updatedAt': FieldValue.serverTimestamp(),
      if (clearPhotoUrl) 'photoUrl': null else 'photoUrl': ?photoUrl,
    });
  }

  /// Validates and uploads a group avatar to `groups/{groupId}/avatar/{fileName}`.
  Future<String> uploadGroupAvatar({
    required String groupId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) async {
    if (bytes.isEmpty) {
      throw const ValidationFailure(
        'Die ausgewählte Bilddatei ist leer.',
        debugCode: 'empty-avatar-file',
      );
    }
    if (bytes.length > AppConstants.maxAvatarSizeBytes) {
      throw const ValidationFailure(
        'Das Gruppenbild darf maximal 10 MB groß sein.',
        debugCode: 'avatar-too-large',
      );
    }
    final normalizedMime = contentType.trim().toLowerCase();
    if (!allowedAvatarMimeTypes.contains(normalizedMime)) {
      throw const ValidationFailure(
        'Bitte wähle ein Bild im Format JPG, PNG, WebP oder HEIC.',
        debugCode: 'unsupported-avatar-mime',
      );
    }
    final sanitized = fileName
        .trim()
        .replaceAll(RegExp(r'[/\\]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      throw const ValidationFailure(
        'Ungültiger Dateiname für das Gruppenbild.',
        debugCode: 'invalid-avatar-filename',
      );
    }

    final ref = _store().ref().child('groups/$groupId/avatar/$sanitized');
    await ref.putData(bytes, SettableMetadata(contentType: normalizedMime));
    return ref.getDownloadURL();
  }

  /// Creates a 7-day group invitation via callable `createInvitation`.
  Future<GroupInvitation> createInvitation(String groupId) async {
    final data = await _call('createInvitation', <String, dynamic>{
      'groupId': groupId,
    });
    final code = data['code'];
    final codeHash = data['codeHash'];
    if (code is! String ||
        code.isEmpty ||
        codeHash is! String ||
        codeHash.isEmpty) {
      throw const FormatException('createInvitation returned incomplete data.');
    }
    return GroupInvitation(
      codeHash: codeHash,
      groupId: groupId,
      createdBy: (data['createdBy'] as String?) ?? '',
      createdAt:
          tryParseUtcDateTime(data['createdAt']) ?? DateTime.now().toUtc(),
      expiresAt: parseUtcDateTime(data['expiresAt'], fieldName: 'expiresAt'),
      revoked: false,
      code: code,
    );
  }

  /// Lists invitations for a group (admin-only) via callable `listInvitations`.
  Future<List<GroupInvitation>> listInvitations(String groupId) async {
    final data = await _call('listInvitations', <String, dynamic>{
      'groupId': groupId,
    });
    final rawList = data['invitations'];
    if (rawList is! List) {
      return const <GroupInvitation>[];
    }
    final items = <GroupInvitation>[];
    for (final entry in rawList) {
      final map = _asMap(entry);
      final codeHash = map['codeHash'];
      if (codeHash is! String || codeHash.isEmpty) {
        continue;
      }
      items.add(
        GroupInvitation(
          codeHash: codeHash,
          groupId: groupId,
          createdBy: (map['createdBy'] as String?) ?? '',
          createdAt: parseUtcDateTime(map['createdAt'], fieldName: 'createdAt'),
          expiresAt: parseUtcDateTime(map['expiresAt'], fieldName: 'expiresAt'),
          revoked: map['revoked'] == true,
          revokedAt: tryParseUtcDateTime(map['revokedAt']),
        ),
      );
    }
    return List<GroupInvitation>.unmodifiable(items);
  }

  /// Revokes an invitation via callable `revokeInvitation`.
  Future<void> revokeInvitation({
    required String groupId,
    required String codeHash,
  }) => _call('revokeInvitation', <String, dynamic>{
    'groupId': groupId,
    'codeHash': codeHash,
  });

  /// Joins a group via callable `joinGroupByInvite`.
  Future<String> joinGroupByInvite(String code) async {
    final data = await _call('joinGroupByInvite', <String, dynamic>{
      'code': code,
    });
    final groupId = data['groupId'];
    if (groupId is! String || groupId.isEmpty) {
      throw const FormatException('joinGroupByInvite returned no groupId.');
    }
    return groupId;
  }

  /// Updates a member's role via callable `updateMemberRole`.
  Future<void> updateMemberRole({
    required String groupId,
    required String targetUid,
    required GroupMemberRole role,
  }) => _call('updateMemberRole', <String, dynamic>{
    'groupId': groupId,
    'targetUid': targetUid,
    'role': role.value,
  });

  /// Removes another member via callable `removeMember`.
  Future<void> removeMember({
    required String groupId,
    required String targetUid,
  }) => _call('removeMember', <String, dynamic>{
    'groupId': groupId,
    'targetUid': targetUid,
  });

  /// Leaves the group via callable `leaveGroup` (`true` if group was deleted).
  Future<bool> leaveGroup(String groupId) async {
    final data = await _call('leaveGroup', <String, dynamic>{
      'groupId': groupId,
    });
    return data['groupDeleted'] == true;
  }

  Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<Object?, Object?>) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    throw const FormatException('Expected map response from Cloud Function.');
  }
}
