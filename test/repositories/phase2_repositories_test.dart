import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/providers/activity_providers.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/poll_providers.dart';
import 'package:kafu/repositories/activity_repository.dart';
import 'package:kafu/repositories/chat_repository.dart';
import 'package:kafu/repositories/event_repository.dart';
import 'package:kafu/repositories/poll_repository.dart';
import 'package:kafu/services/activity_service.dart';
import 'package:kafu/services/chat_service.dart';
import 'package:kafu/services/event_service.dart';
import 'package:kafu/services/media_service.dart';
import 'package:kafu/services/poll_service.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:mocktail/mocktail.dart';

class _MockChatService extends Mock implements ChatService {}

class _MockStorageService extends Mock implements StorageService {}

class _MockPollService extends Mock implements PollService {}

class _MockEventService extends Mock implements EventService {}

class _MockActivityService extends Mock implements ActivityService {}

void main() {
  setUpAll(() {
    registerFallbackValue(ChatMessageType.text);
    registerFallbackValue(EventCategory.other);
    registerFallbackValue(EventRsvpStatus.going);
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(const <PollOption>[]);
  });

  group('StorageService.validateChatMedia (PRD §6 limits)', () {
    test('accepts valid image, video, and audio payloads within limits', () {
      expect(
        StorageService.validateChatMedia(
          mediaType: ChatMessageType.image,
          bytes: Uint8List(1024),
          fileName: 'photo.JPG',
        ),
        'image/jpeg',
      );
      expect(
        StorageService.validateChatMedia(
          mediaType: ChatMessageType.video,
          bytes: Uint8List(2048),
          fileName: 'clip.mp4',
        ),
        'video/mp4',
      );
      expect(
        StorageService.validateChatMedia(
          mediaType: ChatMessageType.audio,
          bytes: Uint8List(4096),
          fileName: 'voice.m4a',
          audioDurationSeconds: AppConstants.maxVoiceDurationSeconds,
        ),
        'audio/m4a',
      );
    });

    test('enforces 10 MB image limit and blocks SVG XSS vector', () {
      expect(
        () => StorageService.validateChatMedia(
          mediaType: ChatMessageType.image,
          bytes: Uint8List(AppConstants.maxImageSizeBytes + 1),
          fileName: 'huge.png',
          contentType: 'image/png',
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.debugCode,
            'debugCode',
            'image-too-large',
          ),
        ),
      );

      expect(
        () => StorageService.validateChatMedia(
          mediaType: ChatMessageType.image,
          bytes: Uint8List.fromList(<int>[1, 2, 3]),
          fileName: 'evil.svg',
          contentType: 'image/svg+xml',
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.debugCode,
            'debugCode',
            'media-invalid-mime',
          ),
        ),
      );
    });

    test('enforces 100 MB video limit and 300 s / 15 MB audio limits', () {
      expect(
        () => StorageService.validateChatMedia(
          mediaType: ChatMessageType.video,
          bytes: Uint8List(AppConstants.maxVideoSizeBytes + 1),
          fileName: 'movie.mp4',
          contentType: 'video/mp4',
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.debugCode,
            'debugCode',
            'video-too-large',
          ),
        ),
      );

      expect(
        () => StorageService.validateChatMedia(
          mediaType: ChatMessageType.audio,
          bytes: Uint8List(1024),
          fileName: 'voice.m4a',
          contentType: 'audio/m4a',
          audioDurationSeconds: AppConstants.maxVoiceDurationSeconds + 1,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.debugCode,
            'debugCode',
            'audio-too-long',
          ),
        ),
      );

      expect(
        () => StorageService.validateChatMedia(
          mediaType: ChatMessageType.audio,
          bytes: Uint8List(AppConstants.maxAudioSizeBytes + 1),
          fileName: 'voice.m4a',
          contentType: 'audio/m4a',
          audioDurationSeconds: 120,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.debugCode,
            'debugCode',
            'audio-too-large',
          ),
        ),
      );
    });
  });

  group(
    'ChatRepository & ChatTimelineController pagination/retry (CHAT-6)',
    () {
      late _MockChatService chatService;
      late _MockStorageService storageService;
      late ChatRepository repository;

      setUp(() {
        chatService = _MockChatService();
        storageService = _MockStorageService();
        repository = ChatRepository(
          chatService: chatService,
          storageService: storageService,
        );
      });

      test(
        'sendMediaMessage uploads to storage then writes Firestore message',
        () async {
          final now = DateTime.utc(2026, 12, 9, 15, 0);
          final bytes = Uint8List.fromList(<int>[10, 20, 30]);
          final expectedMessage = ChatMessage(
            id: 'msg-55',
            chatId: 'group_main',
            groupId: 'grp-1',
            senderId: 'uid-1',
            senderDisplayName: 'Alex',
            type: ChatMessageType.image,
            text: 'Treffen!',
            mediaUrl: 'https://storage.example.com/photo.jpg',
            mediaStoragePath: 'groups/grp-1/chats/group_main/msg-55/photo.jpg',
            mediaMimeType: 'image/jpeg',
            mediaSizeBytes: 3,
            createdAt: now,
            updatedAt: now,
          );

          when(
            () => chatService.newMessageId(
              groupId: 'grp-1',
              chatId: 'group_main',
            ),
          ).thenReturn('msg-55');
          when(
            () => storageService.uploadChatMedia(
              groupId: 'grp-1',
              chatId: 'group_main',
              messageId: 'msg-55',
              uploaderUid: 'uid-1',
              mediaType: ChatMessageType.image,
              bytes: bytes,
              fileName: 'photo.jpg',
              contentType: 'image/jpeg',
              audioDurationSeconds: null,
            ),
          ).thenAnswer(
            (_) async => const ChatMediaUploadResult(
              downloadUrl: 'https://storage.example.com/photo.jpg',
              storagePath: 'groups/grp-1/chats/group_main/msg-55/photo.jpg',
              mimeType: 'image/jpeg',
              sizeBytes: 3,
            ),
          );
          when(
            () => chatService.sendMessage(
              groupId: 'grp-1',
              chatId: 'group_main',
              messageId: 'msg-55',
              senderId: 'uid-1',
              senderDisplayName: 'Alex',
              type: ChatMessageType.image,
              text: 'Treffen!',
              mediaUrl: 'https://storage.example.com/photo.jpg',
              mediaStoragePath:
                  'groups/grp-1/chats/group_main/msg-55/photo.jpg',
              mediaMimeType: 'image/jpeg',
              mediaSizeBytes: 3,
              audioDurationSeconds: null,
              pollId: null,
              replyToMessageId: null,
              replyToPreview: null,
              replyToSenderName: null,
              chatPreview: 'Treffen!',
            ),
          ).thenAnswer((_) async => expectedMessage);

          final result = await repository.sendMediaMessage(
            groupId: 'grp-1',
            chatId: 'group_main',
            senderId: 'uid-1',
            senderDisplayName: 'Alex',
            media: PickedMediaFile(
              bytes: bytes,
              fileName: 'photo.jpg',
              mimeType: 'image/jpeg',
              mediaType: ChatMessageType.image,
            ),
            caption: '  Treffen! ',
          );

          expect(result, expectedMessage);
        },
      );

      test(
        'deleteMessage soft-deletes and cleans up Cloud Storage media',
        () async {
          when(
            () => chatService.softDeleteMessage(
              groupId: 'grp-1',
              chatId: 'group_main',
              messageId: 'msg-1',
            ),
          ).thenAnswer((_) async {});
          when(
            () => storageService.deleteStoragePath(
              'groups/grp-1/chats/group_main/msg-1/a.jpg',
            ),
          ).thenAnswer((_) async {});

          await repository.deleteMessage(
            groupId: 'grp-1',
            chatId: 'group_main',
            messageId: 'msg-1',
            mediaStoragePath: 'groups/grp-1/chats/group_main/msg-1/a.jpg',
          );

          verify(
            () => storageService.deleteStoragePath(
              'groups/grp-1/chats/group_main/msg-1/a.jpg',
            ),
          ).called(1);
        },
      );

      test(
        'ChatTimelineController loads paginated pages and deduplicates',
        () async {
          final t1 = DateTime.utc(2026, 12, 9, 10, 0);
          final t2 = DateTime.utc(2026, 12, 9, 11, 0);
          final t3 = DateTime.utc(2026, 12, 9, 12, 0);
          ChatMessage msg(String id, DateTime at) => ChatMessage(
            id: id,
            chatId: 'group_main',
            groupId: 'grp-1',
            senderId: 'uid-1',
            senderDisplayName: 'Alex',
            type: ChatMessageType.text,
            text: id,
            createdAt: at,
            updatedAt: at,
          );

          when(
            () => chatService.fetchOlderMessages(
              groupId: 'grp-1',
              chatId: 'group_main',
              cursor: t3,
              limit: 2,
            ),
          ).thenAnswer(
            (_) async => PagedResult<ChatMessage>(
              items: <ChatMessage>[msg('m2', t2), msg('m1', t1)],
              nextCursor: t1,
              hasMore: false,
            ),
          );

          final container = ProviderContainer(
            overrides: [chatRepositoryProvider.overrideWithValue(repository)],
          );
          addTearDown(container.dispose);

          final notifier = container.read(
            chatTimelineProvider('group_main').notifier,
          );
          await notifier.loadOlderMessages(
            groupId: 'grp-1',
            initialCursor: t3,
            limit: 2,
          );

          final state = container.read(chatTimelineProvider('group_main'));
          expect(state.olderMessages.map((m) => m.id), const <String>[
            'm2',
            'm1',
          ]);
          expect(state.hasMoreOlder, isFalse);

          // Merging with live stream deduplicates m2 and sorts newest first.
          final merged = state.mergeMessages(<ChatMessage>[
            msg('m3', t3),
            msg('m2', t2),
          ]);
          expect(merged.map((m) => m.id).toList(), const <String>[
            'm3',
            'm2',
            'm1',
          ]);
        },
      );

      test(
        'ChatTimelineController tracks failed send and retries cleanly',
        () async {
          final now = DateTime.utc(2026, 12, 9, 16, 0);
          var attempts = 0;

          when(
            () => chatService.newMessageId(
              groupId: 'grp-1',
              chatId: 'group_main',
            ),
          ).thenReturn('msg-retry');
          when(
            () => chatService.sendMessage(
              groupId: 'grp-1',
              chatId: 'group_main',
              messageId: 'msg-retry',
              senderId: 'uid-1',
              senderDisplayName: 'Alex',
              type: ChatMessageType.text,
              text: 'Hallo!',
              mediaUrl: null,
              mediaStoragePath: null,
              mediaMimeType: null,
              mediaSizeBytes: null,
              audioDurationSeconds: null,
              pollId: null,
              replyToMessageId: null,
              replyToPreview: null,
              replyToSenderName: null,
              chatPreview: 'Hallo!',
            ),
          ).thenAnswer((_) async {
            attempts += 1;
            if (attempts == 1) {
              throw FirebaseFunctionsException(
                code: 'unavailable',
                message: 'offline',
              );
            }
            return ChatMessage(
              id: 'msg-retry',
              chatId: 'group_main',
              groupId: 'grp-1',
              senderId: 'uid-1',
              senderDisplayName: 'Alex',
              type: ChatMessageType.text,
              text: 'Hallo!',
              createdAt: now,
              updatedAt: now,
            );
          });

          final container = ProviderContainer(
            overrides: [chatRepositoryProvider.overrideWithValue(repository)],
          );
          addTearDown(container.dispose);

          final notifier = container.read(
            chatTimelineProvider('group_main').notifier,
          );
          await notifier.sendTextWithStatus(
            groupId: 'grp-1',
            senderId: 'uid-1',
            senderDisplayName: 'Alex',
            text: 'Hallo!',
          );

          final failedState = container.read(
            chatTimelineProvider('group_main'),
          );
          expect(failedState.pendingMessages.length, 1);
          expect(failedState.pendingMessages.first.isFailed, isTrue);
          expect(
            failedState.pendingMessages.first.failure,
            isA<NetworkFailure>(),
          );

          await notifier.retryPendingMessage(
            failedState.pendingMessages.first.localId,
          );

          final recoveredState = container.read(
            chatTimelineProvider('group_main'),
          );
          expect(recoveredState.pendingMessages, isEmpty);
          expect(attempts, 2);
        },
      );
    },
  );

  group('PollRepository & PollActionsController', () {
    late _MockPollService pollService;
    late _MockChatService chatService;
    late _MockStorageService storageService;
    late PollRepository pollRepository;
    late ChatRepository chatRepository;

    setUp(() {
      pollService = _MockPollService();
      chatService = _MockChatService();
      storageService = _MockStorageService();
      pollRepository = PollRepository(pollService);
      chatRepository = ChatRepository(
        chatService: chatService,
        storageService: storageService,
      );
    });

    test('validates poll question and 2..10 unique options', () {
      expect(PollRepository.validateQuestion(''), isNotNull);
      expect(PollRepository.validateQuestion('Freitag?'), isNull);
      expect(
        PollRepository.validateOptionLabels(const <String>['Ja']),
        isNotNull,
      );
      expect(
        PollRepository.validateOptionLabels(const <String>['Ja', 'ja']),
        isNotNull,
      );
      expect(
        PollRepository.validateOptionLabels(const <String>[
          'Ja',
          'Nein',
          'Vielleicht',
        ]),
        isNull,
      );
    });

    test(
      'createPollInChat creates poll and sends linked poll message',
      () async {
        final now = DateTime.utc(2026, 12, 9, 17, 0);
        final createdPoll = GroupPoll(
          id: 'poll-9',
          groupId: 'grp-1',
          chatId: 'group_main',
          question: 'Kino?',
          options: const <PollOption>[
            PollOption(id: 'opt_1', label: 'Ja'),
            PollOption(id: 'opt_2', label: 'Nein'),
          ],
          createdBy: 'uid-1',
          createdAt: now,
          updatedAt: now,
        );

        when(
          () => pollService.createPoll(
            groupId: 'grp-1',
            chatId: 'group_main',
            question: 'Kino?',
            options: any(named: 'options'),
            createdBy: 'uid-1',
          ),
        ).thenAnswer((_) async => createdPoll);
        when(
          () =>
              chatService.newMessageId(groupId: 'grp-1', chatId: 'group_main'),
        ).thenReturn('msg-poll-9');
        when(
          () => chatService.sendMessage(
            groupId: 'grp-1',
            chatId: 'group_main',
            messageId: 'msg-poll-9',
            senderId: 'uid-1',
            senderDisplayName: 'Alex',
            type: ChatMessageType.poll,
            text: 'Kino?',
            pollId: 'poll-9',
            chatPreview: 'Umfrage: Kino?',
          ),
        ).thenAnswer(
          (_) async => ChatMessage(
            id: 'msg-poll-9',
            chatId: 'group_main',
            groupId: 'grp-1',
            senderId: 'uid-1',
            senderDisplayName: 'Alex',
            type: ChatMessageType.poll,
            text: 'Kino?',
            pollId: 'poll-9',
            createdAt: now,
            updatedAt: now,
          ),
        );

        final container = ProviderContainer(
          overrides: [
            pollRepositoryProvider.overrideWithValue(pollRepository),
            chatRepositoryProvider.overrideWithValue(chatRepository),
          ],
        );
        addTearDown(container.dispose);

        final result = await container
            .read(pollActionsProvider.notifier)
            .createPollInChat(
              groupId: 'grp-1',
              chatId: 'group_main',
              question: '  Kino? ',
              optionLabels: const <String>['Ja', 'Nein'],
              createdBy: 'uid-1',
              creatorDisplayName: 'Alex',
            );

        expect(result.id, 'poll-9');
        verify(
          () => chatService.sendMessage(
            groupId: 'grp-1',
            chatId: 'group_main',
            messageId: 'msg-poll-9',
            senderId: 'uid-1',
            senderDisplayName: 'Alex',
            type: ChatMessageType.poll,
            text: 'Kino?',
            pollId: 'poll-9',
            chatPreview: 'Umfrage: Kino?',
          ),
        ).called(1);
      },
    );
  });

  group('EventRepository & ActivityRepository', () {
    test(
      'EventRepository validates inputs and normalizes startAt to UTC',
      () async {
        final eventService = _MockEventService();
        final eventRepo = EventRepository(eventService);
        final localStart = DateTime(2026, 12, 24, 19, 30);
        final now = DateTime.utc(2026, 12, 9, 10, 0);

        when(
          () => eventService.createEvent(
            groupId: 'grp-1',
            title: 'Weihnachtstreffen',
            description: 'Glühwein',
            category: EventCategory.downtown,
            startAtUtc: localStart.toUtc(),
            location: 'Marktplatz',
            budgetCents: 2000,
            createdBy: 'uid-1',
            createdByName: 'Alex',
          ),
        ).thenAnswer(
          (_) async => GroupEvent(
            id: 'evt-1',
            groupId: 'grp-1',
            title: 'Weihnachtstreffen',
            description: 'Glühwein',
            category: EventCategory.downtown,
            startAt: localStart.toUtc(),
            location: 'Marktplatz',
            budgetCents: 2000,
            createdBy: 'uid-1',
            createdByName: 'Alex',
            createdAt: now,
            updatedAt: now,
          ),
        );

        final created = await eventRepo.createEvent(
          groupId: 'grp-1',
          title: '  Weihnachtstreffen ',
          description: ' Glühwein ',
          category: EventCategory.downtown,
          startAt: localStart,
          location: ' Marktplatz ',
          budgetCents: 2000,
          createdBy: 'uid-1',
          createdByName: 'Alex',
        );
        expect(created.startAt.isUtc, isTrue);

        await expectLater(
          eventRepo.createEvent(
            groupId: 'grp-1',
            title: ' ',
            category: EventCategory.other,
            startAt: localStart,
            location: 'Ort',
            createdBy: 'uid-1',
            createdByName: 'Alex',
          ),
          throwsA(isA<ValidationFailure>()),
        );

        await expectLater(
          eventRepo.createEvent(
            groupId: 'grp-1',
            title: 'Test',
            category: EventCategory.other,
            startAt: localStart,
            location: 'Ort',
            budgetCents: -100,
            createdBy: 'uid-1',
            createdByName: 'Alex',
          ),
          throwsA(isA<ValidationFailure>()),
        );
      },
    );

    test(
      'ActivityFeedPaginationController paginates and deduplicates items',
      () async {
        final activityService = _MockActivityService();
        final activityRepo = ActivityRepository(activityService);
        final t1 = DateTime.utc(2026, 12, 9, 10, 0);
        final t2 = DateTime.utc(2026, 12, 9, 11, 0);

        ActivityItem item(String id, DateTime at) => ActivityItem(
          id: id,
          groupId: 'grp-1',
          type: ActivityType.eventCreated,
          actorId: 'uid-1',
          actorDisplayName: 'Alex',
          title: 'Event $id',
          createdAt: at,
        );

        when(
          () => activityService.fetchOlderActivities(
            groupId: 'grp-1',
            cursor: t2,
            limit: 10,
          ),
        ).thenAnswer(
          (_) async => PagedResult<ActivityItem>(
            items: <ActivityItem>[item('a1', t1)],
            nextCursor: t1,
            hasMore: false,
          ),
        );

        final container = ProviderContainer(
          overrides: [
            activityRepositoryProvider.overrideWithValue(activityRepo),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(activityFeedPaginationProvider.notifier)
            .loadMore(groupId: 'grp-1', initialCursor: t2, limit: 10);

        final state = container.read(activityFeedPaginationProvider);
        expect(state.olderItems.length, 1);
        expect(state.hasMore, isFalse);

        final merged = state.mergeItems(<ActivityItem>[
          item('a2', t2),
          item('a1', t1),
        ]);
        expect(merged.map((i) => i.id).toList(), const <String>['a2', 'a1']);
      },
    );
  });
}
