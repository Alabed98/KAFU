import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Interactive option row inside [ChatPollCard] displaying live vote tallies (`CHAT-5`).
class ChatPollOptionTile extends StatelessWidget {
  const ChatPollOptionTile({
    super.key,
    required this.pollId,
    required this.tally,
    required this.isClosed,
    required this.isMutating,
    required this.onTap,
  });

  final String pollId;
  final PollOptionTally tally;
  final bool isClosed;
  final bool isMutating;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final selected = tally.isSelectedByCurrentUser;

    return Material(
      color: colors.backgroundSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KafuSpacing.radiusMd),
        side: BorderSide(
          color: selected
              ? colors.accent
              : colors.textSecondary.withValues(alpha: 0.2),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('poll-option-$pollId-${tally.option.id}'),
        onTap: (isClosed || isMutating) ? null : onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppConstants.minTouchTargetSize,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KafuSpacing.sm + 4,
              vertical: KafuSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: selected ? colors.accent : colors.textSecondary,
                    ),
                    const SizedBox(width: KafuSpacing.sm),
                    Expanded(
                      child: Text(
                        tally.option.label,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    const SizedBox(width: KafuSpacing.sm),
                    Text(
                      '${tally.voteCount} (${tally.percentageRounded}%)',
                      style: textTheme.labelSmall?.copyWith(
                        color: selected ? colors.accent : colors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KafuSpacing.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(KafuSpacing.radiusFull),
                  child: LinearProgressIndicator(
                    value: tally.percentage.clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: colors.surfaceCard,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      selected
                          ? colors.accent
                          : colors.textSecondary.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                if (selected) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    l10n.pollYourVoteBadge,
                    style: textTheme.labelSmall?.copyWith(color: colors.accent),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
