import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/features/chat/widgets/chat_avatar.dart';
import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Overview card tile for the group chat or a 1:1 private chat (`CHAT-1`).
class ChatListTileCard extends StatelessWidget {
  const ChatListTileCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    required this.photoUrl,
    required this.isGroup,
    required this.isBusy,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final DateTime? timestamp;
  final String? photoUrl;
  final bool isGroup;
  final bool isBusy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return KafuCard(
      onTap: isBusy ? null : onTap,
      semanticLabel: '$title, $subtitle',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppConstants.minTouchTargetSize,
        ),
        child: Row(
          children: <Widget>[
            ChatAvatar(
              label: title,
              photoUrl: photoUrl,
              radius: 24,
              isGroup: isGroup,
            ),
            const SizedBox(width: KafuSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          title,
                          style: textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (timestamp != null) ...<Widget>[
                        const SizedBox(width: KafuSpacing.sm),
                        Text(
                          formatChatTimestamp(timestamp!),
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: KafuSpacing.xs),
            Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}
