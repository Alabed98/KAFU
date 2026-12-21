import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_calendar_view.dart';
import 'package:kafu/features/events/widgets/event_card.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/providers/event_providers.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:material_ui/material_ui.dart';

/// View modes available on the Events tab (`EVT-5`).
enum EventsViewMode { upcoming, calendar, past }

/// Events tab screen with Upcoming, Calendar, and Past views plus event
/// creation entry point (`EVT-1`, `EVT-2`, `EVT-5`).
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key, this.initialCalendarDate});

  /// Optional initial reference date for the calendar tab (useful in tests).
  final DateTime? initialCalendarDate;

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  EventsViewMode _viewMode = EventsViewMode.upcoming;

  void _openCreateEvent() {
    GoRouter.maybeOf(context)?.push(AppRoutes.eventCreate);
  }

  void _openEventDetail(GroupEvent event) {
    GoRouter.maybeOf(context)?.push(AppRoutes.eventDetail(event.id));
  }

  void _retry() {
    ref.invalidate(activeGroupEventsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;

    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('events-create-fab'),
        backgroundColor: colors.accent,
        foregroundColor: colors.backgroundPrimary,
        onPressed: _openCreateEvent,
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.eventsCreateAction),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KafuSpacing.md,
                KafuSpacing.md,
                KafuSpacing.md,
                KafuSpacing.sm,
              ),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<EventsViewMode>(
                  key: const Key('events-view-switch'),
                  showSelectedIcon: false,
                  segments: <ButtonSegment<EventsViewMode>>[
                    ButtonSegment<EventsViewMode>(
                      value: EventsViewMode.upcoming,
                      label: Text(l10n.eventsTabUpcoming),
                    ),
                    ButtonSegment<EventsViewMode>(
                      value: EventsViewMode.calendar,
                      label: Text(l10n.eventsTabCalendar),
                    ),
                    ButtonSegment<EventsViewMode>(
                      value: EventsViewMode.past,
                      label: Text(l10n.eventsTabPast),
                    ),
                  ],
                  selected: <EventsViewMode>{_viewMode},
                  onSelectionChanged: (selection) {
                    if (selection.isNotEmpty) {
                      setState(() => _viewMode = selection.first);
                    }
                  },
                ),
              ),
            ),
            Expanded(child: _buildBody(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = context.l10n;

    return switch (_viewMode) {
      EventsViewMode.upcoming =>
        AsyncStateView.fromAsyncValue<List<GroupEvent>>(
          value: ref.watch(activeUpcomingEventsProvider),
          isEmpty: (events) => events.isEmpty,
          emptyIcon: Icons.event_available_outlined,
          emptyTitle: l10n.eventsUpcomingEmptyTitle,
          emptySubtitle: l10n.eventsUpcomingEmptyBody,
          emptyActionLabel: l10n.eventsCreateAction,
          onEmptyAction: _openCreateEvent,
          onRetry: _retry,
          dataBuilder: (context, events) => _EventListView(
            key: const Key('events-upcoming-list'),
            events: events,
            isPast: false,
            onEventTap: _openEventDetail,
          ),
        ),
      EventsViewMode.calendar =>
        AsyncStateView.fromAsyncValue<List<GroupEvent>>(
          value: ref.watch(activeGroupEventsProvider),
          onRetry: _retry,
          dataBuilder: (context, events) => EventCalendarView(
            events: events,
            initialDate: widget.initialCalendarDate,
            onEventTap: _openEventDetail,
          ),
        ),
      EventsViewMode.past => AsyncStateView.fromAsyncValue<List<GroupEvent>>(
        value: ref.watch(activePastEventsProvider),
        isEmpty: (events) => events.isEmpty,
        emptyIcon: Icons.history_rounded,
        emptyTitle: l10n.eventsPastEmptyTitle,
        emptySubtitle: l10n.eventsPastEmptyBody,
        onRetry: _retry,
        dataBuilder: (context, events) => _EventListView(
          key: const Key('events-past-list'),
          events: events,
          isPast: true,
          onEventTap: _openEventDetail,
        ),
      ),
    };
  }
}

class _EventListView extends StatelessWidget {
  const _EventListView({
    super.key,
    required this.events,
    required this.isPast,
    required this.onEventTap,
  });

  final List<GroupEvent> events;
  final bool isPast;
  final ValueChanged<GroupEvent> onEventTap;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        KafuSpacing.md,
        KafuSpacing.sm,
        KafuSpacing.md,
        KafuSpacing.xxl + KafuSpacing.xl,
      ),
      itemCount: events.length,
      separatorBuilder: (_, _) => const SizedBox(height: KafuSpacing.sm),
      itemBuilder: (context, index) {
        final event = events[index];
        return EventCard(
          event: event,
          isPast: isPast,
          onTap: () => onEventTap(event),
        );
      },
    );
  }
}
