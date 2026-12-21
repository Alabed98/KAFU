import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Server-generated activity categories stored at `groups/{groupId}/activities`
/// (`HOME-4`).
enum ActivityType {
  eventCreated('event_created'),
  eventRsvp('event_rsvp'),
  pollCreated('poll_created'),
  chatMedia('chat_media'),
  chatMessage('chat_message'),
  predictionSubmitted('prediction_submitted'),
  footballResult('football_result'),
  other('other');

  const ActivityType(this.value);

  final String value;

  /// Parses canonical snake_case values written by Cloud Functions as well as
  /// camelCase aliases for robustness.
  static ActivityType fromValue(String? raw) {
    return switch (raw) {
      'event_created' || 'eventCreated' => ActivityType.eventCreated,
      'event_rsvp' || 'eventRsvp' => ActivityType.eventRsvp,
      'poll_created' || 'pollCreated' => ActivityType.pollCreated,
      'chat_media' || 'chatMedia' => ActivityType.chatMedia,
      'chat_message' || 'chatMessage' => ActivityType.chatMessage,
      'prediction_submitted' ||
      'predictionSubmitted' => ActivityType.predictionSubmitted,
      'football_result' || 'footballResult' => ActivityType.footballResult,
      final String nonEmpty when nonEmpty.trim().isNotEmpty =>
        ActivityType.other,
      _ => throw FormatException('Invalid ActivityType "$raw".'),
    };
  }
}

/// Immutable read-only activity feed entry stored at
/// `groups/{groupId}/activities/{activityId}` (`HOME-4`, server-only writes).
@immutable
class ActivityItem {
  ActivityItem({
    required this.id,
    required this.groupId,
    required this.type,
    required this.actorId,
    required this.actorDisplayName,
    required this.title,
    this.subtitle,
    this.targetId,
    this.targetRoute,
    required DateTime createdAt,
  }) : createdAt = createdAt.toUtc();

  factory ActivityItem.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final actorId = map['actorId'] as String?;
    final title = map['title'] as String?;
    if (id == null ||
        id.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        actorId == null ||
        actorId.isEmpty ||
        title == null ||
        title.trim().isEmpty) {
      throw const FormatException('ActivityItem is missing required fields.');
    }

    return ActivityItem(
      id: id,
      groupId: groupId,
      type: ActivityType.fromValue(map['type'] as String?),
      actorId: actorId,
      actorDisplayName: map['actorDisplayName'] as String? ?? '',
      title: title,
      subtitle: map['subtitle'] as String?,
      targetId: map['targetId'] as String?,
      targetRoute: map['targetRoute'] as String?,
      createdAt: parseUtcDateTime(map['createdAt'], fieldName: 'createdAt'),
    );
  }

  final String id;
  final String groupId;
  final ActivityType type;
  final String actorId;
  final String actorDisplayName;
  final String title;
  final String? subtitle;
  final String? targetId;
  final String? targetRoute;
  final DateTime createdAt;

  DateTime get localCreatedAt => createdAt.toLocal();

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'groupId': groupId,
    'type': type.value,
    'actorId': actorId,
    'actorDisplayName': actorDisplayName,
    'title': title,
    'subtitle': subtitle,
    'targetId': targetId,
    'targetRoute': targetRoute,
    'createdAt': toUtcTimestamp(createdAt),
  };

  ActivityItem copyWith({
    String? id,
    String? groupId,
    ActivityType? type,
    String? actorId,
    String? actorDisplayName,
    String? title,
    String? subtitle,
    bool clearSubtitle = false,
    String? targetId,
    bool clearTargetId = false,
    String? targetRoute,
    bool clearTargetRoute = false,
    DateTime? createdAt,
  }) {
    return ActivityItem(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      type: type ?? this.type,
      actorId: actorId ?? this.actorId,
      actorDisplayName: actorDisplayName ?? this.actorDisplayName,
      title: title ?? this.title,
      subtitle: clearSubtitle ? null : (subtitle ?? this.subtitle),
      targetId: clearTargetId ? null : (targetId ?? this.targetId),
      targetRoute: clearTargetRoute ? null : (targetRoute ?? this.targetRoute),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivityItem &&
          id == other.id &&
          groupId == other.groupId &&
          type == other.type &&
          actorId == other.actorId &&
          actorDisplayName == other.actorDisplayName &&
          title == other.title &&
          subtitle == other.subtitle &&
          targetId == other.targetId &&
          targetRoute == other.targetRoute &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    type,
    actorId,
    actorDisplayName,
    title,
    subtitle,
    targetId,
    targetRoute,
    createdAt,
  );

  @override
  String toString() => 'ActivityItem(id: $id, type: ${type.value})';
}
