import 'package:flutter/foundation.dart';

/// Immutable cursor-based page of items returned by paginated repositories.
@immutable
class PagedResult<T> {
  const PagedResult({
    required this.items,
    required this.hasMore,
    this.nextCursor,
  });

  final List<T> items;
  final Object? nextCursor;
  final bool hasMore;

  bool get isEmpty => items.isEmpty;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PagedResult<T> &&
            listEquals(items, other.items) &&
            nextCursor == other.nextCursor &&
            hasMore == other.hasMore;
  }

  @override
  int get hashCode => Object.hash(Object.hashAll(items), nextCursor, hasMore);

  @override
  String toString() => 'PagedResult(count: ${items.length}, hasMore: $hasMore)';
}
