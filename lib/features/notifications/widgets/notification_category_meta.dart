import 'package:intl/intl.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/notification_settings.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:material_ui/material_ui.dart';

/// UI metadata (localized title, subtitle, icon, semantic color) for all 7
/// `PRD §4.9` notification categories.
@immutable
class NotificationCategoryMeta {
  const NotificationCategoryMeta({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final NotificationCategory category;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  static NotificationCategoryMeta resolve(
    NotificationCategory category, {
    required AppLocalizations l10n,
    required KafuColorTokens colors,
  }) {
    return switch (category) {
      NotificationCategory.chatMessage => NotificationCategoryMeta(
        category: category,
        title: l10n.notificationsCategoryChatTitle,
        subtitle: l10n.notificationsCategoryChatSubtitle,
        icon: Icons.chat_bubble_outline_rounded,
        color: colors.accent,
      ),
      NotificationCategory.invitation => NotificationCategoryMeta(
        category: category,
        title: l10n.notificationsCategoryInvitationTitle,
        subtitle: l10n.notificationsCategoryInvitationSubtitle,
        icon: Icons.person_add_alt_1_outlined,
        color: colors.success,
      ),
      NotificationCategory.eventChange => NotificationCategoryMeta(
        category: category,
        title: l10n.notificationsCategoryEventChangeTitle,
        subtitle: l10n.notificationsCategoryEventChangeSubtitle,
        icon: Icons.event_outlined,
        color: colors.accent,
      ),
      NotificationCategory.eventReminder => NotificationCategoryMeta(
        category: category,
        title: l10n.notificationsCategoryEventReminderTitle,
        subtitle: l10n.notificationsCategoryEventReminderSubtitle,
        icon: Icons.alarm_rounded,
        color: colors.warning,
      ),
      NotificationCategory.pollCreated => NotificationCategoryMeta(
        category: category,
        title: l10n.notificationsCategoryPollTitle,
        subtitle: l10n.notificationsCategoryPollSubtitle,
        icon: Icons.poll_outlined,
        color: colors.accent,
      ),
      NotificationCategory.matchKickoff => NotificationCategoryMeta(
        category: category,
        title: l10n.notificationsCategoryKickoffTitle,
        subtitle: l10n.notificationsCategoryKickoffSubtitle,
        icon: Icons.sports_soccer_rounded,
        color: colors.warning,
      ),
      NotificationCategory.predictionResults => NotificationCategoryMeta(
        category: category,
        title: l10n.notificationsCategoryPredictionResultsTitle,
        subtitle: l10n.notificationsCategoryPredictionResultsSubtitle,
        icon: Icons.emoji_events_outlined,
        color: colors.success,
      ),
    };
  }
}

/// Formats a notification timestamp in local German date/time format.
String formatNotificationTimestamp(DateTime utcTimestamp, {DateTime? now}) {
  final local = utcTimestamp.toLocal();
  final reference = (now ?? DateTime.now()).toLocal();
  final isSameDay =
      local.year == reference.year &&
      local.month == reference.month &&
      local.day == reference.day;

  if (isSameDay) {
    return DateFormat('HH:mm', 'de').format(local);
  }
  return DateFormat('dd.MM.yyyy · HH:mm', 'de').format(local);
}
