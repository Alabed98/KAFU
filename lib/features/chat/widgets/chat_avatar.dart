import 'package:kafu/features/chat/widgets/chat_formatters.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Circular avatar for group chat or 1:1 private chat peers.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    required this.label,
    this.photoUrl,
    this.radius = 22,
    this.isGroup = false,
  });

  final String label;
  final String? photoUrl;
  final double radius;
  final bool isGroup;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = photoUrl != null && photoUrl!.trim().isNotEmpty;

    return CircleAvatar(
      radius: radius,
      backgroundColor: isGroup
          ? colors.accent.withValues(alpha: 0.16)
          : colors.backgroundSecondary,
      backgroundImage: hasPhoto ? NetworkImage(photoUrl!.trim()) : null,
      child: hasPhoto
          ? null
          : isGroup
          ? Icon(Icons.groups_rounded, color: colors.accent, size: radius)
          : Text(
              initialsForName(label),
              style: textTheme.labelLarge?.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
