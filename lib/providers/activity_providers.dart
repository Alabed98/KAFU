import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/repositories/activity_repository.dart';
import 'package:kafu/services/activity_service.dart';

/// Low-level read-only activity service provider.
final activityServiceProvider = Provider<ActivityService>(
  (ref) => ActivityService(),
);

/// Shared read-only activity repository provider (`HOME-4`, ADR-013).
final activityRepositoryProvider = Provider<ActivityRepository>(
  (ref) => ActivityRepository(ref.watch(activityServiceProvider)),
);

/// Streams the latest page of server-generated activities for the active group.
final activeLatestActivitiesProvider =
    StreamProvider.autoDispose<PagedResult<ActivityItem>>((ref) {
      final groupId = ref.watch(
        appSessionProvider.select((session) => session.activeGroupId),
      );
      if (groupId == null || groupId.isEmpty) {
        return Stream<PagedResult<ActivityItem>>.value(
          const PagedResult<ActivityItem>(
            items: <ActivityItem>[],
            hasMore: false,
          ),
        );
      }
      return ref
          .watch(activityRepositoryProvider)
          .watchLatestActivities(groupId);
    });

/// Client-side pagination state for older activity feed entries (`HOME-4`).
@immutable
class ActivityFeedPaginationState {
  ActivityFeedPaginationState({
    List<ActivityItem> olderItems = const <ActivityItem>[],
    this.nextCursor,
    this.hasMore = true,
    this.isLoadingMore = false,
    this.loadError,
  }) : olderItems = List<ActivityItem>.unmodifiable(olderItems);

  final List<ActivityItem> olderItems;
  final Object? nextCursor;
  final bool hasMore;
  final bool isLoadingMore;
  final AppFailure? loadError;

  /// Merges real-time [latestItems] with paginated [olderItems], deduplicating
  /// by ID and ordering newest first.
  List<ActivityItem> mergeItems(List<ActivityItem> latestItems) {
    final byId = <String, ActivityItem>{};
    for (final item in olderItems) {
      byId[item.id] = item;
    }
    for (final item in latestItems) {
      byId[item.id] = item;
    }
    final merged = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<ActivityItem>.unmodifiable(merged);
  }

  ActivityFeedPaginationState copyWith({
    List<ActivityItem>? olderItems,
    Object? nextCursor,
    bool clearNextCursor = false,
    bool? hasMore,
    bool? isLoadingMore,
    AppFailure? loadError,
    bool clearLoadError = false,
  }) {
    return ActivityFeedPaginationState(
      olderItems: olderItems ?? this.olderItems,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadError: clearLoadError ? null : (loadError ?? this.loadError),
    );
  }
}

/// Controller for fetching older activity feed pages in the active group.
class ActivityFeedPaginationController
    extends Notifier<ActivityFeedPaginationState> {
  @override
  ActivityFeedPaginationState build() {
    ref.watch(appSessionProvider.select((session) => session.activeGroupId));
    return ActivityFeedPaginationState();
  }

  Future<void> loadMore({
    required String groupId,
    Object? initialCursor,
    int limit = AppConstants.defaultActivityPageSize,
  }) async {
    if (state.isLoadingMore || !state.hasMore) {
      return;
    }
    final cursor = state.nextCursor ?? initialCursor;
    if (cursor == null) {
      state = state.copyWith(hasMore: false);
      return;
    }

    state = state.copyWith(isLoadingMore: true, clearLoadError: true);
    try {
      final page = await ref
          .read(activityRepositoryProvider)
          .fetchOlderActivities(groupId: groupId, cursor: cursor, limit: limit);
      if (!ref.mounted) {
        return;
      }
      final existingIds = state.olderItems.map((i) => i.id).toSet();
      state = state.copyWith(
        olderItems: <ActivityItem>[
          ...state.olderItems,
          ...page.items.where((i) => !existingIds.contains(i.id)),
        ],
        nextCursor: page.nextCursor,
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (error) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoadingMore: false,
        loadError: ActivityRepository.mapError(error),
      );
    }
  }
}

/// Shared provider for paginated activity feed loading.
final activityFeedPaginationProvider =
    NotifierProvider.autoDispose<
      ActivityFeedPaginationController,
      ActivityFeedPaginationState
    >(ActivityFeedPaginationController.new);
