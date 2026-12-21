import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/repositories/chat_repository.dart';
import 'package:kafu/repositories/poll_repository.dart';
import 'package:kafu/services/poll_service.dart';

/// Low-level Firestore poll service provider.
final pollServiceProvider = Provider<PollService>((ref) => PollService());

/// Shared poll repository provider (`CHAT-5`, ADR-013).
final pollRepositoryProvider = Provider<PollRepository>(
  (ref) => PollRepository(ref.watch(pollServiceProvider)),
);

/// Streams all polls in the active group, newest first.
final activeGroupPollsProvider = StreamProvider.autoDispose<List<GroupPoll>>((
  ref,
) {
  final groupId = ref.watch(
    appSessionProvider.select((session) => session.activeGroupId),
  );
  if (groupId == null || groupId.isEmpty) {
    return Stream<List<GroupPoll>>.value(const <GroupPoll>[]);
  }
  return ref.watch(pollRepositoryProvider).watchGroupPolls(groupId);
});

/// Streams only currently open polls in the active group (used on Home `HOME-2`).
final activeOpenPollsProvider = StreamProvider.autoDispose<List<GroupPoll>>((
  ref,
) {
  final groupId = ref.watch(
    appSessionProvider.select((session) => session.activeGroupId),
  );
  if (groupId == null || groupId.isEmpty) {
    return Stream<List<GroupPoll>>.value(const <GroupPoll>[]);
  }
  return ref
      .watch(pollRepositoryProvider)
      .watchGroupPolls(groupId, openOnly: true);
});

/// Streams a single [GroupPoll] by [pollId] in the active group.
final pollStreamProvider = StreamProvider.autoDispose
    .family<GroupPoll?, String>((ref, pollId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<GroupPoll?>.value(null);
      }
      return ref
          .watch(pollRepositoryProvider)
          .watchPoll(groupId: groupId, pollId: pollId);
    });

/// Streams all [PollVote] records for [pollId] in the active group.
final pollVotesStreamProvider = StreamProvider.autoDispose
    .family<List<PollVote>, String>((ref, pollId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<List<PollVote>>.value(const <PollVote>[]);
      }
      return ref
          .watch(pollRepositoryProvider)
          .watchPollVotes(groupId: groupId, pollId: pollId);
    });

/// Computed live [PollResults] combining poll metadata, votes, and current UID.
final pollResultsProvider = Provider.autoDispose
    .family<AsyncValue<PollResults?>, String>((ref, pollId) {
      final pollAsync = ref.watch(pollStreamProvider(pollId));
      final votesAsync = ref.watch(pollVotesStreamProvider(pollId));
      final currentUid = ref.watch(
        appSessionProvider.select((session) => session.uid),
      );

      return pollAsync.when(
        loading: () => const AsyncLoading<PollResults?>(),
        error: AsyncError<PollResults?>.new,
        data: (poll) {
          if (poll == null) {
            return const AsyncData<PollResults?>(null);
          }
          return votesAsync.when(
            loading: () => const AsyncLoading<PollResults?>(),
            error: AsyncError<PollResults?>.new,
            data: (votes) => AsyncData<PollResults?>(
              poll.computeResults(votes, currentUid: currentUid),
            ),
          );
        },
      );
    });

/// Controller handling poll creation, voting, and closing (`CHAT-5`).
class PollActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  PollRepository get _pollRepository => ref.read(pollRepositoryProvider);
  ChatRepository get _chatRepository => ref.read(chatRepositoryProvider);

  Future<T> _run<T>(Future<T> Function() action) async {
    state = const AsyncLoading<void>();
    try {
      final result = await action();
      if (ref.mounted) {
        state = const AsyncData<void>(null);
      }
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<void>(error, stackTrace);
      }
      rethrow;
    }
  }

  /// Creates a poll and posts its linked chat message in [chatId].
  Future<GroupPoll> createPollInChat({
    required String groupId,
    required String chatId,
    required String question,
    required List<String> optionLabels,
    required String createdBy,
    required String creatorDisplayName,
  }) {
    return _run(() async {
      final poll = await _pollRepository.createPoll(
        groupId: groupId,
        chatId: chatId,
        question: question,
        optionLabels: optionLabels,
        createdBy: createdBy,
      );
      await _chatRepository.sendPollMessage(
        groupId: groupId,
        chatId: chatId,
        senderId: createdBy,
        senderDisplayName: creatorDisplayName,
        pollId: poll.id,
        question: poll.question,
      );
      return poll;
    });
  }

  Future<void> castVote({
    required String groupId,
    required String pollId,
    required String uid,
    required String optionId,
  }) => _run(
    () => _pollRepository.castVote(
      groupId: groupId,
      pollId: pollId,
      uid: uid,
      optionId: optionId,
    ),
  );

  Future<void> closePoll({required String groupId, required String pollId}) =>
      _run(() => _pollRepository.closePoll(groupId: groupId, pollId: pollId));
}

/// Shared provider for [PollActionsController].
final pollActionsProvider =
    NotifierProvider<PollActionsController, AsyncValue<void>>(
      PollActionsController.new,
    );
