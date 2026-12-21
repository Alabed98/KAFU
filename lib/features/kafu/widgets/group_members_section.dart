import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/kafu/widgets/kafu_member_row.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

enum _MemberMenuAction { promote, demote, remove }

/// Renders the group member list with profile links, role badges, and admin
/// management actions (`KAFU-1`, `KAFU-2`).
class GroupMembersSection extends StatelessWidget {
  const GroupMembersSection({
    super.key,
    required this.membersAsync,
    required this.currentUid,
    required this.isCurrentUserAdmin,
    required this.isBusy,
    required this.onRetry,
    required this.onChangeRole,
    required this.onRemoveMember,
    this.onMemberTap,
  });

  final AsyncValue<List<GroupMember>> membersAsync;
  final String? currentUid;
  final bool isCurrentUserAdmin;
  final bool isBusy;
  final VoidCallback onRetry;
  final Future<void> Function(GroupMember member, GroupMemberRole newRole)
  onChangeRole;
  final Future<void> Function(GroupMember member) onRemoveMember;
  final ValueChanged<GroupMember>? onMemberTap;

  Future<void> _confirmAndExecute(
    BuildContext context, {
    required GroupMember member,
    required _MemberMenuAction action,
  }) async {
    final l10n = context.l10n;
    final name = member.displayName.isNotEmpty
        ? member.displayName
        : member.username;

    final String title;
    final String message;
    final String confirmLabel;
    final bool isDestructive;

    switch (action) {
      case _MemberMenuAction.promote:
        title = l10n.groupPromoteAdmin;
        message = l10n.groupPromoteConfirmBody(name);
        confirmLabel = l10n.commonConfirm;
        isDestructive = false;
      case _MemberMenuAction.demote:
        title = l10n.groupDemoteAdmin;
        message = l10n.groupDemoteConfirmBody(name);
        confirmLabel = l10n.commonConfirm;
        isDestructive = false;
      case _MemberMenuAction.remove:
        title = l10n.groupRemoveMember;
        message = l10n.groupRemoveConfirmBody(name);
        confirmLabel = l10n.groupRemoveMember;
        isDestructive = true;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.kafuColors;
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            ElevatedButton(
              key: const Key('member-action-confirm-button'),
              style: isDestructive
                  ? ElevatedButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.textPrimary,
                    )
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    switch (action) {
      case _MemberMenuAction.promote:
        await onChangeRole(member, GroupMemberRole.admin);
      case _MemberMenuAction.demote:
        await onChangeRole(member, GroupMemberRole.member);
      case _MemberMenuAction.remove:
        await onRemoveMember(member);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(l10n.groupMembersTitle, style: textTheme.titleLarge),
            if (membersAsync.asData != null)
              Text(
                '${membersAsync.asData!.value.length} / ${AppConstants.maxGroupMembers}',
                style: textTheme.labelMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
          ],
        ),
        const SizedBox(height: KafuSpacing.sm),
        AsyncStateView.fromAsyncValue<List<GroupMember>>(
          value: membersAsync,
          isEmpty: (members) => members.isEmpty,
          emptyIcon: Icons.people_outline_rounded,
          onRetry: onRetry,
          dataBuilder: (context, members) {
            return KafuCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  for (var i = 0; i < members.length; i++) ...<Widget>[
                    KafuMemberRow(
                      member: members[i],
                      isSelf: members[i].uid == currentUid,
                      tileKey: Key('group-member-tile-${members[i].uid}'),
                      onTap: onMemberTap == null
                          ? null
                          : () => onMemberTap!(members[i]),
                      trailing: isCurrentUserAdmin
                          ? _buildAdminMenu(
                              context,
                              member: members[i],
                              isSelf: members[i].uid == currentUid,
                            )
                          : null,
                    ),
                    if (i < members.length - 1) const Divider(),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAdminMenu(
    BuildContext context, {
    required GroupMember member,
    required bool isSelf,
  }) {
    final l10n = context.l10n;
    final colors = context.kafuColors;

    return PopupMenuButton<_MemberMenuAction>(
      key: Key('member-actions-${member.uid}'),
      enabled: !isBusy,
      tooltip: l10n.groupManagementTitle,
      onSelected: (action) =>
          _confirmAndExecute(context, member: member, action: action),
      itemBuilder: (context) => <PopupMenuEntry<_MemberMenuAction>>[
        if (!member.isAdmin)
          PopupMenuItem<_MemberMenuAction>(
            value: _MemberMenuAction.promote,
            child: Text(l10n.groupPromoteAdmin),
          )
        else
          PopupMenuItem<_MemberMenuAction>(
            value: _MemberMenuAction.demote,
            child: Text(l10n.groupDemoteAdmin),
          ),
        if (!isSelf)
          PopupMenuItem<_MemberMenuAction>(
            value: _MemberMenuAction.remove,
            child: Text(
              l10n.groupRemoveMember,
              style: TextStyle(color: colors.error),
            ),
          ),
      ],
    );
  }
}
