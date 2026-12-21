import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Immutable group invitation representation (GRP-2).
///
/// Server documents live at `invitations/{codeHash}` and never store plaintext
/// codes. The optional [code] is transient and only present immediately after
/// calling `createInvitation`.
@immutable
class GroupInvitation {
  const GroupInvitation({
    required this.codeHash,
    required this.groupId,
    required this.createdBy,
    required this.createdAt,
    required this.expiresAt,
    required this.revoked,
    this.revokedAt,
    this.code,
  });

  factory GroupInvitation.fromMap(
    Map<String, dynamic> map, {
    String? fallbackCodeHash,
  }) {
    final codeHash = (map['codeHash'] as String?) ?? fallbackCodeHash;
    final groupId = map['groupId'] as String?;
    final createdBy = map['createdBy'] as String?;
    final revoked = map['revoked'];

    if (codeHash == null ||
        codeHash.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        createdBy == null ||
        createdBy.isEmpty ||
        revoked is! bool) {
      throw const FormatException(
        'GroupInvitation map is missing required fields.',
      );
    }

    return GroupInvitation(
      codeHash: codeHash,
      groupId: groupId,
      createdBy: createdBy,
      createdAt: parseUtcDateTime(map['createdAt'], fieldName: 'createdAt'),
      expiresAt: parseUtcDateTime(map['expiresAt'], fieldName: 'expiresAt'),
      revoked: revoked,
      revokedAt: tryParseUtcDateTime(map['revokedAt']),
      code: map['code'] as String?,
    );
  }

  final String codeHash;
  final String groupId;
  final String createdBy;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool revoked;
  final DateTime? revokedAt;

  /// Transient plaintext invitation code returned once upon creation.
  final String? code;

  /// Returns `true` when the invitation is neither revoked nor expired at [nowUtc].
  bool isActiveAt(DateTime nowUtc) => !revoked && expiresAt.isAfter(nowUtc);

  /// Serializes only persistent metadata (never writes transient plaintext [code]).
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'codeHash': codeHash,
      'groupId': groupId,
      'createdBy': createdBy,
      'createdAt': toUtcTimestamp(createdAt),
      'expiresAt': toUtcTimestamp(expiresAt),
      'revoked': revoked,
      'revokedAt': revokedAt == null ? null : toUtcTimestamp(revokedAt!),
    };
  }

  GroupInvitation copyWith({
    String? codeHash,
    String? groupId,
    String? createdBy,
    DateTime? createdAt,
    DateTime? expiresAt,
    bool? revoked,
    DateTime? revokedAt,
    bool clearRevokedAt = false,
    String? code,
    bool clearCode = false,
  }) {
    return GroupInvitation(
      codeHash: codeHash ?? this.codeHash,
      groupId: groupId ?? this.groupId,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      revoked: revoked ?? this.revoked,
      revokedAt: clearRevokedAt ? null : (revokedAt ?? this.revokedAt),
      code: clearCode ? null : (code ?? this.code),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GroupInvitation &&
            codeHash == other.codeHash &&
            groupId == other.groupId &&
            createdBy == other.createdBy &&
            createdAt == other.createdAt &&
            expiresAt == other.expiresAt &&
            revoked == other.revoked &&
            revokedAt == other.revokedAt &&
            code == other.code;
  }

  @override
  int get hashCode => Object.hash(
    codeHash,
    groupId,
    createdBy,
    createdAt,
    expiresAt,
    revoked,
    revokedAt,
    code,
  );

  @override
  String toString() =>
      'GroupInvitation(groupId: $groupId, revoked: $revoked, expiresAt: $expiresAt)';
}
