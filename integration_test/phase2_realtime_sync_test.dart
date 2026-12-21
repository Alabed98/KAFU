import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kafu/app.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/repositories/activity_repository.dart';
import 'package:kafu/repositories/auth_repository.dart';
import 'package:kafu/repositories/chat_repository.dart';
import 'package:kafu/repositories/event_repository.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/repositories/poll_repository.dart';
import 'package:kafu/services/activity_service.dart';
import 'package:kafu/services/auth_service.dart';
import 'package:kafu/services/chat_service.dart';
import 'package:kafu/services/event_service.dart';
import 'package:kafu/services/firebase_initializer.dart';
import 'package:kafu/services/group_service.dart';
import 'package:kafu/services/poll_service.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:material_ui/material_ui.dart';

/// Phase 2 End-to-End Real-Time Sync Acceptance Test (PRD §4.2..§4.4, §8).
///
/// Run against a booted Android/iOS emulator with the local Firebase Emulator
/// Suite running (`firebase.cmd emulators:start --only auth,firestore,storage,functions`):
/// ```bash
/// flutter test integration_test/phase2_realtime_sync_test.dart \
///   --dart-define=USE_FIREBASE_EMULATORS=true
/// ```
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final envConfig = FirebaseRuntimeConfig.fromEnvironment();
    final emulatorConfig = FirebaseRuntimeConfig(
      useEmulators: true,
      emulatorHost: envConfig.emulatorHost,
      region: envConfig.region,
      projectId: envConfig.projectId,
    );
    await FirebaseInitializer.initialize(config: emulatorConfig);
  });

  testWidgets(
    'Phase 2 real-time sync: group chat, private chat, polls, events/RSVP, and Home feed',
    (tester) async {
      final storageService = StorageService();
      final authRepository = AuthRepository(
        authService: AuthService(),
        storageService: storageService,
      );
      final groupRepository = GroupRepository(GroupService());
      final chatRepository = ChatRepository(
        chatService: ChatService(),
        storageService: storageService,
      );
      final pollRepository = PollRepository(PollService());
      final eventRepository = EventRepository(EventService());
      final activityRepository = ActivityRepository(ActivityService());

      final runId = DateTime.now().millisecondsSinceEpoch;
      final emailA = 'p2_a_$runId@kafu.local';
      final emailB = 'p2_b_$runId@kafu.local';
      const password = 'KafuTestPassword123!';

      // 1. Account A registers, creates a group, and creates an invitation.
      final profileA = await authRepository.registerWithEmailAndPassword(
        email: emailA,
        password: password,
        displayName: 'Alex Phase2',
        username: 'p2_a_$runId',
      );
      final groupId = await groupRepository.createGroup(name: 'KAFU Phase 2');
      final invite = await groupRepository.createInvitation(groupId);
      final mainChatId = await chatRepository.ensureGroupChat(groupId);
      expect(mainChatId, AppConstants.groupMainChatId);

      // Account A sends a group message, creates a poll, and creates an event.
      await chatRepository.sendTextMessage(
        groupId: groupId,
        chatId: mainChatId,
        senderId: profileA.uid,
        senderDisplayName: profileA.displayName,
        text: 'Willkommen in Phase 2!',
      );
      final poll = await pollRepository.createPoll(
        groupId: groupId,
        chatId: mainChatId,
        question: 'Samstag Pizza?',
        optionLabels: const <String>['Ja', 'Nein'],
        createdBy: profileA.uid,
      );
      await chatRepository.sendPollMessage(
        groupId: groupId,
        chatId: mainChatId,
        senderId: profileA.uid,
        senderDisplayName: profileA.displayName,
        pollId: poll.id,
        question: poll.question,
      );
      final event = await eventRepository.createEvent(
        groupId: groupId,
        title: 'Samstag Abend',
        description: 'Treffen in der Innenstadt',
        category: EventCategory.downtown,
        startAt: DateTime.now().toUtc().add(const Duration(days: 2)),
        location: 'Marktplatz',
        budgetCents: 2500,
        createdBy: profileA.uid,
        createdByName: profileA.displayName,
      );

      await authRepository.signOut();

      // 2. Account B joins, receives real-time chat/poll/event/activity data,
      // votes in the poll, RSVPs to the event, and opens a 1:1 private chat.
      final profileB = await authRepository.registerWithEmailAndPassword(
        email: emailB,
        password: password,
        displayName: 'Sam Phase2',
        username: 'p2_b_$runId',
      );
      await groupRepository.joinGroupByInvite(invite.code!);

      final latestMessages = await chatRepository
          .watchLatestMessages(groupId: groupId, chatId: mainChatId)
          .first;
      expect(
        latestMessages.items.any((m) => m.text == 'Willkommen in Phase 2!'),
        isTrue,
      );

      await pollRepository.castVote(
        groupId: groupId,
        pollId: poll.id,
        uid: profileB.uid,
        optionId: poll.options.first.id,
      );
      final votes = await pollRepository
          .watchPollVotes(groupId: groupId, pollId: poll.id)
          .first;
      expect(votes.single.uid, profileB.uid);

      await eventRepository.setEventRsvp(
        groupId: groupId,
        eventId: event.id,
        uid: profileB.uid,
        status: EventRsvpStatus.going,
      );
      await eventRepository.addEventComment(
        groupId: groupId,
        eventId: event.id,
        authorId: profileB.uid,
        authorDisplayName: profileB.displayName,
        text: 'Bin dabei!',
      );
      final rsvps = await eventRepository
          .watchEventResponses(groupId: groupId, eventId: event.id)
          .first;
      expect(rsvps.single.status, EventRsvpStatus.going);

      // Private 1:1 chat between A and B.
      final privateChatId = await chatRepository.createOrGetPrivateChat(
        groupId: groupId,
        peerUid: profileA.uid,
      );
      expect(privateChatId, buildPrivateChatId(profileA.uid, profileB.uid));
      await chatRepository.sendTextMessage(
        groupId: groupId,
        chatId: privateChatId,
        senderId: profileB.uid,
        senderDisplayName: profileB.displayName,
        text: 'Geheime 1:1 Nachricht',
      );

      // Server-generated activity feed must contain group activities and NEVER
      // leak private 1:1 chat messages.
      final activities = await activityRepository
          .watchLatestActivities(groupId)
          .first;
      expect(
        activities.items.any(
          (a) =>
              a.type == ActivityType.eventCreated ||
              a.type == ActivityType.chatMessage,
        ),
        isTrue,
      );
      expect(
        activities.items.any(
          (a) => (a.subtitle ?? '').contains('Geheime 1:1 Nachricht'),
        ),
        isFalse,
      );

      // Verify live Home screen renders real Phase 2 event & greeting.
      await tester.pumpWidget(const ProviderScope(child: KafuApp()));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Hallo, Sam Phase2'), findsOneWidget);
      expect(find.text('Samstag Abend'), findsWidgets);

      await authRepository.signOut();
    },
  );
}
