import 'package:firebase_core/firebase_core.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/services/event_service.dart';

/// Shared repository for group events, RSVPs, and comments (`EVT-1..6`, ADR-013).
class EventRepository {
  const EventRepository(this._service);

  final EventService _service;

  static String? validateTitle(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Bitte gib einen Titel für das Event ein.';
    }
    if (trimmed.length > AppConstants.maxEventTitleLength) {
      return 'Der Titel darf maximal ${AppConstants.maxEventTitleLength} Zeichen lang sein.';
    }
    return null;
  }

  static String? validateLocation(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Bitte gib einen Treffpunkt ein.';
    }
    if (trimmed.length > AppConstants.maxEventLocationLength) {
      return 'Der Treffpunkt darf maximal ${AppConstants.maxEventLocationLength} Zeichen lang sein.';
    }
    return null;
  }

  static String? validateDescription(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.length > AppConstants.maxEventDescriptionLength) {
      return 'Die Beschreibung darf maximal ${AppConstants.maxEventDescriptionLength} Zeichen lang sein.';
    }
    return null;
  }

  static String? validateBudgetCents(int? budgetCents) {
    if (budgetCents != null && budgetCents < 0) {
      return 'Das Budget darf nicht negativ sein.';
    }
    return null;
  }

  static String? validateCommentText(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Bitte gib einen Kommentar ein.';
    }
    if (trimmed.length > AppConstants.maxEventCommentLength) {
      return 'Ein Kommentar darf maximal ${AppConstants.maxEventCommentLength} Zeichen lang sein.';
    }
    return null;
  }

  static AppFailure mapError(Object error) {
    if (error is AppFailure) {
      return error;
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' ||
        'unauthorized' => ForbiddenFailure(debugCode: code),
        'unavailable' ||
        'network-request-failed' ||
        'deadline-exceeded' => NetworkFailure(debugCode: code),
        _ => UnknownFailure(debugCode: code),
      };
    }
    return const UnknownFailure(debugCode: 'event-unexpected');
  }

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } catch (error) {
      throw mapError(error);
    }
  }

  Stream<List<GroupEvent>> watchGroupEvents(String groupId) {
    return _service.watchGroupEvents(groupId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<GroupEvent?> watchEvent({
    required String groupId,
    required String eventId,
  }) {
    return _service.watchEvent(groupId: groupId, eventId: eventId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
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
  }) {
    final validationError =
        validateTitle(title) ??
        validateLocation(location) ??
        validateDescription(description) ??
        validateBudgetCents(budgetCents);
    if (validationError != null) {
      return Future<GroupEvent>.error(
        ValidationFailure(validationError, debugCode: 'invalid-event-input'),
      );
    }
    return _guard(
      () => _service.createEvent(
        groupId: groupId,
        title: title.trim(),
        description: description.trim(),
        category: category,
        startAtUtc: startAt.toUtc(),
        location: location.trim(),
        budgetCents: budgetCents,
        createdBy: createdBy,
        createdByName: createdByName,
      ),
    );
  }

  Future<void> updateEvent({
    required String groupId,
    required String eventId,
    required String title,
    String description = '',
    required EventCategory category,
    required DateTime startAt,
    required String location,
    int? budgetCents,
  }) {
    final validationError =
        validateTitle(title) ??
        validateLocation(location) ??
        validateDescription(description) ??
        validateBudgetCents(budgetCents);
    if (validationError != null) {
      return Future<void>.error(
        ValidationFailure(validationError, debugCode: 'invalid-event-input'),
      );
    }
    return _guard(
      () => _service.updateEvent(
        groupId: groupId,
        eventId: eventId,
        title: title.trim(),
        description: description.trim(),
        category: category,
        startAtUtc: startAt.toUtc(),
        location: location.trim(),
        budgetCents: budgetCents,
      ),
    );
  }

  Future<void> deleteEvent({
    required String groupId,
    required String eventId,
  }) => _guard(() => _service.deleteEvent(groupId: groupId, eventId: eventId));

  Stream<List<EventRsvp>> watchEventResponses({
    required String groupId,
    required String eventId,
  }) {
    return _service
        .watchEventResponses(groupId: groupId, eventId: eventId)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Future<void> setEventRsvp({
    required String groupId,
    required String eventId,
    required String uid,
    required EventRsvpStatus status,
  }) => _guard(
    () => _service.setEventRsvp(
      groupId: groupId,
      eventId: eventId,
      uid: uid,
      status: status,
    ),
  );

  Stream<List<EventComment>> watchEventComments({
    required String groupId,
    required String eventId,
  }) {
    return _service
        .watchEventComments(groupId: groupId, eventId: eventId)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Future<EventComment> addEventComment({
    required String groupId,
    required String eventId,
    required String authorId,
    required String authorDisplayName,
    required String text,
  }) {
    final validationError = validateCommentText(text);
    if (validationError != null) {
      return Future<EventComment>.error(
        ValidationFailure(validationError, debugCode: 'invalid-comment'),
      );
    }
    return _guard(
      () => _service.addEventComment(
        groupId: groupId,
        eventId: eventId,
        authorId: authorId,
        authorDisplayName: authorDisplayName,
        text: text.trim(),
      ),
    );
  }

  Future<void> deleteEventComment({
    required String groupId,
    required String eventId,
    required String commentId,
  }) => _guard(
    () => _service.deleteEventComment(
      groupId: groupId,
      eventId: eventId,
      commentId: commentId,
    ),
  );
}
