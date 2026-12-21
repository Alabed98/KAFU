import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/events/screens/event_detail_screen.dart';
import 'package:kafu/features/events/widgets/event_ui_helpers.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_member.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'event_test_helpers.dart';

void main() {
  late MockEventRepository eventRepository;
  late MockGroupRepository groupRepository;

  setUpAll(() {
    registerFallbackValue(EventRsvpStatus.going);
  });

  setUp(() {
    eventRepository = MockEventRepository();
    groupRepository = MockGroupRepository();
    when(() => groupRepository.watchGroupMembers('grp-1'))
        .thenAnswer((_) => Stream<List<GroupMember>>.value(buildTestMembers()));
  });

  testWidgets('renders loading, empty/not-found, and error states with retry', (
    tester,
  ) async {
    final controller = StreamController<GroupEvent?>();
    addTearDown(controller.close);
    when(() => eventRepository.watchEvent(groupId: 'grp-1', eventId: 'evt-1'))
        .thenAnswer((_) => controller.stream);
    when(
      () => eventRepository.watchEventResponses(
        groupId: 'grp-1',
        eventId: 'evt-1',
      ),
    ).thenAnswer((_) => Stream<List<EventRsvp>>.value(const <EventRsvp>[]));
    when(
      () => eventRepository.watchEventComments(
        groupId: 'grp-1',
        eventId: 'evt-1',
      ),
    ).thenAnswer(
      (_) => Stream<List<EventComment>>.value(const <EventComment>[]),
    );

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventDetailScreen(eventId: 'evt-1'),
        session: buildTestSession(),
        eventRepository: eventRepository,
        groupRepository: groupRepository,
      ),
    );

    // Loading state.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Empty/not-found state.
    controller.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Noch nichts da'), findsOneWidget);

    // Error state.
    when(() => eventRepository.watchEvent(groupId: 'grp-1', eventId: 'evt-err'))
        .thenAnswer(
          (_) =>
              Stream<GroupEvent?>.error(const NetworkFailure(debugCode: 'net')),
        );
    when(
      () => eventRepository.watchEventResponses(
        groupId: 'grp-1',
        eventId: 'evt-err',
      ),
    ).thenAnswer((_) => Stream<List<EventRsvp>>.value(const <EventRsvp>[]));
    when(
      () => eventRepository.watchEventComments(
        groupId: 'grp-1',
        eventId: 'evt-err',
      ),
    ).thenAnswer(
      (_) => Stream<List<EventComment>>.value(const <EventComment>[]),
    );

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventDetailScreen(eventId: 'evt-err'),
        session: buildTestSession(),
        eventRepository: eventRepository,
        groupRepository: groupRepository,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
      findsOneWidget,
    );
    expect(find.text('Erneut versuchen'), findsOneWidget);
  });

  testWidgets('supports RSVP switching, participant grouping, and comments', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final startUtc = DateTime.utc(2027, 7, 20, 18, 0);
    final event = buildTestEvent(
      id: 'evt-1',
      title: 'Sommerfest',
      description: 'Grillen im Garten',
      category: EventCategory.privateEvent,
      startAt: startUtc,
      location: 'Garten',
      budgetCents: 2000,
      createdBy: 'uid-creator',
      createdByName: 'Alex',
    );
    final rsvpNow = DateTime.utc(2027, 7, 1, 10, 0);
    final responses = <EventRsvp>[
      EventRsvp(
        uid: 'uid-creator',
        status: EventRsvpStatus.going,
        updatedAt: rsvpNow,
      ),
      EventRsvp(
        uid: 'uid-admin',
        status: EventRsvpStatus.maybe,
        updatedAt: rsvpNow,
      ),
      EventRsvp(
        uid: 'uid-member',
        status: EventRsvpStatus.declined,
        updatedAt: rsvpNow,
      ),
    ];
    final comment = EventComment(
      id: 'c-1',
      eventId: 'evt-1',
      authorId: 'uid-creator',
      authorDisplayName: 'Alex',
      text: 'Ich bringe Getränke mit!',
      createdAt: rsvpNow,
      updatedAt: rsvpNow,
    );

    when(() => eventRepository.watchEvent(groupId: 'grp-1', eventId: 'evt-1'))
        .thenAnswer((_) => Stream<GroupEvent?>.value(event));
    when(
      () => eventRepository.watchEventResponses(
        groupId: 'grp-1',
        eventId: 'evt-1',
      ),
    ).thenAnswer((_) => Stream<List<EventRsvp>>.value(responses));
    when(
      () => eventRepository.watchEventComments(
        groupId: 'grp-1',
        eventId: 'evt-1',
      ),
    ).thenAnswer((_) => Stream<List<EventComment>>.value([comment]));
    when(
      () => eventRepository.setEventRsvp(
        groupId: 'grp-1',
        eventId: 'evt-1',
        uid: 'uid-creator',
        status: any(named: 'status'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => eventRepository.addEventComment(
        groupId: 'grp-1',
        eventId: 'evt-1',
        authorId: 'uid-creator',
        authorDisplayName: 'Alex',
        text: 'Bin 10 Minuten früher da.',
      ),
    ).thenAnswer((_) async => comment);
    when(
      () => eventRepository.deleteEventComment(
        groupId: 'grp-1',
        eventId: 'evt-1',
        commentId: 'c-1',
      ),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(
      wrapWithProviders(
        child: const EventDetailScreen(eventId: 'evt-1'),
        session: buildTestSession(uid: 'uid-creator', displayName: 'Alex'),
        eventRepository: eventRepository,
        groupRepository: groupRepository,
      ),
    );
    await tester.pumpAndSettle();

    // Header, local UTC->local date/time, reminder card, participants.
    expect(find.text('Sommerfest'), findsOneWidget);
    expect(find.text('Private Veranstaltung'), findsOneWidget);
    expect(find.text('Grillen im Garten'), findsOneWidget);
    expect(find.text('Budget: 20,00 €'), findsOneWidget);
    expect(
      find.text(
        '${formatEventLocalDate(startUtc)} · ${formatEventLocalTime(startUtc)}',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('event-reminder-card')), findsOneWidget);
    expect(find.text('1 dabei · 1 vielleicht · 1 abgesagt'), findsOneWidget);
    expect(find.text('Alex (Du)'), findsOneWidget);
    expect(find.text('Samira'), findsOneWidget);
    expect(find.text('Lukas'), findsOneWidget);

    // Switch RSVP to Vielleicht & Nicht dabei.
    await tester.tap(find.byKey(const Key('event-rsvp-maybe')));
    await tester.pumpAndSettle();
    verify(
      () => eventRepository.setEventRsvp(
        groupId: 'grp-1',
        eventId: 'evt-1',
        uid: 'uid-creator',
        status: EventRsvpStatus.maybe,
      ),
    ).called(1);

    await tester.tap(find.byKey(const Key('event-rsvp-declined')));
    await tester.pumpAndSettle();
    verify(
      () => eventRepository.setEventRsvp(
        groupId: 'grp-1',
        eventId: 'evt-1',
        uid: 'uid-creator',
        status: EventRsvpStatus.declined,
      ),
    ).called(1);

    // Add comment.
    await tester.enterText(
      find.byKey(const Key('event-comment-input')),
      'Bin 10 Minuten früher da.',
    );
    await tester.tap(find.byKey(const Key('event-comment-send-button')));
    await tester.pumpAndSettle();
    verify(
      () => eventRepository.addEventComment(
        groupId: 'grp-1',
        eventId: 'evt-1',
        authorId: 'uid-creator',
        authorDisplayName: 'Alex',
        text: 'Bin 10 Minuten früher da.',
      ),
    ).called(1);

    // Delete own comment with confirmation dialog.
    await tester.tap(find.byKey(const Key('event-comment-delete-c-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event-comment-delete-confirm-c-1')));
    await tester.pumpAndSettle();
    verify(
      () => eventRepository.deleteEventComment(
        groupId: 'grp-1',
        eventId: 'evt-1',
        commentId: 'c-1',
      ),
    ).called(1);
  });

  group('edit/delete permission visibility (EVT-4)', () {
    final now = DateTime.utc(2027, 7, 1, 10, 0);
    final event = buildTestEvent(
      id: 'evt-perm',
      createdBy: 'uid-creator',
      createdByName: 'Alex',
    );
    final comments = <EventComment>[
      EventComment(
        id: 'c-creator',
        eventId: 'evt-perm',
        authorId: 'uid-creator',
        authorDisplayName: 'Alex',
        text: 'Kommentar vom Ersteller',
        createdAt: now,
        updatedAt: now,
      ),
      EventComment(
        id: 'c-member',
        eventId: 'evt-perm',
        authorId: 'uid-member',
        authorDisplayName: 'Lukas',
        text: 'Kommentar vom Mitglied',
        createdAt: now,
        updatedAt: now,
      ),
    ];

    void stubStreams() {
      when(
        () => eventRepository.watchEvent(groupId: 'grp-1', eventId: 'evt-perm'),
      ).thenAnswer((_) => Stream<GroupEvent?>.value(event));
      when(
        () => eventRepository.watchEventResponses(
          groupId: 'grp-1',
          eventId: 'evt-perm',
        ),
      ).thenAnswer((_) => Stream<List<EventRsvp>>.value(const <EventRsvp>[]));
      when(
        () => eventRepository.watchEventComments(
          groupId: 'grp-1',
          eventId: 'evt-perm',
        ),
      ).thenAnswer((_) => Stream<List<EventComment>>.value(comments));
    }

    testWidgets('creator sees edit/delete and only own comment delete', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      stubStreams();

      await tester.pumpWidget(
        wrapWithProviders(
          child: const EventDetailScreen(eventId: 'evt-perm'),
          session: buildTestSession(uid: 'uid-creator', displayName: 'Alex'),
          eventRepository: eventRepository,
          groupRepository: groupRepository,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('event-detail-edit-button')), findsOneWidget);
      expect(
        find.byKey(const Key('event-detail-delete-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('event-comment-delete-c-creator')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('event-comment-delete-c-member')),
        findsNothing,
      );
    });

    testWidgets(
      'admin (non-creator) sees edit/delete, deletes event & any comment',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        stubStreams();
        when(
          () => eventRepository.deleteEvent(
            groupId: 'grp-1',
            eventId: 'evt-perm',
          ),
        ).thenAnswer((_) async {});

        await tester.pumpWidget(
          wrapWithProviders(
            child: const EventDetailScreen(eventId: 'evt-perm'),
            session: buildTestSession(uid: 'uid-admin', displayName: 'Samira'),
            eventRepository: eventRepository,
            groupRepository: groupRepository,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('event-detail-edit-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('event-detail-delete-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('event-comment-delete-c-creator')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('event-comment-delete-c-member')),
          findsOneWidget,
        );

        // Confirm event delete dialog triggers repository.deleteEvent.
        await tester.tap(find.byKey(const Key('event-detail-delete-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('event-delete-confirm-button')));
        await tester.pumpAndSettle();
        verify(
          () => eventRepository.deleteEvent(
            groupId: 'grp-1',
            eventId: 'evt-perm',
          ),
        ).called(1);
      },
    );

    testWidgets(
      'regular member (non-creator, non-admin) cannot edit/delete event',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        stubStreams();

        await tester.pumpWidget(
          wrapWithProviders(
            child: const EventDetailScreen(eventId: 'evt-perm'),
            session: buildTestSession(uid: 'uid-member', displayName: 'Lukas'),
            eventRepository: eventRepository,
            groupRepository: groupRepository,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('event-detail-edit-button')), findsNothing);
        expect(
          find.byKey(const Key('event-detail-delete-button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('event-comment-delete-c-creator')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('event-comment-delete-c-member')),
          findsOneWidget,
        );
      },
    );
  });
}
