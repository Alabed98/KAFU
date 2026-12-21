import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_avatar.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:material_ui/material_ui.dart';

/// Modal bottom sheet letting the user pick a group member for a 1:1 chat (`CHAT-1`).
Future<GroupMember?> showStartPrivateChatSheet(BuildContext context) {
  return showModalBottomSheet<GroupMember>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _StartPrivateChatSheet(),
  );
}

class _StartPrivateChatSheet extends ConsumerWidget {
  const _StartPrivateChatSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final currentUid = ref.watch(
      appSessionProvider.select((session) => session.uid),
    );
    final membersAsync = ref.watch(activeGroupMembersProvider);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            KafuSpacing.md,
            KafuSpacing.md,
            KafuSpacing.md,
            KafuSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.chatStartPrivateTitle,
                      style: textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
                    constraints: const BoxConstraints(
                      minWidth: AppConstants.minTouchTargetSize,
                      minHeight: AppConstants.minTouchTargetSize,
                    ),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: KafuSpacing.sm),
              Flexible(
                child: AsyncStateView.fromAsyncValue<List<GroupMember>>(
                  value: membersAsync,
                  isEmpty: (members) =>
                      members.where((m) => m.uid != currentUid).isEmpty,
                  emptyIcon: Icons.person_outline_rounded,
                  emptyTitle: l10n.chatStartPrivateTitle,
                  emptySubtitle: l10n.chatStartPrivateEmpty,
                  onRetry: () => ref.invalidate(activeGroupMembersProvider),
                  dataBuilder: (context, members) {
                    final peers = members
                        .where((m) => m.uid != currentUid)
                        .toList(growable: false);
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: peers.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: KafuSpacing.xs),
                      itemBuilder: (context, index) {
                        final peer = peers[index];
                        return Material(
                          color: colors.surfaceCard,
                          borderRadius: BorderRadius.circular(
                            KafuSpacing.radiusMd,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: Key('start-private-member-${peer.uid}'),
                            onTap: () => Navigator.of(context).pop(peer),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: AppConstants.minTouchTargetSize + 12,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: KafuSpacing.md,
                                  vertical: KafuSpacing.sm,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    ChatAvatar(
                                      label: peer.displayName,
                                      photoUrl: peer.photoUrl,
                                      radius: 20,
                                    ),
                                    const SizedBox(width: KafuSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Text(
                                            peer.displayName,
                                            style: textTheme.titleSmall,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (peer.username.isNotEmpty)
                                            Text(
                                              '@${peer.username}',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: colors.textSecondary,
                                                  ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: colors.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
