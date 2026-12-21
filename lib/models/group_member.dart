import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Role of a user inside a KAFU group (PRD §2).
enum GroupMemberRole {
  admin('admin'),
  member('member');

  const GroupMemberRole(this.value);

  final String value;

  static GroupMemberRole fromValue(String? raw) {
    return switch (raw) {
      'admin' => GroupMemberRole.admin,
      'member' => GroupMemberRole.member,
      _ => throw FormatException('Invalid GroupMemberRole "$raw".'),
    };
  }
}

/// Immutable group membership stored at `groups/{groupId}/groupMembers/{uid}`.
@immutable
class GroupMember {
  const GroupMember({
    required this.uid,
    required this.role,
    required this.displayName,
    required this.username,
    this.photoUrl,
    required this.joinedAt,
  });

  factory GroupMember.fromMap(Map<String, dynamic> map, {String? fallbackUid}) {
    final uid = (map['uid'] as String?) ?? fallbackUid;
    if (uid == null || uid.isEmpty) {
      throw const FormatException('GroupMember requires a non-empty "uid".');
    }

    return GroupMember(
      uid: uid,
      role: GroupMemberRole.fromValue(map['role'] as String?),
      displayName: map['displayName'] as String? ?? '',
      username: map['username'] as String? ?? '',
      photoUrl: map['photoUrl'] as String?,
      joinedAt: parseUtcDateTime(map['joinedAt'], fieldName: 'joinedAt'),
    );
  }

  final String uid;
  final GroupMemberRole role;
  final String displayName;
  final String username;
  final String? photoUrl;
  final DateTime joinedAt;

  bool get isAdmin => role == GroupMemberRole.admin;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'role': role.value,
      'displayName': displayName,
      'username': username,
      'photoUrl': photoUrl,
      'joinedAt': toUtcTimestamp(joinedAt),
    };
  }

  GroupMember copyWith({
    String? uid,
    GroupMemberRole? role,
    String? displayName,
    String? username,
    String? photoUrl,
    bool clearPhotoUrl = false,
    DateTime? joinedAt,
  }) {
    return GroupMember(
      uid: uid ?? this.uid,
      role: role ?? this.role,
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GroupMember &&
            uid == other.uid &&
            role == other.role &&
            displayName == other.displayName &&
            username == other.username &&
            photoUrl == other.photoUrl &&
            joinedAt == other.joinedAt;
  }

  @override
  int get hashCode =>
      Object.hash(uid, role, displayName, username, photoUrl, joinedAt);

  @override
  String toString() => 'GroupMember(uid: $uid, role: ${role.value})';
}
