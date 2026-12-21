import 'package:intl/intl.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Header card for [MemberProfileScreen] displaying avatar, display name,
/// `@username`, role badge, local join date, and optional birthday (`KAFU-1`).
class MemberProfileHeaderCard extends StatelessWidget {
  const MemberProfileHeaderCard({
    super.key,
    required this.member,
    required this.userProfile,
    required this.isSelf,
  });

  final GroupMember member;
  final UserProfile? userProfile;
  final bool isSelf;

  String _initials(String source) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) {
      return 'K';
    }
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final rawDisplayName = (userProfile?.displayName.trim().isNotEmpty ?? false)
        ? userProfile!.displayName.trim()
        : member.displayName.trim();
    final rawUsername = (userProfile?.username.trim().isNotEmpty ?? false)
        ? userProfile!.username.trim()
        : member.username.trim();
    final displayTitle = rawDisplayName.isNotEmpty
        ? rawDisplayName
        : rawUsername;
    final photoUrl = (userProfile?.photoUrl?.isNotEmpty ?? false)
        ? userProfile!.photoUrl
        : member.photoUrl;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;
    final birthday = userProfile?.birthday;

    final joinedFormatted = DateFormat('dd.MM.yyyy')
        .format(member.joinedAt.toLocal());

    return KafuCard(
      key: const Key('member-profile-header-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 32,
                backgroundColor: colors.backgroundSecondary,
                backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
                child: hasPhoto
                    ? null
                    : Text(
                        _initials(displayTitle),
                        style: textTheme.headlineSmall?.copyWith(
                          color: colors.accent,
                        ),
                      ),
              ),
              const SizedBox(width: KafuSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isSelf
                          ? l10n.groupMemberSelfLabel(displayTitle)
                          : displayTitle,
                      style: textTheme.headlineSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (rawUsername.isNotEmpty) ...<Widget>[
                      const SizedBox(height: KafuSpacing.xs),
                      Text(
                        '@$rawUsername',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: KafuSpacing.sm),
                    Container(
                      key: const Key('member-profile-role-badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: KafuSpacing.sm,
                        vertical: KafuSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: member.isAdmin
                            ? colors.accent.withValues(alpha: 0.16)
                            : colors.backgroundSecondary,
                        borderRadius: BorderRadius.circular(
                          KafuSpacing.radiusSm,
                        ),
                      ),
                      child: Text(
                        member.isAdmin
                            ? l10n.groupRoleAdmin
                            : l10n.groupRoleMember,
                        style: textTheme.labelSmall?.copyWith(
                          color: member.isAdmin
                              ? colors.accent
                              : colors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.md),
          const Divider(),
          const SizedBox(height: KafuSpacing.sm),
          Row(
            children: <Widget>[
              Icon(
                Icons.calendar_today_outlined,
                size: 18,
                color: colors.textSecondary,
              ),
              const SizedBox(width: KafuSpacing.sm),
              Expanded(
                child: Text(
                  l10n.kafuMemberJoinedAt(joinedFormatted),
                  key: const Key('member-profile-joined-at'),
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (birthday != null) ...<Widget>[
            const SizedBox(height: KafuSpacing.sm),
            Row(
              key: const Key('member-profile-birthday-row'),
              children: <Widget>[
                Icon(
                  Icons.cake_outlined,
                  size: 18,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: KafuSpacing.sm),
                Expanded(
                  child: Text(
                    DateFormat('dd.MM.yyyy').format(birthday.toLocal()),
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
