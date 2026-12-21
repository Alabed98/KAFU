import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_activity_feed_section.dart';
import 'package:kafu/features/home/widgets/home_header_card.dart';
import 'package:kafu/features/home/widgets/home_latest_messages_card.dart';
import 'package:kafu/features/home/widgets/home_next_event_card.dart';
import 'package:kafu/features/home/widgets/home_open_polls_card.dart';
import 'package:kafu/features/home/widgets/home_quick_actions_section.dart';
import 'package:kafu/features/home/widgets/home_upcoming_matches_card.dart';
import 'package:kafu/models/group.dart';
import 'package:kafu/providers/activity_providers.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/chat_providers.dart';
import 'package:kafu/providers/event_providers.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/providers/poll_providers.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:material_ui/material_ui.dart';

/// Home dashboard tab (`HOME-1`..`HOME-4`, ADR-004).
///
/// Renders header, working quick actions (Create Event, Write Message, Submit
/// Prediction), live overview cards (next event, latest group chat message,
/// open polls, upcoming football matches), and the real-time server-generated
/// activity feed with pagination.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.watch(appSessionProvider);
    final groupAsync = ref.watch(activeGroupProvider);

    return SafeArea(
      top: false,
      child: AsyncStateView.fromAsyncValue<Group?>(
        value: groupAsync,
        isEmpty: (group) => group == null,
        emptyIcon: Icons.groups_outlined,
        emptyTitle: l10n.groupGateTitle,
        emptySubtitle: l10n.groupGateSubtitle,
        onRetry: () => ref.invalidate(activeGroupProvider),
        dataBuilder: (context, group) {
          final activeGroup = group!;
          final nextEventAsync = ref.watch(activeNextEventProvider);
          final groupChatAsync = ref.watch(activeGroupMainChatProvider);
          final openPollsAsync = ref.watch(activeOpenPollsProvider);
          final upcomingMatchesAsync = ref.watch(
            effectiveUpcomingFootballMatchesProvider,
          );
          final isFootballDemoMode = ref.watch(isFootballDemoModeProvider);
          final activitiesAsync = ref.watch(activeLatestActivitiesProvider);
          final paginationState = ref.watch(activityFeedPaginationProvider);

          return ListView(
            key: const Key('home-dashboard-list'),
            padding: KafuSpacing.pagePadding,
            children: <Widget>[
              HomeHeaderCard(group: activeGroup, profile: session.profile),
              const SizedBox(height: KafuSpacing.lg),
              const HomeQuickActionsSection(),
              const SizedBox(height: KafuSpacing.lg),
              HomeNextEventCard(
                nextEventAsync: nextEventAsync,
                onRetry: () => ref.invalidate(activeGroupEventsProvider),
              ),
              const SizedBox(height: KafuSpacing.md),
              HomeLatestMessagesCard(
                groupChatAsync: groupChatAsync,
                onRetry: () => ref.invalidate(activeGroupMainChatProvider),
              ),
              const SizedBox(height: KafuSpacing.md),
              HomeOpenPollsCard(
                openPollsAsync: openPollsAsync,
                onRetry: () => ref.invalidate(activeOpenPollsProvider),
              ),
              const SizedBox(height: KafuSpacing.md),
              HomeUpcomingMatchesCard(
                upcomingMatchesAsync: upcomingMatchesAsync,
                isDemoMode: isFootballDemoMode,
                onRetry: () => ref.invalidate(footballMatchesStreamProvider),
              ),
              const SizedBox(height: KafuSpacing.lg),
              HomeActivityFeedSection(
                latestActivitiesAsync: activitiesAsync,
                paginationState: paginationState,
                onRetry: () => ref.invalidate(activeLatestActivitiesProvider),
                onLoadMore: (initialCursor) {
                  ref
                      .read(activityFeedPaginationProvider.notifier)
                      .loadMore(
                        groupId: activeGroup.id,
                        initialCursor: initialCursor,
                      );
                },
              ),
              const SizedBox(height: KafuSpacing.md),
            ],
          );
        },
      ),
    );
  }
}
