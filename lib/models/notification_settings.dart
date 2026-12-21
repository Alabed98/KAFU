import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// All 7 individually toggleable push/in-app notification categories (PRD §4.9).
enum NotificationCategory {
  chatMessage('chatMessage'),
  invitation('invitation'),
  eventChange('eventChange'),
  eventReminder('eventReminder'),
  pollCreated('pollCreated'),
  matchKickoff('matchKickoff'),
  predictionResults('predictionResults');

  const NotificationCategory(this.value);

  final String value;

  static NotificationCategory fromValue(String? raw) {
    return switch (raw?.trim()) {
      'chatMessage' || 'chat_message' => NotificationCategory.chatMessage,
      'invitation' => NotificationCategory.invitation,
      'eventChange' || 'event_change' => NotificationCategory.eventChange,
      'eventReminder' || 'event_reminder' => NotificationCategory.eventReminder,
      'pollCreated' || 'poll_created' => NotificationCategory.pollCreated,
      'matchKickoff' || 'match_kickoff' => NotificationCategory.matchKickoff,
      'predictionResults' ||
      'prediction_results' => NotificationCategory.predictionResults,
      _ => throw FormatException('Invalid NotificationCategory "$raw".'),
    };
  }
}

/// Validates that a notification deep-link target route points strictly to an
/// internal KAFU route without URI schemes, hosts, or path traversal (`PRD §4.9`).
bool isSafeNotificationTargetRoute(String? route) {
  if (route == null) {
    return false;
  }
  final trimmed = route.trim();
  if (trimmed.isEmpty || trimmed != route) {
    return false;
  }
  if (!trimmed.startsWith('/') || trimmed.startsWith('//')) {
    return false;
  }
  if (trimmed.contains('://') ||
      trimmed.contains('\\') ||
      trimmed.contains('..') ||
      trimmed.contains('?') ||
      trimmed.contains('#')) {
    return false;
  }
  if (RegExp(r'[\x00-\x1F\x7F\s]').hasMatch(trimmed)) {
    return false;
  }

  const allowedPrefixes = <String>[
    '/home',
    '/chat',
    '/events',
    '/football',
    '/kafu',
    '/restaurants',
    '/settings',
    '/notifications',
  ];

  for (final prefix in allowedPrefixes) {
    if (trimmed == prefix || trimmed.startsWith('$prefix/')) {
      return true;
    }
  }
  return false;
}

/// Immutable user notification preferences & FCM token registration stored at
/// `users/{uid}/private/settings` (`PRD §4.9`, `PRD §4.10`).
@immutable
class NotificationSettings {
  NotificationSettings({
    this.notificationsEnabled = true,
    Map<NotificationCategory, bool>? preferences,
    List<String> fcmTokens = const <String>[],
    DateTime? updatedAt,
  }) : preferences = Map<NotificationCategory, bool>.unmodifiable(
         <NotificationCategory, bool>{
           for (final category in NotificationCategory.values)
             category: preferences?[category] ?? true,
         },
       ),
       fcmTokens = List<String>.unmodifiable(fcmTokens),
       updatedAt = updatedAt?.toUtc();

  factory NotificationSettings.defaults() => NotificationSettings();

  factory NotificationSettings.fromMap(Map<String, dynamic> map) {
    final enabled = map['notificationsEnabled'] is bool
        ? map['notificationsEnabled'] as bool
        : true;

    final parsedPrefs = <NotificationCategory, bool>{
      for (final category in NotificationCategory.values) category: true,
    };
    final rawPrefs = map['preferences'];
    if (rawPrefs is Map<Object?, Object?>) {
      for (final entry in rawPrefs.entries) {
        final key = entry.key?.toString();
        final value = entry.value;
        if (value is! bool) {
          continue;
        }
        try {
          parsedPrefs[NotificationCategory.fromValue(key)] = value;
        } on FormatException {
          // Ignore unknown future categories cleanly.
        }
      }
    }

    final rawTokens = map['fcmTokens'];
    final tokens = rawTokens is List<Object?>
        ? rawTokens
              .whereType<String>()
              .map((token) => token.trim())
              .where((token) => token.isNotEmpty)
              .toSet()
              .toList(growable: false)
        : const <String>[];

    return NotificationSettings(
      notificationsEnabled: enabled,
      preferences: parsedPrefs,
      fcmTokens: tokens,
      updatedAt: tryParseUtcDateTime(map['updatedAt']),
    );
  }

  final bool notificationsEnabled;
  final Map<NotificationCategory, bool> preferences;
  final List<String> fcmTokens;
  final DateTime? updatedAt;

  /// Effective delivery flag for [category] (master toggle AND category toggle).
  bool isCategoryEnabled(NotificationCategory category) =>
      notificationsEnabled && (preferences[category] ?? true);

  /// Individual stored preference for [category] regardless of master switch.
  bool isCategoryToggleOn(NotificationCategory category) =>
      preferences[category] ?? true;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'notificationsEnabled': notificationsEnabled,
    'preferences': <String, bool>{
      for (final category in NotificationCategory.values)
        category.value: preferences[category] ?? true,
    },
    'fcmTokens': fcmTokens,
    if (updatedAt != null) 'updatedAt': toUtcTimestamp(updatedAt!),
  };

  NotificationSettings copyWith({
    bool? notificationsEnabled,
    Map<NotificationCategory, bool>? preferences,
    List<String>? fcmTokens,
    DateTime? updatedAt,
  }) {
    return NotificationSettings(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      preferences: preferences ?? this.preferences,
      fcmTokens: fcmTokens ?? this.fcmTokens,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  NotificationSettings copyWithCategory(
    NotificationCategory category,
    bool enabled, {
    DateTime? updatedAt,
  }) {
    final nextPrefs = <NotificationCategory, bool>{
      ...preferences,
      category: enabled,
    };
    return copyWith(preferences: nextPrefs, updatedAt: updatedAt);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationSettings &&
          notificationsEnabled == other.notificationsEnabled &&
          mapEquals(preferences, other.preferences) &&
          listEquals(fcmTokens, other.fcmTokens) &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    notificationsEnabled,
    Object.hashAllUnordered(preferences.entries),
    Object.hashAll(fcmTokens),
    updatedAt,
  );

  /// Intentionally excludes raw FCM tokens from debug output (GEMINI.md).
  @override
  String toString() =>
      'NotificationSettings(enabled: $notificationsEnabled, tokens: ${fcmTokens.length})';
}

/// Immutable server-created notification stored at
/// `groups/{groupId}/notifications/{notificationId}` (`PRD §4.9`).
@immutable
class AppNotification {
  AppNotification({
    required this.id,
    required this.groupId,
    required this.recipientUid,
    required this.actorId,
    required this.category,
    required this.title,
    required this.body,
    this.targetRoute,
    this.isRead = false,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc();

  factory AppNotification.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final recipientUid = map['recipientUid'] as String?;
    final actorId = map['actorId'] as String? ?? '';
    final title = map['title'] as String?;
    final body = map['body'] as String? ?? '';

    if (id == null ||
        id.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        recipientUid == null ||
        recipientUid.isEmpty ||
        title == null ||
        title.trim().isEmpty) {
      throw const FormatException(
        'AppNotification is missing required fields.',
      );
    }

    final createdAt = parseUtcDateTime(
      map['createdAt'],
      fieldName: 'createdAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? createdAt;

    return AppNotification(
      id: id,
      groupId: groupId,
      recipientUid: recipientUid,
      actorId: actorId,
      category: NotificationCategory.fromValue(map['category'] as String?),
      title: title,
      body: body,
      targetRoute: map['targetRoute'] as String?,
      isRead: map['isRead'] == true,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String groupId;
  final String recipientUid;
  final String actorId;
  final NotificationCategory category;
  final String title;
  final String body;
  final String? targetRoute;
  final bool isRead;
  final DateTime createdAt;
  final DateTime updatedAt;

  DateTime get localCreatedAt => createdAt.toLocal();

  /// True when [targetRoute] passes strict internal deep-link validation.
  bool get hasSafeTargetRoute => isSafeNotificationTargetRoute(targetRoute);

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'groupId': groupId,
    'recipientUid': recipientUid,
    'actorId': actorId,
    'category': category.value,
    'title': title,
    'body': body,
    'targetRoute': targetRoute,
    'isRead': isRead,
    'createdAt': toUtcTimestamp(createdAt),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  AppNotification copyWith({
    String? id,
    String? groupId,
    String? recipientUid,
    String? actorId,
    NotificationCategory? category,
    String? title,
    String? body,
    String? targetRoute,
    bool clearTargetRoute = false,
    bool? isRead,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppNotification(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      recipientUid: recipientUid ?? this.recipientUid,
      actorId: actorId ?? this.actorId,
      category: category ?? this.category,
      title: title ?? this.title,
      body: body ?? this.body,
      targetRoute: clearTargetRoute ? null : (targetRoute ?? this.targetRoute),
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppNotification &&
          id == other.id &&
          groupId == other.groupId &&
          recipientUid == other.recipientUid &&
          actorId == other.actorId &&
          category == other.category &&
          title == other.title &&
          body == other.body &&
          targetRoute == other.targetRoute &&
          isRead == other.isRead &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    recipientUid,
    actorId,
    category,
    title,
    body,
    targetRoute,
    isRead,
    createdAt,
    updatedAt,
  );

  /// Intentionally excludes notification text/body from logs (GEMINI.md).
  @override
  String toString() =>
      'AppNotification(id: $id, category: ${category.value}, isRead: $isRead)';
}
