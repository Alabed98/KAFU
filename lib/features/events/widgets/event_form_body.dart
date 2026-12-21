import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/events/widgets/event_category_selector.dart';
import 'package:kafu/features/events/widgets/event_date_time_picker_row.dart';
import 'package:kafu/features/events/widgets/event_reminder_card.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/repositories/event_repository.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Input cards, reminder preview, error banner, and submit button for
/// [EventFormScreen] (`EVT-1`, `EVT-2`, `EVT-6`).
class EventFormBody extends StatelessWidget {
  const EventFormBody({
    super.key,
    required this.formKey,
    required this.titleController,
    required this.locationController,
    required this.budgetController,
    required this.descriptionController,
    required this.category,
    required this.localDateTime,
    required this.isSubmitting,
    required this.failure,
    required this.validateBudget,
    required this.onCategorySelected,
    required this.onPickDate,
    required this.onPickTime,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController titleController;
  final TextEditingController locationController;
  final TextEditingController budgetController;
  final TextEditingController descriptionController;
  final EventCategory category;
  final DateTime localDateTime;
  final bool isSubmitting;
  final AppFailure? failure;
  final FormFieldValidator<String> validateBudget;
  final ValueChanged<EventCategory> onCategorySelected;
  final VoidCallback onPickDate;
  final VoidCallback onPickTime;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;

    return Form(
      key: formKey,
      child: ListView(
        padding: KafuSpacing.pagePadding,
        children: <Widget>[
          KafuCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextFormField(
                  key: const Key('event-form-title-field'),
                  controller: titleController,
                  enabled: !isSubmitting,
                  maxLength: AppConstants.maxEventTitleLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.eventTitleLabel,
                    hintText: l10n.eventTitleHint,
                    prefixIcon: const Icon(Icons.title_rounded),
                  ),
                  validator: EventRepository.validateTitle,
                ),
                const SizedBox(height: KafuSpacing.md),
                Text(l10n.eventCategoryLabel, style: textTheme.titleSmall),
                const SizedBox(height: KafuSpacing.sm),
                EventCategorySelector(
                  selected: category,
                  enabled: !isSubmitting,
                  onSelected: onCategorySelected,
                ),
              ],
            ),
          ),
          const SizedBox(height: KafuSpacing.md),
          KafuCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                EventDateTimePickerRow(
                  localDateTime: localDateTime,
                  enabled: !isSubmitting,
                  onPickDate: onPickDate,
                  onPickTime: onPickTime,
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('event-form-location-field'),
                  controller: locationController,
                  enabled: !isSubmitting,
                  maxLength: AppConstants.maxEventLocationLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.eventLocationLabel,
                    hintText: l10n.eventLocationHint,
                    prefixIcon: const Icon(Icons.place_outlined),
                  ),
                  validator: EventRepository.validateLocation,
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('event-form-budget-field'),
                  controller: budgetController,
                  enabled: !isSubmitting,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.eventBudgetLabel,
                    hintText: l10n.eventBudgetHint,
                    prefixIcon: const Icon(Icons.euro_rounded),
                  ),
                  validator: validateBudget,
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('event-form-description-field'),
                  controller: descriptionController,
                  enabled: !isSubmitting,
                  maxLength: AppConstants.maxEventDescriptionLength,
                  maxLines: 4,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.eventDescriptionLabel,
                    hintText: l10n.eventDescriptionHint,
                    alignLabelWithHint: true,
                  ),
                  validator: EventRepository.validateDescription,
                ),
              ],
            ),
          ),
          const SizedBox(height: KafuSpacing.md),
          EventReminderCard(startAtUtc: localDateTime.toUtc()),
          if (failure != null) ...<Widget>[
            const SizedBox(height: KafuSpacing.md),
            KafuCard(
              key: const Key('event-form-error-card'),
              borderColor: colors.error.withValues(alpha: 0.5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.error_outline_rounded, color: colors.error),
                  const SizedBox(width: KafuSpacing.sm),
                  Expanded(
                    child: Text(
                      failure!.localizedMessage(l10n),
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: KafuSpacing.lg),
          KafuButton(
            key: const Key('event-form-submit-button'),
            label: l10n.eventSaveAction,
            icon: Icons.check_rounded,
            isLoading: isSubmitting,
            expand: true,
            onPressed: onSubmit,
          ),
          const SizedBox(height: KafuSpacing.lg),
        ],
      ),
    );
  }
}
