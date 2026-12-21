import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_invitation.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/services/group_service.dart';

/// Shared repository coordinating group streams, invite code parsing,
/// validation, and typed error mapping on top of [GroupService].
class GroupRepository {
  const GroupRepository(this._service);

  static const int maxGroupNameLength = 60;

  final GroupService _service;

  /// Extracts a clean invitation code from raw text or invite URLs
  /// (`?code=...` or `/join/<code...>`).
  static String extractInviteCode(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    final parsedUri = Uri.tryParse(trimmed);
    if (parsedUri != null) {
      for (final entry in parsedUri.queryParameters.entries) {
        if (entry.key.toLowerCase() == 'code' &&
            entry.value.trim().isNotEmpty) {
          return entry.value.trim();
        }
      }
      final segments = parsedUri.pathSegments
          .where((segment) => segment.trim().isNotEmpty)
          .toList(growable: false);
      for (var i = 0; i < segments.length; i++) {
        if (segments[i].toLowerCase() == 'join') {
          return i + 1 < segments.length
              ? Uri.decodeComponent(segments[i + 1]).trim()
              : '';
        }
      }
      if (parsedUri.hasScheme &&
          const <String>{'http', 'https', 'kafu'}.contains(parsedUri.scheme)) {
        return '';
      }
    }
    return trimmed;
  }

  /// Validates a group name against PRD / Firestore Rules (1..60 trimmed chars).
  static String? validateGroupName(String? raw, [AppLocalizations? l10n]) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return l10n?.validationGroupNameRequired ??
          'Bitte gib einen Gruppennamen ein.';
    }
    if (trimmed.length > maxGroupNameLength) {
      return l10n?.validationGroupNameMaxLength(maxGroupNameLength) ??
          'Der Gruppenname darf maximal $maxGroupNameLength Zeichen lang sein.';
    }
    return null;
  }

  /// Maps Firebase errors into user-safe [AppFailure] instances.
  static AppFailure mapError(
    Object error, {
    bool isJoinInvite = false,
    bool isRoleOrLeave = false,
  }) {
    if (error is AppFailure) {
      return error;
    }
    if (error is FirebaseFunctionsException) {
      final code = error.code.toLowerCase();
      final msg = (error.message ?? '').toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' => ForbiddenFailure(debugCode: code),
        'unavailable' || 'deadline-exceeded' => NetworkFailure(debugCode: code),
        'already-exists' => const ValidationFailure(
          'Du bist bereits Mitglied dieser Gruppe.',
          debugCode: 'already-member',
        ),
        'not-found' =>
          isJoinInvite
              ? const InvalidInvitationFailure(debugCode: 'invite-not-found')
              : UnknownFailure(debugCode: code),
        'failed-precondition' => _mapPrecondition(
          msg,
          code: code,
          isJoinInvite: isJoinInvite,
          isRoleOrLeave: isRoleOrLeave,
        ),
        'invalid-argument' =>
          isJoinInvite
              ? const InvalidInvitationFailure(debugCode: 'invite-invalid')
              : ValidationFailure(
                  'Bitte prüfe deine Eingabe und versuche es erneut.',
                  debugCode: code,
                ),
        _ => UnknownFailure(debugCode: code),
      };
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' ||
        'unauthorized' => ForbiddenFailure(debugCode: code),
        'unavailable' ||
        'network-request-failed' ||
        'deadline-exceeded' => NetworkFailure(debugCode: code),
        _ => UnknownFailure(debugCode: code),
      };
    }
    return const UnknownFailure(debugCode: 'unexpected');
  }

  static AppFailure _mapPrecondition(
    String msgLower, {
    required String code,
    required bool isJoinInvite,
    required bool isRoleOrLeave,
  }) {
    if (msgLower.contains('maximale') ||
        msgLower.contains('10') ||
        msgLower.contains('voll')) {
      return const GroupFullFailure(debugCode: 'group-full');
    }
    if (msgLower.contains('widerrufen')) {
      return const InvalidInvitationFailure(debugCode: 'invite-revoked');
    }
    if (msgLower.contains('abgelaufen')) {
      return const InvalidInvitationFailure(debugCode: 'invite-expired');
    }
    if (isJoinInvite) {
      return const InvalidInvitationFailure(debugCode: 'invite-precondition');
    }
    if (isRoleOrLeave ||
        msgLower.contains('admin') ||
        msgLower.contains('nachfolger')) {
      return const LastAdminFailure(debugCode: 'last-admin');
    }
    return UnknownFailure(debugCode: code);
  }

  Future<T> _guard<T>(
    Future<T> Function() op, {
    bool isJoinInvite = false,
    bool isRoleOrLeave = false,
  }) async {
    try {
      return await op();
    } catch (error) {
      throw mapError(
        error,
        isJoinInvite: isJoinInvite,
        isRoleOrLeave: isRoleOrLeave,
      );
    }
  }

  Stream<Group?> watchGroup(String groupId) {
    return _service.watchGroup(groupId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<List<GroupMember>> watchGroupMembers(String groupId) {
    return _service.watchGroupMembers(groupId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Future<String> createGroup({required String name, String? photoUrl}) {
    final trimmed = name.trim();
    final err = validateGroupName(trimmed);
    if (err != null) {
      return Future<String>.error(
        ValidationFailure(err, debugCode: 'invalid-group-name'),
      );
    }
    return _guard(
      () => _service.createGroup(name: trimmed, photoUrl: photoUrl),
    );
  }

  Future<void> updateGroupMetadata({
    required String groupId,
    required String name,
    String? photoUrl,
    bool clearPhotoUrl = false,
  }) {
    final trimmed = name.trim();
    final err = validateGroupName(trimmed);
    if (err != null) {
      return Future<void>.error(
        ValidationFailure(err, debugCode: 'invalid-group-name'),
      );
    }
    return _guard(
      () => _service.updateGroupMetadata(
        groupId: groupId,
        name: trimmed,
        photoUrl: photoUrl,
        clearPhotoUrl: clearPhotoUrl,
      ),
    );
  }

  Future<String> uploadGroupAvatar({
    required String groupId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) {
    return _guard(
      () => _service.uploadGroupAvatar(
        groupId: groupId,
        bytes: bytes,
        fileName: fileName,
        contentType: contentType,
      ),
    );
  }

  Future<GroupInvitation> createInvitation(String groupId) =>
      _guard(() => _service.createInvitation(groupId));

  Future<List<GroupInvitation>> listInvitations(String groupId) =>
      _guard(() => _service.listInvitations(groupId));

  Future<void> revokeInvitation({
    required String groupId,
    required String codeHash,
  }) => _guard(
    () => _service.revokeInvitation(groupId: groupId, codeHash: codeHash),
  );

  Future<String> joinGroupByInvite(String rawInput) {
    final code = extractInviteCode(rawInput);
    if (code.isEmpty) {
      return Future<String>.error(
        const InvalidInvitationFailure(debugCode: 'empty-invite-code'),
      );
    }
    return _guard(() => _service.joinGroupByInvite(code), isJoinInvite: true);
  }

  Future<void> updateMemberRole({
    required String groupId,
    required String targetUid,
    required GroupMemberRole role,
  }) => _guard(
    () => _service.updateMemberRole(
      groupId: groupId,
      targetUid: targetUid,
      role: role,
    ),
    isRoleOrLeave: true,
  );

  Future<void> removeMember({
    required String groupId,
    required String targetUid,
  }) => _guard(
    () => _service.removeMember(groupId: groupId, targetUid: targetUid),
  );

  Future<bool> leaveGroup(String groupId) =>
      _guard(() => _service.leaveGroup(groupId), isRoleOrLeave: true);
}
