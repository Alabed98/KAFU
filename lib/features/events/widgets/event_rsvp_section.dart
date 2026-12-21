import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// RSVP selector ("Dabei / Vielleicht / Nicht dabei") and grouped participant
/// list with member avatars and names (`EVT-3`).
class EventRsvpSection extends StatelessWidget {
  const EventRsvpSection({
    super.key,
    required this.responsesAsync,
    required this.members,
    required this.currentUid,
    required this.isUpdating,
    required this.onSelectStatus,
    required this.onRetry,
  });

  final AsyncValue<List<EventRsvp>> responsesAsync;
  final List<GroupMember> members;
  final String? currentUid;
  final bool isUpdating;
  final ValueChanged<EventRsvpStatus> onSelectStatus;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final responses = responsesAsync.asData?.value ?? const <EventRsvp>[];
    final currentStatus = responses
        .where((rsvp) => rsvp.uid == currentUid)
        .firstOrNull
        ?.status;

    final memberByUid = <String, GroupMember>{
      for (final member in members) member.uid: member,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KafuCard(
          key: const Key('event-rsvp-selector-card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.eventRsvpSectionTitle, style: textTheme.titleSmall),
              const SizedBox(height: KafuSpacing.md),
              Wrap(
                spacing: KafuSpacing.sm,
                runSpacing: KafuSpacing.sm,
                children: EventRsvpStatus.values
                    .map(
                      (status) => _RsvpChoiceButton(
                        status: status,
                        selected: currentStatus == status,
                        disabled: isUpdating,
                        onTap: () => onSelectStatus(status),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
          ),
        ),
        const SizedBox(height: KafuSpacing.md),
        KafuCard(
          key: const Key('event-participants-card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.eventParticipantsTitle, style: textTheme.titleSmall),
              const SizedBox(height: KafuSpacing.sm),
              AsyncStateView.fromAsyncValue<List<EventRsvp>>(
                value: responsesAsync,
                isEmpty: (list) => list.isEmpty,
                emptyIcon: Icons.group_outlined,
                emptyTitle: l10n.eventParticipantsEmpty,
                emptySubtitle: l10n.eventRsvpSectionTitle,
                onRetry: onRetry,
                dataBuilder: (context, list) {
                  final going = list
                      .where((r) => r.status == EventRsvpStatus.going)
                      .toList(growable: false);
                  final maybe = list
                      .where((r) => r.status == EventRsvpStatus.maybe)
                      .toList(growable: false);
                  final declined = list
                      .where((r) => r.status == EventRsvpStatus.declined)
                      .toList(growable: false);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.eventParticipantsCount(
                          going.length,
                          maybe.length,
                          declined.length,
                        ),
                        key: const Key('event-participants-summary'),
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: KafuSpacing.md),
                      if (going.isNotEmpty)
                        _ParticipantGroup(
                          status: EventRsvpStatus.going,
                          entries: going,
                          memberByUid: memberByUid,
                          currentUid: currentUid,
                        ),
                      if (maybe.isNotEmpty) ...<Widget>[
                        if (going.isNotEmpty)
                          const SizedBox(height: KafuSpacing.md),
                        _ParticipantGroup(
                          status: EventRsvpStatus.maybe,
                          entries: maybe,
                          memberByUid: memberByUid,
                          currentUid: currentUid,
                        ),
                      ],
                      if (declined.isNotEmpty) ...<Widget>[
                        if (going.isNotEmpty || maybe.isNotEmpty)
                          const SizedBox(height: KafuSpacing.md),
                        _ParticipantGroup(
                          status: EventRsvpStatus.declined,
                          entries: declined,
                          memberByUid: memberByUid,
                          currentUid: currentUid,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RsvpChoiceButton extends StatelessWidget {
  const _RsvpChoiceButton({
    required this.status,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final EventRsvpStatus status;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final statusColor = eventRsvpColor(status, colors);
    final label = eventRsvpLabel(status, l10n);

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppConstants.minTouchTargetSize,
        minWidth: AppConstants.minTouchTargetSize,
      ),
      child: Material(
        color: selected
            ? statusColor.withValues(alpha: 0.2)
            : colors.backgroundSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
          side: BorderSide(
            color: selected
                ? statusColor
                : colors.textSecondary.withValues(alpha: 0.25),
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('event-rsvp-${status.value}'),
          onTap: disabled ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KafuSpacing.md,
              vertical: KafuSpacing.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  eventRsvpIcon(status),
                  size: 18,
                  color: selected ? statusColor : colors.textSecondary,
                ),
                const SizedBox(width: KafuSpacing.sm),
                Text(
                  label,
                  style: textTheme.labelLarge?.copyWith(
                    color: selected ? statusColor : colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ParticipantGroup extends StatelessWidget {
  const _ParticipantGroup({
    required this.status,
    required this.entries,
    required this.memberByUid,
    required this.currentUid,
  });

  final EventRsvpStatus status;
  final List<EventRsvp> entries;
  final Map<String, GroupMember> memberByUid;
  final String? currentUid;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final statusColor = eventRsvpColor(status, colors);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(eventRsvpIcon(status), size: 16, color: statusColor),
            const SizedBox(width: KafuSpacing.xs),
            Text(
              '${eventRsvpLabel(status, l10n)} (${entries.length})',
              style: textTheme.labelMedium?.copyWith(color: statusColor),
            ),
          ],
        ),
        const SizedBox(height: KafuSpacing.sm),
        Wrap(
          spacing: KafuSpacing.sm,
          runSpacing: KafuSpacing.sm,
          children: entries
              .map((rsvp) {
                final member = memberByUid[rsvp.uid];
                final baseName =
                    member != null && member.displayName.trim().isNotEmpty
                    ? member.displayName
                    : rsvp.uid;
                final label = rsvp.uid == currentUid
                    ? l10n.groupMemberSelfLabel(baseName)
                    : baseName;

                return Container(
                  key: Key('event-participant-${rsvp.uid}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: KafuSpacing.sm,
                    vertical: KafuSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.backgroundSecondary,
                    borderRadius: BorderRadius.circular(KafuSpacing.radiusFull),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      EventMemberAvatar(
                        displayName: baseName,
                        photoUrl: member?.photoUrl,
                        radius: 14,
                      ),
                      const SizedBox(width: KafuSpacing.sm),
                      Text(label, style: textTheme.bodySmall),
                    ],
                  ),
                );
              })
              .toList(growable: false),
        ),
      ],
    );
  }
}
