import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_activity_row.dart';
import 'package:kafu/models/activity_item.dart';
import 'package:kafu/models/paged_result.dart';
import 'package:kafu/providers/activity_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Real-time group activity feed with cursor pagination (`HOME-4`).
///
/// Only renders server-generated [ActivityItem] records from Firestore.
class HomeActivityFeedSection extends StatelessWidget {
  const HomeActivityFeedSection({
    super.key,
    required this.latestActivitiesAsync,
    required this.paginationState,
    required this.onRetry,
    required this.onLoadMore,
  });

  final AsyncValue<PagedResult<ActivityItem>> latestActivitiesAsync;
  final ActivityFeedPaginationState paginationState;
  final VoidCallback onRetry;
  final ValueChanged<Object?> onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.homeActivityFeedTitle, style: textTheme.titleLarge),
        const SizedBox(height: KafuSpacing.sm),
        latestActivitiesAsync.when(
          loading: () => KafuCard(
            key: const Key('home-activity-loading'),
            child: Row(
              children: <Widget>[
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: KafuSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.commonLoading,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          error: (error, _) {
            final message = error is AppFailure
                ? error.localizedMessage(l10n)
                : l10n.commonErrorGeneric;
            return KafuCard(
              key: const Key('home-activity-error'),
              borderColor: colors.error.withValues(alpha: 0.4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.error_outline_rounded,
                        color: colors.error,
                        size: 20,
                      ),
                      const SizedBox(width: KafuSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.commonErrorTitle,
                          style: textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    message,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: KafuSpacing.sm),
                  KafuButton(
                    key: const Key('home-activity-retry-button'),
                    label: l10n.commonRetry,
                    variant: KafuButtonVariant.secondary,
                    icon: Icons.refresh_rounded,
                    onPressed: onRetry,
                  ),
                ],
              ),
            );
          },
          data: (latestPage) {
            final mergedItems = paginationState.mergeItems(latestPage.items);
            if (mergedItems.isEmpty) {
              return KafuCard(
                key: const Key('home-activity-empty'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.bolt_outlined,
                          size: 22,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: KafuSpacing.sm),
                        Expanded(
                          child: Text(
                            l10n.homeActivityFeedEmptyTitle,
                            style: textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: KafuSpacing.xs),
                    Text(
                      l10n.homeActivityFeedEmptyBody,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }

            final hasFetchedOlder =
                paginationState.olderItems.isNotEmpty ||
                !paginationState.hasMore;
            final canLoadMore = hasFetchedOlder
                ? paginationState.hasMore
                : latestPage.hasMore && latestPage.nextCursor != null;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                KafuCard(
                  key: const Key('home-activity-list-card'),
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      for (var i = 0; i < mergedItems.length; i++) ...<Widget>[
                        HomeActivityRow(item: mergedItems[i]),
                        if (i < mergedItems.length - 1) const Divider(),
                      ],
                    ],
                  ),
                ),
                if (paginationState.loadError != null) ...<Widget>[
                  const SizedBox(height: KafuSpacing.sm),
                  KafuCard(
                    key: const Key('home-activity-pagination-error'),
                    borderColor: colors.error.withValues(alpha: 0.4),
                    child: Text(
                      paginationState.loadError!.localizedMessage(l10n),
                      style: textTheme.bodySmall?.copyWith(color: colors.error),
                    ),
                  ),
                ],
                if (canLoadMore) ...<Widget>[
                  const SizedBox(height: KafuSpacing.sm),
                  KafuButton(
                    key: const Key('home-activity-load-more-button'),
                    label: l10n.homeActivityLoadMore,
                    variant: KafuButtonVariant.secondary,
                    icon: Icons.expand_more_rounded,
                    isLoading: paginationState.isLoadingMore,
                    expand: true,
                    onPressed: paginationState.isLoadingMore
                        ? null
                        : () => onLoadMore(latestPage.nextCursor),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}
