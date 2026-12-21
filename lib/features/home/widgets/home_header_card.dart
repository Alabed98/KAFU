import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_formatters.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:kafu/widgets/kafu_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Home header displaying KAFU brand logo, greeting, profile avatar shortcut,
/// active group name, and real member count (`HOME-1`).
class HomeHeaderCard extends StatelessWidget {
  const HomeHeaderCard({super.key, required this.group, required this.profile});

  final Group group;
  final UserProfile? profile;

  void _openSettings(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(AppRoutes.settings);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final displayName = profile?.displayName.trim() ?? '';
    final greetingText = displayName.isNotEmpty
        ? l10n.homeGreeting(displayName)
        : l10n.appName;
    final photoUrl = profile?.photoUrl;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return KafuCard(
      key: const Key('home-header-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: KafuLogo(size: KafuLogoSize.compact),
                ),
              ),
              Semantics(
                button: true,
                label: l10n.navOpenSettings,
                child: Tooltip(
                  message: l10n.navOpenSettings,
                  child: InkResponse(
                    key: const Key('home-profile-avatar-button'),
                    onTap: () => _openSettings(context),
                    radius: AppConstants.minTouchTargetSize / 2,
                    child: SizedBox(
                      width: AppConstants.minTouchTargetSize,
                      height: AppConstants.minTouchTargetSize,
                      child: Center(
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: colors.backgroundSecondary,
                          backgroundImage: hasPhoto
                              ? NetworkImage(photoUrl)
                              : null,
                          child: hasPhoto
                              ? null
                              : Text(
                                  initialsForDisplayName(displayName),
                                  style: textTheme.labelLarge?.copyWith(
                                    color: colors.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: KafuSpacing.sm),
          Text(
            greetingText,
            style: textTheme.headlineSmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: KafuSpacing.sm),
          Wrap(
            spacing: KafuSpacing.sm,
            runSpacing: KafuSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: KafuSpacing.sm,
                  vertical: KafuSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: colors.backgroundSecondary,
                  borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.groups_rounded, size: 16, color: colors.accent),
                    const SizedBox(width: KafuSpacing.xs),
                    Flexible(
                      child: Text(
                        group.name,
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.people_outline_rounded,
                    size: 16,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: KafuSpacing.xs),
                  Text(
                    l10n.groupMemberCount(
                      group.memberCount,
                      AppConstants.maxGroupMembers,
                    ),
                    key: const Key('home-member-count-text'),
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
