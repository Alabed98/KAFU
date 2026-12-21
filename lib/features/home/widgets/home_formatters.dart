import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:material_ui/material_ui.dart';

/// Formats a UTC [DateTime] into the user's local `dd.MM.yyyy, HH:mm` string.
String formatHomeLocalDateTime(DateTime utcDateTime) {
  return DateFormat('dd.MM.yyyy, HH:mm').format(utcDateTime.toLocal());
}

/// Returns the localized German label for an [EventCategory] (`EVT-2`).
String localizedEventCategory(EventCategory category, AppLocalizations l10n) {
  return switch (category) {
    EventCategory.downtown => l10n.eventCategoryDowntown,
    EventCategory.restaurant => l10n.eventCategoryRestaurant,
    EventCategory.bar => l10n.eventCategoryBar,
    EventCategory.club => l10n.eventCategoryClub,
    EventCategory.football => l10n.eventCategoryFootball,
    EventCategory.privateEvent => l10n.eventCategoryPrivate,
    EventCategory.other => l10n.eventCategoryOther,
  };
}

/// Returns the localized competition label for a [FootballMatch] (`FB-1`).
String localizedFootballCompetition(
  FootballMatch match,
  AppLocalizations l10n,
) {
  return switch (match.competitionId) {
    AppConstants.footballCompetitionBundesliga =>
      l10n.footballCompetitionBundesliga,
    AppConstants.footballCompetitionChampionsLeague =>
      l10n.footballCompetitionChampionsLeague,
    _ => match.competitionName,
  };
}

/// Returns a short localized badge label for football-related [ActivityType]s
/// (`HOME-4`), or `null` when the server title already stands on its own.
String? localizedActivityBadge(ActivityType type, AppLocalizations l10n) {
  return switch (type) {
    ActivityType.predictionSubmitted => l10n.homeActivityPredictionLabel,
    ActivityType.footballResult => l10n.homeActivityFootballResultLabel,
    ActivityType.eventCreated ||
    ActivityType.eventRsvp ||
    ActivityType.pollCreated ||
    ActivityType.chatMedia ||
    ActivityType.chatMessage ||
    ActivityType.other => null,
  };
}

/// Computes up to two uppercase initials for avatar fallbacks.
String initialsForDisplayName(String? displayName) {
  final trimmed = displayName?.trim() ?? '';
  if (trimmed.isEmpty) {
    return 'K';
  }
  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}

/// Validates that a server-provided activity `targetRoute` is a safe, active
/// internal KAFU GoRouter path without schemes, hosts, or traversal segments.
bool isValidActivityTargetRoute(String? rawRoute) {
  return AppRoutes.resolveDeepLinkRoute(rawRoute) != null;
}

/// Navigates cleanly to a validated internal KAFU route if a [GoRouter] exists.
void navigateToHomeTarget(BuildContext context, String route) {
  final router = GoRouter.maybeOf(context);
  final resolved = AppRoutes.resolveDeepLinkRoute(route);
  if (router == null || resolved == null) {
    return;
  }
  if (AppRoutes.isRootOverlayPath(resolved)) {
    router.push(resolved);
  } else {
    router.go(resolved);
  }
}
