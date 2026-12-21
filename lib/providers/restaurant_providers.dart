import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/models/restaurant.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/repositories/restaurant_repository.dart';
import 'package:kafu/services/restaurant_service.dart';

/// Low-level Firestore service for restaurant proposals and voting (`RES-1..3`).
final restaurantServiceProvider = Provider<RestaurantService>(
  (ref) => RestaurantService(),
);

/// Shared repository for restaurant proposals, rounds, and votes (ADR-013).
final restaurantRepositoryProvider = Provider<RestaurantRepository>(
  (ref) => RestaurantRepository(
    restaurantService: ref.watch(restaurantServiceProvider),
    storageService: ref.watch(storageServiceProvider),
  ),
);

/// Streams all proposed restaurants in the active group, newest first.
final activeGroupRestaurantsProvider =
    StreamProvider.autoDispose<List<Restaurant>>((ref) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<List<Restaurant>>.value(const <Restaurant>[]);
      }
      return ref
          .watch(restaurantRepositoryProvider)
          .watchGroupRestaurants(groupId);
    });

/// Streams all restaurant voting rounds in the active group.
final activeRestaurantRoundsProvider =
    StreamProvider.autoDispose<List<RestaurantRound>>((ref) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<List<RestaurantRound>>.value(const <RestaurantRound>[]);
      }
      return ref
          .watch(restaurantRepositoryProvider)
          .watchRestaurantRounds(groupId);
    });

/// Currently open restaurant voting rounds (`!isClosed && now < closesAt`),
/// soonest closing first (used on Restaurants screen and Home `HOME-2`).
final activeOpenRestaurantRoundsProvider =
    Provider.autoDispose<AsyncValue<List<RestaurantRound>>>((ref) {
      return ref.watch(activeRestaurantRoundsProvider).whenData((rounds) {
        final nowUtc = DateTime.now().toUtc();
        final open = rounds.where((r) => r.isOpenAt(nowUtc)).toList()
          ..sort((a, b) => a.closesAt.compareTo(b.closesAt));
        return List<RestaurantRound>.unmodifiable(open);
      });
    });

/// Streams a single [RestaurantRound] by [roundId] in the active group.
final restaurantRoundStreamProvider = StreamProvider.autoDispose
    .family<RestaurantRound?, String>((ref, roundId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<RestaurantRound?>.value(null);
      }
      return ref
          .watch(restaurantRepositoryProvider)
          .watchRestaurantRound(groupId: groupId, roundId: roundId);
    });

/// Streams all [RestaurantVote] records for [roundId] in the active group.
final restaurantVotesStreamProvider = StreamProvider.autoDispose
    .family<List<RestaurantVote>, String>((ref, roundId) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<List<RestaurantVote>>.value(const <RestaurantVote>[]);
      }
      return ref
          .watch(restaurantRepositoryProvider)
          .watchRestaurantVotes(groupId: groupId, roundId: roundId);
    });

/// Computed live [RestaurantRoundResults] combining restaurants, round, votes,
/// and current user UID, highlighting ALL tied leaders (`RES-2`).
final restaurantRoundResultsProvider = Provider.autoDispose
    .family<AsyncValue<RestaurantRoundResults?>, String>((ref, roundId) {
      final roundAsync = ref.watch(restaurantRoundStreamProvider(roundId));
      final restaurantsAsync = ref.watch(activeGroupRestaurantsProvider);
      final votesAsync = ref.watch(restaurantVotesStreamProvider(roundId));
      final currentUid = ref.watch(
        appSessionProvider.select((session) => session.uid),
      );

      return roundAsync.when(
        loading: () => const AsyncLoading<RestaurantRoundResults?>(),
        error: AsyncError<RestaurantRoundResults?>.new,
        data: (round) {
          if (round == null) {
            return const AsyncData<RestaurantRoundResults?>(null);
          }
          return restaurantsAsync.when(
            loading: () => const AsyncLoading<RestaurantRoundResults?>(),
            error: AsyncError<RestaurantRoundResults?>.new,
            data: (restaurants) {
              return votesAsync.when(
                loading: () => const AsyncLoading<RestaurantRoundResults?>(),
                error: AsyncError<RestaurantRoundResults?>.new,
                data: (votes) => AsyncData<RestaurantRoundResults?>(
                  computeRestaurantRoundResults(
                    restaurants: restaurants,
                    round: round,
                    votes: votes,
                    currentUid: currentUid,
                  ),
                ),
              );
            },
          );
        },
      );
    });

/// Controller handling restaurant CRUD, voting rounds, and votes (`RES-1..3`).
class RestaurantActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData<void>(null);

  RestaurantRepository get _repository =>
      ref.read(restaurantRepositoryProvider);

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

  Future<Restaurant> createRestaurant({
    required String groupId,
    required String name,
    required String address,
    required int priceLevel,
    String notes = '',
    List<PickedRestaurantImage> images = const <PickedRestaurantImage>[],
    required String createdBy,
    required String createdByName,
  }) => _run(
    () => _repository.createRestaurant(
      groupId: groupId,
      name: name,
      address: address,
      priceLevel: priceLevel,
      notes: notes,
      images: images,
      createdBy: createdBy,
      createdByName: createdByName,
    ),
  );

  Future<void> updateRestaurant({
    required String groupId,
    required String restaurantId,
    required String uploaderUid,
    required String name,
    required String address,
    required int priceLevel,
    String notes = '',
    List<String>? existingImageUrls,
    List<String>? existingImageStoragePaths,
    List<PickedRestaurantImage> addedImages = const <PickedRestaurantImage>[],
    List<String> removedStoragePaths = const <String>[],
  }) => _run(
    () => _repository.updateRestaurant(
      groupId: groupId,
      restaurantId: restaurantId,
      uploaderUid: uploaderUid,
      name: name,
      address: address,
      priceLevel: priceLevel,
      notes: notes,
      existingImageUrls: existingImageUrls,
      existingImageStoragePaths: existingImageStoragePaths,
      addedImages: addedImages,
      removedStoragePaths: removedStoragePaths,
    ),
  );

  Future<void> deleteRestaurant({
    required String groupId,
    required String restaurantId,
    List<String> imageStoragePaths = const <String>[],
  }) => _run(
    () => _repository.deleteRestaurant(
      groupId: groupId,
      restaurantId: restaurantId,
      imageStoragePaths: imageStoragePaths,
    ),
  );

  Future<RestaurantRound> createRound({
    required String groupId,
    required String title,
    required List<String> restaurantIds,
    required DateTime closesAt,
    required String createdBy,
    required String createdByName,
  }) => _run(
    () => _repository.createRound(
      groupId: groupId,
      title: title,
      restaurantIds: restaurantIds,
      closesAt: closesAt,
      createdBy: createdBy,
      createdByName: createdByName,
    ),
  );

  Future<void> closeRound({required String groupId, required String roundId}) =>
      _run(() => _repository.closeRound(groupId: groupId, roundId: roundId));

  Future<void> castVote({
    required String groupId,
    required String roundId,
    required String uid,
    required String restaurantId,
    RestaurantRound? round,
  }) => _run(
    () => _repository.castVote(
      groupId: groupId,
      roundId: roundId,
      uid: uid,
      restaurantId: restaurantId,
      round: round,
    ),
  );
}

/// Shared provider for [RestaurantActionsController].
final restaurantActionsProvider =
    NotifierProvider<RestaurantActionsController, AsyncValue<void>>(
      RestaurantActionsController.new,
    );
