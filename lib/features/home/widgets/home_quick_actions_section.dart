import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/home/widgets/home_formatters.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:material_ui/material_ui.dart';

/// Working Phase 1–3 quick actions (`HOME-3`, ADR-004).
///
/// Only implemented actions are rendered: Create Event, Write Message, and
/// Submit Football Prediction. Restaurant voting is excluded from scope.
class HomeQuickActionsSection extends StatelessWidget {
  const HomeQuickActionsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.homeQuickActionsTitle, style: textTheme.titleLarge),
        const SizedBox(height: KafuSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final createEventButton = KafuButton(
              key: const Key('home-quick-action-create-event'),
              label: l10n.homeQuickActionCreateEvent,
              icon: Icons.event_available_rounded,
              expand: true,
              onPressed: () =>
                  navigateToHomeTarget(context, AppRoutes.eventCreate),
            );
            final writeMessageButton = KafuButton(
              key: const Key('home-quick-action-write-message'),
              label: l10n.homeQuickActionWriteMessage,
              icon: Icons.chat_bubble_outline_rounded,
              variant: KafuButtonVariant.secondary,
              expand: true,
              onPressed: () => navigateToHomeTarget(
                context,
                AppRoutes.chatRoom(AppConstants.groupMainChatId),
              ),
            );
            final submitPredictionButton = KafuButton(
              key: const Key('home-quick-action-submit-prediction'),
              label: l10n.homeQuickActionSubmitPrediction,
              icon: Icons.sports_soccer_rounded,
              variant: KafuButtonVariant.secondary,
              expand: true,
              onPressed: () =>
                  navigateToHomeTarget(context, AppRoutes.football),
            );

            final useStackedLayout =
                constraints.maxWidth < 340 ||
                MediaQuery.textScalerOf(context).scale(14) > 18;

            if (useStackedLayout) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  createEventButton,
                  const SizedBox(height: KafuSpacing.sm),
                  writeMessageButton,
                  const SizedBox(height: KafuSpacing.sm),
                  submitPredictionButton,
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(child: createEventButton),
                    const SizedBox(width: KafuSpacing.sm),
                    Expanded(child: writeMessageButton),
                  ],
                ),
                const SizedBox(height: KafuSpacing.sm),
                submitPredictionButton,
              ],
            );
          },
        ),
      ],
    );
  }
}
