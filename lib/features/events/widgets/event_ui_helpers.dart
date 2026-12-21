import 'package:intl/intl.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Result of parsing a localized EUR budget string into integer cents.
@immutable
class BudgetParseResult {
  const BudgetParseResult({
    this.cents,
    this.isValid = true,
    this.isNegative = false,
  });

  final int? cents;
  final bool isValid;
  final bool isNegative;
}

/// Returns the localized German label for each PRD §4.4 event category (`EVT-2`).
String eventCategoryLabel(EventCategory category, AppLocalizations l10n) {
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

/// Returns a distinct icon representing [category] (`EVT-2`).
IconData eventCategoryIcon(EventCategory category) {
  return switch (category) {
    EventCategory.downtown => Icons.location_city_rounded,
    EventCategory.restaurant => Icons.restaurant_rounded,
    EventCategory.bar => Icons.local_bar_rounded,
    EventCategory.club => Icons.nightlife_rounded,
    EventCategory.football => Icons.sports_soccer_rounded,
    EventCategory.privateEvent => Icons.home_rounded,
    EventCategory.other => Icons.event_rounded,
  };
}

/// Returns the localized German label for an RSVP status (`EVT-3`).
String eventRsvpLabel(EventRsvpStatus status, AppLocalizations l10n) {
  return switch (status) {
    EventRsvpStatus.going => l10n.eventRsvpGoing,
    EventRsvpStatus.maybe => l10n.eventRsvpMaybe,
    EventRsvpStatus.declined => l10n.eventRsvpDeclined,
  };
}

/// Returns the semantic icon for an RSVP status (`EVT-3`).
IconData eventRsvpIcon(EventRsvpStatus status) {
  return switch (status) {
    EventRsvpStatus.going => Icons.check_circle_rounded,
    EventRsvpStatus.maybe => Icons.help_outline_rounded,
    EventRsvpStatus.declined => Icons.cancel_outlined,
  };
}

/// Returns the semantic theme token color for an RSVP status (`EVT-3`).
Color eventRsvpColor(EventRsvpStatus status, KafuColorTokens colors) {
  return switch (status) {
    EventRsvpStatus.going => colors.success,
    EventRsvpStatus.maybe => colors.warning,
    EventRsvpStatus.declined => colors.error,
  };
}

/// Formats a UTC or local [DateTime] into local date `dd.MM.yyyy` (`EVT-1`).
String formatEventLocalDate(DateTime dateTime) =>
    DateFormat('dd.MM.yyyy').format(dateTime.toLocal());

/// Formats a UTC or local [DateTime] into local 24h time `HH:mm` (`EVT-1`).
String formatEventLocalTime(DateTime dateTime) =>
    DateFormat('HH:mm').format(dateTime.toLocal());

/// Formats a UTC or local [DateTime] into local `dd.MM.yyyy, HH:mm` (`EVT-1`).
String formatEventLocalDateTime(DateTime dateTime) =>
    DateFormat('dd.MM.yyyy, HH:mm').format(dateTime.toLocal());

/// Formats non-negative integer [cents] into German EUR display (e.g. `25,00 €`).
String formatBudgetCents(int cents) {
  final safeCents = cents < 0 ? 0 : cents;
  final euros = safeCents ~/ 100;
  final remainder = (safeCents % 100).toString().padLeft(2, '0');
  return '$euros,$remainder €';
}

/// Formats [cents] for pre-filling an editable EUR input field (e.g. `25,00`).
String formatBudgetCentsForInput(int cents) {
  final safeCents = cents < 0 ? 0 : cents;
  final euros = safeCents ~/ 100;
  final remainder = (safeCents % 100).toString().padLeft(2, '0');
  return '$euros,$remainder';
}

/// Parses an optional EUR input string (`25`, `25,00`, `25.5`) into exact integer
/// cents without floating-point rounding drift.
BudgetParseResult parseBudgetEurosToCents(String raw) {
  final cleaned = raw.replaceAll('€', '').trim();
  if (cleaned.isEmpty) {
    return const BudgetParseResult(cents: null, isValid: true);
  }
  if (cleaned.startsWith('-')) {
    return const BudgetParseResult(isValid: false, isNegative: true);
  }
  final normalized = cleaned.replaceAll(',', '.');
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(normalized);
  if (match == null) {
    return const BudgetParseResult(isValid: false);
  }
  final euros = int.tryParse(match.group(1)!);
  if (euros == null || euros > 10000000) {
    return const BudgetParseResult(isValid: false);
  }
  final fractionGroup = match.group(2);
  final fractionCents = switch (fractionGroup) {
    null => 0,
    final f when f.length == 1 => int.parse(f) * 10,
    final f => int.parse(f),
  };
  return BudgetParseResult(cents: euros * 100 + fractionCents, isValid: true);
}

/// Extracts uppercase initials for avatar fallback rendering.
String memberInitials(String displayName) {
  final trimmed = displayName.trim();
  if (trimmed.isEmpty) {
    return '?';
  }
  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}

/// Compact badge showing an event's category icon and localized label (`EVT-2`).
class EventCategoryBadge extends StatelessWidget {
  const EventCategoryBadge({super.key, required this.category});

  final EventCategory category;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final label = eventCategoryLabel(category, context.l10n);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KafuSpacing.sm,
        vertical: KafuSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(KafuSpacing.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(eventCategoryIcon(category), size: 14, color: colors.accent),
          const SizedBox(width: KafuSpacing.xs),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular member avatar showing profile photo or initials fallback.
class EventMemberAvatar extends StatelessWidget {
  const EventMemberAvatar({
    super.key,
    required this.displayName,
    this.photoUrl,
    this.radius = 18,
  });

  final String displayName;
  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;

    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.backgroundSecondary,
      backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
      child: hasPhoto
          ? null
          : Text(
              memberInitials(displayName),
              style: textTheme.labelMedium?.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
