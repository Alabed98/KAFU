import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/events/screens/events_screen.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'event_test_helpers.dart';

void main() {
  late MockEventRepository repository;

  setUp(() {
    repository = MockEventRepository();
  });

  testWidgets('renders loading, empty, and success states for Upcoming/Past', (
    tester,
  ) async {
    final controller = StreamController<List<GroupEvent>>();
    addTearDown(controller.close);
    when(() => repository.watchGroupEvents('grp-1'))
        .thenAnswer((_) => controller.stream);

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventsScreen(),
        session: buildTestSession(),
        eventRepository: repository,
      ),
    );

    // Loading state.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Empty upcoming state.
    controller.add(const <GroupEvent>[]);
    await tester.pumpAndSettle();
    expect(find.text('Keine anstehenden Events'), findsOneWidget);

    // Switch to Past -> empty past state.
    await tester.tap(find.text('Vergangen'));
    await tester.pumpAndSettle();
    expect(find.text('Noch keine vergangenen Events'), findsOneWidget);

    // Push upcoming + past events.
    final upcomingStartUtc = DateTime.now().toUtc().add(
      const Duration(days: 5, hours: 2),
    );
    final pastStartUtc = DateTime.now().toUtc().subtract(
      const Duration(days: 4, hours: 3),
    );
    controller.add(<GroupEvent>[
      buildTestEvent(
        id: 'evt-future',
        title: 'Burger Abend',
        category: EventCategory.restaurant,
        startAt: upcomingStartUtc,
        location: 'Burgerhaus',
        budgetCents: 2500,
        createdByName: 'Alex',
      ),
      buildTestEvent(
        id: 'evt-past',
        title: 'Letzter Spieltag',
        category: EventCategory.football,
        startAt: pastStartUtc,
        location: 'Wohnzimmer',
        budgetCents: null,
        createdByName: 'Samira',
      ),
    ]);
    await tester.pumpAndSettle();

    // Currently on Past tab -> sees past event with local formatted timestamp.
    expect(find.text('Letzter Spieltag'), findsOneWidget);
    expect(find.text('Fußball schauen'), findsOneWidget);
    expect(find.text(formatEventLocalDateTime(pastStartUtc)), findsOneWidget);
    expect(find.text('Burger Abend'), findsNothing);

    // Switch back to Upcoming -> sees upcoming event with EUR budget & local time.
    await tester.tap(find.text('Anstehend'));
    await tester.pumpAndSettle();
    expect(find.text('Burger Abend'), findsOneWidget);
    expect(find.text('Restaurant'), findsOneWidget);
    expect(find.text('Burgerhaus'), findsOneWidget);
    expect(find.text('Budget: 25,00 €'), findsOneWidget);
    expect(find.text('Erstellt von Alex'), findsOneWidget);
    expect(
      find.text(formatEventLocalDateTime(upcomingStartUtc)),
      findsOneWidget,
    );
    expect(find.text('Letzter Spieltag'), findsNothing);
  });

  testWidgets('renders error state and recovers on retry', (tester) async {
    var shouldFail = true;
    when(() => repository.watchGroupEvents('grp-1')).thenAnswer((_) {
      if (shouldFail) {
        return Stream<List<GroupEvent>>.error(
          const NetworkFailure(debugCode: 'offline'),
        );
      }
      return Stream<List<GroupEvent>>.value(<GroupEvent>[
        buildTestEvent(id: 'evt-recovered', title: 'Wieder online'),
      ]);
    });

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventsScreen(),
        session: buildTestSession(),
        eventRepository: repository,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
      findsOneWidget,
    );

    shouldFail = false;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();

    expect(find.text('Wieder online'), findsOneWidget);
  });

  testWidgets('displays all 7 PRD event categories with German labels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final base = DateTime.now().toUtc().add(const Duration(days: 2));
    final events = <GroupEvent>[
      for (var i = 0; i < EventCategory.values.length; i++)
        buildTestEvent(
          id: 'evt-cat-$i',
          title: 'Event $i',
          category: EventCategory.values[i],
          startAt: base.add(Duration(hours: i + 1)),
        ),
    ];

    when(() => repository.watchGroupEvents('grp-1'))
        .thenAnswer((_) => Stream<List<GroupEvent>>.value(events));

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventsScreen(),
        session: buildTestSession(),
        eventRepository: repository,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Innenstadt'), findsOneWidget);
    expect(find.text('Restaurant'), findsOneWidget);
    expect(find.text('Bar'), findsOneWidget);
    expect(find.text('Club'), findsOneWidget);
    expect(find.text('Fußball schauen'), findsOneWidget);
    expect(find.text('Private Veranstaltung'), findsOneWidget);
    expect(find.text('Sonstiges'), findsOneWidget);
  });

  testWidgets(
    'calendar view highlights event days and filters events on day tap',
    (tester) async {
      final referenceDate = DateTime(2027, 4, 10, 12, 0);
      final eventDayLocal = DateTime(2027, 4, 15, 20, 30);
      final eventOn15th = buildTestEvent(
        id: 'evt-cal-15',
        title: 'Cocktailbar Abend',
        category: EventCategory.bar,
        startAt: eventDayLocal.toUtc(),
        location: 'Skybar',
      );

      when(() => repository.watchGroupEvents('grp-1'))
          .thenAnswer((_) => Stream<List<GroupEvent>>.value([eventOn15th]));

      await tester.pumpWidget(
        wrapWithProviders(
          child: EventsScreen(initialCalendarDate: referenceDate),
          session: buildTestSession(),
          eventRepository: repository,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kalender'));
      await tester.pumpAndSettle();

      // Reference day (10th) has no events.
      expect(find.text('Keine Events an diesem Tag.'), findsOneWidget);
      // 15th is highlighted with a dot.
      expect(
        find.byKey(const Key('calendar-day-dot-2027-4-15')),
        findsOneWidget,
      );

      // Tap 15th -> shows Cocktailbar Abend.
      await tester.tap(find.byKey(const Key('calendar-day-2027-4-15')));
      await tester.pumpAndSettle();
      expect(find.text('Cocktailbar Abend'), findsOneWidget);
      expect(find.text('Skybar'), findsOneWidget);
    },
  );

  testWidgets('navigates to create event and event detail routes', (
    tester,
  ) async {
    final event = buildTestEvent(id: 'evt-nav', title: 'Club Nacht');
    when(() => repository.watchGroupEvents('grp-1'))
        .thenAnswer((_) => Stream<List<GroupEvent>>.value([event]));

    final router = GoRouter(
      initialLocation: AppRoutes.events,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.events,
          builder: (_, _) => const EventsScreen(),
          routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.eventCreateSegment,
              builder: (_, _) => const Scaffold(body: Text('CREATE_ROUTE')),
            ),
            GoRoute(
              path: AppRoutes.eventDetailSegment,
              builder: (_, state) => Scaffold(
                body: Text('DETAIL_${state.pathParameters['eventId']}'),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      wrapWithRouter(
        router: router,
        session: buildTestSession(),
        eventRepository: repository,
      ),
    );
    await tester.pumpAndSettle();

    // Tap FAB -> create route.
    await tester.tap(find.byKey(const Key('events-create-fab')));
    await tester.pumpAndSettle();
    expect(find.text('CREATE_ROUTE'), findsOneWidget);

    // Go back and tap event card -> detail route.
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event-card-evt-nav')));
    await tester.pumpAndSettle();
    expect(find.text('DETAIL_evt-nav'), findsOneWidget);
  });
}
