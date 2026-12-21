import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:material_ui/material_ui.dart';

/// Avatar preview and picker button used on [EditProfileScreen].
class ProfileAvatarSection extends StatelessWidget {
  const ProfileAvatarSection({
    super.key,
    required this.selectedAvatar,
    required this.existingPhotoUrl,
    required this.isLoading,
    required this.onPickAvatar,
  });

  final AvatarUploadData? selectedAvatar;
  final String? existingPhotoUrl;
  final bool isLoading;
  final VoidCallback onPickAvatar;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final hasRemotePhoto =
        existingPhotoUrl != null && existingPhotoUrl!.isNotEmpty;

    final ImageProvider<Object>? imageProvider = selectedAvatar != null
        ? MemoryImage(selectedAvatar!.bytes)
        : (hasRemotePhoto ? NetworkImage(existingPhotoUrl!) : null);

    return Center(
      child: Column(
        children: <Widget>[
          CircleAvatar(
            radius: 44,
            backgroundColor: colors.surfaceCard,
            backgroundImage: imageProvider,
            child: imageProvider == null
                ? Icon(
                    Icons.person_outline_rounded,
                    size: 40,
                    color: colors.accent,
                  )
                : null,
          ),
          const SizedBox(height: KafuSpacing.sm),
          KafuButton(
            key: const Key('edit-profile-avatar-button'),
            label: l10n.profilePickAvatar,
            variant: KafuButtonVariant.secondary,
            icon: Icons.photo_library_outlined,
            onPressed: isLoading ? null : onPickAvatar,
          ),
        ],
      ),
    );
  }
}
