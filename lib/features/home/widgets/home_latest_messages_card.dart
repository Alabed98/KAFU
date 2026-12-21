import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_formatters.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Home overview card for the latest group chat message (`HOME-2`).
class HomeLatestMessagesCard extends StatelessWidget {
  const HomeLatestMessagesCard({
    super.key,
    required this.groupChatAsync,
    required this.onRetry,
  });

  final AsyncValue<ChatRoom?> groupChatAsync;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final groupChatRoute = AppRoutes.chatRoom(AppConstants.groupMainChatId);

    return groupChatAsync.when(
      loading: () => KafuCard(
        key: const Key('home-latest-messages-loading'),
        child: _CardFrame(
          icon: Icons.chat_bubble_outline_rounded,
          title: l10n.homeLatestMessagesTitle,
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
          key: const Key('home-latest-messages-error'),
          borderColor: colors.error.withValues(alpha: 0.4),
          child: _CardFrame(
            icon: Icons.chat_bubble_outline_rounded,
            title: l10n.homeLatestMessagesTitle,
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
                  key: const Key('home-latest-messages-retry-button'),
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
      data: (chatRoom) {
        final preview = chatRoom?.lastMessagePreview?.trim() ?? '';
        final lastAt = chatRoom?.lastMessageAt;

        if (preview.isEmpty) {
          return KafuCard(
            key: const Key('home-latest-messages-empty'),
            onTap: () => navigateToHomeTarget(context, groupChatRoute),
            semanticLabel:
                '${l10n.homeLatestMessagesEmptyTitle}. ${l10n.homeOpenGroupChatAction}',
            child: _CardFrame(
              icon: Icons.chat_bubble_outline_rounded,
              title: l10n.homeLatestMessagesTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.homeLatestMessagesEmptyTitle,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    l10n.homeLatestMessagesEmptyBody,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return KafuCard(
          key: const Key('home-latest-messages-card'),
          onTap: () => navigateToHomeTarget(context, groupChatRoute),
          semanticLabel:
              '${l10n.homeLatestMessagesTitle}: $preview. ${l10n.homeOpenGroupChatAction}',
          child: _CardFrame(
            icon: Icons.chat_bubble_rounded,
            title: l10n.homeLatestMessagesTitle,
            trailing: lastAt == null
                ? null
                : Text(
                    formatHomeLocalDateTime(lastAt),
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  preview,
                  style: textTheme.bodyLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: KafuSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      l10n.homeOpenGroupChatAction,
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.accent,
                      ),
                    ),
                    const SizedBox(width: KafuSpacing.xs),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.accent,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CardFrame extends StatelessWidget {
  const _CardFrame({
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
