import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_formatters.dart';
import 'package:kafu/models/group_poll.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Home overview card for currently open group chat polls (`HOME-2`).
class HomeOpenPollsCard extends StatelessWidget {
  const HomeOpenPollsCard({
    super.key,
    required this.openPollsAsync,
    required this.onRetry,
  });

  final AsyncValue<List<GroupPoll>> openPollsAsync;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return openPollsAsync.when(
      loading: () => KafuCard(
        key: const Key('home-open-polls-loading'),
        child: _PollsCardFrame(
          icon: Icons.poll_outlined,
          title: l10n.homeOpenPollsTitle,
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
      ),
      error: (error, _) {
        final message = error is AppFailure
            ? error.localizedMessage(l10n)
            : l10n.commonErrorGeneric;
        return KafuCard(
          key: const Key('home-open-polls-error'),
          borderColor: colors.error.withValues(alpha: 0.4),
          child: _PollsCardFrame(
            icon: Icons.poll_outlined,
            title: l10n.homeOpenPollsTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  message,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: KafuSpacing.sm),
                KafuButton(
                  key: const Key('home-open-polls-retry-button'),
                  label: l10n.commonRetry,
                  variant: KafuButtonVariant.secondary,
                  icon: Icons.refresh_rounded,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        );
      },
      data: (polls) {
        if (polls.isEmpty) {
          return KafuCard(
            key: const Key('home-open-polls-empty'),
            child: _PollsCardFrame(
              icon: Icons.poll_outlined,
              title: l10n.homeOpenPollsTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.homeOpenPollsEmptyTitle,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    l10n.homeOpenPollsEmptyBody,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final latestPoll = polls.first;
        return KafuCard(
          key: const Key('home-open-polls-card'),
          onTap: () => navigateToHomeTarget(
            context,
            AppRoutes.chatRoom(latestPoll.chatId),
          ),
          semanticLabel:
              '${l10n.homeOpenPollsTitle}: ${polls.length}. ${latestPoll.question}',
          child: _PollsCardFrame(
            icon: Icons.poll_rounded,
            title: l10n.homeOpenPollsTitle,
            trailing: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: KafuSpacing.sm,
                vertical: KafuSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: colors.success.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(KafuSpacing.radiusSm),
              ),
              child: Text(
                '${polls.length} · ${l10n.pollOpenBadge}',
                style: textTheme.labelSmall?.copyWith(
                  color: colors.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    latestPoll.question,
                    style: textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: KafuSpacing.sm),
                Icon(Icons.chevron_right_rounded, color: colors.accent),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PollsCardFrame extends StatelessWidget {
  const _PollsCardFrame({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(icon, size: 20, color: colors.accent),
            const SizedBox(width: KafuSpacing.sm),
            Expanded(
              child: Text(
                title,
                style: textTheme.labelLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: KafuSpacing.sm),
              trailing!,
            ],
          ],
        ),
        const SizedBox(height: KafuSpacing.sm),
        child,
      ],
    );
  }
}
