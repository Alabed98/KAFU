import 'package:flutter/foundation.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/routing/app_routes.dart';

/// Immutable payload representing a push notification received while the app
/// is in the foreground (`PRD §4.9`).
///
/// Intentionally omits title/body/PII from [toString] (`GEMINI.md`).
@immutable
class ForegroundPushMessage {
  const ForegroundPushMessage({
    required this.title,
    this.body = '',
    this.category,
    this.targetRoute,
    this.groupId,
  });

  factory ForegroundPushMessage.fromPayload({
    String? title,
    String? body,
    Map<String, dynamic> data = const <String, dynamic>{},
  }) {
    final rawTitle = (title ?? data['title'] as String? ?? '').trim();
    final rawBody = (body ?? data['body'] as String? ?? '').trim();
    final rawRoute = data['targetRoute'] as String?;
    final rawCategory = data['category'] as String?;
    final rawGroupId = (data['groupId'] as String?)?.trim();

    NotificationCategory? parsedCategory;
    if (rawCategory != null && rawCategory.trim().isNotEmpty) {
      try {
        parsedCategory = NotificationCategory.fromValue(rawCategory);
      } on FormatException {
        parsedCategory = null;
      }
    }

    return ForegroundPushMessage(
      title: rawTitle,
      body: rawBody,
      category: parsedCategory,
      targetRoute: AppRoutes.resolveDeepLinkRoute(rawRoute),
      groupId: rawGroupId != null && rawGroupId.isNotEmpty ? rawGroupId : null,
    );
  }

  final String title;
  final String body;
  final NotificationCategory? category;
  final String? targetRoute;
  final String? groupId;

  String? get resolvedTargetRoute =>
      AppRoutes.resolveDeepLinkRoute(targetRoute);

  bool get hasActiveTargetRoute => resolvedTargetRoute != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ForegroundPushMessage &&
          title == other.title &&
          body == other.body &&
          category == other.category &&
          targetRoute == other.targetRoute &&
          groupId == other.groupId;

  @override
  int get hashCode => Object.hash(title, body, category, targetRoute, groupId);

  /// Intentionally excludes message title/body and PII from logs (`GEMINI.md`).
  @override
  String toString() =>
      'ForegroundPushMessage(category: ${category?.value}, hasRoute: $hasActiveTargetRoute)';
}
