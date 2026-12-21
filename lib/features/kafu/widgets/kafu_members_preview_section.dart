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

/// Interactive member directory on the KAFU tab linking to member profiles
/// (`KAFU-1`, `KAFU-2`).
class KafuMembersPreviewSection extends StatelessWidget {
  const KafuMembersPreviewSection({
    super.key,
    required this.membersAsync,
    required this.currentUid,
    required this.onRetry,
    required this.onMemberTap,
  });

  final AsyncValue<List<GroupMember>> membersAsync;
  final String? currentUid;
  final VoidCallback onRetry;
  final ValueChanged<GroupMember> onMemberTap;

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
              key: const Key('kafu-members-preview-card'),
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  for (var i = 0; i < members.length; i++) ...<Widget>[
                    KafuMemberRow(
                      member: members[i],
                      isSelf: members[i].uid == currentUid,
                      tileKey: Key('kafu-member-tile-${members[i].uid}'),
                      onTap: () => onMemberTap(members[i]),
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
}
