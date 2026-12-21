import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/repositories/event_repository.dart';
import 'package:kafu/services/event_service.dart';

/// Low-level Firestore event service provider.
final eventServiceProvider = Provider<EventService>((ref) => EventService());

/// Shared event repository provider (`EVT-1..6`, ADR-013).
final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => EventRepository(ref.watch(eventServiceProvider)),
);

/// Streams all events in the active group, sorted ascending by UTC `startAt`.
final activeGroupEventsProvider = StreamProvider.autoDispose<List<GroupEvent>>((
  ref,
) {
  final groupId = ref.watch(
    appSessionProvider.select((session) => session.activeGroupId),
  );
  if (groupId == null || groupId.isEmpty) {
    return Stream<List<GroupEvent>>.value(const <GroupEvent>[]);
  }
  return ref.watch(eventRepositoryProvider).watchGroupEvents(groupId);
});

/// Upcoming events in the active group, soonest first (`EVT-5`).
final activeUpcomingEventsProvider =
    Provider.autoDispose<AsyncValue<List<GroupEvent>>>((ref) {
      return ref
          .watch(activeGroupEventsProvider)
          .whenData(filterUpcomingEvents);
    });

/// Past events in the active group, most recent first (`EVT-5`).
final activePastEventsProvider =
    Provider.autoDispose<AsyncValue<List<GroupEvent>>>((ref) {
      return ref.watch(activeGroupEventsProvider).whenData(filterPastEvents);
    });

/// The single soonest upcoming event in the active group (for Home `HOME-2`).
final activeNextEventProvider = Provider.autoDispose<AsyncValue<GroupEvent?>>((
  ref,
) {
  return ref
      .watch(activeUpcomingEventsProvider)
      .whenData((events) => events.isEmpty ? null : events.first);
});

/// Streams a single [GroupEvent] by [eventId] in the active group.
final eventStreamProvider = StreamProvider.autoDispose
    .family<GroupEvent?, String>((ref, eventId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<GroupEvent?>.value(null);
      }
      return ref
          .watch(eventRepositoryProvider)
          .watchEvent(groupId: groupId, eventId: eventId);
    });

/// Streams all RSVP responses for [eventId] in the active group (`EVT-3`).
final eventResponsesStreamProvider = StreamProvider.autoDispose
    .family<List<EventRsvp>, String>((ref, eventId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<List<EventRsvp>>.value(const <EventRsvp>[]);
      }
      return ref
          .watch(eventRepositoryProvider)
          .watchEventResponses(groupId: groupId, eventId: eventId);
    });

/// Streams all comments for [eventId] in the active group (`EVT-4`).
final eventCommentsStreamProvider = StreamProvider.autoDispose
    .family<List<EventComment>, String>((ref, eventId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<List<EventComment>>.value(const <EventComment>[]);
      }
      return ref
          .watch(eventRepositoryProvider)
          .watchEventComments(groupId: groupId, eventId: eventId);
    });

/// Controller handling event CRUD, RSVP updates, and comments (`EVT-1..6`).
class EventActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  EventRepository get _repository => ref.read(eventRepositoryProvider);

  Future<T> _run<T>(Future<T> Function() action) async {
    state = const AsyncLoading<void>();
    try {
      final result = await action();
      if (ref.mounted) {
        state = const AsyncData<void>(null);
      }
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<void>(error, stackTrace);
      }
      rethrow;
    }
  }

  Future<GroupEvent> createEvent({
    required String groupId,
    required String title,
    String description = '',
    required EventCategory category,
    required DateTime startAt,
    required String location,
    int? budgetCents,
    required String createdBy,
    required String createdByName,
  }) => _run(
    () => _repository.createEvent(
      groupId: groupId,
      title: title,
      description: description,
      category: category,
      startAt: startAt,
      location: location,
      budgetCents: budgetCents,
      createdBy: createdBy,
      createdByName: createdByName,
    ),
  );

  Future<void> updateEvent({
    required String groupId,
    required String eventId,
    required String title,
    String description = '',
    required EventCategory category,
    required DateTime startAt,
    required String location,
    int? budgetCents,
  }) => _run(
    () => _repository.updateEvent(
      groupId: groupId,
      eventId: eventId,
      title: title,
      description: description,
      category: category,
      startAt: startAt,
      location: location,
      budgetCents: budgetCents,
    ),
  );

  Future<void> deleteEvent({
    required String groupId,
    required String eventId,
  }) => _run(() => _repository.deleteEvent(groupId: groupId, eventId: eventId));

  Future<void> setEventRsvp({
    required String groupId,
    required String eventId,
    required String uid,
    required EventRsvpStatus status,
  }) => _run(
    () => _repository.setEventRsvp(
      groupId: groupId,
      eventId: eventId,
      uid: uid,
      status: status,
    ),
  );

  Future<EventComment> addEventComment({
    required String groupId,
    required String eventId,
    required String authorId,
    required String authorDisplayName,
    required String text,
  }) => _run(
    () => _repository.addEventComment(
      groupId: groupId,
      eventId: eventId,
      authorId: authorId,
      authorDisplayName: authorDisplayName,
      text: text,
    ),
  );

  Future<void> deleteEventComment({
    required String groupId,
    required String eventId,
    required String commentId,
  }) => _run(
    () => _repository.deleteEventComment(
      groupId: groupId,
      eventId: eventId,
      commentId: commentId,
    ),
  );
}

/// Shared provider for [EventActionsController].
final eventActionsProvider =
    NotifierProvider<EventActionsController, AsyncValue<void>>(
      EventActionsController.new,
    );
