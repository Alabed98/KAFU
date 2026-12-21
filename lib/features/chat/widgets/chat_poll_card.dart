import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/chat/widgets/chat_poll_option_tile.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/poll_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Embedded live poll card rendered inside a chat bubble (`CHAT-5`).
///
/// Supports live vote counts, percentages, single changeable vote per member,
/// and closing by the poll creator or a group admin.
class ChatPollCard extends ConsumerStatefulWidget {
  const ChatPollCard({
    super.key,
    required this.pollId,
    required this.fallbackQuestion,
    required this.isGroupAdmin,
  });

  final String pollId;
  final String fallbackQuestion;
  final bool isGroupAdmin;

  @override
  ConsumerState<ChatPollCard> createState() => _ChatPollCardState();
}

class _ChatPollCardState extends ConsumerState<ChatPollCard> {
  bool _isMutating = false;
  AppFailure? _error;

  Future<void> _castVote(GroupPoll poll, String optionId) async {
    if (_isMutating || poll.isClosed) {
      return;
    }
    final session = ref.read(appSessionProvider);
    final groupId = session.activeGroupId;
    final uid = session.uid;
    if (groupId == null || uid == null) {
      return;
    }
    setState(() {
      _isMutating = true;
      _error = null;
    });
    try {
      await ref
          .read(pollActionsProvider.notifier)
          .castVote(
            groupId: groupId,
            pollId: poll.id,
            uid: uid,
            optionId: optionId,
          );
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _error = failure);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = const UnknownFailure(debugCode: 'poll-vote-ui'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  Future<void> _confirmAndClosePoll(GroupPoll poll) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.pollCloseAction),
        content: Text(l10n.pollCloseConfirmBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: Key('poll-close-confirm-${poll.id}'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.commonConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final groupId = ref.read(appSessionProvider).activeGroupId;
    if (groupId == null) {
      return;
    }
    setState(() {
      _isMutating = true;
      _error = null;
    });
    try {
      await ref
          .read(pollActionsProvider.notifier)
          .closePoll(groupId: groupId, pollId: poll.id);
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _error = failure);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = const UnknownFailure(debugCode: 'poll-close-ui'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final currentUid = ref.watch(
      appSessionProvider.select((session) => session.uid),
    );
    final pollAsync = ref.watch(pollStreamProvider(widget.pollId));
    final resultsAsync = ref.watch(pollResultsProvider(widget.pollId));

    if (pollAsync.isLoading || resultsAsync.isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: KafuSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: KafuSpacing.sm),
            Text(
              l10n.commonLoading,
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      );
    }

    if (pollAsync.hasError || resultsAsync.hasError) {
      final err = pollAsync.error ?? resultsAsync.error;
      final message = err is AppFailure
          ? err.localizedMessage(l10n)
          : l10n.commonErrorGeneric;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            message,
            style: textTheme.bodySmall?.copyWith(color: colors.error),
          ),
          TextButton(
            onPressed: () {
              ref.invalidate(pollStreamProvider(widget.pollId));
              ref.invalidate(pollVotesStreamProvider(widget.pollId));
            },
            child: Text(l10n.commonRetry),
          ),
        ],
      );
    }

    final poll = pollAsync.asData?.value;
    final results = resultsAsync.asData?.value;
    if (poll == null || results == null) {
      return Text(
        widget.fallbackQuestion.isNotEmpty
            ? widget.fallbackQuestion
            : l10n.pollTitle,
        style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
      );
    }

    final canClose =
        !poll.isClosed && (poll.createdBy == currentUid || widget.isGroupAdmin);

    return Column(
      key: Key('chat-poll-card-${poll.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.poll_rounded, size: 18, color: colors.accent),
            const SizedBox(width: KafuSpacing.xs),
            Text(
              l10n.pollTitle,
              style: textTheme.labelMedium?.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: KafuSpacing.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: poll.isClosed
                    ? colors.backgroundSecondary
                    : colors.success.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(KafuSpacing.radiusFull),
              ),
              child: Text(
                poll.isClosed ? l10n.pollClosedBadge : l10n.pollOpenBadge,
                style: textTheme.labelSmall?.copyWith(
                  color: poll.isClosed ? colors.textSecondary : colors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: KafuSpacing.sm),
        Text(poll.question, style: textTheme.titleSmall),
        const SizedBox(height: KafuSpacing.sm),
        for (final tally in results.tallies)
          Padding(
            padding: const EdgeInsets.only(bottom: KafuSpacing.xs),
            child: ChatPollOptionTile(
              pollId: poll.id,
              tally: tally,
              isClosed: poll.isClosed,
              isMutating: _isMutating,
              onTap: () => _castVote(poll, tally.option.id),
            ),
          ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: KafuSpacing.xs),
          Text(
            _error!.localizedMessage(l10n),
            style: textTheme.labelSmall?.copyWith(color: colors.error),
          ),
        ],
        const SizedBox(height: KafuSpacing.xs),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.pollVoteCount(results.totalVotes),
                style: textTheme.labelSmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
            if (canClose)
              TextButton(
                key: Key('poll-close-button-${poll.id}'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    AppConstants.minTouchTargetSize,
                    AppConstants.minTouchTargetSize,
                  ),
                  foregroundColor: colors.warning,
                ),
                onPressed: _isMutating
                    ? null
                    : () => _confirmAndClosePoll(poll),
                child: Text(l10n.pollCloseAction),
              ),
          ],
        ),
        if (!poll.isClosed)
          Text(
            l10n.pollChangeVoteHint,
            style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
          ),
      ],
    );
  }
}
