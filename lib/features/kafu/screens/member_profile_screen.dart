import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/kafu/widgets/member_profile_header_card.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:kafu/widgets/phase_status_card.dart';
import 'package:material_ui/material_ui.dart';

/// Group member profile screen (`KAFU-1`, ADR-005).
///
/// Displays avatar, display name, username, role badge, local join date,
/// optional birthday, a working 1:1 private chat CTA for other members, and
/// an honest Phase 4 notice for personal statistics.
class MemberProfileScreen extends ConsumerStatefulWidget {
  const MemberProfileScreen({super.key, required this.memberUid});

  final String memberUid;

  @override
  ConsumerState<MemberProfileScreen> createState() =>
      _MemberProfileScreenState();
}

class _MemberProfileScreenState extends ConsumerState<MemberProfileScreen> {
  bool _isStartingChat = false;
  AppFailure? _chatFailure;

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

  Future<void> _startPrivateChat(String groupId) async {
    if (_isStartingChat) {
      return;
    }
    setState(() {
      _isStartingChat = true;
      _chatFailure = null;
    });

    try {
      final chatId = await ref
          .read(chatActionsProvider.notifier)
          .createOrGetPrivateChat(groupId: groupId, peerUid: widget.memberUid);
      if (!mounted) {
        return;
      }
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(AppRoutes.chatRoom(chatId));
      }
    } on AppFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() => _chatFailure = failure);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(
        () => _chatFailure = const UnknownFailure(
          debugCode: 'member-profile-private-chat',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isStartingChat = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final session = ref.watch(appSessionProvider);
    final membersAsync = ref.watch(activeGroupMembersProvider);
    final profileAsync = ref.watch(userProfileStreamProvider(widget.memberUid));

    final currentUid = session.uid;
    final activeGroupId = session.activeGroupId;
    final isSelf = currentUid != null && currentUid == widget.memberUid;

    return SafeArea(
      top: false,
      child: ListView(
        padding: KafuSpacing.pagePadding,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                key: const Key('member-profile-back-button'),
                tooltip: l10n.commonBack,
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: _navigateBack,
              ),
              const SizedBox(width: KafuSpacing.xs),
              Expanded(
                child: Text(
                  l10n.kafuMemberProfileTitle,
                  style: textTheme.headlineSmall,
                ),
              ),
            ],
          ),
          if (_chatFailure != null) ...<Widget>[
            const SizedBox(height: KafuSpacing.sm),
            KafuCard(
              key: const Key('member-profile-error-card'),
              borderColor: colors.error.withValues(alpha: 0.5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.error_outline_rounded, color: colors.error),
                  const SizedBox(width: KafuSpacing.sm),
                  Expanded(
                    child: Text(
                      _chatFailure!.localizedMessage(l10n),
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _chatFailure = null),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: KafuSpacing.md),
          AsyncStateView.fromAsyncValue<List<GroupMember>>(
            value: membersAsync,
            isEmpty: (members) =>
                members.where((m) => m.uid == widget.memberUid).isEmpty,
            emptyIcon: Icons.person_off_outlined,
            emptyTitle: l10n.kafuMemberProfileTitle,
            emptySubtitle: l10n.kafuMemberNotFound,
            onRetry: () {
              ref.invalidate(activeGroupMembersProvider);
              ref.invalidate(userProfileStreamProvider(widget.memberUid));
            },
            dataBuilder: (context, members) {
              final member = members.firstWhere(
                (m) => m.uid == widget.memberUid,
              );
              final userProfile = profileAsync.asData?.value;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  MemberProfileHeaderCard(
                    member: member,
                    userProfile: userProfile,
                    isSelf: isSelf,
                  ),
                  if (!isSelf &&
                      activeGroupId != null &&
                      activeGroupId.isNotEmpty) ...<Widget>[
                    const SizedBox(height: KafuSpacing.md),
                    KafuButton(
                      key: const Key('member-profile-private-chat-button'),
                      label: l10n.kafuMemberStartPrivateChat,
                      icon: Icons.chat_bubble_outline_rounded,
                      isLoading: _isStartingChat,
                      expand: true,
                      onPressed: _isStartingChat
                          ? null
                          : () => _startPrivateChat(activeGroupId),
                    ),
                  ],
                  const SizedBox(height: KafuSpacing.lg),
                  PhaseStatusCard(
                    key: const Key('member-profile-stats-card'),
                    icon: Icons.bar_chart_rounded,
                    title: l10n.kafuMemberStatsTitle,
                    body: l10n.kafuMemberStatsPhase4Body,
                    phaseNumber: 4,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
