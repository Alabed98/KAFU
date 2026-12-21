import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Immutable private KAFU group stored at `groups/{groupId}` (GRP-1).
@immutable
class Group {
  const Group({
    required this.id,
    required this.name,
    this.photoUrl,
    required this.createdBy,
    required this.memberCount,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Group.fromMap(Map<String, dynamic> map, {String? fallbackId}) {
    final id = (map['id'] as String?) ?? fallbackId;
    if (id == null || id.isEmpty) {
      throw const FormatException('Group requires a non-empty "id".');
    }

    final name = map['name'] as String?;
    final createdBy = map['createdBy'] as String?;
    final memberCountRaw = map['memberCount'];
    if (name == null || createdBy == null || memberCountRaw is! num) {
      throw const FormatException('Group map is missing required fields.');
    }

    return Group(
      id: id,
      name: name,
      photoUrl: map['photoUrl'] as String?,
      createdBy: createdBy,
      memberCount: memberCountRaw.toInt(),
      createdAt: parseUtcDateTime(map['createdAt'], fieldName: 'createdAt'),
      updatedAt: parseUtcDateTime(map['updatedAt'], fieldName: 'updatedAt'),
    );
  }

  final String id;
  final String name;
  final String? photoUrl;
  final String createdBy;
  final int memberCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'photoUrl': photoUrl,
      'createdBy': createdBy,
      'memberCount': memberCount,
      'createdAt': toUtcTimestamp(createdAt),
      'updatedAt': toUtcTimestamp(updatedAt),
    };
  }

  Group copyWith({
    String? id,
    String? name,
    String? photoUrl,
    bool clearPhotoUrl = false,
    String? createdBy,
    int? memberCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Group(
      id: id ?? this.id,
      name: name ?? this.name,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      createdBy: createdBy ?? this.createdBy,
      memberCount: memberCount ?? this.memberCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Group &&
            id == other.id &&
            name == other.name &&
            photoUrl == other.photoUrl &&
            createdBy == other.createdBy &&
            memberCount == other.memberCount &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    photoUrl,
    createdBy,
    memberCount,
    createdAt,
    updatedAt,
  );

  @override
  String toString() => 'Group(id: $id, memberCount: $memberCount)';
}
