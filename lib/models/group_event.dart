import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/model_timestamp.dart';

/// All 7 event categories specified in PRD §4.4 (`EVT-2`).
enum EventCategory {
  downtown('downtown'),
  restaurant('restaurant'),
  bar('bar'),
  club('club'),
  football('football'),
  privateEvent('privateEvent'),
  other('other');

  const EventCategory(this.value);

  final String value;

  static EventCategory fromValue(String? raw) {
    return switch (raw) {
      'downtown' => EventCategory.downtown,
      'restaurant' => EventCategory.restaurant,
      'bar' => EventCategory.bar,
      'club' => EventCategory.club,
      'football' => EventCategory.football,
      'privateEvent' => EventCategory.privateEvent,
      'other' => EventCategory.other,
      _ => throw FormatException('Invalid EventCategory "$raw".'),
    };
  }
}

/// Participation response values (`EVT-3`).
enum EventRsvpStatus {
  going('going'),
  maybe('maybe'),
  declined('declined');

  const EventRsvpStatus(this.value);

  final String value;

  static EventRsvpStatus fromValue(String? raw) {
    return switch (raw) {
      'going' => EventRsvpStatus.going,
      'maybe' => EventRsvpStatus.maybe,
      'declined' => EventRsvpStatus.declined,
      _ => throw FormatException('Invalid EventRsvpStatus "$raw".'),
    };
  }
}

/// Computed UTC reminder schedule for an event (`EVT-6`, ADR-003).
@immutable
class EventReminderSchedule {
  const EventReminderSchedule({
    required this.startAtUtc,
    required this.h24AtUtc,
    required this.h2AtUtc,
    required this.h24IsUpcoming,
    required this.h2IsUpcoming,
  });

  final DateTime startAtUtc;
  final DateTime h24AtUtc;
  final DateTime h2AtUtc;
  final bool h24IsUpcoming;
  final bool h2IsUpcoming;

  DateTime get localH24At => h24AtUtc.toLocal();
  DateTime get localH2At => h2AtUtc.toLocal();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EventReminderSchedule &&
          startAtUtc == other.startAtUtc &&
          h24AtUtc == other.h24AtUtc &&
          h2AtUtc == other.h2AtUtc &&
          h24IsUpcoming == other.h24IsUpcoming &&
          h2IsUpcoming == other.h2IsUpcoming;

  @override
  int get hashCode =>
      Object.hash(startAtUtc, h24AtUtc, h2AtUtc, h24IsUpcoming, h2IsUpcoming);
}

/// Pure helper computing default 24 h and 2 h UTC reminder timestamps before
/// [startAtUtc] (`EVT-6`, ADR-003).
EventReminderSchedule computeEventReminderTimes(
  DateTime startAtUtc, {
  DateTime? nowUtc,
}) {
  final start = startAtUtc.toUtc();
  final referenceNow = (nowUtc ?? DateTime.now().toUtc()).toUtc();
  final h24 = start.subtract(
    const Duration(hours: AppConstants.eventReminderPrimaryHours),
  );
  final h2 = start.subtract(
    const Duration(hours: AppConstants.eventReminderSecondaryHours),
  );
  return EventReminderSchedule(
    startAtUtc: start,
    h24AtUtc: h24,
    h2AtUtc: h2,
    h24IsUpcoming: h24.isAfter(referenceNow),
    h2IsUpcoming: h2.isAfter(referenceNow),
  );
}

/// Immutable group event stored at `groups/{groupId}/events/{eventId}` (`EVT-1..6`).
///
/// [startAt] is always stored in UTC; use [localStartAt] for UI rendering.
@immutable
class GroupEvent {
  GroupEvent({
    required this.id,
    required this.groupId,
    required this.title,
    this.description = '',
    required this.category,
    required DateTime startAt,
    required this.location,
    this.budgetCents,
    required this.createdBy,
    required this.createdByName,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : startAt = startAt.toUtc(),
       createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc();

  factory GroupEvent.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final title = map['title'] as String?;
    final location = map['location'] as String?;
    final createdBy = map['createdBy'] as String?;
    if (id == null ||
        id.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        title == null ||
        title.trim().isEmpty ||
        location == null ||
        location.trim().isEmpty ||
        createdBy == null ||
        createdBy.isEmpty) {
      throw const FormatException('GroupEvent is missing required fields.');
    }

    final createdAt = parseUtcDateTime(
      map['createdAt'],
      fieldName: 'createdAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? createdAt;

    return GroupEvent(
      id: id,
      groupId: groupId,
      title: title,
      description: map['description'] as String? ?? '',
      category: EventCategory.fromValue(map['category'] as String?),
      startAt: parseUtcDateTime(map['startAt'], fieldName: 'startAt'),
      location: location,
      budgetCents: (map['budgetCents'] as num?)?.toInt(),
      createdBy: createdBy,
      createdByName: map['createdByName'] as String? ?? '',
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String groupId;
  final String title;
  final String description;
  final EventCategory category;
  final DateTime startAt;
  final String location;
  final int? budgetCents;
  final String createdBy;
  final String createdByName;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Local wall-clock representation of [startAt] (PRD §4.4).
  DateTime get localStartAt => startAt.toLocal();

  bool isPastAt(DateTime nowUtc) => startAt.isBefore(nowUtc.toUtc());
  bool isUpcomingAt(DateTime nowUtc) => !isPastAt(nowUtc);

  EventReminderSchedule reminderSchedule({DateTime? nowUtc}) =>
      computeEventReminderTimes(startAt, nowUtc: nowUtc);

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'groupId': groupId,
    'title': title,
    'description': description,
    'category': category.value,
    'startAt': toUtcTimestamp(startAt),
    'location': location,
    'budgetCents': budgetCents,
    'createdBy': createdBy,
    'createdByName': createdByName,
    'createdAt': toUtcTimestamp(createdAt),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  GroupEvent copyWith({
    String? id,
    String? groupId,
    String? title,
    String? description,
    EventCategory? category,
    DateTime? startAt,
    String? location,
    int? budgetCents,
    bool clearBudgetCents = false,
    String? createdBy,
    String? createdByName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return GroupEvent(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      startAt: startAt ?? this.startAt,
      location: location ?? this.location,
      budgetCents: clearBudgetCents ? null : (budgetCents ?? this.budgetCents),
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GroupEvent &&
          id == other.id &&
          groupId == other.groupId &&
          title == other.title &&
          description == other.description &&
          category == other.category &&
          startAt == other.startAt &&
          location == other.location &&
          budgetCents == other.budgetCents &&
          createdBy == other.createdBy &&
          createdByName == other.createdByName &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    title,
    description,
    category,
    startAt,
    location,
    budgetCents,
    createdBy,
    createdByName,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'GroupEvent(id: $id, category: ${category.value}, startAt: $startAt)';
}

/// Immutable RSVP stored at `groups/{groupId}/events/{eventId}/responses/{uid}`.
@immutable
class EventRsvp {
  EventRsvp({
    required this.uid,
    required this.status,
    required DateTime updatedAt,
  }) : updatedAt = updatedAt.toUtc();

  factory EventRsvp.fromMap(Map<String, dynamic> map, {String? fallbackUid}) {
    final uid = (map['uid'] as String?) ?? fallbackUid;
    if (uid == null || uid.isEmpty) {
      throw const FormatException('EventRsvp requires a non-empty "uid".');
    }
    return EventRsvp(
      uid: uid,
      status: EventRsvpStatus.fromValue(map['status'] as String?),
      updatedAt: parseUtcDateTime(map['updatedAt'], fieldName: 'updatedAt'),
    );
  }

  final String uid;
  final EventRsvpStatus status;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'uid': uid,
    'status': status.value,
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  EventRsvp copyWith({
    String? uid,
    EventRsvpStatus? status,
    DateTime? updatedAt,
  }) {
    return EventRsvp(
      uid: uid ?? this.uid,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EventRsvp &&
          uid == other.uid &&
          status == other.status &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(uid, status, updatedAt);
}

/// Immutable comment stored at `groups/{groupId}/events/{eventId}/comments/{commentId}`.
@immutable
class EventComment {
  EventComment({
    required this.id,
    required this.eventId,
    required this.authorId,
    required this.authorDisplayName,
    required this.text,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc();

  factory EventComment.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackEventId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final eventId = (map['eventId'] as String?) ?? fallbackEventId;
    final authorId = map['authorId'] as String?;
    final text = map['text'] as String?;
    if (id == null ||
        id.isEmpty ||
        eventId == null ||
        eventId.isEmpty ||
        authorId == null ||
        authorId.isEmpty ||
        text == null ||
        text.trim().isEmpty) {
      throw const FormatException('EventComment is missing required fields.');
    }
    final createdAt = parseUtcDateTime(
      map['createdAt'],
      fieldName: 'createdAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? createdAt;

    return EventComment(
      id: id,
      eventId: eventId,
      authorId: authorId,
      authorDisplayName: map['authorDisplayName'] as String? ?? '',
      text: text,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String eventId;
  final String authorId;
  final String authorDisplayName;
  final String text;
  final DateTime createdAt;
  final DateTime updatedAt;

  DateTime get localCreatedAt => createdAt.toLocal();

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'eventId': eventId,
    'authorId': authorId,
    'authorDisplayName': authorDisplayName,
    'text': text,
    'createdAt': toUtcTimestamp(createdAt),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  EventComment copyWith({
    String? id,
    String? eventId,
    String? authorId,
    String? authorDisplayName,
    String? text,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EventComment(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      authorId: authorId ?? this.authorId,
      authorDisplayName: authorDisplayName ?? this.authorDisplayName,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EventComment &&
          id == other.id &&
          eventId == other.eventId &&
          authorId == other.authorId &&
          authorDisplayName == other.authorDisplayName &&
          text == other.text &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    eventId,
    authorId,
    authorDisplayName,
    text,
    createdAt,
    updatedAt,
  );

  @override
  String toString() => 'EventComment(id: $id, eventId: $eventId)';
}

/// Returns upcoming events sorted ascending by UTC [GroupEvent.startAt] (`EVT-5`).
List<GroupEvent> filterUpcomingEvents(
  List<GroupEvent> events, {
  DateTime? nowUtc,
}) {
  final referenceNow = (nowUtc ?? DateTime.now().toUtc()).toUtc();
  final upcoming =
      events.where((event) => event.isUpcomingAt(referenceNow)).toList()
        ..sort((a, b) => a.startAt.compareTo(b.startAt));
  return List<GroupEvent>.unmodifiable(upcoming);
}

/// Returns past events sorted descending by UTC [GroupEvent.startAt] (`EVT-5`).
List<GroupEvent> filterPastEvents(List<GroupEvent> events, {DateTime? nowUtc}) {
  final referenceNow = (nowUtc ?? DateTime.now().toUtc()).toUtc();
  final past = events.where((event) => event.isPastAt(referenceNow)).toList()
    ..sort((a, b) => b.startAt.compareTo(a.startAt));
  return List<GroupEvent>.unmodifiable(past);
}

/// Groups [events] by their local calendar day (`DateTime(year, month, day)`),
/// keeping each day's events sorted ascending by start time (`EVT-5`).
Map<DateTime, List<GroupEvent>> groupEventsByLocalDay(List<GroupEvent> events) {
  final grouped = <DateTime, List<GroupEvent>>{};
  for (final event in events) {
    final local = event.localStartAt;
    final dayKey = DateTime(local.year, local.month, local.day);
    grouped.putIfAbsent(dayKey, () => <GroupEvent>[]).add(event);
  }
  final sortedKeys = grouped.keys.toList()..sort();
  return Map<DateTime, List<GroupEvent>>.unmodifiable(
    <DateTime, List<GroupEvent>>{
      for (final key in sortedKeys)
        key: List<GroupEvent>.unmodifiable(
          grouped[key]!..sort((a, b) => a.startAt.compareTo(b.startAt)),
        ),
    },
  );
}
