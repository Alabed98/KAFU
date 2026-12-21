import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/kafu/widgets/group_header_card.dart';
import 'package:kafu/features/kafu/widgets/group_invitations_section.dart';
import 'package:kafu/features/kafu/widgets/group_members_section.dart';
import 'package:kafu/features/kafu/widgets/leave_group_section.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_invitation.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Full group management screen for KAFU-2 & PRD §2 roles/invitations/leave flow.
class GroupManagementScreen extends ConsumerStatefulWidget {
  const GroupManagementScreen({super.key});

  @override
  ConsumerState<GroupManagementScreen> createState() =>
      _GroupManagementScreenState();
}

class _GroupManagementScreenState extends ConsumerState<GroupManagementScreen> {
  bool _isBusy = false;
  AppFailure? _actionFailure;
  GroupInvitation? _latestCreatedInvitation;

  void _navigateBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.kafu);
      }
    }
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_isBusy) {
      return;
    }
    setState(() {
      _isBusy = true;
      _actionFailure = null;
    });
    try {
      await action();
    } on AppFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() => _actionFailure = failure);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(
        () => _actionFailure = const UnknownFailure(
          debugCode: 'group-management-action',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _renameGroup(Group group, String newName) {
    return _runAction(() async {
      await ref
          .read(groupActionsProvider.notifier)
          .updateGroupName(groupId: group.id, name: newName);
    });
  }

  Future<void> _pickAndUploadAvatar(Group group) {
    return _runAction(() async {
      final picker = ref.read(groupAvatarPickerProvider);
      final picked = await picker();
      if (picked == null) {
        return;
      }
      await ref
          .read(groupActionsProvider.notifier)
          .uploadAndUpdateGroupAvatar(
            groupId: group.id,
            currentName: group.name,
            avatar: picked,
          );
    });
  }

  Future<void> _createInvitation(String groupId) {
    return _runAction(() async {
      final invitation = await ref
          .read(groupActionsProvider.notifier)
          .createInvitation(groupId);
      if (!mounted) {
        return;
      }
      setState(() => _latestCreatedInvitation = invitation);
    });
  }

  Future<void> _revokeInvitation(String groupId, GroupInvitation invitation) {
    return _runAction(() async {
      await ref
          .read(groupActionsProvider.notifier)
          .revokeInvitation(groupId: groupId, codeHash: invitation.codeHash);
      if (!mounted) {
        return;
      }
      if (_latestCreatedInvitation?.codeHash == invitation.codeHash) {
        setState(() => _latestCreatedInvitation = null);
      }
    });
  }

  Future<void> _changeMemberRole(
    String groupId,
    GroupMember member,
    GroupMemberRole newRole,
  ) {
    return _runAction(() async {
      await ref
          .read(groupActionsProvider.notifier)
          .updateMemberRole(
            groupId: groupId,
            targetUid: member.uid,
            role: newRole,
          );
    });
  }

  Future<void> _removeMember(String groupId, GroupMember member) {
    return _runAction(() async {
      await ref
          .read(groupActionsProvider.notifier)
          .removeMember(groupId: groupId, targetUid: member.uid);
    });
  }

  void _openMemberProfile(GroupMember member) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(AppRoutes.kafuMemberProfile(member.uid));
    }
  }

  Future<void> _leaveGroup(String groupId) {
    return _runAction(() async {
      await ref.read(groupActionsProvider.notifier).leaveGroup(groupId);
      if (!mounted) {
        return;
      }
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(AppRoutes.groupGate);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final session = ref.watch(appSessionProvider);
    final groupAsync = ref.watch(activeGroupProvider);
    final membersAsync = ref.watch(activeGroupMembersProvider);

    final members = membersAsync.asData?.value ?? const <GroupMember>[];
    final currentUid = session.uid;
    final currentMember = members
        .where((member) => member.uid == currentUid)
        .firstOrNull;
    final isCurrentUserAdmin = currentMember?.isAdmin ?? false;
    final adminCount = members.where((member) => member.isAdmin).length;

    return ListView(
      padding: KafuSpacing.pagePadding,
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButton(
              key: const Key('group-management-back-button'),
              tooltip: l10n.commonBack,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: _navigateBack,
            ),
            const SizedBox(width: KafuSpacing.xs),
            Expanded(
              child: Text(
                l10n.groupManagementTitle,
                style: textTheme.headlineSmall,
              ),
            ),
          ],
        ),
        if (_actionFailure != null) ...<Widget>[
          const SizedBox(height: KafuSpacing.sm),
          KafuCard(
            key: const Key('group-management-error-card'),
            borderColor: colors.error.withValues(alpha: 0.5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.error_outline_rounded, color: colors.error),
                const SizedBox(width: KafuSpacing.sm),
                Expanded(
                  child: Text(
                    _actionFailure!.localizedMessage(l10n),
                    style: textTheme.bodyMedium?.copyWith(color: colors.error),
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => _actionFailure = null),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: KafuSpacing.md),
        AsyncStateView.fromAsyncValue<Group?>(
          value: groupAsync,
          isEmpty: (group) => group == null,
          emptyIcon: Icons.groups_outlined,
          emptyTitle: l10n.groupGateTitle,
          emptySubtitle: l10n.groupGateSubtitle,
          onRetry: () {
            ref.invalidate(activeGroupProvider);
            ref.invalidate(activeGroupMembersProvider);
          },
          dataBuilder: (context, group) {
            final activeGroup = group!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                GroupHeaderCard(
                  group: activeGroup,
                  isAdmin: isCurrentUserAdmin,
                  isBusy: _isBusy,
                  onRename: (newName) => _renameGroup(activeGroup, newName),
                  onPickAndUploadAvatar: () =>
                      _pickAndUploadAvatar(activeGroup),
                ),
                const SizedBox(height: KafuSpacing.lg),
                GroupMembersSection(
                  membersAsync: membersAsync,
                  currentUid: currentUid,
                  isCurrentUserAdmin: isCurrentUserAdmin,
                  isBusy: _isBusy,
                  onRetry: () => ref.invalidate(activeGroupMembersProvider),
                  onMemberTap: _openMemberProfile,
                  onChangeRole: (member, newRole) =>
                      _changeMemberRole(activeGroup.id, member, newRole),
                  onRemoveMember: (member) =>
                      _removeMember(activeGroup.id, member),
                ),
                if (isCurrentUserAdmin) ...<Widget>[
                  const SizedBox(height: KafuSpacing.lg),
                  GroupInvitationsSection(
                    groupId: activeGroup.id,
                    latestCreatedInvitation: _latestCreatedInvitation,
                    isBusy: _isBusy,
                    onCreateInvitation: () => _createInvitation(activeGroup.id),
                    onRevokeInvitation: (invitation) =>
                        _revokeInvitation(activeGroup.id, invitation),
                  ),
                ],
                const SizedBox(height: KafuSpacing.lg),
                LeaveGroupSection(
                  memberCount: activeGroup.memberCount,
                  isCurrentUserAdmin: isCurrentUserAdmin,
                  adminCount: adminCount,
                  isBusy: _isBusy,
                  onConfirmLeave: () => _leaveGroup(activeGroup.id),
                ),
                const SizedBox(height: KafuSpacing.lg),
              ],
            );
          },
        ),
      ],
    );
  }
}
