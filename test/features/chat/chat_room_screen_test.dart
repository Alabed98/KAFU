import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/features/chat/screens/chat_room_screen.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/providers/media_providers.dart';
import 'package:kafu/providers/poll_providers.dart';
import 'package:kafu/repositories/chat_repository.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/repositories/poll_repository.dart';
import 'package:kafu/services/media_service.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockChatRepository extends Mock implements ChatRepository {}

class _MockGroupRepository extends Mock implements GroupRepository {}

class _MockPollRepository extends Mock implements PollRepository {}

class _MockMediaPicker extends Mock implements ChatMediaPicker {}

class _FakeVoiceRecorder implements VoiceMessageRecorder {
  final StreamController<Duration> _controller =
      StreamController<Duration>.broadcast();
  bool _recording = false;
  bool cancelled = false;
  bool stopCalled = false;
  PickedMediaFile? nextFile;

  @override
  bool get isRecording => _recording;

  @override
  Stream<Duration> get durationStream => _controller.stream;

  void emitDuration(Duration duration) => _controller.add(duration);

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> startRecording() async {
    _recording = true;
  }

  @override
  Future<PickedMediaFile?> stopRecording() async {
    stopCalled = true;
    _recording = false;
    return nextFile;
  }

  @override
  Future<void> cancelRecording() async {
    _recording = false;
    cancelled = true;
  }

  @override
  Future<void> dispose() => _controller.close();
}

class _FakeAudioPlayer implements AudioPlaybackController {
  final StreamController<AudioPlaybackState> _controller =
      StreamController<AudioPlaybackState>.broadcast();
  AudioPlaybackState _state = const AudioPlaybackState();
  String? lastPlayedUrl;
  String? lastTrackId;
  bool paused = false;

  @override
  Stream<AudioPlaybackState> get stateStream => _controller.stream;

  @override
  AudioPlaybackState get currentState => _state;

  @override
  Future<void> playUrl(String url, {required String trackId}) async {
    lastPlayedUrl = url;
    lastTrackId = trackId;
    paused = false;
    _state = AudioPlaybackState(
      activeTrackId: trackId,
      isPlaying: true,
      position: const Duration(seconds: 4),
      duration: const Duration(seconds: 15),
    );
    _controller.add(_state);
  }

  @override
  Future<void> pause() async {
    paused = true;
    _state = _state.copyWith(isPlaying: false);
    _controller.add(_state);
  }

  @override
  Future<void> resume() async {
    paused = false;
    _state = _state.copyWith(isPlaying: true);
    _controller.add(_state);
  }

  @override
  Future<void> stop() async {
    _state = const AudioPlaybackState();
    _controller.add(_state);
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> dispose() => _controller.close();
}

final DateTime _now = DateTime.utc(2026, 12, 9, 16, 0);

AppSessionState _sessionFor(String uid, String displayName) =>
    AppSessionState.authenticated(
      uid: uid,
      profile: UserProfile(
        uid: uid,
        username: displayName.toLowerCase(),
        displayName: displayName,
        activeGroupId: 'grp-1',
        createdAt: _now,
        updatedAt: _now,
      ),
      activeGroupId: 'grp-1',
    );

List<GroupMember> _members() => <GroupMember>[
  GroupMember(
    uid: 'uid-admin',
    role: GroupMemberRole.admin,
    displayName: 'Alex Admin',
    username: 'alex',
    joinedAt: _now,
  ),
  GroupMember(
    uid: 'uid-member',
    role: GroupMemberRole.member,
    displayName: 'Mika',
    username: 'mika',
    joinedAt: _now,
  ),
];

ChatRoom _groupRoom({String? pinnedMessageId}) => ChatRoom(
  id: AppConstants.groupMainChatId,
  groupId: 'grp-1',
  type: ChatRoomType.group,
  participantIds: const <String>['uid-admin', 'uid-member'],
  pinnedMessageId: pinnedMessageId,
  createdAt: _now,
  updatedAt: _now,
);

ChatRoom _privateRoom() => ChatRoom(
  id: 'dm_uid-admin_uid-member',
  groupId: 'grp-1',
  type: ChatRoomType.private,
  participantIds: const <String>['uid-admin', 'uid-member'],
  createdAt: _now,
  updatedAt: _now,
);

ChatMessage _textMsg({
  required String id,
  required String senderId,
  required String senderName,
  required String text,
  String chatId = AppConstants.groupMainChatId,
  Map<String, List<String>> reactions = const <String, List<String>>{},
  Map<String, DateTime> readBy = const <String, DateTime>{},
  bool isPinned = false,
  bool isEdited = false,
  bool isDeleted = false,
  bool isAnonymized = false,
  DateTime? createdAt,
}) {
  final ts = createdAt ?? _now;
  return ChatMessage(
    id: id,
    chatId: chatId,
    groupId: 'grp-1',
    senderId: senderId,
    senderDisplayName: senderName,
    type: ChatMessageType.text,
    text: text,
    reactions: reactions,
    readBy: readBy,
    isPinned: isPinned,
    isEdited: isEdited,
    isDeleted: isDeleted,
    isAnonymized: isAnonymized,
    createdAt: ts,
    updatedAt: ts,
  );
}

Widget _wrapRoom({
  required String chatId,
  required String currentUid,
  required String currentDisplayName,
  required _MockChatRepository chatRepo,
  required _MockGroupRepository groupRepo,
  required _MockPollRepository pollRepo,
  ChatMediaPicker? mediaPicker,
  VoiceMessageRecorder? recorder,
  AudioPlaybackController? audioPlayer,
}) {
  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(
        _sessionFor(currentUid, currentDisplayName),
      ),
      chatRepositoryProvider.overrideWithValue(chatRepo),
      groupRepositoryProvider.overrideWithValue(groupRepo),
      pollRepositoryProvider.overrideWithValue(pollRepo),
      if (mediaPicker != null)
        chatMediaPickerProvider.overrideWithValue(mediaPicker),
      if (recorder != null)
        voiceMessageRecorderProvider.overrideWithValue(recorder),
      if (audioPlayer != null)
        audioPlaybackControllerProvider.overrideWithValue(audioPlayer),
    ],
    child: MaterialApp(
      theme: KafuTheme.dark(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ChatRoomScreen(chatId: chatId),
    ),
  );
}

void main() {
  late _MockChatRepository chatRepo;
  late _MockGroupRepository groupRepo;
  late _MockPollRepository pollRepo;
  late _FakeVoiceRecorder voiceRecorder;
  late _FakeAudioPlayer audioPlayer;

  setUpAll(() {
    registerFallbackValue(
      PickedMediaFile(
        bytes: Uint8List(1),
        fileName: 'fallback.m4a',
        mimeType: 'audio/m4a',
        mediaType: ChatMessageType.audio,
      ),
    );
  });

  setUp(() {
    chatRepo = _MockChatRepository();
    groupRepo = _MockGroupRepository();
    pollRepo = _MockPollRepository();
    voiceRecorder = _FakeVoiceRecorder();
    audioPlayer = _FakeAudioPlayer();

    when(() => groupRepo.watchGroup('grp-1')).thenAnswer(
      (_) => Stream<Group?>.value(
        Group(
          id: 'grp-1',
          name: 'KAFU Crew',
          createdBy: 'uid-admin',
          memberCount: 2,
          createdAt: _now,
          updatedAt: _now,
        ),
      ),
    );
    when(() => groupRepo.watchGroupMembers('grp-1'))
        .thenAnswer((_) => Stream<List<GroupMember>>.value(_members()));
    when(
      () => chatRepo.markMessageRead(
        groupId: any(named: 'groupId'),
        chatId: any(named: 'chatId'),
        messageId: any(named: 'messageId'),
        uid: any(named: 'uid'),
      ),
    ).thenAnswer((_) async {});
  });

  tearDown(() async {
    await voiceRecorder.dispose();
    await audioPlayer.dispose();
  });

  testWidgets(
    'ChatRoomScreen renders loading, empty, error with retry, and rich message types',
    (tester) async {
      final messagesController = StreamController<PagedResult<ChatMessage>>();
      addTearDown(messagesController.close);

      when(
        () => chatRepo.watchChatRoom(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer((_) => Stream<ChatRoom?>.value(_groupRoom()));
      when(
        () => chatRepo.watchLatestMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer((_) => messagesController.stream);

      await tester.pumpWidget(
        _wrapRoom(
          chatId: AppConstants.groupMainChatId,
          currentUid: 'uid-member',
          currentDisplayName: 'Mika',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
          recorder: voiceRecorder,
          audioPlayer: audioPlayer,
        ),
      );

      // 1. Loading state.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // 2. Empty state.
      messagesController.add(
        const PagedResult<ChatMessage>(items: <ChatMessage>[], hasMore: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('Noch keine Nachrichten'), findsOneWidget);
      expect(find.byKey(const Key('chat-message-input')), findsOneWidget);

      // 3. Success state with own read receipt, deleted, anonymized, video & audio.
      messagesController.add(
        PagedResult<ChatMessage>(
          items: <ChatMessage>[
            _textMsg(
              id: 'msg-own',
              senderId: 'uid-member',
              senderName: 'Mika',
              text: 'Hallo zusammen!',
              readBy: <String, DateTime>{'uid-admin': _now},
              isEdited: true,
            ),
            _textMsg(
              id: 'msg-deleted',
              senderId: 'uid-admin',
              senderName: 'Alex Admin',
              text: '',
              isDeleted: true,
              createdAt: _now.subtract(const Duration(minutes: 1)),
            ),
            _textMsg(
              id: 'msg-anon',
              senderId: 'deleted-user',
              senderName: '',
              text: 'Historische Nachricht',
              isAnonymized: true,
              createdAt: _now.subtract(const Duration(minutes: 2)),
            ),
            ChatMessage(
              id: 'msg-video',
              chatId: AppConstants.groupMainChatId,
              groupId: 'grp-1',
              senderId: 'uid-admin',
              senderDisplayName: 'Alex Admin',
              type: ChatMessageType.video,
              mediaUrl: 'https://example.com/clip.mp4',
              mediaSizeBytes: 2 * 1024 * 1024,
              createdAt: _now.subtract(const Duration(minutes: 3)),
              updatedAt: _now.subtract(const Duration(minutes: 3)),
            ),
            ChatMessage(
              id: 'msg-audio',
              chatId: AppConstants.groupMainChatId,
              groupId: 'grp-1',
              senderId: 'uid-admin',
              senderDisplayName: 'Alex Admin',
              type: ChatMessageType.audio,
              mediaUrl: 'https://example.com/voice.m4a',
              audioDurationSeconds: 15,
              createdAt: _now.subtract(const Duration(minutes: 4)),
              updatedAt: _now.subtract(const Duration(minutes: 4)),
            ),
          ],
          hasMore: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hallo zusammen!'), findsOneWidget);
      expect(find.text('Gelesen von 1'), findsOneWidget);
      expect(find.text('Bearbeitet'), findsOneWidget);
      expect(find.text('Diese Nachricht wurde gelöscht.'), findsOneWidget);
      expect(find.text('Gelöschtes Mitglied'), findsOneWidget);
      expect(find.text('Historische Nachricht'), findsOneWidget);
      expect(find.text('Video abspielen'), findsOneWidget);

      // Voice playback play/pause delegates cleanly to AudioPlaybackController.
      await tester.tap(find.byKey(const Key('chat-audio-toggle-msg-audio')));
      await tester.pumpAndSettle();
      expect(audioPlayer.lastTrackId, 'msg-audio');
      expect(audioPlayer.paused, isFalse);

      await tester.tap(find.byKey(const Key('chat-audio-toggle-msg-audio')));
      await tester.pumpAndSettle();
      expect(audioPlayer.paused, isTrue);

      // Incoming unread messages trigger markMessageRead (CHAT-4).
      verify(
        () => chatRepo.markMessageRead(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: 'msg-video',
          uid: 'uid-member',
        ),
      ).called(1);
    },
  );

  testWidgets('ChatRoomScreen renders error state with retry button', (
    tester,
  ) async {
    when(
      () => chatRepo.watchChatRoom(
        groupId: 'grp-1',
        chatId: AppConstants.groupMainChatId,
      ),
    ).thenAnswer((_) => Stream<ChatRoom?>.value(_groupRoom()));
    when(
      () => chatRepo.watchLatestMessages(
        groupId: 'grp-1',
        chatId: AppConstants.groupMainChatId,
      ),
    ).thenAnswer(
      (_) => Stream<PagedResult<ChatMessage>>.error(
        const NetworkFailure(debugCode: 'offline'),
      ),
    );

    await tester.pumpWidget(
      _wrapRoom(
        chatId: AppConstants.groupMainChatId,
        currentUid: 'uid-member',
        currentDisplayName: 'Mika',
        chatRepo: chatRepo,
        groupRepo: groupRepo,
        pollRepo: pollRepo,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Keine Verbindung möglich. Bitte prüfe dein Internet.'),
      findsOneWidget,
    );
    expect(find.text('Erneut versuchen'), findsOneWidget);
  });

  testWidgets(
    'sending failed message shows retry and discard buttons (CHAT-6)',
    (tester) async {
      when(
        () => chatRepo.watchChatRoom(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer((_) => Stream<ChatRoom?>.value(_groupRoom()));
      when(
        () => chatRepo.watchLatestMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer(
        (_) => Stream<PagedResult<ChatMessage>>.value(
          const PagedResult<ChatMessage>(
            items: <ChatMessage>[],
            hasMore: false,
          ),
        ),
      );

      var sendAttempts = 0;
      when(
        () => chatRepo.sendTextMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          text: 'Komme gleich',
        ),
      ).thenAnswer((_) async {
        sendAttempts += 1;
        if (sendAttempts == 1) {
          throw const NetworkFailure(debugCode: 'offline');
        }
        return _textMsg(
          id: 'msg-sent',
          senderId: 'uid-member',
          senderName: 'Mika',
          text: 'Komme gleich',
        );
      });

      await tester.pumpWidget(
        _wrapRoom(
          chatId: AppConstants.groupMainChatId,
          currentUid: 'uid-member',
          currentDisplayName: 'Mika',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('chat-message-input')),
        'Komme gleich',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send-button')));
      await tester.pumpAndSettle();

      expect(find.text('Komme gleich'), findsOneWidget);
      expect(find.text('Erneut senden'), findsOneWidget);
      expect(find.text('Verwerfen'), findsOneWidget);

      // Retry succeeds and clears pending failed bubble.
      await tester.tap(find.text('Erneut senden'));
      await tester.pumpAndSettle();

      expect(sendAttempts, 2);
      expect(find.text('Erneut senden'), findsNothing);
    },
  );

  testWidgets(
    'enforces role permissions: admin deletes other message in group chat, NEVER in private chat',
    (tester) async {
      final otherGroupMsg = _textMsg(
        id: 'msg-other-group',
        senderId: 'uid-member',
        senderName: 'Mika',
        text: 'Nachricht in Gruppe',
      );

      when(
        () => chatRepo.watchChatRoom(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer((_) => Stream<ChatRoom?>.value(_groupRoom()));
      when(
        () => chatRepo.watchLatestMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer(
        (_) => Stream<PagedResult<ChatMessage>>.value(
          PagedResult<ChatMessage>(
            items: <ChatMessage>[otherGroupMsg],
            hasMore: false,
          ),
        ),
      );
      when(
        () => chatRepo.deleteMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: 'msg-other-group',
          mediaStoragePath: null,
        ),
      ).thenAnswer((_) async {});

      // 1. Admin in GROUP chat sees Delete (not Edit) on another member's message.
      await tester.pumpWidget(
        _wrapRoom(
          chatId: AppConstants.groupMainChatId,
          currentUid: 'uid-admin',
          currentDisplayName: 'Alex Admin',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(
        find.byKey(const Key('chat-message-msg-other-group')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('message-action-edit')), findsNothing);
      expect(find.byKey(const Key('message-action-delete')), findsOneWidget);

      await tester.tap(find.byKey(const Key('message-action-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat-delete-confirm-button')));
      await tester.pumpAndSettle();

      verify(
        () => chatRepo.deleteMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: 'msg-other-group',
          mediaStoragePath: null,
        ),
      ).called(1);

      // 2. Admin in PRIVATE 1:1 chat must NEVER see Delete on peer's message!
      final privateRoom = _privateRoom();
      final otherPrivateMsg = _textMsg(
        id: 'msg-other-dm',
        chatId: privateRoom.id,
        senderId: 'uid-member',
        senderName: 'Mika',
        text: 'Geheime Nachricht',
      );
      when(
        () => chatRepo.watchChatRoom(groupId: 'grp-1', chatId: privateRoom.id),
      ).thenAnswer((_) => Stream<ChatRoom?>.value(privateRoom));
      when(
        () => chatRepo.watchLatestMessages(
          groupId: 'grp-1',
          chatId: privateRoom.id,
        ),
      ).thenAnswer(
        (_) => Stream<PagedResult<ChatMessage>>.value(
          PagedResult<ChatMessage>(
            items: <ChatMessage>[otherPrivateMsg],
            hasMore: false,
          ),
        ),
      );

      await tester.pumpWidget(
        _wrapRoom(
          chatId: privateRoom.id,
          currentUid: 'uid-admin',
          currentDisplayName: 'Alex Admin',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(
        find.byKey(const Key('chat-message-msg-other-dm')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('message-action-edit')), findsNothing);
      expect(find.byKey(const Key('message-action-delete')), findsNothing);
    },
  );

  testWidgets(
    'supports reply, reactions, edit, pinned banner unpin, and pagination trigger',
    (tester) async {
      final ownMsg = _textMsg(
        id: 'msg-1',
        senderId: 'uid-member',
        senderName: 'Mika',
        text: 'Ursprünglicher Text',
        reactions: const <String, List<String>>{
          '👍': <String>['uid-admin'],
        },
        isPinned: true,
      );
      final olderMsg = _textMsg(
        id: 'msg-older',
        senderId: 'uid-admin',
        senderName: 'Alex Admin',
        text: 'Ältere Nachricht aus Historie',
        createdAt: _now.subtract(const Duration(hours: 2)),
      );

      when(
        () => chatRepo.watchChatRoom(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer(
        (_) => Stream<ChatRoom?>.value(_groupRoom(pinnedMessageId: 'msg-1')),
      );
      when(
        () => chatRepo.watchLatestMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer(
        (_) => Stream<PagedResult<ChatMessage>>.value(
          PagedResult<ChatMessage>(
            items: <ChatMessage>[ownMsg],
            hasMore: true,
            nextCursor: 'cursor-1',
          ),
        ),
      );
      when(
        () => chatRepo.fetchOlderMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          cursor: 'cursor-1',
        ),
      ).thenAnswer(
        (_) async => PagedResult<ChatMessage>(
          items: <ChatMessage>[olderMsg],
          hasMore: false,
        ),
      );
      when(
        () => chatRepo.toggleReaction(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: 'msg-1',
          emoji: '👍',
          uid: 'uid-member',
          add: true,
        ),
      ).thenAnswer((_) async {});
      when(
        () => chatRepo.editMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: 'msg-1',
          newText: 'Bearbeiteter Text',
        ),
      ).thenAnswer((_) async {});
      when(
        () => chatRepo.setPinnedMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: null,
          previousPinnedMessageId: 'msg-1',
        ),
      ).thenAnswer((_) async {});
      when(
        () => chatRepo.sendTextMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          text: 'Meine Antwort',
          replyToMessageId: 'msg-1',
          replyToPreview: 'Ursprünglicher Text',
          replyToSenderName: 'Mika',
        ),
      ).thenAnswer(
        (_) async => _textMsg(
          id: 'msg-reply',
          senderId: 'uid-member',
          senderName: 'Mika',
          text: 'Meine Antwort',
        ),
      );

      await tester.pumpWidget(
        _wrapRoom(
          chatId: AppConstants.groupMainChatId,
          currentUid: 'uid-member',
          currentDisplayName: 'Mika',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Pinned banner visible & unpin works.
      expect(find.byKey(const Key('chat-pinned-banner')), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('chat-pinned-banner-unpin-button')),
      );
      await tester.pumpAndSettle();
      verify(
        () => chatRepo.setPinnedMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: null,
          previousPinnedMessageId: 'msg-1',
        ),
      ).called(1);

      // Reaction chip tap toggles reaction.
      await tester.tap(find.byKey(const Key('reaction-chip-msg-1-👍')));
      await tester.pumpAndSettle();
      verify(
        () => chatRepo.toggleReaction(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: 'msg-1',
          emoji: '👍',
          uid: 'uid-member',
          add: true,
        ),
      ).called(1);

      // Edit own message via action sheet.
      await tester.longPress(find.byKey(const Key('chat-message-msg-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('message-action-edit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-editing-banner')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('chat-message-input')),
        'Bearbeiteter Text',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send-button')));
      await tester.pumpAndSettle();
      verify(
        () => chatRepo.editMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          messageId: 'msg-1',
          newText: 'Bearbeiteter Text',
        ),
      ).called(1);

      // Reply to message via action sheet.
      await tester.longPress(find.byKey(const Key('chat-message-msg-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('message-action-reply')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-reply-banner')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('chat-message-input')),
        'Meine Antwort',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat-send-button')));
      await tester.pumpAndSettle();
      verify(
        () => chatRepo.sendTextMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          text: 'Meine Antwort',
          replyToMessageId: 'msg-1',
          replyToPreview: 'Ursprünglicher Text',
          replyToSenderName: 'Mika',
        ),
      ).called(1);

      // Pagination button loads older messages (CHAT-6).
      await tester.tap(find.byKey(const Key('chat-load-older-button')));
      await tester.pumpAndSettle();
      verify(
        () => chatRepo.fetchOlderMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          cursor: 'cursor-1',
        ),
      ).called(1);
      expect(find.text('Ältere Nachricht aus Historie'), findsOneWidget);
    },
  );

  testWidgets(
    'live poll card supports voting, vote switching, live counts, and closing (CHAT-5)',
    (tester) async {
      final poll = GroupPoll(
        id: 'poll-1',
        groupId: 'grp-1',
        chatId: AppConstants.groupMainChatId,
        question: 'Freitag Pizza oder Burger?',
        options: const <PollOption>[
          PollOption(id: 'opt_1', label: 'Pizza'),
          PollOption(id: 'opt_2', label: 'Burger'),
        ],
        createdBy: 'uid-admin',
        createdAt: _now,
        updatedAt: _now,
      );
      final votesController = StreamController<List<PollVote>>();
      addTearDown(votesController.close);

      when(
        () => chatRepo.watchChatRoom(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer((_) => Stream<ChatRoom?>.value(_groupRoom()));
      when(
        () => chatRepo.watchLatestMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer(
        (_) => Stream<PagedResult<ChatMessage>>.value(
          PagedResult<ChatMessage>(
            items: <ChatMessage>[
              ChatMessage(
                id: 'msg-poll-1',
                chatId: AppConstants.groupMainChatId,
                groupId: 'grp-1',
                senderId: 'uid-admin',
                senderDisplayName: 'Alex Admin',
                type: ChatMessageType.poll,
                text: poll.question,
                pollId: poll.id,
                createdAt: _now,
                updatedAt: _now,
              ),
            ],
            hasMore: false,
          ),
        ),
      );
      when(() => pollRepo.watchPoll(groupId: 'grp-1', pollId: 'poll-1'))
          .thenAnswer((_) => Stream<GroupPoll?>.value(poll));
      when(() => pollRepo.watchPollVotes(groupId: 'grp-1', pollId: 'poll-1'))
          .thenAnswer((_) => votesController.stream);
      when(
        () => pollRepo.castVote(
          groupId: 'grp-1',
          pollId: 'poll-1',
          uid: 'uid-admin',
          optionId: any(named: 'optionId'),
        ),
      ).thenAnswer((invocation) async {
        final optionId = invocation.namedArguments[#optionId] as String;
        votesController.add(<PollVote>[
          PollVote(uid: 'uid-admin', optionId: optionId, updatedAt: _now),
        ]);
      });
      when(() => pollRepo.closePoll(groupId: 'grp-1', pollId: 'poll-1'))
          .thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapRoom(
          chatId: AppConstants.groupMainChatId,
          currentUid: 'uid-admin',
          currentDisplayName: 'Alex Admin',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
        ),
      );

      votesController.add(const <PollVote>[]);
      await tester.pumpAndSettle();

      expect(find.text('Freitag Pizza oder Burger?'), findsOneWidget);
      expect(find.text('Keine Stimmen'), findsOneWidget);

      // Cast initial vote for Pizza.
      await tester.tap(find.byKey(const Key('poll-option-poll-1-opt_1')));
      await tester.pumpAndSettle();
      verify(
        () => pollRepo.castVote(
          groupId: 'grp-1',
          pollId: 'poll-1',
          uid: 'uid-admin',
          optionId: 'opt_1',
        ),
      ).called(1);
      expect(find.text('1 Stimme'), findsOneWidget);
      expect(find.text('1 (100%)'), findsOneWidget);
      expect(find.text('Deine Stimme'), findsOneWidget);

      // Switch vote to Burger (1 changeable vote per user).
      await tester.tap(find.byKey(const Key('poll-option-poll-1-opt_2')));
      await tester.pumpAndSettle();
      verify(
        () => pollRepo.castVote(
          groupId: 'grp-1',
          pollId: 'poll-1',
          uid: 'uid-admin',
          optionId: 'opt_2',
        ),
      ).called(1);
      expect(find.text('1 Stimme'), findsOneWidget);

      // Creator/Admin can close poll after confirmation.
      await tester.tap(find.byKey(const Key('poll-close-button-poll-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('poll-close-confirm-poll-1')));
      await tester.pumpAndSettle();
      verify(() => pollRepo.closePoll(groupId: 'grp-1', pollId: 'poll-1'))
          .called(1);
    },
  );

  testWidgets(
    'voice recording countdown and stop sends audio message via media repository',
    (tester) async {
      voiceRecorder.nextFile = PickedMediaFile(
        bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
        fileName: 'voice.m4a',
        mimeType: 'audio/m4a',
        mediaType: ChatMessageType.audio,
        durationSeconds: 12,
      );

      when(
        () => chatRepo.watchChatRoom(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer((_) => Stream<ChatRoom?>.value(_groupRoom()));
      when(
        () => chatRepo.watchLatestMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer(
        (_) => Stream<PagedResult<ChatMessage>>.value(
          const PagedResult<ChatMessage>(
            items: <ChatMessage>[],
            hasMore: false,
          ),
        ),
      );
      when(
        () => chatRepo.sendMediaMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          media: any(named: 'media'),
        ),
      ).thenAnswer(
        (_) async => ChatMessage(
          id: 'msg-voice',
          chatId: AppConstants.groupMainChatId,
          groupId: 'grp-1',
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          type: ChatMessageType.audio,
          mediaUrl: 'https://example.com/voice.m4a',
          audioDurationSeconds: 12,
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await tester.pumpWidget(
        _wrapRoom(
          chatId: AppConstants.groupMainChatId,
          currentUid: 'uid-member',
          currentDisplayName: 'Mika',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
          mediaPicker: _MockMediaPicker(),
          recorder: voiceRecorder,
          audioPlayer: audioPlayer,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('chat-record-voice-button')));
      await tester.pump();
      voiceRecorder.emitDuration(const Duration(seconds: 12));
      await tester.pump();

      expect(find.byKey(const Key('composer-recording-bar')), findsOneWidget);
      expect(find.textContaining('00:12 / -04:48'), findsOneWidget);

      await tester.tap(find.byKey(const Key('voice-stop-button')));
      await tester.pumpAndSettle();

      expect(voiceRecorder.stopCalled, isTrue);
      expect(find.byKey(const Key('composer-recording-bar')), findsNothing);
      verify(
        () => chatRepo.sendMediaMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          media: any(named: 'media'),
        ),
      ).called(1);
    },
  );

  testWidgets(
    'group chat creates poll via CreatePollSheet while private chat hides poll option (CHAT-5)',
    (tester) async {
      final createdPoll = GroupPoll(
        id: 'poll-new',
        groupId: 'grp-1',
        chatId: AppConstants.groupMainChatId,
        question: 'Samstag Stadion?',
        options: const <PollOption>[
          PollOption(id: 'opt_1', label: 'Ja'),
          PollOption(id: 'opt_2', label: 'Nein'),
        ],
        createdBy: 'uid-member',
        createdAt: _now,
        updatedAt: _now,
      );

      when(
        () => chatRepo.watchChatRoom(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer((_) => Stream<ChatRoom?>.value(_groupRoom()));
      when(
        () => chatRepo.watchLatestMessages(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
        ),
      ).thenAnswer(
        (_) => Stream<PagedResult<ChatMessage>>.value(
          const PagedResult<ChatMessage>(
            items: <ChatMessage>[],
            hasMore: false,
          ),
        ),
      );
      when(
        () => pollRepo.createPoll(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          question: 'Samstag Stadion?',
          optionLabels: const <String>['Ja', 'Nein'],
          createdBy: 'uid-member',
        ),
      ).thenAnswer((_) async => createdPoll);
      when(
        () => chatRepo.sendPollMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          pollId: 'poll-new',
          question: 'Samstag Stadion?',
        ),
      ).thenAnswer(
        (_) async => ChatMessage(
          id: 'msg-poll-new',
          chatId: AppConstants.groupMainChatId,
          groupId: 'grp-1',
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          type: ChatMessageType.poll,
          text: 'Samstag Stadion?',
          pollId: 'poll-new',
          createdAt: _now,
          updatedAt: _now,
        ),
      );

      await tester.pumpWidget(
        _wrapRoom(
          chatId: AppConstants.groupMainChatId,
          currentUid: 'uid-member',
          currentDisplayName: 'Mika',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('chat-attach-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('attach-create-poll')), findsOneWidget);

      await tester.tap(find.byKey(const Key('attach-create-poll')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('create-poll-question-field')),
        'Samstag Stadion?',
      );
      await tester.enterText(
        find.byKey(const Key('create-poll-option-0')),
        'Ja',
      );
      await tester.enterText(
        find.byKey(const Key('create-poll-option-1')),
        'Nein',
      );
      await tester.tap(find.byKey(const Key('create-poll-submit-button')));
      await tester.pumpAndSettle();

      verify(
        () => pollRepo.createPoll(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          question: 'Samstag Stadion?',
          optionLabels: const <String>['Ja', 'Nein'],
          createdBy: 'uid-member',
        ),
      ).called(1);
      verify(
        () => chatRepo.sendPollMessage(
          groupId: 'grp-1',
          chatId: AppConstants.groupMainChatId,
          senderId: 'uid-member',
          senderDisplayName: 'Mika',
          pollId: 'poll-new',
          question: 'Samstag Stadion?',
        ),
      ).called(1);

      // Private chat hides Create Poll in attachment sheet.
      final dm = _privateRoom();
      when(() => chatRepo.watchChatRoom(groupId: 'grp-1', chatId: dm.id))
          .thenAnswer((_) => Stream<ChatRoom?>.value(dm));
      when(() => chatRepo.watchLatestMessages(groupId: 'grp-1', chatId: dm.id))
          .thenAnswer(
            (_) => Stream<PagedResult<ChatMessage>>.value(
              const PagedResult<ChatMessage>(
                items: <ChatMessage>[],
                hasMore: false,
              ),
            ),
          );

      await tester.pumpWidget(
        _wrapRoom(
          chatId: dm.id,
          currentUid: 'uid-member',
          currentDisplayName: 'Mika',
          chatRepo: chatRepo,
          groupRepo: groupRepo,
          pollRepo: pollRepo,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('chat-attach-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('attach-create-poll')), findsNothing);
    },
  );
}
