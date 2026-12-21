import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_card.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Interactive dark-mode monthly calendar grid highlighting days with events
/// via [groupEventsByLocalDay] (`EVT-5`).
class EventCalendarView extends StatefulWidget {
  const EventCalendarView({
    super.key,
    required this.events,
    required this.onEventTap,
    this.initialDate,
  });

  final List<GroupEvent> events;
  final ValueChanged<GroupEvent> onEventTap;
  final DateTime? initialDate;

  @override
  State<EventCalendarView> createState() => _EventCalendarViewState();
}

class _EventCalendarViewState extends State<EventCalendarView> {
  late DateTime _displayedMonth;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final nowLocal = (widget.initialDate ?? DateTime.now()).toLocal();
    _selectedDay = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    _displayedMonth = DateTime(nowLocal.year, nowLocal.month);
  }

  void _changeMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
      );
      final maxDay = DateUtils.getDaysInMonth(
        _displayedMonth.year,
        _displayedMonth.month,
      );
      final clampedDay = _selectedDay.day > maxDay ? maxDay : _selectedDay.day;
      _selectedDay = DateTime(
        _displayedMonth.year,
        _displayedMonth.month,
        clampedDay,
      );
    });
  }

  void _selectDay(DateTime day) {
    setState(() => _selectedDay = day);
  }

  List<String> _mondayFirstWeekdays(BuildContext context) {
    final narrow = MaterialLocalizations.of(context).narrowWeekdays;
    // MaterialLocalizations.narrowWeekdays starts on Sunday (index 0).
    if (narrow.length == 7) {
      return <String>[...narrow.sublist(1), narrow.first];
    }
    return narrow;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final materialL10n = MaterialLocalizations.of(context);

    final eventsByDay = groupEventsByLocalDay(widget.events);
    final selectedEvents = eventsByDay[_selectedDay] ?? const <GroupEvent>[];
    final todayLocal = DateTime.now();
    final todayKey = DateTime(
      todayLocal.year,
      todayLocal.month,
      todayLocal.day,
    );

    final daysInMonth = DateUtils.getDaysInMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
    final firstWeekdayOffset =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1).weekday - 1;
    final totalCells = ((firstWeekdayOffset + daysInMonth + 6) ~/ 7) * 7;
    final weekdays = _mondayFirstWeekdays(context);

    return ListView(
      key: const Key('events-calendar-view'),
      padding: const EdgeInsets.fromLTRB(
        KafuSpacing.md,
        KafuSpacing.sm,
        KafuSpacing.md,
        KafuSpacing.xxl + KafuSpacing.xl,
      ),
      children: <Widget>[
        KafuCard(
          padding: const EdgeInsets.all(KafuSpacing.md),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  IconButton(
                    key: const Key('calendar-prev-month-button'),
                    tooltip: materialL10n.previousMonthTooltip,
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => _changeMonth(-1),
                  ),
                  Expanded(
                    child: Text(
                      materialL10n.formatMonthYear(_displayedMonth),
                      key: const Key('calendar-month-label'),
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const Key('calendar-next-month-button'),
                    tooltip: materialL10n.nextMonthTooltip,
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () => _changeMonth(1),
                  ),
                ],
              ),
              const SizedBox(height: KafuSpacing.sm),
              Row(
                children: weekdays
                    .map(
                      (dayLabel) => Expanded(
                        child: Text(
                          dayLabel,
                          textAlign: TextAlign.center,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
              const SizedBox(height: KafuSpacing.sm),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent: AppConstants.minTouchTargetSize,
                ),
                itemCount: totalCells,
                itemBuilder: (context, index) {
                  final dayNumber = index - firstWeekdayOffset + 1;
                  if (dayNumber < 1 || dayNumber > daysInMonth) {
                    return const SizedBox.shrink();
                  }
                  final cellDate = DateTime(
                    _displayedMonth.year,
                    _displayedMonth.month,
                    dayNumber,
                  );
                  final hasEvents = eventsByDay.containsKey(cellDate);
                  final isSelected = cellDate == _selectedDay;
                  final isToday = cellDate == todayKey;

                  return _CalendarDayCell(
                    day: cellDate,
                    hasEvents: hasEvents,
                    isSelected: isSelected,
                    isToday: isToday,
                    onTap: () => _selectDay(cellDate),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: KafuSpacing.md),
        Text(
          formatEventLocalDate(_selectedDay),
          key: const Key('calendar-selected-day-label'),
          style: textTheme.titleSmall?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: KafuSpacing.sm),
        if (selectedEvents.isEmpty)
          KafuCard(
            key: const Key('calendar-day-empty-card'),
            child: Row(
              children: <Widget>[
                Icon(Icons.event_busy_outlined, color: colors.textSecondary),
                const SizedBox(width: KafuSpacing.md),
                Expanded(
                  child: Text(
                    l10n.eventsCalendarNoEventsForDay,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < selectedEvents.length; i++) ...<Widget>[
            EventCard(
              event: selectedEvents[i],
              isPast: selectedEvents[i].isPastAt(DateTime.now().toUtc()),
              onTap: () => widget.onEventTap(selectedEvents[i]),
            ),
            if (i < selectedEvents.length - 1)
              const SizedBox(height: KafuSpacing.sm),
          ],
      ],
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.day,
    required this.hasEvents,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final bool hasEvents;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return InkResponse(
      key: Key('calendar-day-${day.year}-${day.month}-${day.day}'),
      onTap: onTap,
      radius: AppConstants.minTouchTargetSize / 2,
      child: Center(
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isSelected
                ? colors.accent
                : hasEvents
                ? colors.accent.withValues(alpha: 0.14)
                : null,
            border: isToday && !isSelected
                ? Border.all(color: colors.accent, width: 1.5)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                '${day.day}',
                style: textTheme.bodySmall?.copyWith(
                  color: isSelected
                      ? colors.backgroundPrimary
                      : colors.textPrimary,
                  fontWeight: isSelected || hasEvents || isToday
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
              if (hasEvents)
                Container(
                  key: Key(
                    'calendar-day-dot-${day.year}-${day.month}-${day.day}',
                  ),
                  margin: const EdgeInsets.only(top: 2),
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? colors.backgroundPrimary
                        : colors.accent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
