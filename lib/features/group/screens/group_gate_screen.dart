import 'package:go_router/go_router.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:kafu/widgets/kafu_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Onboarding gate for authenticated users without an active group (GRP-1/2).
class GroupGateScreen extends StatelessWidget {
  const GroupGateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const KafuLogo(size: KafuLogoSize.compact),
        actions: <Widget>[
          IconButton(
            key: const Key('group-gate-settings-button'),
            tooltip: l10n.navOpenSettings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: KafuSpacing.pagePadding,
          children: <Widget>[
            const SizedBox(height: KafuSpacing.md),
            const Center(
              child: KafuLogo(size: KafuLogoSize.large, showTagline: true),
            ),
            const SizedBox(height: KafuSpacing.xl),
            KafuCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l10n.groupGateTitle, style: textTheme.headlineMedium),
                  const SizedBox(height: KafuSpacing.sm),
                  Text(
                    l10n.groupGateSubtitle,
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: KafuSpacing.lg),
                  KafuButton(
                    key: const Key('group-gate-create-button'),
                    label: l10n.groupCreateAction,
                    icon: Icons.add_circle_outline_rounded,
                    expand: true,
                    onPressed: () => context.push(AppRoutes.groupCreate),
                  ),
                  const SizedBox(height: KafuSpacing.md),
                  KafuButton(
                    key: const Key('group-gate-join-button'),
                    label: l10n.groupJoinAction,
                    variant: KafuButtonVariant.secondary,
                    icon: Icons.vpn_key_outlined,
                    expand: true,
                    onPressed: () => context.push(AppRoutes.groupJoin),
                  ),
                ],
              ),
            ),
            const SizedBox(height: KafuSpacing.lg),
            KafuButton(
              key: const Key('group-gate-settings-text-button'),
              label: l10n.settingsTitle,
              variant: KafuButtonVariant.ghost,
              icon: Icons.manage_accounts_outlined,
              expand: true,
              onPressed: () => context.push(AppRoutes.settings),
            ),
          ],
        ),
      ),
    );
  }
}
