import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/kafu/widgets/kafu_members_preview_section.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:kafu/widgets/phase_status_card.dart';
import 'package:material_ui/material_ui.dart';

/// Main screen for the 5th bottom navigation tab `KAFU` (`KAFU-1`, `KAFU-2`,
/// and honest Phase 4 status).
class KafuTabScreen extends ConsumerWidget {
  const KafuTabScreen({super.key});

  void _openGroupManagement(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutes.kafuGroupManagement);
    }
  }

  void _openMemberProfile(BuildContext context, GroupMember member) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(AppRoutes.kafuMemberProfile(member.uid));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.watch(appSessionProvider);
    final groupAsync = ref.watch(activeGroupProvider);

    return SafeArea(
      top: false,
      child: ListView(
        padding: KafuSpacing.pagePadding,
        children: <Widget>[
          AsyncStateView.fromAsyncValue<Group?>(
            value: groupAsync,
            isEmpty: (group) => group == null,
            emptyIcon: Icons.groups_outlined,
            emptyTitle: l10n.groupGateTitle,
            emptySubtitle: l10n.groupGateSubtitle,
            onRetry: () => ref.invalidate(activeGroupProvider),
            dataBuilder: (context, group) {
              final membersAsync = ref.watch(activeGroupMembersProvider);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _ActiveGroupOverviewCard(
                    group: group!,
                    onManageTap: () => _openGroupManagement(context),
                  ),
                  const SizedBox(height: KafuSpacing.md),
                  KafuButton(
                    key: const Key('kafu-open-group-management-button'),
                    label: l10n.kafuOpenGroupManagement,
                    icon: Icons.manage_accounts_rounded,
                    expand: true,
                    onPressed: () => _openGroupManagement(context),
                  ),
                  const SizedBox(height: KafuSpacing.lg),
                  KafuMembersPreviewSection(
                    membersAsync: membersAsync,
                    currentUid: session.uid,
                    onRetry: () => ref.invalidate(activeGroupMembersProvider),
                    onMemberTap: (member) =>
                        _openMemberProfile(context, member),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: KafuSpacing.lg),
          PhaseStatusCard(
            icon: Icons.groups_rounded,
            title: l10n.kafuOverviewTitle,
            body: l10n.kafuOverviewBody,
            phaseNumber: 4,
            footer: const _Phase4ModulesNotice(),
          ),
        ],
      ),
    );
  }
}

class _ActiveGroupOverviewCard extends StatelessWidget {
  const _ActiveGroupOverviewCard({
    required this.group,
    required this.onManageTap,
  });

  final Group group;
  final VoidCallback onManageTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = group.photoUrl != null && group.photoUrl!.isNotEmpty;

    return KafuCard(
      key: const Key('kafu-active-group-card'),
      onTap: onManageTap,
      semanticLabel: '${group.name}, ${l10n.kafuOpenGroupManagement}',
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 28,
            backgroundColor: colors.backgroundSecondary,
            backgroundImage: hasPhoto ? NetworkImage(group.photoUrl!) : null,
            child: hasPhoto
                ? null
                : Icon(Icons.groups_rounded, color: colors.accent, size: 28),
          ),
          const SizedBox(width: KafuSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  group.name,
                  style: textTheme.titleLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: KafuSpacing.xs),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.people_outline_rounded,
                      size: 16,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: KafuSpacing.xs),
                    Flexible(
                      child: Text(
                        l10n.groupMemberCount(
                          group.memberCount,
                          AppConstants.maxGroupMembers,
                        ),
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: KafuSpacing.sm),
          Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
        ],
      ),
    );
  }
}

/// Non-interactive roadmap overview for upcoming Phase 4 KAFU modules.
class _Phase4ModulesNotice extends StatelessWidget {
  const _Phase4ModulesNotice();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final upcomingModules = <(IconData, String)>[
      (Icons.account_balance_wallet_outlined, l10n.kafuModuleExpenses),
      (Icons.photo_library_outlined, l10n.kafuModuleAlbum),
      (Icons.cake_outlined, l10n.kafuModuleBirthdays),
      (Icons.bar_chart_rounded, l10n.kafuModuleStats),
    ];

    return Wrap(
      spacing: KafuSpacing.sm,
      runSpacing: KafuSpacing.sm,
      children: upcomingModules
          .map(
            (module) => Container(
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
                  Icon(module.$1, size: 16, color: colors.textSecondary),
                  const SizedBox(width: KafuSpacing.xs),
                  Text(
                    module.$2,
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}
