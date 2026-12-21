import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_list_tile_card.dart';
import 'package:kafu/features/chat/widgets/start_private_chat_sheet.dart';
import 'package:kafu/models/chat_room.dart';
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
import 'package:material_ui/material_ui.dart';

/// Chat Overview tab showing the Group Chat and active 1:1 Private Chats (`CHAT-1`).
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  bool _isOpeningChat = false;
  AppFailure? _actionError;

  void _navigateToChatRoom(String chatId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutes.chatRoom(chatId));
    }
  }

  Future<void> _openGroupChat(ChatRoom? existingRoom) async {
    if (_isOpeningChat) {
      return;
    }
    final groupId = ref.read(appSessionProvider).activeGroupId;
    if (groupId == null || groupId.isEmpty) {
      return;
    }
    if (existingRoom != null) {
      _navigateToChatRoom(existingRoom.id);
      return;
    }
    setState(() {
      _isOpeningChat = true;
      _actionError = null;
    });
    try {
      final chatId = await ref
          .read(chatActionsProvider.notifier)
          .ensureGroupChat(groupId);
      if (mounted) {
        _navigateToChatRoom(chatId);
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _actionError = failure);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _actionError = const UnknownFailure(debugCode: 'open-group-chat'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isOpeningChat = false);
      }
    }
  }

  Future<void> _startPrivateChat() async {
    if (_isOpeningChat) {
      return;
    }
    final groupId = ref.read(appSessionProvider).activeGroupId;
    if (groupId == null || groupId.isEmpty) {
      return;
    }
    final selectedMember = await showStartPrivateChatSheet(context);
    if (!mounted || selectedMember == null) {
      return;
    }
    setState(() {
      _isOpeningChat = true;
      _actionError = null;
    });
    try {
      final chatId = await ref
          .read(chatActionsProvider.notifier)
          .createOrGetPrivateChat(
            groupId: groupId,
            peerUid: selectedMember.uid,
          );
      if (mounted) {
        _navigateToChatRoom(chatId);
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _actionError = failure);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _actionError = const UnknownFailure(
            debugCode: 'start-private-chat',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isOpeningChat = false);
      }
    }
  }

  void _retryAll() {
    ref.invalidate(activeGroupMainChatProvider);
    ref.invalidate(activePrivateChatsProvider);
    ref.invalidate(activeGroupMembersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final session = ref.watch(appSessionProvider);
    final currentUid = session.uid ?? '';
    final groupAsync = ref.watch(activeGroupProvider);
    final groupChatAsync = ref.watch(activeGroupMainChatProvider);
    final privateChatsAsync = ref.watch(activePrivateChatsProvider);
    final membersAsync = ref.watch(activeGroupMembersProvider);

    final membersByUid = <String, GroupMember>{
      for (final member in membersAsync.asData?.value ?? const <GroupMember>[])
        member.uid: member,
    };

    if (groupChatAsync.isLoading && privateChatsAsync.isLoading) {
      return const AsyncStateView(
        status: AsyncViewStatus.loading,
        builder: _emptyBuilder,
      );
    }

    if (groupChatAsync.hasError && privateChatsAsync.hasError) {
      final err = groupChatAsync.error ?? privateChatsAsync.error;
      final message = err is AppFailure
          ? err.localizedMessage(l10n)
          : l10n.commonErrorGeneric;
      return AsyncStateView(
        status: AsyncViewStatus.error,
        errorMessage: message,
        onRetry: _retryAll,
        builder: _emptyBuilder,
      );
    }

    final group = groupAsync.asData?.value;
    final groupTitle = (group?.name.trim().isNotEmpty ?? false)
        ? group!.name
        : l10n.chatGroupMainTitle;

    return ListView(
      padding: KafuSpacing.pagePadding,
      children: <Widget>[
        if (_actionError != null) ...<Widget>[
          KafuCard(
            key: const Key('chat-overview-error-card'),
            borderColor: colors.error.withValues(alpha: 0.5),
            child: Row(
              children: <Widget>[
                Icon(Icons.error_outline_rounded, color: colors.error),
                const SizedBox(width: KafuSpacing.sm),
                Expanded(
                  child: Text(
                    _actionError!.localizedMessage(l10n),
                    style: textTheme.bodyMedium?.copyWith(color: colors.error),
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
                  constraints: const BoxConstraints(
                    minWidth: AppConstants.minTouchTargetSize,
                    minHeight: AppConstants.minTouchTargetSize,
                  ),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => _actionError = null),
                ),
              ],
            ),
          ),
          const SizedBox(height: KafuSpacing.md),
        ],
        Text(
          l10n.chatGroupSectionTitle,
          style: textTheme.titleMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: KafuSpacing.sm),
        groupChatAsync.when(
          loading: () => const KafuCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(KafuSpacing.sm),
                child: CircularProgressIndicator(),
              ),
            ),
          ),
          error: (error, _) => AsyncStateView(
            status: AsyncViewStatus.error,
            errorMessage: error is AppFailure
                ? error.localizedMessage(l10n)
                : l10n.commonErrorGeneric,
            onRetry: () => ref.invalidate(activeGroupMainChatProvider),
            builder: _emptyBuilder,
          ),
          data: (groupChat) => ChatListTileCard(
            key: const Key('chat-group-main-card'),
            title: groupTitle,
            subtitle:
                (groupChat?.lastMessagePreview?.trim().isNotEmpty ?? false)
                ? groupChat!.lastMessagePreview!
                : l10n.chatGroupMainSubtitle,
            timestamp: groupChat?.lastMessageAt,
            photoUrl: group?.photoUrl,
            isGroup: true,
            isBusy: _isOpeningChat,
            onTap: () => _openGroupChat(groupChat),
          ),
        ),
        const SizedBox(height: KafuSpacing.lg),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.chatPrivateSectionTitle,
                style: textTheme.titleMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
            KafuButton(
              key: const Key('chat-start-private-button'),
              label: l10n.chatStartPrivateAction,
              variant: KafuButtonVariant.ghost,
              icon: Icons.add_comment_outlined,
              isLoading: _isOpeningChat,
              onPressed: _startPrivateChat,
            ),
          ],
        ),
        const SizedBox(height: KafuSpacing.sm),
        AsyncStateView.fromAsyncValue<List<ChatRoom>>(
          value: privateChatsAsync,
          isEmpty: (chats) => chats.isEmpty,
          emptyIcon: Icons.forum_outlined,
          emptyTitle: l10n.chatPrivateEmptyTitle,
          emptySubtitle: l10n.chatPrivateEmptyBody,
          emptyActionLabel: l10n.chatStartPrivateAction,
          onEmptyAction: _startPrivateChat,
          onRetry: () => ref.invalidate(activePrivateChatsProvider),
          dataBuilder: (context, chats) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final room in chats) ...<Widget>[
                _buildPrivateTile(room, currentUid, membersByUid),
                const SizedBox(height: KafuSpacing.sm),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrivateTile(
    ChatRoom room,
    String currentUid,
    Map<String, GroupMember> membersByUid,
  ) {
    final peerUid = room.peerUidFor(currentUid);
    final peer = peerUid == null ? null : membersByUid[peerUid];
    final peerTitle = (peer?.displayName.trim().isNotEmpty ?? false)
        ? peer!.displayName
        : (room.title?.trim().isNotEmpty ?? false)
        ? room.title!
        : context.l10n.chatMessageAnonymizedAuthor;
    final preview = (room.lastMessagePreview?.trim().isNotEmpty ?? false)
        ? room.lastMessagePreview!
        : context.l10n.chatNoMessagesYet;
    return ChatListTileCard(
      key: Key('chat-private-card-${room.id}'),
      title: peerTitle,
      subtitle: preview,
      timestamp: room.lastMessageAt,
      photoUrl: peer?.photoUrl,
      isGroup: false,
      isBusy: false,
      onTap: () => _navigateToChatRoom(room.id),
    );
  }
}

Widget _emptyBuilder(BuildContext _) => const SizedBox.shrink();
