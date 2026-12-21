import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_invitation.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/services/group_service.dart';

/// Immutable picked image payload ready for group avatar upload.
@immutable
class PickedGroupImage {
  const PickedGroupImage({
    required this.bytes,
    required this.fileName,
    required this.contentType,
  });

  final Uint8List bytes;
  final String fileName;
  final String contentType;
}

/// Callback signature for selecting a group avatar image.
typedef GroupAvatarPicker = Future<PickedGroupImage?> Function();

/// Resolves a raster image MIME type from explicit MIME or filename extension.
String inferRasterImageMimeType({String? mimeType, required String fileName}) {
  final explicit = mimeType?.trim().toLowerCase();
  if (explicit != null && explicit.isNotEmpty) {
    return explicit;
  }
  final lower = fileName.trim().toLowerCase();
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  if (lower.endsWith('.heic')) {
    return 'image/heic';
  }
  if (lower.endsWith('.heif')) {
    return 'image/heif';
  }
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  return 'application/octet-stream';
}

/// Injectable gallery picker for group avatars (overridable in tests).
final groupAvatarPickerProvider = Provider<GroupAvatarPicker>((ref) {
  final picker = ImagePicker();
  return () async {
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (file == null) {
      return null;
    }
    final bytes = await file.readAsBytes();
    final contentType = inferRasterImageMimeType(
      mimeType: file.mimeType,
      fileName: file.name,
    );
    if (bytes.length > AppConstants.maxAvatarSizeBytes) {
      throw const ValidationFailure(
        'Das Gruppenbild darf maximal 10 MB groß sein.',
        debugCode: 'avatar-too-large',
      );
    }
    if (!GroupService.allowedAvatarMimeTypes.contains(contentType)) {
      throw const ValidationFailure(
        'Bitte wähle ein Bild im Format JPG, PNG, WebP oder HEIC.',
        debugCode: 'unsupported-avatar-mime',
      );
    }
    return PickedGroupImage(
      bytes: bytes,
      fileName: file.name,
      contentType: contentType,
    );
  };
});

/// Low-level group Firebase service provider.
final groupServiceProvider = Provider<GroupService>((ref) => GroupService());

/// Shared group repository provider.
final groupRepositoryProvider = Provider<GroupRepository>(
  (ref) => GroupRepository(ref.watch(groupServiceProvider)),
);

/// Streams a group document by [groupId].
final groupStreamProvider = StreamProvider.autoDispose.family<Group?, String>(
  (ref, groupId) => ref.watch(groupRepositoryProvider).watchGroup(groupId),
);

/// Streams members of a group by [groupId].
final groupMembersStreamProvider = StreamProvider.autoDispose
    .family<List<GroupMember>, String>(
      (ref, groupId) =>
          ref.watch(groupRepositoryProvider).watchGroupMembers(groupId),
    );

/// Streams the active group for the currently signed-in session.
final activeGroupProvider = StreamProvider.autoDispose<Group?>((ref) {
  final activeGroupId = ref.watch(
    appSessionProvider.select((session) => session.activeGroupId),
  );
  if (activeGroupId == null || activeGroupId.isEmpty) {
    return Stream<Group?>.value(null);
  }
  return ref.watch(groupRepositoryProvider).watchGroup(activeGroupId);
});

/// Streams the members of the active group for the current session.
final activeGroupMembersProvider =
    StreamProvider.autoDispose<List<GroupMember>>((ref) {
      final activeGroupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (activeGroupId == null || activeGroupId.isEmpty) {
        return Stream<List<GroupMember>>.value(const <GroupMember>[]);
      }
      return ref
          .watch(groupRepositoryProvider)
          .watchGroupMembers(activeGroupId);
    });

/// Loads invitations for [groupId] (admin-only callable).
final groupInvitationsProvider = FutureProvider.autoDispose
    .family<List<GroupInvitation>, String>(
      (ref, groupId) =>
          ref.watch(groupRepositoryProvider).listInvitations(groupId),
    );

/// Controller handling group mutations with Riverpod async state tracking.
class GroupActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  GroupRepository get _repository => ref.read(groupRepositoryProvider);

  Future<T> _run<T>(Future<T> Function() action) async {
    state = const AsyncLoading<void>();
    try {
      final result = await action();
      if (ref.mounted) {
        state = const AsyncData<void>(null);
      }
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<void>(error, stackTrace);
      }
      rethrow;
    }
  }

  /// Creates a group and optionally uploads & links its initial avatar.
  Future<String> createGroup({required String name, PickedGroupImage? avatar}) {
    return _run(() async {
      final groupId = await _repository.createGroup(name: name);
      if (avatar != null) {
        final photoUrl = await _repository.uploadGroupAvatar(
          groupId: groupId,
          bytes: avatar.bytes,
          fileName: avatar.fileName,
          contentType: avatar.contentType,
        );
        await _repository.updateGroupMetadata(
          groupId: groupId,
          name: name,
          photoUrl: photoUrl,
        );
      }
      return groupId;
    });
  }

  Future<String> joinGroupByInvite(String rawInput) {
    return _run(() => _repository.joinGroupByInvite(rawInput));
  }

  Future<void> updateGroupName({
    required String groupId,
    required String name,
  }) {
    return _run(
      () => _repository.updateGroupMetadata(groupId: groupId, name: name),
    );
  }

  Future<String> uploadAndUpdateGroupAvatar({
    required String groupId,
    required String currentName,
    required PickedGroupImage avatar,
  }) {
    return _run(() async {
      final photoUrl = await _repository.uploadGroupAvatar(
        groupId: groupId,
        bytes: avatar.bytes,
        fileName: avatar.fileName,
        contentType: avatar.contentType,
      );
      await _repository.updateGroupMetadata(
        groupId: groupId,
        name: currentName,
        photoUrl: photoUrl,
      );
      return photoUrl;
    });
  }

  Future<GroupInvitation> createInvitation(String groupId) {
    return _run(() async {
      final invitation = await _repository.createInvitation(groupId);
      if (ref.mounted) {
        ref.invalidate(groupInvitationsProvider(groupId));
      }
      return invitation;
    });
  }

  Future<void> revokeInvitation({
    required String groupId,
    required String codeHash,
  }) {
    return _run(() async {
      await _repository.revokeInvitation(groupId: groupId, codeHash: codeHash);
      if (ref.mounted) {
        ref.invalidate(groupInvitationsProvider(groupId));
      }
    });
  }

  Future<void> updateMemberRole({
    required String groupId,
    required String targetUid,
    required GroupMemberRole role,
  }) {
    return _run(
      () => _repository.updateMemberRole(
        groupId: groupId,
        targetUid: targetUid,
        role: role,
      ),
    );
  }

  Future<void> removeMember({
    required String groupId,
    required String targetUid,
  }) {
    return _run(
      () => _repository.removeMember(groupId: groupId, targetUid: targetUid),
    );
  }

  Future<bool> leaveGroup(String groupId) {
    return _run(() => _repository.leaveGroup(groupId));
  }
}

/// Shared provider for [GroupActionsController].
final groupActionsProvider =
    NotifierProvider<GroupActionsController, AsyncValue<void>>(
      GroupActionsController.new,
    );
