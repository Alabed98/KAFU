import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/football/widgets/football_ui_helpers.dart';
import 'package:kafu/models/football_match.dart';
import 'package:kafu/models/football_prediction.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/football_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Displays peer group predictions ONLY after kickoff has started (`FB-5`),
/// showing a clear hidden/locked notice before kickoff.
class FootballGroupPredictionsSection extends ConsumerWidget {
  const FootballGroupPredictionsSection({
    super.key,
    required this.match,
    required this.isDemoMode,
    required this.nowUtc,
  });

  final FootballMatch match;
  final bool isDemoMode;
  final DateTime nowUtc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final currentUid = ref.watch(
      appSessionProvider.select((session) => session.uid),
    );
    final hasKickedOff = match.hasKickedOffAt(nowUtc);

    return KafuCard(
      key: const Key('football-group-predictions-section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.footballGroupPredictionsTitle,
                  style: textTheme.titleMedium,
                ),
              ),
              if (isDemoMode || match.isDemo) const FootballDemoBadge(),
            ],
          ),
          const SizedBox(height: KafuSpacing.sm),
          if (!hasKickedOff)
            _HiddenBeforeKickoffNotice(colors: colors, textTheme: textTheme)
          else if (isDemoMode || match.isDemo)
            _buildDemoPredictions(context, ref, currentUid)
          else
            _buildRealPredictions(context, ref, currentUid),
        ],
      ),
    );
  }

  Widget _buildDemoPredictions(
    BuildContext context,
    WidgetRef ref,
    String? currentUid,
  ) {
    final l10n = context.l10n;
    final demoState = ref.watch(footballDemoStateProvider);
    final visible = demoState.visiblePredictionsForMatch(
      match,
      viewerUid: currentUid,
      nowUtc: nowUtc,
    );

    if (visible.isEmpty) {
      return _EmptyPredictionsText(text: l10n.footballGroupPredictionsEmpty);
    }

    return _PredictionList(
      predictions: visible,
      currentUid: currentUid,
      resolveMember: (uid) =>
          (displayName: demoState.participantNames[uid] ?? uid, photoUrl: null),
    );
  }

  Widget _buildRealPredictions(
    BuildContext context,
    WidgetRef ref,
    String? currentUid,
  ) {
    final l10n = context.l10n;
    final predictionsAsync = ref.watch(
      matchPredictionsAfterKickoffProvider(match),
    );
    final members =
        ref.watch(activeGroupMembersProvider).asData?.value ??
        const <GroupMember>[];
    final membersByUid = <String, GroupMember>{
      for (final member in members) member.uid: member,
    };

    return AsyncStateView.fromAsyncValue<List<FootballPrediction>>(
      value: predictionsAsync,
      isEmpty: (items) => items.isEmpty,
      emptyIcon: Icons.sports_soccer_outlined,
      emptyTitle: l10n.footballGroupPredictionsTitle,
      emptySubtitle: l10n.footballGroupPredictionsEmpty,
      onRetry: () =>
          ref.invalidate(matchPredictionsAfterKickoffProvider(match)),
      dataBuilder: (context, items) => _PredictionList(
        predictions: items,
        currentUid: currentUid,
        resolveMember: (uid) {
          final member = membersByUid[uid];
          return (
            displayName: member?.displayName ?? uid,
            photoUrl: member?.photoUrl,
          );
        },
      ),
    );
  }
}

class _HiddenBeforeKickoffNotice extends StatelessWidget {
  const _HiddenBeforeKickoffNotice({
    required this.colors,
    required this.textTheme,
  });

  final KafuColorTokens colors;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      key: const Key('football-foreign-predictions-hidden'),
      decoration: BoxDecoration(
        color: colors.backgroundSecondary,
        borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
      ),
      child: Padding(
        padding: const EdgeInsets.all(KafuSpacing.md),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.visibility_off_outlined,
              size: 22,
              color: colors.textSecondary,
            ),
            const SizedBox(width: KafuSpacing.sm),
            Expanded(
              child: Text(
                l10n.footballForeignPredictionsHidden,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyPredictionsText extends StatelessWidget {
  const _EmptyPredictionsText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: KafuSpacing.sm),
      child: Text(
        text,
        style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
      ),
    );
  }
}

class _PredictionList extends StatelessWidget {
  const _PredictionList({
    required this.predictions,
    required this.currentUid,
    required this.resolveMember,
  });

  final List<FootballPrediction> predictions;
  final String? currentUid;
  final ({String displayName, String? photoUrl}) Function(String uid)
  resolveMember;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    final sorted = List<FootballPrediction>.of(predictions)
      ..sort((a, b) {
        final byPoints = (b.points ?? -1).compareTo(a.points ?? -1);
        if (byPoints != 0) {
          return byPoints;
        }
        return a.uid.compareTo(b.uid);
      });

    return Column(
      children: <Widget>[
        for (var i = 0; i < sorted.length; i++) ...<Widget>[
          if (i > 0)
            Divider(
              height: KafuSpacing.md,
              color: colors.textSecondary.withValues(alpha: 0.14),
            ),
          _buildRow(context, sorted[i], colors, textTheme),
        ],
      ],
    );
  }

  Widget _buildRow(
    BuildContext context,
    FootballPrediction prediction,
    KafuColorTokens colors,
    TextTheme textTheme,
  ) {
    final member = resolveMember(prediction.uid);
    final isSelf = currentUid != null && prediction.uid == currentUid;
    final displayName = isSelf
        ? context.l10n.groupMemberSelfLabel(member.displayName)
        : member.displayName;

    return Padding(
      key: Key('football-group-prediction-${prediction.uid}'),
      padding: const EdgeInsets.symmetric(vertical: KafuSpacing.xs),
      child: Row(
        children: <Widget>[
          FootballMemberAvatar(
            displayName: member.displayName,
            photoUrl: member.photoUrl,
            radius: 16,
            highlight: isSelf,
          ),
          const SizedBox(width: KafuSpacing.sm),
          Expanded(
            child: Text(
              displayName,
              style: textTheme.bodyMedium?.copyWith(
                color: isSelf ? colors.accent : colors.textPrimary,
                fontWeight: isSelf ? FontWeight.w700 : FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: KafuSpacing.sm),
          Text(
            '${prediction.predictedHomeGoals} : ${prediction.predictedAwayGoals}',
            style: textTheme.titleSmall?.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (prediction.isScored) ...<Widget>[
            const SizedBox(width: KafuSpacing.sm),
            FootballPillBadge(
              label: localizedPredictionPointsBadge(prediction, context.l10n),
              color: predictionPointsColor(prediction, colors),
            ),
          ],
        ],
      ),
    );
  }
}
