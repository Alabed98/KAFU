import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Accessible member row shared by KAFU tab and group management member lists.
class KafuMemberRow extends StatelessWidget {
  const KafuMemberRow({
    super.key,
    required this.member,
    required this.isSelf,
    this.tileKey,
    this.onTap,
    this.trailing,
  });

  final GroupMember member;
  final bool isSelf;
  final Key? tileKey;
  final VoidCallback? onTap;
  final Widget? trailing;

  String _initials() {
    final source = member.displayName.trim().isNotEmpty
        ? member.displayName.trim()
        : member.username.trim();
    if (source.isEmpty) {
      return 'K';
    }
    return source.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = member.photoUrl != null && member.photoUrl!.isNotEmpty;
    final displayTitle = member.displayName.isNotEmpty
        ? member.displayName
        : member.username;
    final labelTitle = isSelf
        ? l10n.groupMemberSelfLabel(displayTitle)
        : displayTitle;

    final infoContent = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppConstants.minTouchTargetSize,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: KafuSpacing.md,
          vertical: KafuSpacing.sm,
        ),
        child: Row(
          children: <Widget>[
            CircleAvatar(
              radius: 20,
              backgroundColor: colors.backgroundSecondary,
              backgroundImage: hasPhoto ? NetworkImage(member.photoUrl!) : null,
              child: hasPhoto
                  ? null
                  : Text(
                      _initials(),
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.accent,
                      ),
                    ),
            ),
            const SizedBox(width: KafuSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    labelTitle,
                    style: textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (member.username.isNotEmpty)
                    Text(
                      '@${member.username}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: KafuSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: KafuSpacing.sm,
                vertical: KafuSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: member.isAdmin
                    ? colors.accent.withValues(alpha: 0.16)
                    : colors.backgroundSecondary,
                borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
              ),
              child: Text(
                member.isAdmin ? l10n.groupRoleAdmin : l10n.groupRoleMember,
                style: textTheme.labelSmall?.copyWith(
                  color: member.isAdmin ? colors.accent : colors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (trailing == null && onTap != null) ...<Widget>[
              const SizedBox(width: KafuSpacing.xs),
              Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
            ],
          ],
        ),
      ),
    );

    final interactiveInfo = onTap == null
        ? infoContent
        : Semantics(
            button: true,
            label: '$labelTitle, ${l10n.kafuMembersSectionAction}',
            child: InkWell(key: tileKey, onTap: onTap, child: infoContent),
          );

    if (trailing == null) {
      return interactiveInfo;
    }

    return Row(
      children: <Widget>[
        Expanded(child: interactiveInfo),
        Padding(
          padding: const EdgeInsets.only(right: KafuSpacing.xs),
          child: trailing!,
        ),
      ],
    );
  }
}
