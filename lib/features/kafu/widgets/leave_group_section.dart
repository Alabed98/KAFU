import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Destructive Leave-Group section enforcing PRD §2 last-admin / sole-member disclosure.
class LeaveGroupSection extends StatelessWidget {
  const LeaveGroupSection({
    super.key,
    required this.memberCount,
    required this.isCurrentUserAdmin,
    required this.adminCount,
    required this.isBusy,
    required this.onConfirmLeave,
  });

  final int memberCount;
  final bool isCurrentUserAdmin;
  final int adminCount;
  final bool isBusy;
  final Future<void> Function() onConfirmLeave;

  Future<void> _showLeaveDialog(BuildContext context) async {
    final l10n = context.l10n;
    final isSoleMember = memberCount <= 1;
    final isLastAdminWithOthers =
        isCurrentUserAdmin && adminCount <= 1 && memberCount > 1;

    final String explanation = isSoleMember
        ? l10n.groupLeaveSoleMemberBody
        : isLastAdminWithOthers
        ? '${l10n.errorLastAdmin} ${l10n.groupLeaveLastAdminExtra}'
        : l10n.groupLeaveConfirmBody;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.kafuColors;
        return AlertDialog(
          title: Text(l10n.groupLeaveAction),
          content: Text(explanation),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            ElevatedButton(
              key: const Key('leave-group-confirm-button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.textPrimary,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.groupLeaveAction),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await onConfirmLeave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return KafuCard(
      borderColor: colors.error.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.groupLeaveAction,
            style: textTheme.titleMedium?.copyWith(color: colors.error),
          ),
          const SizedBox(height: KafuSpacing.xs),
          Text(
            l10n.groupLeaveRuleHint,
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: KafuSpacing.md),
          KafuButton(
            key: const Key('leave-group-button'),
            label: l10n.groupLeaveAction,
            variant: KafuButtonVariant.destructive,
            icon: Icons.exit_to_app_rounded,
            isLoading: isBusy,
            expand: true,
            onPressed: isBusy ? null : () => _showLeaveDialog(context),
          ),
        ],
      ),
    );
  }
}
