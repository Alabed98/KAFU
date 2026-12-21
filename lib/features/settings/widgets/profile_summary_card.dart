import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/settings/models/settings_validators.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Compact profile header card displayed at the top of [SettingsScreen].
class SettingsProfileSummaryCard extends StatelessWidget {
  const SettingsProfileSummaryCard({super.key, required this.profile});

  final UserProfile? profile;

  String _initials(String? displayName) {
    final trimmed = displayName?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'K';
    }
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final photoUrl = profile?.photoUrl;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return KafuCard(
      key: const Key('settings-profile-summary-card'),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 28,
            backgroundColor: colors.backgroundSecondary,
            backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
            child: hasPhoto
                ? null
                : Text(
                    _initials(profile?.displayName),
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.accent,
                    ),
                  ),
          ),
          const SizedBox(width: KafuSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  profile?.displayName.isNotEmpty == true
                      ? profile!.displayName
                      : context.l10n.appName,
                  style: textTheme.titleMedium,
                ),
                if (profile?.username.isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    '@${profile!.username}',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
                if (profile?.birthday != null) ...<Widget>[
                  const SizedBox(height: KafuSpacing.xs),
                  Text(
                    SettingsValidators.formatBirthday(profile!.birthday!),
                    style: textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
