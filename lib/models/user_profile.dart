import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Immutable user profile stored at `users/{uid}` (AUTH-2).
@immutable
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.username,
    required this.displayName,
    this.photoUrl,
    this.birthday,
    this.activeGroupId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map, {String? fallbackUid}) {
    final uid = (map['uid'] as String?) ?? fallbackUid;
    if (uid == null || uid.isEmpty) {
      throw const FormatException('UserProfile requires a non-empty "uid".');
    }

    final username = map['username'] as String? ?? '';
    final displayName = map['displayName'] as String? ?? '';

    return UserProfile(
      uid: uid,
      username: username,
      displayName: displayName,
      photoUrl: map['photoUrl'] as String?,
      birthday: tryParseUtcDateTime(map['birthday']),
      activeGroupId: map['activeGroupId'] as String?,
      createdAt: parseUtcDateTime(map['createdAt'], fieldName: 'createdAt'),
      updatedAt: parseUtcDateTime(map['updatedAt'], fieldName: 'updatedAt'),
    );
  }

  final String uid;
  final String username;
  final String displayName;
  final String? photoUrl;
  final DateTime? birthday;
  final String? activeGroupId;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Returns `true` when required profile fields from `AUTH-2` are filled.
  bool get isComplete =>
      username.trim().isNotEmpty && displayName.trim().isNotEmpty;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'username': username,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'birthday': birthday == null ? null : toUtcTimestamp(birthday!),
      'activeGroupId': activeGroupId,
      'createdAt': toUtcTimestamp(createdAt),
      'updatedAt': toUtcTimestamp(updatedAt),
    };
  }

  UserProfile copyWith({
    String? uid,
    String? username,
    String? displayName,
    String? photoUrl,
    bool clearPhotoUrl = false,
    DateTime? birthday,
    bool clearBirthday = false,
    String? activeGroupId,
    bool clearActiveGroupId = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      birthday: clearBirthday ? null : (birthday ?? this.birthday),
      activeGroupId: clearActiveGroupId
          ? null
          : (activeGroupId ?? this.activeGroupId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is UserProfile &&
            uid == other.uid &&
            username == other.username &&
            displayName == other.displayName &&
            photoUrl == other.photoUrl &&
            birthday == other.birthday &&
            activeGroupId == other.activeGroupId &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    uid,
    username,
    displayName,
    photoUrl,
    birthday,
    activeGroupId,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'UserProfile(uid: $uid, hasGroup: ${activeGroupId != null})';
}
