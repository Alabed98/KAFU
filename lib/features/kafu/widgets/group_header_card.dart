import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Group header displaying avatar, name, member count, and admin edit actions.
class GroupHeaderCard extends StatelessWidget {
  const GroupHeaderCard({
    super.key,
    required this.group,
    required this.isAdmin,
    required this.isBusy,
    required this.onRename,
    required this.onPickAndUploadAvatar,
  });

  final Group group;
  final bool isAdmin;
  final bool isBusy;
  final Future<void> Function(String newName) onRename;
  final Future<void> Function() onPickAndUploadAvatar;

  Future<void> _showRenameDialog(BuildContext context) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _RenameGroupDialog(initialName: group.name),
    );
    if (newName != null && newName.isNotEmpty && newName != group.name) {
      await onRename(newName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = group.photoUrl != null && group.photoUrl!.isNotEmpty;

    return KafuCard(
      key: const Key('group-management-header-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 32,
                backgroundColor: colors.backgroundSecondary,
                backgroundImage: hasPhoto
                    ? NetworkImage(group.photoUrl!)
                    : null,
                child: hasPhoto
                    ? null
                    : Icon(
                        Icons.groups_rounded,
                        size: 32,
                        color: colors.accent,
                      ),
              ),
              const SizedBox(width: KafuSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(group.name, style: textTheme.headlineSmall),
                    const SizedBox(height: KafuSpacing.xs),
                    Text(
                      l10n.groupMemberCount(
                        group.memberCount,
                        AppConstants.maxGroupMembers,
                      ),
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isAdmin) ...<Widget>[
            const SizedBox(height: KafuSpacing.md),
            Wrap(
              spacing: KafuSpacing.sm,
              runSpacing: KafuSpacing.sm,
              children: <Widget>[
                KafuButton(
                  key: const Key('group-edit-name-button'),
                  label: l10n.groupNameLabel,
                  variant: KafuButtonVariant.secondary,
                  icon: Icons.edit_outlined,
                  onPressed: isBusy ? null : () => _showRenameDialog(context),
                ),
                KafuButton(
                  key: const Key('group-edit-avatar-button'),
                  label: l10n.profilePickAvatar,
                  variant: KafuButtonVariant.secondary,
                  icon: Icons.photo_camera_outlined,
                  isLoading: isBusy,
                  onPressed: isBusy ? null : onPickAndUploadAvatar,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RenameGroupDialog extends StatefulWidget {
  const _RenameGroupDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameGroupDialog> createState() => _RenameGroupDialogState();
}

class _RenameGroupDialogState extends State<_RenameGroupDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.groupNameLabel),
      content: Form(
        key: _formKey,
        child: TextFormField(
          key: const Key('rename-group-field'),
          controller: _controller,
          autofocus: true,
          maxLength: GroupRepository.maxGroupNameLength,
          decoration: InputDecoration(labelText: l10n.groupNameLabel),
          validator: (value) => GroupRepository.validateGroupName(value, l10n),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        ElevatedButton(
          key: const Key('rename-group-confirm-button'),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(_controller.text.trim());
            }
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
