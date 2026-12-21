import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/events/screens/event_form_screen.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'event_test_helpers.dart';

void main() {
  late MockEventRepository repository;

  setUpAll(() {
    registerFallbackValue(EventCategory.downtown);
    registerFallbackValue(DateTime.utc(2026));
  });

  setUp(() {
    repository = MockEventRepository();
  });

  group('parseBudgetEurosToCents', () {
    test('parses valid EUR inputs cleanly to integer cents', () {
      expect(parseBudgetEurosToCents('').cents, isNull);
      expect(parseBudgetEurosToCents('').isValid, isTrue);
      expect(parseBudgetEurosToCents('0').cents, 0);
      expect(parseBudgetEurosToCents('25').cents, 2500);
      expect(parseBudgetEurosToCents('25,5').cents, 2550);
      expect(parseBudgetEurosToCents('25,00 €').cents, 2500);
      expect(parseBudgetEurosToCents('19.99').cents, 1999);
    });

    test('rejects negative and malformed EUR inputs', () {
      final negative = parseBudgetEurosToCents('-10');
      expect(negative.isValid, isFalse);
      expect(negative.isNegative, isTrue);

      expect(parseBudgetEurosToCents('abc').isValid, isFalse);
      expect(parseBudgetEurosToCents('12,345').isValid, isFalse);
    });
  });

  testWidgets('validates required fields and budget in create mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventFormScreen(),
        session: buildTestSession(),
        eventRepository: repository,
      ),
    );
    await tester.pumpAndSettle();

    // Honest reminder preview & Phase 3 note visible.
    expect(find.byKey(const Key('event-reminder-card')), findsOneWidget);
    expect(
      find.text(
        'Zeiten werden serverseitig synchronisiert; Push-Zustellung wird in Phase 3 aktiviert.',
      ),
      findsOneWidget,
    );

    // Enter negative budget and submit with empty title & location.
    await tester.enterText(
      find.byKey(const Key('event-form-budget-field')),
      '-5',
    );
    await tester.ensureVisible(
      find.byKey(const Key('event-form-submit-button')),
    );
    await tester.tap(find.byKey(const Key('event-form-submit-button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Bitte gib einen Titel für das Event ein.'),
      findsOneWidget,
    );
    expect(find.text('Bitte gib einen Treffpunkt ein.'), findsOneWidget);
    expect(find.text('Das Budget darf nicht negativ sein.'), findsOneWidget);

    verifyNever(
      () => repository.createEvent(
        groupId: any(named: 'groupId'),
        title: any(named: 'title'),
        description: any(named: 'description'),
        category: any(named: 'category'),
        startAt: any(named: 'startAt'),
        location: any(named: 'location'),
        budgetCents: any(named: 'budgetCents'),
        createdBy: any(named: 'createdBy'),
        createdByName: any(named: 'createdByName'),
      ),
    );
  });

  testWidgets('submits create event with UTC timestamp and EUR cents', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    DateTime? capturedStartAt;
    when(
      () => repository.createEvent(
        groupId: 'grp-1',
        title: 'Champions League Abend',
        description: 'Snacks mitbringen',
        category: EventCategory.football,
        startAt: any(named: 'startAt'),
        location: 'Bei Alex',
        budgetCents: 1550,
        createdBy: 'uid-creator',
        createdByName: 'Alex',
      ),
    ).thenAnswer((invocation) async {
      capturedStartAt = invocation.namedArguments[#startAt] as DateTime;
      return buildTestEvent(
        id: 'evt-created',
        title: 'Champions League Abend',
        category: EventCategory.football,
        startAt: capturedStartAt!,
        location: 'Bei Alex',
        budgetCents: 1550,
      );
    });

    final router = GoRouter(
      initialLocation: AppRoutes.eventCreate,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.eventCreate,
          builder: (_, _) => const EventFormScreen(),
        ),
        GoRoute(
          path: AppRoutes.eventDetailPattern,
          builder: (_, state) =>
              Scaffold(body: Text('DETAIL_${state.pathParameters['eventId']}')),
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

    await tester.enterText(
      find.byKey(const Key('event-form-title-field')),
      'Champions League Abend',
    );
    await tester.tap(find.byKey(const Key('event-category-football')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('event-form-location-field')),
      'Bei Alex',
    );
    await tester.enterText(
      find.byKey(const Key('event-form-budget-field')),
      '15,50',
    );
    await tester.enterText(
      find.byKey(const Key('event-form-description-field')),
      'Snacks mitbringen',
    );

    await tester.ensureVisible(
      find.byKey(const Key('event-form-submit-button')),
    );
    await tester.tap(find.byKey(const Key('event-form-submit-button')));
    await tester.pumpAndSettle();

    expect(capturedStartAt, isNotNull);
    expect(capturedStartAt!.isUtc, isTrue);
    expect(find.text('DETAIL_evt-created'), findsOneWidget);
  });

  testWidgets('prefills existing event and updates in edit mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final existing = buildTestEvent(
      id: 'evt-edit-1',
      title: 'Alter Titel',
      description: 'Alte Beschreibung',
      category: EventCategory.bar,
      startAt: DateTime.utc(2027, 6, 12, 18, 0),
      location: 'Alte Bar',
      budgetCents: 3000,
    );
    final controller = StreamController<GroupEvent?>();
    addTearDown(controller.close);

    when(() => repository.watchEvent(groupId: 'grp-1', eventId: 'evt-edit-1'))
        .thenAnswer((_) => controller.stream);
    when(
      () => repository.updateEvent(
        groupId: 'grp-1',
        eventId: 'evt-edit-1',
        title: 'Neuer Titel',
        description: 'Alte Beschreibung',
        category: EventCategory.club,
        startAt: any(named: 'startAt'),
        location: 'Alte Bar',
        budgetCents: 3000,
      ),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventFormScreen(eventId: 'evt-edit-1'),
        session: buildTestSession(),
        eventRepository: repository,
      ),
    );

    // Loading state first.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    controller.add(existing);
    await tester.pumpAndSettle();

    // Verify prefilled fields.
    expect(find.text('Alter Titel'), findsOneWidget);
    expect(find.text('Alte Bar'), findsOneWidget);
    expect(find.text('30,00'), findsOneWidget);
    expect(find.text('Alte Beschreibung'), findsOneWidget);

    // Update title & category and submit.
    await tester.enterText(
      find.byKey(const Key('event-form-title-field')),
      'Neuer Titel',
    );
    await tester.tap(find.byKey(const Key('event-category-club')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('event-form-submit-button')),
    );
    await tester.tap(find.byKey(const Key('event-form-submit-button')));
    await tester.pumpAndSettle();

    verify(
      () => repository.updateEvent(
        groupId: 'grp-1',
        eventId: 'evt-edit-1',
        title: 'Neuer Titel',
        description: 'Alte Beschreibung',
        category: EventCategory.club,
        startAt: any(named: 'startAt'),
        location: 'Alte Bar',
        budgetCents: 3000,
      ),
    ).called(1);
  });

  testWidgets('shows error state in edit mode when event stream fails', (
    tester,
  ) async {
    when(
      () => repository.watchEvent(groupId: 'grp-1', eventId: 'evt-err'),
    ).thenAnswer(
      (_) =>
          Stream<GroupEvent?>.error(const ForbiddenFailure(debugCode: '403')),
    );

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventFormScreen(eventId: 'evt-err'),
        session: buildTestSession(),
        eventRepository: repository,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Du hast keine Berechtigung für diese Aktion.'),
      findsOneWidget,
    );
    expect(find.text('Erneut versuchen'), findsOneWidget);
  });
}
