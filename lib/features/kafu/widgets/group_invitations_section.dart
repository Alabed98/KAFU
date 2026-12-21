import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/models/group_invitation.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Admin-only invitations section: create, copy one-time code, list, revoke (GRP-2).
class GroupInvitationsSection extends ConsumerWidget {
  const GroupInvitationsSection({
    super.key,
    required this.groupId,
    required this.latestCreatedInvitation,
    required this.isBusy,
    required this.onCreateInvitation,
    required this.onRevokeInvitation,
  });

  final String groupId;
  final GroupInvitation? latestCreatedInvitation;
  final bool isBusy;
  final Future<void> Function() onCreateInvitation;
  final Future<void> Function(GroupInvitation invitation) onRevokeInvitation;

  String _formatLocalDateTime(DateTime utcDateTime) {
    final local = utcDateTime.toLocal();
    return DateFormat('dd.MM.yyyy, HH:mm').format(local);
  }

  Future<void> _copyCode(BuildContext context, String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(context.l10n.commonCopied)));
  }

  Future<void> _confirmRevoke(
    BuildContext context,
    GroupInvitation invitation,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.kafuColors;
        return AlertDialog(
          title: Text(l10n.groupRevokeInvitation),
          content: Text(l10n.groupInviteRevokeConfirmBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            ElevatedButton(
              key: const Key('revoke-invitation-confirm-button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.textPrimary,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.groupRevokeInvitation),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await onRevokeInvitation(invitation);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final invitationsAsync = ref.watch(groupInvitationsProvider(groupId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.groupInvitationsTitle, style: textTheme.titleLarge),
        const SizedBox(height: KafuSpacing.sm),
        KafuButton(
          key: const Key('create-invitation-button'),
          label: l10n.groupCreateInvitation,
          icon: Icons.add_link_rounded,
          isLoading: isBusy,
          expand: true,
          onPressed: isBusy ? null : onCreateInvitation,
        ),
        if (latestCreatedInvitation?.code != null) ...<Widget>[
          const SizedBox(height: KafuSpacing.md),
          KafuCard(
            key: const Key('created-invitation-card'),
            borderColor: colors.accent.withValues(alpha: 0.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.groupInviteCodeLabel,
                  style: textTheme.labelMedium?.copyWith(color: colors.accent),
                ),
                const SizedBox(height: KafuSpacing.xs),
                SelectableText(
                  latestCreatedInvitation!.code!,
                  key: const Key('created-invitation-code-text'),
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: KafuSpacing.xs),
                Text(
                  l10n.groupInviteValidUntil(
                    _formatLocalDateTime(latestCreatedInvitation!.expiresAt),
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: KafuSpacing.md),
                KafuButton(
                  key: const Key('copy-invitation-button'),
                  label: l10n.commonCopy,
                  variant: KafuButtonVariant.secondary,
                  icon: Icons.copy_rounded,
                  expand: true,
                  onPressed: () =>
                      _copyCode(context, latestCreatedInvitation!.code!),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: KafuSpacing.md),
        AsyncStateView.fromAsyncValue<List<GroupInvitation>>(
          value: invitationsAsync,
          isEmpty: (items) => items.isEmpty,
          emptyIcon: Icons.vpn_key_outlined,
          emptyTitle: l10n.commonEmptyTitle,
          emptySubtitle: l10n.groupInvitationsEmptySubtitle,
          onRetry: () => ref.invalidate(groupInvitationsProvider(groupId)),
          dataBuilder: (context, invitations) {
            final nowUtc = DateTime.now().toUtc();
            return KafuCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  for (var i = 0; i < invitations.length; i++) ...<Widget>[
                    _InvitationRow(
                      invitation: invitations[i],
                      nowUtc: nowUtc,
                      formattedExpiry: _formatLocalDateTime(
                        invitations[i].expiresAt,
                      ),
                      isBusy: isBusy,
                      onRevoke: () => _confirmRevoke(context, invitations[i]),
                    ),
                    if (i < invitations.length - 1) const Divider(),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _InvitationRow extends StatelessWidget {
  const _InvitationRow({
    required this.invitation,
    required this.nowUtc,
    required this.formattedExpiry,
    required this.isBusy,
    required this.onRevoke,
  });

  final GroupInvitation invitation;
  final DateTime nowUtc;
  final String formattedExpiry;
  final bool isBusy;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final isActive = invitation.isActiveAt(nowUtc);

    final (String statusLabel, Color statusColor) = invitation.revoked
        ? (l10n.groupInviteStatusRevoked, colors.error)
        : isActive
        ? (l10n.groupInviteStatusActive, colors.success)
        : (l10n.groupInviteStatusExpired, colors.warning);

    final shortId = invitation.codeHash.length > 8
        ? invitation.codeHash.substring(0, 8)
        : invitation.codeHash;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: KafuSpacing.md,
        vertical: KafuSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: KafuSpacing.sm,
                        vertical: KafuSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(
                          KafuSpacing.radiusSm,
                        ),
                      ),
                      child: Text(
                        statusLabel,
                        style: textTheme.labelSmall?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: KafuSpacing.sm),
                    Text(
                      '#$shortId',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KafuSpacing.xs),
                Text(
                  l10n.groupInviteValidUntil(formattedExpiry),
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (isActive)
            TextButton(
              key: Key('revoke-invitation-${invitation.codeHash}'),
              onPressed: isBusy ? null : onRevoke,
              child: Text(
                l10n.groupRevokeInvitation,
                style: textTheme.labelLarge?.copyWith(color: colors.error),
              ),
            ),
        ],
      ),
    );
  }
}
