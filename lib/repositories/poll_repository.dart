import 'package:firebase_core/firebase_core.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/services/poll_service.dart';

/// Shared repository for group polls and live votes (`CHAT-5`, ADR-013).
class PollRepository {
  const PollRepository(this._service);

  final PollService _service;

  /// Validates poll question length (1..200 trimmed characters).
  static String? validateQuestion(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Bitte gib eine Frage für die Umfrage ein.';
    }
    if (trimmed.length > AppConstants.maxPollQuestionLength) {
      return 'Die Frage darf maximal ${AppConstants.maxPollQuestionLength} Zeichen lang sein.';
    }
    return null;
  }

  /// Validates poll options (2..10 non-empty unique labels).
  static String? validateOptionLabels(List<String> rawLabels) {
    final cleaned = rawLabels
        .map((label) => label.trim())
        .where((label) => label.isNotEmpty)
        .toList(growable: false);
    if (cleaned.length < AppConstants.minPollOptions) {
      return 'Bitte gib mindestens ${AppConstants.minPollOptions} Antwortmöglichkeiten ein.';
    }
    if (cleaned.length > AppConstants.maxPollOptions) {
      return 'Maximal ${AppConstants.maxPollOptions} Antwortmöglichkeiten sind erlaubt.';
    }
    final uniqueLower = cleaned.map((label) => label.toLowerCase()).toSet();
    if (uniqueLower.length != cleaned.length) {
      return 'Die Antwortmöglichkeiten müssen sich unterscheiden.';
    }
    return null;
  }

  /// Maps Firebase exceptions to user-safe [AppFailure] values.
  static AppFailure mapError(Object error) {
    if (error is AppFailure) {
      return error;
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' ||
        'unauthorized' => ForbiddenFailure(debugCode: code),
        'unavailable' ||
        'network-request-failed' ||
        'deadline-exceeded' => NetworkFailure(debugCode: code),
        _ => UnknownFailure(debugCode: code),
      };
    }
    return const UnknownFailure(debugCode: 'poll-unexpected');
  }

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } catch (error) {
      throw mapError(error);
    }
  }

  Stream<List<GroupPoll>> watchGroupPolls(
    String groupId, {
    bool openOnly = false,
  }) {
    return _service.watchGroupPolls(groupId, openOnly: openOnly).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<GroupPoll?> watchPoll({
    required String groupId,
    required String pollId,
  }) {
    return _service.watchPoll(groupId: groupId, pollId: pollId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<List<PollVote>> watchPollVotes({
    required String groupId,
    required String pollId,
  }) {
    return _service
        .watchPollVotes(groupId: groupId, pollId: pollId)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Future<GroupPoll> createPoll({
    required String groupId,
    required String chatId,
    required String question,
    required List<String> optionLabels,
    required String createdBy,
  }) {
    final questionError = validateQuestion(question);
    if (questionError != null) {
      return Future<GroupPoll>.error(
        ValidationFailure(questionError, debugCode: 'invalid-poll-question'),
      );
    }
    final optionsError = validateOptionLabels(optionLabels);
    if (optionsError != null) {
      return Future<GroupPoll>.error(
        ValidationFailure(optionsError, debugCode: 'invalid-poll-options'),
      );
    }
    final cleanedLabels = optionLabels
        .map((label) => label.trim())
        .where((label) => label.isNotEmpty)
        .toList(growable: false);
    final options = <PollOption>[
      for (var i = 0; i < cleanedLabels.length; i++)
        PollOption(id: 'opt_${i + 1}', label: cleanedLabels[i]),
    ];

    return _guard(
      () => _service.createPoll(
        groupId: groupId,
        chatId: chatId,
        question: question.trim(),
        options: options,
        createdBy: createdBy,
      ),
    );
  }

  Future<void> castVote({
    required String groupId,
    required String pollId,
    required String uid,
    required String optionId,
  }) {
    if (optionId.trim().isEmpty) {
      return Future<void>.error(
        const ValidationFailure(
          'Bitte wähle eine gültige Antwortmöglichkeit.',
          debugCode: 'empty-poll-option',
        ),
      );
    }
    return _guard(
      () => _service.castVote(
        groupId: groupId,
        pollId: pollId,
        uid: uid,
        optionId: optionId.trim(),
      ),
    );
  }

  Future<void> closePoll({required String groupId, required String pollId}) =>
      _guard(() => _service.closePoll(groupId: groupId, pollId: pollId));
}
