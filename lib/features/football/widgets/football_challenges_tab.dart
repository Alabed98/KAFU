import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_leaderboard.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Challenges tab displaying Bester Spieltag, Zuerst 100 Punkte, and Meiste
/// exakte Ergebnisse (`FB-7`), strictly separated in Demo Mode (`FB-3`).
class FootballChallengesTab extends ConsumerWidget {
  const FootballChallengesTab({super.key, this.headerBanner});

  final Widget? headerBanner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final isDemo = ref.watch(isFootballDemoModeProvider);

    final AsyncValue<List<FootballChallenge>> challengesAsync = isDemo
        ? AsyncData<List<FootballChallenge>>(
            ref.watch(footballDemoStateProvider).challenges,
          )
        : ref.watch(activeFootballChallengesProvider);

    return AsyncStateView.fromAsyncValue<List<FootballChallenge>>(
      value: challengesAsync,
      isEmpty: (challenges) => challenges.isEmpty,
      emptyIcon: Icons.emoji_events_outlined,
      emptyTitle: l10n.footballChallengesEmptyTitle,
      emptySubtitle: l10n.footballChallengesEmptyBody,
      onRetry: () => ref.invalidate(activeFootballChallengesProvider),
      dataBuilder: (context, challenges) {
        final byType = <FootballChallengeType, FootballChallenge>{
          for (final challenge in challenges) challenge.type: challenge,
        };
        const orderedTypes = <FootballChallengeType>[
          FootballChallengeType.bestMatchday,
          FootballChallengeType.firstTo100,
          FootballChallengeType.mostExact,
        ];
        final ordered = <FootballChallenge>[
          for (final type in orderedTypes)
            if (byType.containsKey(type)) byType[type]!,
        ];

        return ListView(
          key: const Key('football-challenges-list'),
          padding: const EdgeInsets.fromLTRB(
            KafuSpacing.md,
            KafuSpacing.sm,
            KafuSpacing.md,
            KafuSpacing.lg,
          ),
          children: <Widget>[
            if (headerBanner != null) ...<Widget>[
              headerBanner!,
              const SizedBox(height: KafuSpacing.sm),
            ],
            for (var i = 0; i < ordered.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: KafuSpacing.sm),
              _ChallengeCard(challenge: ordered[i], isDemoMode: isDemo),
            ],
          ],
        );
      },
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({required this.challenge, required this.isDemoMode});

  final FootballChallenge challenge;
  final bool isDemoMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    final (
      IconData icon,
      String title,
      String subtitle,
    ) = switch (challenge.type) {
      FootballChallengeType.bestMatchday => (
        Icons.bolt_rounded,
        l10n.footballChallengeBestMatchdayTitle,
        l10n.footballChallengeBestMatchdaySubtitle,
      ),
      FootballChallengeType.firstTo100 => (
        Icons.flag_rounded,
        l10n.footballChallengeFirstTo100Title,
        l10n.footballChallengeFirstTo100Subtitle,
      ),
      FootballChallengeType.mostExact => (
        Icons.gps_fixed_rounded,
        l10n.footballChallengeMostExactTitle,
        l10n.footballChallengeMostExactSubtitle,
      ),
    };

    final metricLabel = switch (challenge.type) {
      FootballChallengeType.bestMatchday => l10n.footballPointsBadge(
        challenge.value,
      ),
      FootballChallengeType.firstTo100 => l10n.footballChallengeProgressTo100(
        challenge.value,
      ),
      FootballChallengeType.mostExact => l10n.footballChallengeExactCount(
        challenge.value,
      ),
    };

    final metaNote = _buildMetaNote(context);
    final isFirstTo100 = challenge.type == FootballChallengeType.firstTo100;
    final isAchieved =
        isFirstTo100 &&
        (challenge.achievedAt != null || challenge.meta['reached'] == true);
    final progress = (challenge.value / AppConstants.footballFirstTo100Target)
        .clamp(0.0, 1.0);

    return KafuCard(
      key: Key('football-challenge-card-${challenge.type.value}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(KafuSpacing.sm),
                  child: Icon(icon, size: 22, color: colors.accent),
                ),
              ),
              const SizedBox(width: KafuSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: textTheme.titleMedium),
                    const SizedBox(height: KafuSpacing.xs),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isDemoMode) ...<Widget>[
                const SizedBox(width: KafuSpacing.xs),
                const FootballDemoBadge(),
              ],
            ],
          ),
          const SizedBox(height: KafuSpacing.md),
          if (!challenge.hasLeader)
            Text(
              l10n.footballChallengeNoLeader,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            )
          else
            Row(
              children: <Widget>[
                FootballMemberAvatar(
                  displayName: challenge.leaderDisplayName ?? '',
                  photoUrl: challenge.leaderPhotoUrl,
                  radius: 18,
                  highlight: true,
                ),
                const SizedBox(width: KafuSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        challenge.leaderDisplayName ?? '',
                        style: textTheme.titleSmall?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (metaNote != null) ...<Widget>[
                        const SizedBox(height: KafuSpacing.xs),
                        Text(
                          metaNote,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: KafuSpacing.sm),
                FootballPillBadge(
                  label: isAchieved
                      ? l10n.footballChallengeAchievedBadge
                      : metricLabel,
                  color: isAchieved ? colors.success : colors.accent,
                ),
              ],
            ),
          if (isFirstTo100) ...<Widget>[
            const SizedBox(height: KafuSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(KafuSpacing.radiusFull),
              child: LinearProgressIndicator(
                key: const Key('football-challenge-first-to-100-progress'),
                value: progress,
                minHeight: 8,
                backgroundColor: colors.backgroundSecondary,
                valueColor: AlwaysStoppedAnimation<Color>(
                  progress >= 1.0 ? colors.success : colors.accent,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _buildMetaNote(BuildContext context) {
    if (challenge.type != FootballChallengeType.bestMatchday) {
      return null;
    }
    final l10n = context.l10n;
    final compId = challenge.meta['competitionId'] as String?;
    final rawMatchday = challenge.meta['matchday'];
    final matchday = rawMatchday is num ? rawMatchday.toInt() : null;
    if (compId == null && matchday == null) {
      return null;
    }
    final compLabel = compId == null
        ? ''
        : localizedCompetitionName(compId, compId, l10n);
    if (compLabel.isNotEmpty && matchday != null) {
      return '$compLabel · ${l10n.footballMatchdayLabel(matchday)}';
    }
    if (matchday != null) {
      return l10n.footballMatchdayLabel(matchday);
    }
    return compLabel;
  }
}
