import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_comments_section.dart';
import 'package:kafu/features/events/widgets/event_detail_header_card.dart';
import 'package:kafu/features/events/widgets/event_reminder_card.dart';
import 'package:kafu/features/events/widgets/event_rsvp_section.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/event_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Full event details screen with RSVP selection, grouped participants,
/// real-time comments, computed reminder schedule, and creator/admin
/// edit/delete actions (`EVT-1..EVT-6`).
class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({super.key, required this.eventId});

  final String eventId;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  bool _isBusy = false;
  AppFailure? _actionFailure;

  Future<bool> _runAction(Future<void> Function() action) async {
    if (_isBusy) {
      return false;
    }
    setState(() {
      _isBusy = true;
      _actionFailure = null;
    });
    try {
      await action();
      return true;
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _actionFailure = failure);
      }
      return false;
    } catch (_) {
      if (mounted) {
        setState(
          () => _actionFailure = const UnknownFailure(
            debugCode: 'event-detail-action',
          ),
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _setRsvp(GroupEvent event, EventRsvpStatus status) async {
    final session = ref.read(appSessionProvider);
    final uid = session.uid;
    if (uid == null || uid.isEmpty) {
      return;
    }
    await _runAction(
      () => ref
          .read(eventActionsProvider.notifier)
          .setEventRsvp(
            groupId: event.groupId,
            eventId: event.id,
            uid: uid,
            status: status,
          ),
    );
  }

  Future<bool> _addComment(GroupEvent event, String text) {
    final session = ref.read(appSessionProvider);
    final uid = session.uid;
    if (uid == null || uid.isEmpty) {
      return Future<bool>.value(false);
    }
    return _runAction(
      () => ref
          .read(eventActionsProvider.notifier)
          .addEventComment(
            groupId: event.groupId,
            eventId: event.id,
            authorId: uid,
            authorDisplayName: session.profile?.displayName ?? '',
            text: text,
          ),
    );
  }

  Future<void> _deleteComment(GroupEvent event, EventComment comment) async {
    await _runAction(
      () => ref
          .read(eventActionsProvider.notifier)
          .deleteEventComment(
            groupId: event.groupId,
            eventId: event.id,
            commentId: comment.id,
          ),
    );
  }

  Future<void> _confirmDeleteEvent(GroupEvent event) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.eventDeleteConfirmTitle),
          content: Text(l10n.eventDeleteConfirmBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            KafuButton(
              key: const Key('event-delete-confirm-button'),
              label: l10n.commonDelete,
              variant: KafuButtonVariant.destructive,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }

    final deleted = await _runAction(
      () => ref
          .read(eventActionsProvider.notifier)
          .deleteEvent(groupId: event.groupId, eventId: event.id),
    );
    if (!deleted || !mounted) {
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.events);
      }
    }
  }

  void _retryAll() {
    ref.invalidate(eventStreamProvider(widget.eventId));
    ref.invalidate(eventResponsesStreamProvider(widget.eventId));
    ref.invalidate(eventCommentsStreamProvider(widget.eventId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final session = ref.watch(appSessionProvider);
    final eventAsync = ref.watch(eventStreamProvider(widget.eventId));
    final responsesAsync = ref.watch(
      eventResponsesStreamProvider(widget.eventId),
    );
    final commentsAsync = ref.watch(
      eventCommentsStreamProvider(widget.eventId),
    );
    final members =
        ref.watch(activeGroupMembersProvider).asData?.value ??
        const <GroupMember>[];

    final currentUid = session.uid;
    final isCurrentUserAdmin =
        members.where((m) => m.uid == currentUid).firstOrNull?.isAdmin ?? false;
    final loadedEvent = eventAsync.asData?.value;
    final canManageEvent =
        loadedEvent != null &&
        currentUid != null &&
        (loadedEvent.createdBy == currentUid || isCurrentUserAdmin);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.eventDetailTitle),
        actions: <Widget>[
          if (canManageEvent) ...<Widget>[
            IconButton(
              key: const Key('event-detail-edit-button'),
              tooltip: l10n.eventEditTitle,
              icon: const Icon(Icons.edit_outlined),
              onPressed: _isBusy
                  ? null
                  : () =>
                        GoRouter.maybeOf(context)
                            ?.push(AppRoutes.eventEdit(loadedEvent.id)),
            ),
            IconButton(
              key: const Key('event-detail-delete-button'),
              tooltip: l10n.eventDeleteAction,
              icon: Icon(Icons.delete_outline_rounded, color: colors.error),
              onPressed: _isBusy
                  ? null
                  : () => _confirmDeleteEvent(loadedEvent),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: AsyncStateView.fromAsyncValue<GroupEvent?>(
          value: eventAsync,
          isEmpty: (event) => event == null,
          emptyIcon: Icons.event_busy_outlined,
          emptyTitle: l10n.commonEmptyTitle,
          emptySubtitle: l10n.commonEmptySubtitle,
          onRetry: _retryAll,
          dataBuilder: (context, event) {
            final currentEvent = event!;
            return ListView(
              padding: KafuSpacing.pagePadding,
              children: <Widget>[
                if (_actionFailure != null) ...<Widget>[
                  KafuCard(
                    key: const Key('event-detail-error-card'),
                    borderColor: colors.error.withValues(alpha: 0.5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(Icons.error_outline_rounded, color: colors.error),
                        const SizedBox(width: KafuSpacing.sm),
                        Expanded(
                          child: Text(
                            _actionFailure!.localizedMessage(l10n),
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.error,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.commonClose,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () =>
                              setState(() => _actionFailure = null),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                EventDetailHeaderCard(event: currentEvent),
                const SizedBox(height: KafuSpacing.md),
                EventReminderCard(startAtUtc: currentEvent.startAt),
                const SizedBox(height: KafuSpacing.md),
                EventRsvpSection(
                  responsesAsync: responsesAsync,
                  members: members,
                  currentUid: currentUid,
                  isUpdating: _isBusy,
                  onSelectStatus: (status) => _setRsvp(currentEvent, status),
                  onRetry: () => ref.invalidate(
                    eventResponsesStreamProvider(widget.eventId),
                  ),
                ),
                const SizedBox(height: KafuSpacing.md),
                EventCommentsSection(
                  commentsAsync: commentsAsync,
                  members: members,
                  currentUid: currentUid,
                  isCurrentUserAdmin: isCurrentUserAdmin,
                  isBusy: _isBusy,
                  onAddComment: (text) => _addComment(currentEvent, text),
                  onDeleteComment: (comment) =>
                      _deleteComment(currentEvent, comment),
                  onRetry: () => ref.invalidate(
                    eventCommentsStreamProvider(widget.eventId),
                  ),
                ),
                const SizedBox(height: KafuSpacing.lg),
              ],
            );
          },
        ),
      ),
    );
  }
}
