import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/models/model_timestamp.dart';

/// Immutable restaurant proposal stored at
/// `groups/{groupId}/restaurants/{restaurantId}` (`RES-1`).
@immutable
class Restaurant {
  Restaurant({
    required this.id,
    required this.groupId,
    required this.name,
    required this.address,
    required this.priceLevel,
    this.notes = '',
    List<String> imageUrls = const <String>[],
    List<String> imageStoragePaths = const <String>[],
    required this.createdBy,
    required this.createdByName,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : imageUrls = List<String>.unmodifiable(imageUrls),
       imageStoragePaths = List<String>.unmodifiable(imageStoragePaths),
       createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc();

  factory Restaurant.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final name = map['name'] as String?;
    final address = map['address'] as String?;
    final rawPrice = map['priceLevel'];
    final createdBy = map['createdBy'] as String?;
    final createdByName = map['createdByName'] as String? ?? '';

    if (id == null ||
        id.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        name == null ||
        name.trim().isEmpty ||
        address == null ||
        address.trim().isEmpty ||
        rawPrice is! num ||
        createdBy == null ||
        createdBy.isEmpty) {
      throw const FormatException('Restaurant is missing required fields.');
    }

    final priceLevel = rawPrice.toInt();
    if (priceLevel < AppConstants.minRestaurantPriceLevel ||
        priceLevel > AppConstants.maxRestaurantPriceLevel) {
      throw FormatException('Invalid Restaurant priceLevel "$priceLevel".');
    }

    final imageUrls = _parseStringList(map['imageUrls']);
    final imageStoragePaths = _parseStringList(map['imageStoragePaths']);
    final createdAt = parseUtcDateTime(
      map['createdAt'],
      fieldName: 'createdAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? createdAt;

    return Restaurant(
      id: id,
      groupId: groupId,
      name: name,
      address: address,
      priceLevel: priceLevel,
      notes: (map['notes'] as String?) ?? '',
      imageUrls: imageUrls,
      imageStoragePaths: imageStoragePaths,
      createdBy: createdBy,
      createdByName: createdByName,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String groupId;
  final String name;
  final String address;
  final int priceLevel;
  final String notes;
  final List<String> imageUrls;
  final List<String> imageStoragePaths;
  final String createdBy;
  final String createdByName;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Euro symbol representation (`€` to `€€€€`) for display (`RES-1`).
  String get priceSymbol =>
      '€' *
      priceLevel.clamp(
        AppConstants.minRestaurantPriceLevel,
        AppConstants.maxRestaurantPriceLevel,
      );

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'groupId': groupId,
    'name': name,
    'address': address,
    'priceLevel': priceLevel,
    'notes': notes,
    'imageUrls': imageUrls,
    'imageStoragePaths': imageStoragePaths,
    'createdBy': createdBy,
    'createdByName': createdByName,
    'createdAt': toUtcTimestamp(createdAt),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  Restaurant copyWith({
    String? id,
    String? groupId,
    String? name,
    String? address,
    int? priceLevel,
    String? notes,
    List<String>? imageUrls,
    List<String>? imageStoragePaths,
    String? createdBy,
    String? createdByName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Restaurant(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      name: name ?? this.name,
      address: address ?? this.address,
      priceLevel: priceLevel ?? this.priceLevel,
      notes: notes ?? this.notes,
      imageUrls: imageUrls ?? this.imageUrls,
      imageStoragePaths: imageStoragePaths ?? this.imageStoragePaths,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Restaurant &&
          id == other.id &&
          groupId == other.groupId &&
          name == other.name &&
          address == other.address &&
          priceLevel == other.priceLevel &&
          notes == other.notes &&
          listEquals(imageUrls, other.imageUrls) &&
          listEquals(imageStoragePaths, other.imageStoragePaths) &&
          createdBy == other.createdBy &&
          createdByName == other.createdByName &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    name,
    address,
    priceLevel,
    notes,
    Object.hashAll(imageUrls),
    Object.hashAll(imageStoragePaths),
    createdBy,
    createdByName,
    createdAt,
    updatedAt,
  );

  @override
  String toString() => 'Restaurant(id: $id, priceLevel: $priceLevel)';
}

/// Immutable voting round stored at
/// `groups/{groupId}/restaurantRounds/{roundId}` (`RES-2`, `RES-3`).
@immutable
class RestaurantRound {
  RestaurantRound({
    required this.id,
    required this.groupId,
    required this.title,
    required List<String> restaurantIds,
    required DateTime closesAt,
    this.isClosed = false,
    required this.createdBy,
    required this.createdByName,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : restaurantIds = List<String>.unmodifiable(restaurantIds),
       closesAt = closesAt.toUtc(),
       createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc();

  factory RestaurantRound.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackGroupId,
  }) {
    final id = (map['id'] as String?) ?? fallbackId;
    final groupId = (map['groupId'] as String?) ?? fallbackGroupId;
    final title = map['title'] as String?;
    final createdBy = map['createdBy'] as String?;
    final createdByName = map['createdByName'] as String? ?? '';
    final restaurantIds = _parseStringList(map['restaurantIds']);

    if (id == null ||
        id.isEmpty ||
        groupId == null ||
        groupId.isEmpty ||
        title == null ||
        title.trim().isEmpty ||
        createdBy == null ||
        createdBy.isEmpty ||
        restaurantIds.isEmpty) {
      throw const FormatException(
        'RestaurantRound is missing required fields.',
      );
    }

    final closesAt = parseUtcDateTime(map['closesAt'], fieldName: 'closesAt');
    final createdAt = parseUtcDateTime(
      map['createdAt'],
      fieldName: 'createdAt',
    );
    final updatedAt = tryParseUtcDateTime(map['updatedAt']) ?? createdAt;

    return RestaurantRound(
      id: id,
      groupId: groupId,
      title: title,
      restaurantIds: restaurantIds,
      closesAt: closesAt,
      isClosed: map['isClosed'] == true,
      createdBy: createdBy,
      createdByName: createdByName,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  final String id;
  final String groupId;
  final String title;
  final List<String> restaurantIds;
  final DateTime closesAt;
  final bool isClosed;
  final String createdBy;
  final String createdByName;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Returns whether votes may still be cast or changed at [nowUtc] (`RES-3`).
  bool isOpenAt(DateTime nowUtc) =>
      !isClosed && nowUtc.toUtc().isBefore(closesAt);

  /// Convenience getter evaluated against current UTC time.
  bool get isOpenNow => isOpenAt(DateTime.now().toUtc());

  DateTime get localClosesAt => closesAt.toLocal();

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'groupId': groupId,
    'title': title,
    'restaurantIds': restaurantIds,
    'closesAt': toUtcTimestamp(closesAt),
    'isClosed': isClosed,
    'createdBy': createdBy,
    'createdByName': createdByName,
    'createdAt': toUtcTimestamp(createdAt),
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  RestaurantRound copyWith({
    String? id,
    String? groupId,
    String? title,
    List<String>? restaurantIds,
    DateTime? closesAt,
    bool? isClosed,
    String? createdBy,
    String? createdByName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RestaurantRound(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      title: title ?? this.title,
      restaurantIds: restaurantIds ?? this.restaurantIds,
      closesAt: closesAt ?? this.closesAt,
      isClosed: isClosed ?? this.isClosed,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RestaurantRound &&
          id == other.id &&
          groupId == other.groupId &&
          title == other.title &&
          listEquals(restaurantIds, other.restaurantIds) &&
          closesAt == other.closesAt &&
          isClosed == other.isClosed &&
          createdBy == other.createdBy &&
          createdByName == other.createdByName &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    groupId,
    title,
    Object.hashAll(restaurantIds),
    closesAt,
    isClosed,
    createdBy,
    createdByName,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'RestaurantRound(id: $id, candidates: ${restaurantIds.length}, isClosed: $isClosed)';
}

/// Immutable single user vote stored at
/// `groups/{groupId}/restaurantRounds/{roundId}/restaurantVotes/{uid}` (`RES-3`).
@immutable
class RestaurantVote {
  RestaurantVote({
    required this.uid,
    required this.restaurantId,
    required DateTime updatedAt,
  }) : updatedAt = updatedAt.toUtc();

  factory RestaurantVote.fromMap(
    Map<String, dynamic> map, {
    String? fallbackUid,
  }) {
    final uid = (map['uid'] as String?) ?? fallbackUid;
    final restaurantId = map['restaurantId'] as String?;
    if (uid == null ||
        uid.isEmpty ||
        restaurantId == null ||
        restaurantId.isEmpty) {
      throw const FormatException(
        'RestaurantVote requires non-empty "uid" and "restaurantId".',
      );
    }
    return RestaurantVote(
      uid: uid,
      restaurantId: restaurantId,
      updatedAt: parseUtcDateTime(map['updatedAt'], fieldName: 'updatedAt'),
    );
  }

  final String uid;
  final String restaurantId;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'uid': uid,
    'restaurantId': restaurantId,
    'updatedAt': toUtcTimestamp(updatedAt),
  };

  RestaurantVote copyWith({
    String? uid,
    String? restaurantId,
    DateTime? updatedAt,
  }) {
    return RestaurantVote(
      uid: uid ?? this.uid,
      restaurantId: restaurantId ?? this.restaurantId,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RestaurantVote &&
          uid == other.uid &&
          restaurantId == other.restaurantId &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(uid, restaurantId, updatedAt);
}

/// Immutable vote tally for a single restaurant candidate inside a voting round.
@immutable
class RestaurantCandidateTally {
  RestaurantCandidateTally({
    required this.restaurant,
    required this.voteCount,
    required this.percentage,
    required List<String> voterUids,
    required this.isLeading,
    required this.isSelectedByCurrentUser,
  }) : voterUids = List<String>.unmodifiable(voterUids);

  final Restaurant restaurant;
  final int voteCount;

  /// Share of total votes in `[0.0, 1.0]`.
  final double percentage;
  final List<String> voterUids;

  /// True for the sole leader, or for ALL tied leaders when tied (`RES-2`).
  final bool isLeading;
  final bool isSelectedByCurrentUser;

  int get percentageRounded => (percentage * 100).round();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RestaurantCandidateTally &&
          restaurant == other.restaurant &&
          voteCount == other.voteCount &&
          percentage == other.percentage &&
          listEquals(voterUids, other.voterUids) &&
          isLeading == other.isLeading &&
          isSelectedByCurrentUser == other.isSelectedByCurrentUser;

  @override
  int get hashCode => Object.hash(
    restaurant,
    voteCount,
    percentage,
    Object.hashAll(voterUids),
    isLeading,
    isSelectedByCurrentUser,
  );
}

/// Computed live tally for a [RestaurantRound] (`RES-2`, `RES-3`).
@immutable
class RestaurantRoundResults {
  RestaurantRoundResults({
    required this.round,
    required List<RestaurantCandidateTally> candidates,
    required this.totalVotes,
    required Set<String> leadingRestaurantIds,
    this.currentUserRestaurantId,
  }) : candidates = List<RestaurantCandidateTally>.unmodifiable(candidates),
       leadingRestaurantIds = Set<String>.unmodifiable(leadingRestaurantIds);

  final RestaurantRound round;
  final List<RestaurantCandidateTally> candidates;
  final int totalVotes;
  final Set<String> leadingRestaurantIds;
  final String? currentUserRestaurantId;

  bool get hasVotes => totalVotes > 0;
  bool get hasTie => leadingRestaurantIds.length > 1;
}

/// Computes sorted candidate vote tallies for a [RestaurantRound].
///
/// Enforces one vote per UID (newest `updatedAt` wins if duplicates exist),
/// ignores votes targeting candidates outside the round, and marks **all**
/// tied leaders with `isLeading == true` when a tie occurs (`RES-2`).
RestaurantRoundResults computeRestaurantRoundResults({
  required List<Restaurant> restaurants,
  required RestaurantRound round,
  required List<RestaurantVote> votes,
  String? currentUid,
}) {
  final restaurantsById = <String, Restaurant>{
    for (final restaurant in restaurants) restaurant.id: restaurant,
  };

  final candidateOrder = <String, int>{};
  final resolvedCandidates = <Restaurant>[];
  for (final id in round.restaurantIds) {
    final restaurant = restaurantsById[id];
    if (restaurant != null && !candidateOrder.containsKey(id)) {
      candidateOrder[id] = resolvedCandidates.length;
      resolvedCandidates.add(restaurant);
    }
  }

  final latestVoteByUid = <String, RestaurantVote>{};
  for (final vote in votes) {
    if (!candidateOrder.containsKey(vote.restaurantId)) {
      continue;
    }
    final existing = latestVoteByUid[vote.uid];
    if (existing == null || !vote.updatedAt.isBefore(existing.updatedAt)) {
      latestVoteByUid[vote.uid] = vote;
    }
  }

  final votersByRestaurant = <String, List<String>>{
    for (final restaurant in resolvedCandidates) restaurant.id: <String>[],
  };
  for (final vote in latestVoteByUid.values) {
    votersByRestaurant[vote.restaurantId]?.add(vote.uid);
  }

  final totalVotes = latestVoteByUid.length;
  var maxVotes = 0;
  for (final voters in votersByRestaurant.values) {
    if (voters.length > maxVotes) {
      maxVotes = voters.length;
    }
  }

  final currentUserRestaurantId = currentUid == null
      ? null
      : latestVoteByUid[currentUid]?.restaurantId;

  final leadingIds = <String>{};
  final tallies = resolvedCandidates.map((restaurant) {
    final voters = votersByRestaurant[restaurant.id] ?? const <String>[];
    final count = voters.length;
    final isLeading = maxVotes > 0 && count == maxVotes;
    if (isLeading) {
      leadingIds.add(restaurant.id);
    }
    return RestaurantCandidateTally(
      restaurant: restaurant,
      voteCount: count,
      percentage: totalVotes == 0 ? 0.0 : count / totalVotes,
      voterUids: voters,
      isLeading: isLeading,
      isSelectedByCurrentUser: currentUserRestaurantId == restaurant.id,
    );
  }).toList();

  tallies.sort((a, b) {
    final byVotes = b.voteCount.compareTo(a.voteCount);
    if (byVotes != 0) {
      return byVotes;
    }
    final orderA = candidateOrder[a.restaurant.id] ?? 0;
    final orderB = candidateOrder[b.restaurant.id] ?? 0;
    return orderA.compareTo(orderB);
  });

  return RestaurantRoundResults(
    round: round,
    candidates: tallies,
    totalVotes: totalVotes,
    leadingRestaurantIds: leadingIds,
    currentUserRestaurantId: currentUserRestaurantId,
  );
}

List<String> _parseStringList(Object? raw) {
  if (raw is! List<Object?>) {
    return const <String>[];
  }
  return raw
      .whereType<String>()
      .map((entry) => entry.trim())
      .where((entry) => entry.isNotEmpty)
      .toList(growable: false);
}
