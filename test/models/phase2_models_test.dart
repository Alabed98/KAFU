import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/routing/app_routes.dart';

void main() {
  group('ChatRoom & private chat ID helpers', () {
    test('buildPrivateChatId is deterministic regardless of UID order', () {
      expect(buildPrivateChatId('uid-b', 'uid-a'), 'dm_uid-a_uid-b');
      expect(buildPrivateChatId('uid-a', 'uid-b'), 'dm_uid-a_uid-b');
      expect(sortedPrivateChatParticipants('uid-z', 'uid-a'), const <String>[
        'uid-a',
        'uid-z',
      ]);
    });

    test('buildPrivateChatId rejects identical or empty UIDs', () {
      expect(() => buildPrivateChatId('uid-1', 'uid-1'), throwsFormatException);
      expect(() => buildPrivateChatId('', 'uid-2'), throwsFormatException);
    });

    test('ChatRoom round-trips group and private rooms via toMap/fromMap', () {
      final createdAt = DateTime.utc(2026, 12, 9, 10, 0);
      final updatedAt = DateTime.utc(2026, 12, 9, 12, 15);
      final room = ChatRoom(
        id: 'dm_uid-1_uid-2',
        groupId: 'grp-1',
        type: ChatRoomType.private,
        participantIds: const <String>['uid-1', 'uid-2'],
        lastMessagePreview: 'Bis gleich!',
        lastMessageAt: updatedAt,
        lastMessageSenderId: 'uid-1',
        pinnedMessageId: 'msg-9',
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

      final map = room.toMap();
      expect(map['createdAt'], isA<Timestamp>());
      expect(map['lastMessageAt'], isA<Timestamp>());

      final restored = ChatRoom.fromMap(map);
      expect(restored, room);
      expect(restored.hashCode, room.hashCode);
      expect(restored.isPrivate, isTrue);
      expect(restored.isGroup, isFalse);
      expect(restored.peerUidFor('uid-1'), 'uid-2');
      expect(restored.peerUidFor('uid-2'), 'uid-1');
      expect(restored.toString(), isNot(contains('Bis gleich!')));
    });
  });

  group('ChatMessage & PendingChatMessage', () {
    test('round-trips full message with UTC timestamps, reactions, readBy', () {
      final createdAt = DateTime.utc(2026, 12, 9, 14, 0);
      final updatedAt = DateTime.utc(2026, 12, 9, 14, 5);
      final readAt = DateTime.utc(2026, 12, 9, 14, 6);

      final message = ChatMessage(
        id: 'msg-1',
        chatId: 'group_main',
        groupId: 'grp-1',
        senderId: 'uid-1',
        senderDisplayName: 'Alex',
        type: ChatMessageType.image,
        text: 'Geheimtext für Test',
        mediaUrl: 'https://storage.example.com/photo.jpg',
        mediaStoragePath: 'groups/grp-1/chats/group_main/msg-1/photo.jpg',
        mediaMimeType: 'image/jpeg',
        mediaSizeBytes: 245000,
        replyToMessageId: 'msg-0',
        replyToPreview: 'Kommst du?',
        replyToSenderName: 'Mika',
        reactions: const <String, List<String>>{
          '🔥': <String>['uid-1', 'uid-2'],
        },
        readBy: <String, DateTime>{'uid-1': createdAt, 'uid-2': readAt},
        isPinned: true,
        isEdited: true,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

      final map = message.toMap();
      expect(map['createdAt'], isA<Timestamp>());
      expect(
        (map['readBy'] as Map<String, Object?>)['uid-2'],
        isA<Timestamp>(),
      );

      final restored = ChatMessage.fromMap(map);
      expect(restored, message);
      expect(restored.hashCode, message.hashCode);
      expect(restored.createdAt.isUtc, isTrue);
      expect(restored.localCreatedAt, createdAt.toLocal());
      expect(restored.hasMedia, isTrue);
      expect(restored.hasReply, isTrue);
      expect(restored.readByOthersCount, 1);
      expect(restored.isReadBy('uid-2'), isTrue);
      expect(restored.hasReacted('🔥', 'uid-2'), isTrue);
      expect(restored.toString(), isNot(contains('Geheimtext')));

      final deleted = restored.copyWith(
        isDeleted: true,
        text: '',
        clearMedia: true,
      );
      expect(deleted.isDeleted, isTrue);
      expect(deleted.mediaUrl, isNull);
      expect(deleted.mediaStoragePath, isNull);
    });

    test(
      'PendingChatMessage transitions status and converts to optimistic msg',
      () {
        final now = DateTime.utc(2026, 12, 9, 15, 0);
        final pending = PendingChatMessage(
          localId: 'pending-1',
          chatId: 'group_main',
          groupId: 'grp-1',
          senderId: 'uid-1',
          senderDisplayName: 'Alex',
          type: ChatMessageType.audio,
          mediaBytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
          mediaFileName: 'voice.m4a',
          mediaMimeType: 'audio/m4a',
          audioDurationSeconds: 18,
          status: MessageSendStatus.sending,
          createdAt: now,
        );

        expect(pending.isSending, isTrue);
        final failed = pending.copyWith(
          status: MessageSendStatus.failed,
          failure: const NetworkFailure(debugCode: 'offline'),
        );
        expect(failed.isFailed, isTrue);
        expect(failed.failure, isA<NetworkFailure>());

        final retrying = failed.copyWith(
          status: MessageSendStatus.sending,
          clearFailure: true,
        );
        expect(retrying.failure, isNull);

        final optimistic = retrying.toOptimisticMessage();
        expect(optimistic.id, 'pending-1');
        expect(optimistic.audioDurationSeconds, 18);
        expect(optimistic.mediaSizeBytes, 4);
      },
    );
  });

  group('GroupPoll & PollResults', () {
    final pollCreated = DateTime.utc(2026, 12, 9, 12, 0);
    final poll = GroupPoll(
      id: 'poll-1',
      groupId: 'grp-1',
      chatId: 'group_main',
      question: 'Samstag Abend?',
      options: const <PollOption>[
        PollOption(id: 'opt_1', label: 'Ja'),
        PollOption(id: 'opt_2', label: 'Nein'),
        PollOption(id: 'opt_3', label: 'Vielleicht'),
      ],
      createdBy: 'uid-1',
      createdAt: pollCreated,
      updatedAt: pollCreated,
    );

    test('round-trips via toMap/fromMap', () {
      final restored = GroupPoll.fromMap(poll.toMap());
      expect(restored, poll);
      expect(restored.hashCode, poll.hashCode);
    });

    test('computes zero-vote state cleanly', () {
      final results = poll.computeResults(
        const <PollVote>[],
        currentUid: 'uid-1',
      );
      expect(results.totalVotes, 0);
      expect(results.currentUserOptionId, isNull);
      expect(results.tallies.every((t) => t.voteCount == 0), isTrue);
      expect(results.tallies.every((t) => t.percentage == 0.0), isTrue);
    });

    test(
      'tallies votes accurately and enforces 1 changeable vote per user',
      () {
        final t1 = DateTime.utc(2026, 12, 9, 12, 1);
        final t2 = DateTime.utc(2026, 12, 9, 12, 2);
        final t3 = DateTime.utc(2026, 12, 9, 12, 3);

        // uid-1 initially voted opt_1 at t1, then switched to opt_3 at t3.
        final votes = <PollVote>[
          PollVote(uid: 'uid-1', optionId: 'opt_1', updatedAt: t1),
          PollVote(uid: 'uid-2', optionId: 'opt_1', updatedAt: t2),
          PollVote(uid: 'uid-1', optionId: 'opt_3', updatedAt: t3),
          // Unknown option is ignored cleanly.
          PollVote(uid: 'uid-3', optionId: 'opt_unknown', updatedAt: t2),
        ];

        final results = poll.computeResults(votes, currentUid: 'uid-1');
        expect(results.totalVotes, 2);
        expect(results.currentUserOptionId, 'opt_3');

        final tally1 = results.tallies[0];
        final tally2 = results.tallies[1];
        final tally3 = results.tallies[2];

        expect(tally1.voteCount, 1);
        expect(tally1.percentage, closeTo(0.5, 0.0001));
        expect(tally1.isSelectedByCurrentUser, isFalse);

        expect(tally2.voteCount, 0);
        expect(tally2.percentage, 0.0);

        expect(tally3.voteCount, 1);
        expect(tally3.percentage, closeTo(0.5, 0.0001));
        expect(tally3.isSelectedByCurrentUser, isTrue);
      },
    );
  });

  group('GroupEvent, UTC conversion, reminders, and calendar grouping', () {
    test('supports all 7 PRD EventCategory values', () {
      expect(EventCategory.values.length, 7);
      for (final category in EventCategory.values) {
        expect(EventCategory.fromValue(category.value), category);
      }
      expect(() => EventCategory.fromValue('unknown'), throwsFormatException);
    });

    test(
      'stores UTC startAt, exposes localStartAt, and round-trips cleanly',
      () {
        final localInput = DateTime(2026, 12, 20, 20, 30);
        final createdAt = DateTime.utc(2026, 12, 9, 10, 0);
        final event = GroupEvent(
          id: 'evt-1',
          groupId: 'grp-1',
          title: 'Bundesliga Abend',
          description: 'Snacks nicht vergessen',
          category: EventCategory.football,
          startAt: localInput,
          location: 'Bei Alex',
          budgetCents: 1500,
          createdBy: 'uid-1',
          createdByName: 'Alex',
          createdAt: createdAt,
          updatedAt: createdAt,
        );

        expect(event.startAt.isUtc, isTrue);
        expect(event.startAt, localInput.toUtc());
        expect(event.localStartAt, localInput);

        final map = event.toMap();
        expect(map['startAt'], isA<Timestamp>());

        final restored = GroupEvent.fromMap(map);
        expect(restored, event);
        expect(restored.startAt.isUtc, isTrue);
        expect(restored.localStartAt, localInput);
        expect(restored.budgetCents, 1500);
      },
    );

    test(
      'computeEventReminderTimes calculates 24h and 2h UTC offsets accurately',
      () {
        final startAtUtc = DateTime.utc(2026, 12, 20, 19, 0);

        final farBefore = computeEventReminderTimes(
          startAtUtc,
          nowUtc: DateTime.utc(2026, 12, 18, 12, 0),
        );
        expect(farBefore.h24AtUtc, DateTime.utc(2026, 12, 19, 19, 0));
        expect(farBefore.h2AtUtc, DateTime.utc(2026, 12, 20, 17, 0));
        expect(farBefore.h24AtUtc.isUtc, isTrue);
        expect(farBefore.h2AtUtc.isUtc, isTrue);
        expect(farBefore.h24IsUpcoming, isTrue);
        expect(farBefore.h2IsUpcoming, isTrue);

        final between = computeEventReminderTimes(
          startAtUtc,
          nowUtc: DateTime.utc(2026, 12, 20, 10, 0),
        );
        expect(between.h24IsUpcoming, isFalse);
        expect(between.h2IsUpcoming, isTrue);

        final almostStarted = computeEventReminderTimes(
          startAtUtc,
          nowUtc: DateTime.utc(2026, 12, 20, 18, 0),
        );
        expect(almostStarted.h24IsUpcoming, isFalse);
        expect(almostStarted.h2IsUpcoming, isFalse);
      },
    );

    test(
      'filters upcoming vs past events and groups by local calendar day',
      () {
        final now = DateTime.utc(2026, 12, 15, 12, 0);
        final pastOld = GroupEvent(
          id: 'evt-past-1',
          groupId: 'grp-1',
          title: 'Alt',
          category: EventCategory.bar,
          startAt: DateTime.utc(2026, 12, 1, 18, 0),
          location: 'Bar A',
          createdBy: 'uid-1',
          createdByName: 'Alex',
          createdAt: now,
          updatedAt: now,
        );
        final pastRecent = pastOld.copyWith(
          id: 'evt-past-2',
          title: 'Neulich',
          startAt: DateTime.utc(2026, 12, 14, 18, 0),
        );
        final upcomingDay1Late = pastOld.copyWith(
          id: 'evt-up-2',
          title: 'Abends',
          startAt: DateTime(2026, 12, 20, 21, 0),
        );
        final upcomingDay1Early = pastOld.copyWith(
          id: 'evt-up-1',
          title: 'Nachmittags',
          startAt: DateTime(2026, 12, 20, 15, 0),
        );
        final upcomingDay2 = pastOld.copyWith(
          id: 'evt-up-3',
          title: 'Nächster Tag',
          startAt: DateTime(2026, 12, 21, 18, 0),
        );

        final all = <GroupEvent>[
          upcomingDay2,
          pastOld,
          upcomingDay1Late,
          pastRecent,
          upcomingDay1Early,
        ];

        final upcoming = filterUpcomingEvents(all, nowUtc: now);
        expect(upcoming.map((e) => e.id).toList(), const <String>[
          'evt-up-1',
          'evt-up-2',
          'evt-up-3',
        ]);

        final past = filterPastEvents(all, nowUtc: now);
        expect(past.map((e) => e.id).toList(), const <String>[
          'evt-past-2',
          'evt-past-1',
        ]);

        final grouped = groupEventsByLocalDay(upcoming);
        expect(grouped.keys.toList(), <DateTime>[
          DateTime(2026, 12, 20),
          DateTime(2026, 12, 21),
        ]);
        expect(
          grouped[DateTime(2026, 12, 20)]!.map((e) => e.id).toList(),
          const <String>['evt-up-1', 'evt-up-2'],
        );
      },
    );

    test('EventRsvp and EventComment round-trip cleanly', () {
      final now = DateTime.utc(2026, 12, 9, 18, 0);
      final rsvp = EventRsvp(
        uid: 'uid-2',
        status: EventRsvpStatus.going,
        updatedAt: now,
      );
      expect(EventRsvp.fromMap(rsvp.toMap()), rsvp);

      final comment = EventComment(
        id: 'cmt-1',
        eventId: 'evt-1',
        authorId: 'uid-2',
        authorDisplayName: 'Mika',
        text: 'Ich bringe Pizza mit!',
        createdAt: now,
        updatedAt: now,
      );
      final restored = EventComment.fromMap(comment.toMap());
      expect(restored, comment);
      expect(restored.toString(), isNot(contains('Pizza')));
    });
  });

  group('ActivityItem & AppRoutes Phase 2 helpers', () {
    test('round-trips snake_case and accepts camelCase activity types', () {
      final createdAt = DateTime.utc(2026, 12, 9, 19, 0);
      final item = ActivityItem(
        id: 'act-1',
        groupId: 'grp-1',
        type: ActivityType.eventCreated,
        actorId: 'uid-1',
        actorDisplayName: 'Alex',
        title: 'Neues Event erstellt',
        subtitle: 'Bundesliga Abend',
        targetId: 'evt-1',
        targetRoute: '/events/evt-1',
        createdAt: createdAt,
      );

      final map = item.toMap();
      expect(map['type'], 'event_created');
      expect(ActivityItem.fromMap(map), item);
      expect(ActivityType.fromValue('eventCreated'), ActivityType.eventCreated);
      expect(ActivityType.fromValue('chat_media'), ActivityType.chatMedia);
      expect(ActivityType.fromValue('chatMedia'), ActivityType.chatMedia);
    });

    test('builds Phase 2 route paths consistently', () {
      expect(AppRoutes.chatRoom('group_main'), '/chat/group_main');
      expect(AppRoutes.eventCreate, '/events/create');
      expect(AppRoutes.eventDetail('evt-42'), '/events/evt-42');
      expect(AppRoutes.eventEdit('evt-42'), '/events/evt-42/edit');
      expect(AppRoutes.kafuMemberProfile('uid-7'), '/kafu/members/uid-7');
    });
  });
}
