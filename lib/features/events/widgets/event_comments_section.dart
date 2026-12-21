import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/repositories/event_repository.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Real-time event comments section with composer and permission-gated deletion
/// (comment author or group admin, `EVT-4`).
class EventCommentsSection extends StatefulWidget {
  const EventCommentsSection({
    super.key,
    required this.commentsAsync,
    required this.members,
    required this.currentUid,
    required this.isCurrentUserAdmin,
    required this.isBusy,
    required this.onAddComment,
    required this.onDeleteComment,
    required this.onRetry,
  });

  final AsyncValue<List<EventComment>> commentsAsync;
  final List<GroupMember> members;
  final String? currentUid;
  final bool isCurrentUserAdmin;
  final bool isBusy;
  final Future<bool> Function(String text) onAddComment;
  final Future<void> Function(EventComment comment) onDeleteComment;
  final VoidCallback onRetry;

  @override
  State<EventCommentsSection> createState() => _EventCommentsSectionState();
}

class _EventCommentsSectionState extends State<EventCommentsSection> {
  final _commentController = TextEditingController();
  String? _validationError;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitComment() async {
    if (widget.isBusy) {
      return;
    }
    final text = _commentController.text;
    final error = EventRepository.validateCommentText(text);
    if (error != null) {
      setState(() => _validationError = error);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _validationError = null);
    final succeeded = await widget.onAddComment(text.trim());
    if (mounted && succeeded) {
      _commentController.clear();
    }
  }

  Future<void> _confirmDelete(EventComment comment) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.commonDelete),
          content: Text(l10n.eventCommentDeleteConfirmBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            KafuButton(
              key: Key('event-comment-delete-confirm-${comment.id}'),
              label: l10n.commonDelete,
              variant: KafuButtonVariant.destructive,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await widget.onDeleteComment(comment);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final memberByUid = <String, GroupMember>{
      for (final member in widget.members) member.uid: member,
    };

    return KafuCard(
      key: const Key('event-comments-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.eventCommentsTitle, style: textTheme.titleSmall),
          const SizedBox(height: KafuSpacing.md),
          AsyncStateView.fromAsyncValue<List<EventComment>>(
            value: widget.commentsAsync,
            isEmpty: (list) => list.isEmpty,
            emptyIcon: Icons.chat_bubble_outline_rounded,
            emptyTitle: l10n.eventCommentsEmpty,
            emptySubtitle: l10n.eventCommentInputHint,
            onRetry: widget.onRetry,
            dataBuilder: (context, comments) {
              return Column(
                children: <Widget>[
                  for (var i = 0; i < comments.length; i++) ...<Widget>[
                    _CommentItem(
                      comment: comments[i],
                      member: memberByUid[comments[i].authorId],
                      canDelete:
                          widget.currentUid != null &&
                          (comments[i].authorId == widget.currentUid ||
                              widget.isCurrentUserAdmin),
                      disabled: widget.isBusy,
                      onDelete: () => _confirmDelete(comments[i]),
                    ),
                    if (i < comments.length - 1)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: KafuSpacing.sm),
                        child: Divider(),
                      ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: KafuSpacing.md),
          const Divider(),
          const SizedBox(height: KafuSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('event-comment-input'),
                  controller: _commentController,
                  enabled: !widget.isBusy,
                  maxLength: AppConstants.maxEventCommentLength,
                  maxLines: 3,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  onChanged: (_) {
                    if (_validationError != null) {
                      setState(() => _validationError = null);
                    }
                  },
                  onSubmitted: (_) => _submitComment(),
                  decoration: InputDecoration(
                    hintText: l10n.eventCommentInputHint,
                    errorText: _validationError,
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: KafuSpacing.sm),
              IconButton(
                key: const Key('event-comment-send-button'),
                tooltip: l10n.eventCommentSendAction,
                style: IconButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: colors.backgroundPrimary,
                  minimumSize: const Size(
                    AppConstants.minTouchTargetSize,
                    AppConstants.minTouchTargetSize,
                  ),
                ),
                icon: const Icon(Icons.send_rounded),
                onPressed: widget.isBusy ? null : _submitComment,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CommentItem extends StatelessWidget {
  const _CommentItem({
    required this.comment,
    required this.member,
    required this.canDelete,
    required this.disabled,
    required this.onDelete,
  });

  final EventComment comment;
  final GroupMember? member;
  final bool canDelete;
  final bool disabled;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final authorName = comment.authorDisplayName.trim().isNotEmpty
        ? comment.authorDisplayName
        : (member?.displayName ?? comment.authorId);

    return Row(
      key: Key('event-comment-${comment.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        EventMemberAvatar(
          displayName: authorName,
          photoUrl: member?.photoUrl,
          radius: 16,
        ),
        const SizedBox(width: KafuSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      authorName,
                      style: textTheme.labelLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: KafuSpacing.sm),
                  Text(
                    formatEventLocalDateTime(comment.createdAt),
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: KafuSpacing.xs),
              Text(comment.text, style: textTheme.bodyMedium),
            ],
          ),
        ),
        if (canDelete)
          IconButton(
            key: Key('event-comment-delete-${comment.id}'),
            tooltip: l10n.commonDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: colors.error,
            ),
            onPressed: disabled ? null : onDelete,
          ),
      ],
    );
  }
}
