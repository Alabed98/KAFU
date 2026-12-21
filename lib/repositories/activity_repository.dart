import 'package:firebase_core/firebase_core.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/services/activity_service.dart';

/// Read-only shared repository for server-generated group activity feed
/// (`HOME-4`, ADR-013).
class ActivityRepository {
  const ActivityRepository(this._service);

  final ActivityService _service;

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
    return const UnknownFailure(debugCode: 'activity-unexpected');
  }

  Stream<PagedResult<ActivityItem>> watchLatestActivities(
    String groupId, {
    int limit = AppConstants.defaultActivityPageSize,
  }) {
    return _service.watchLatestActivities(groupId, limit: limit).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Future<PagedResult<ActivityItem>> fetchOlderActivities({
    required String groupId,
    required Object cursor,
    int limit = AppConstants.defaultActivityPageSize,
  }) async {
    try {
      return await _service.fetchOlderActivities(
        groupId: groupId,
        cursor: cursor,
        limit: limit,
      );
    } catch (error) {
      throw mapError(error);
    }
  }
}
