import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/poll_providers.dart';
import 'package:kafu/repositories/poll_repository.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the Create Poll modal bottom sheet for a group chat (`CHAT-5`).
Future<bool?> showCreatePollSheet(
  BuildContext context, {
  required String chatId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CreatePollSheet(chatId: chatId),
  );
}

class _CreatePollSheet extends ConsumerStatefulWidget {
  const _CreatePollSheet({required this.chatId});

  final String chatId;

  @override
  ConsumerState<_CreatePollSheet> createState() => _CreatePollSheetState();
}

class _CreatePollSheetState extends ConsumerState<_CreatePollSheet> {
  final TextEditingController _questionController = TextEditingController();
  final List<TextEditingController> _optionControllers =
      <TextEditingController>[TextEditingController(), TextEditingController()];

  bool _isSubmitting = false;
  String? _validationError;

  @override
  void dispose() {
    _questionController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    if (_optionControllers.length >= AppConstants.maxPollOptions) {
      return;
    }
    setState(() {
      _optionControllers.add(TextEditingController());
      _validationError = null;
    });
  }

  void _removeOption(int index) {
    if (_optionControllers.length <= AppConstants.minPollOptions) {
      return;
    }
    setState(() {
      final removed = _optionControllers.removeAt(index);
      removed.dispose();
      _validationError = null;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    final question = _questionController.text.trim();
    final labels = _optionControllers
        .map((controller) => controller.text.trim())
        .toList(growable: false);

    final questionError = PollRepository.validateQuestion(question);
    if (questionError != null) {
      setState(() => _validationError = questionError);
      return;
    }
    final optionsError = PollRepository.validateOptionLabels(labels);
    if (optionsError != null) {
      setState(() => _validationError = optionsError);
      return;
    }

    final session = ref.read(appSessionProvider);
    final groupId = session.activeGroupId;
    final uid = session.uid;
    final displayName = session.profile?.displayName ?? '';
    if (groupId == null || uid == null) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _validationError = null;
    });

    try {
      await ref
          .read(pollActionsProvider.notifier)
          .createPollInChat(
            groupId: groupId,
            chatId: widget.chatId,
            question: question,
            optionLabels: labels,
            createdBy: uid,
            creatorDisplayName: displayName,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(
          () => _validationError = failure.localizedMessage(context.l10n),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _validationError = context.l10n.commonErrorGeneric);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          KafuSpacing.md,
          KafuSpacing.md,
          KafuSpacing.md,
          KafuSpacing.md + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.pollCreateTitle,
                      style: textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
                    constraints: const BoxConstraints(
                      minWidth: AppConstants.minTouchTargetSize,
                      minHeight: AppConstants.minTouchTargetSize,
                    ),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: KafuSpacing.md),
              TextField(
                key: const Key('create-poll-question-field'),
                controller: _questionController,
                maxLength: AppConstants.maxPollQuestionLength,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.pollQuestionLabel,
                  hintText: l10n.pollQuestionHint,
                ),
                onChanged: (_) {
                  if (_validationError != null) {
                    setState(() => _validationError = null);
                  }
                },
              ),
              const SizedBox(height: KafuSpacing.sm),
              Text(l10n.pollOptionsLabel, style: textTheme.titleSmall),
              const SizedBox(height: KafuSpacing.sm),
              for (var i = 0; i < _optionControllers.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: KafuSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: Key('create-poll-option-$i'),
                          controller: _optionControllers[i],
                          textInputAction: i == _optionControllers.length - 1
                              ? TextInputAction.done
                              : TextInputAction.next,
                          decoration: InputDecoration(
                            hintText: l10n.pollOptionHint(i + 1),
                          ),
                          onChanged: (_) {
                            if (_validationError != null) {
                              setState(() => _validationError = null);
                            }
                          },
                        ),
                      ),
                      if (_optionControllers.length >
                          AppConstants.minPollOptions)
                        IconButton(
                          key: Key('create-poll-remove-option-$i'),
                          tooltip: l10n.pollRemoveOptionAction,
                          constraints: const BoxConstraints(
                            minWidth: AppConstants.minTouchTargetSize,
                            minHeight: AppConstants.minTouchTargetSize,
                          ),
                          icon: Icon(
                            Icons.remove_circle_outline_rounded,
                            color: colors.textSecondary,
                          ),
                          onPressed: _isSubmitting
                              ? null
                              : () => _removeOption(i),
                        ),
                    ],
                  ),
                ),
              if (_optionControllers.length < AppConstants.maxPollOptions)
                Align(
                  alignment: Alignment.centerLeft,
                  child: KafuButton(
                    key: const Key('create-poll-add-option-button'),
                    label: l10n.pollAddOptionAction,
                    variant: KafuButtonVariant.ghost,
                    icon: Icons.add_rounded,
                    onPressed: _isSubmitting ? null : _addOption,
                  ),
                ),
              if (_validationError != null) ...<Widget>[
                const SizedBox(height: KafuSpacing.sm),
                Text(
                  _validationError!,
                  key: const Key('create-poll-error-text'),
                  style: textTheme.bodySmall?.copyWith(color: colors.error),
                ),
              ],
              const SizedBox(height: KafuSpacing.md),
              KafuButton(
                key: const Key('create-poll-submit-button'),
                label: l10n.pollCreateSubmit,
                icon: Icons.poll_rounded,
                expand: true,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
