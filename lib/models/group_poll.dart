import 'package:flutter/foundation.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Immutable option inside a [GroupPoll] (CHAT-5).
@immutable
class PollOption {
  const PollOption({required this.id, required this.label});

  factory PollOption.fromMap(Map<String, dynamic> map) {
    final id = map['id'] as String?;
    final label = map['label'] as String?;
    if (id == null || id.isEmpty || label == null || label.trim().isEmpty) {
      throw const FormatException(
        'PollOption requires non-empty "id" and "label".',
      );
    }
    return PollOption(id: id, label: label);
  }

  final String id;
  final String label;

  Map<String, dynamic> toMap() => <String, dynamic>{'id': id, 'label': label};

  PollOption copyWith({String? id, String? label}) =>
      PollOption(id: id ?? this.id, label: label ?? this.label);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PollOption && id == other.id && label == other.label;

  @override
  int get hashCode => Object.hash(id, label);
}

/// Immutable single user vote stored at `groups/{groupId}/polls/{pollId}/votes/{uid}`.
@immutable
class PollVote {
  const PollVote({
    required this.uid,
    required this.optionId,
    required this.updatedAt,
  });

  factory PollVote.fromMap(Map<String, dynamic> map, {String? fallbackUid}) {
    final uid = (map['uid'] as String?) ?? fallbackUid;
    final optionId = map['optionId'] as String?;
    if (uid == null || uid.isEmpty || optionId == null || optionId.isEmpty) {
      throw const FormatException(
        'PollVote requires non-empty "uid" and "optionId".',
      );
    }
    return PollVote(
      uid: uid,
      optionId: optionId,
      updatedAt: parseUtcDateTime(map['updatedAt'], fieldName: 'updatedAt'),
    );
  }

  final String uid;
  final String optionId;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'uid': uid,
    'optionId': optionId,
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  PollVote copyWith({String? uid, String? optionId, DateTime? updatedAt}) {
    return PollVote(
      uid: uid ?? this.uid,
      optionId: optionId ?? this.optionId,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PollVote &&
          uid == other.uid &&
          optionId == other.optionId &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(uid, optionId, updatedAt);
}

/// Immutable computed vote tally for a single [PollOption].
@immutable
class PollOptionTally {
  PollOptionTally({
    required this.option,
    required this.voteCount,
    required this.percentage,
    required List<String> voterUids,
    required this.isSelectedByCurrentUser,
  }) : voterUids = List<String>.unmodifiable(voterUids);

  final PollOption option;
  final int voteCount;

  /// Share of total votes in `[0.0, 1.0]`.
  final double percentage;
  final List<String> voterUids;
  final bool isSelectedByCurrentUser;

  int get percentageRounded => (percentage * 100).round();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PollOptionTally &&
          option == other.option &&
          voteCount == other.voteCount &&
          percentage == other.percentage &&
          listEquals(voterUids, other.voterUids) &&
          isSelectedByCurrentUser == other.isSelectedByCurrentUser;

  @override
  int get hashCode => Object.hash(
    option,
    voteCount,
    percentage,
    Object.hashAll(voterUids),
    isSelectedByCurrentUser,
  );
}

/// Live computed tally across all options of a [GroupPoll] (CHAT-5).
@immutable
class PollResults {
  PollResults({
    required this.totalVotes,
    required List<PollOptionTally> tallies,
    this.currentUserOptionId,
  }) : tallies = List<PollOptionTally>.unmodifiable(tallies);

  /// Computes per-option counts, percentages, and the current user's active
  /// choice. Enforces one vote per UID (if multiple votes exist for the same
  /// UID, the newest [PollVote.updatedAt] wins).
  factory PollResults.compute({
    required GroupPoll poll,
    required List<PollVote> votes,
    String? currentUid,
  }) {
    final validOptionIds = poll.options.map((o) => o.id).toSet();
    final latestVoteByUid = <String, PollVote>{};

    for (final vote in votes) {
      if (!validOptionIds.contains(vote.optionId)) {
        continue;
      }
      final existing = latestVoteByUid[vote.uid];
      if (existing == null || !vote.updatedAt.isBefore(existing.updatedAt)) {
        latestVoteByUid[vote.uid] = vote;
      }
    }

    final votersByOption = <String, List<String>>{
      for (final option in poll.options) option.id: <String>[],
    };
    for (final vote in latestVoteByUid.values) {
      votersByOption[vote.optionId]?.add(vote.uid);
    }

    final totalVotes = latestVoteByUid.length;
    final currentUserOptionId = currentUid == null
        ? null
        : latestVoteByUid[currentUid]?.optionId;

    final tallies = poll.options
        .map((option) {
          final voters = votersByOption[option.id] ?? const <String>[];
          final count = voters.length;
          final ratio = totalVotes == 0 ? 0.0 : count / totalVotes;
          return PollOptionTally(
            option: option,
            voteCount: count,
            percentage: ratio,
            voterUids: voters,
            isSelectedByCurrentUser: currentUserOptionId == option.id,
          );
        })
        .toList(growable: false);

    return PollResults(
      totalVotes: totalVotes,
      tallies: tallies,
      currentUserOptionId: currentUserOptionId,
    );
  }

  final int totalVotes;
  final List<PollOptionTally> tallies;
  final String? currentUserOptionId;
}

/// Immutable group poll stored at `groups/{groupId}/polls/{pollId}` (CHAT-5).
@immutable
class GroupPoll {
  GroupPoll({
    required this.id,
    required this.groupId,
    required this.chatId,
    required this.question,
    required List<PollOption> options,
    required this.createdBy,
    this.isClosed = false,
    required this.createdAt,
    required this.updatedAt,
  }) : options = List<PollOption>.unmodifiable(options);

  factory GroupPoll.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final chatId = map['chatId'] as String?;
    final question = map['question'] as String?;
    final createdBy = map['createdBy'] as String?;
    final rawOptions = map['options'];

    if (id == null ||
        id.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        chatId == null ||
        chatId.isEmpty ||
        question == null ||
        question.trim().isEmpty ||
        createdBy == null ||
        createdBy.isEmpty ||
        rawOptions is! List<Object?>) {
      throw const FormatException('GroupPoll is missing required fields.');
    }

    final parsedOptions = rawOptions
        .whereType<Map<Object?, Object?>>()
        .map(
          (entry) => PollOption.fromMap(
            entry.map((key, value) => MapEntry(key.toString(), value)),
          ),
        )
        .toList(growable: false);

    final createdAt = parseUtcDateTime(
      map['createdAt'],
      fieldName: 'createdAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? createdAt;

    return GroupPoll(
      id: id,
      groupId: groupId,
      chatId: chatId,
      question: question,
      options: parsedOptions,
      createdBy: createdBy,
      isClosed: map['isClosed'] == true,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String groupId;
  final String chatId;
  final String question;
  final List<PollOption> options;
  final String createdBy;
  final bool isClosed;
  final DateTime createdAt;
  final DateTime updatedAt;

  PollResults computeResults(List<PollVote> votes, {String? currentUid}) =>
      PollResults.compute(poll: this, votes: votes, currentUid: currentUid);

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'groupId': groupId,
    'chatId': chatId,
    'question': question,
    'options': options.map((o) => o.toMap()).toList(growable: false),
    'createdBy': createdBy,
    'isClosed': isClosed,
    'createdAt': toUtcTimestamp(createdAt),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  GroupPoll copyWith({
    String? id,
    String? groupId,
    String? chatId,
    String? question,
    List<PollOption>? options,
    String? createdBy,
    bool? isClosed,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return GroupPoll(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      chatId: chatId ?? this.chatId,
      question: question ?? this.question,
      options: options ?? this.options,
      createdBy: createdBy ?? this.createdBy,
      isClosed: isClosed ?? this.isClosed,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GroupPoll &&
          id == other.id &&
          groupId == other.groupId &&
          chatId == other.chatId &&
          question == other.question &&
          listEquals(options, other.options) &&
          createdBy == other.createdBy &&
          isClosed == other.isClosed &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    chatId,
    question,
    Object.hashAll(options),
    createdBy,
    isClosed,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'GroupPoll(id: $id, options: ${options.length}, isClosed: $isClosed)';
}
