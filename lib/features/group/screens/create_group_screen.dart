import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Create-group screen allowing name (1–60 chars) and optional avatar (GRP-1).
class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  PickedGroupImage? _selectedAvatar;
  bool _isSubmitting = false;
  AppFailure? _failure;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    if (_isSubmitting) {
      return;
    }
    setState(() => _failure = null);
    try {
      final picker = ref.read(groupAvatarPickerProvider);
      final picked = await picker();
      if (!mounted || picked == null) {
        return;
      }
      setState(() => _selectedAvatar = picked);
    } on AppFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() => _failure = failure);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(
        () => _failure = const UnknownFailure(debugCode: 'avatar-pick-failed'),
      );
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _failure = null;
    });

    try {
      await ref
          .read(groupActionsProvider.notifier)
          .createGroup(
            name: _nameController.text.trim(),
            avatar: _selectedAvatar,
          );
      if (!mounted) {
        return;
      }
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(AppRoutes.home);
      }
    } on AppFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() => _failure = failure);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(
        () => _failure = const UnknownFailure(debugCode: 'create-group-error'),
      );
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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.groupCreateTitle)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: KafuSpacing.pagePadding,
            children: <Widget>[
              Text(
                l10n.groupCreateSubtitle,
                style: textTheme.bodyLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: KafuSpacing.lg),
              KafuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(l10n.groupPhotoLabel, style: textTheme.titleSmall),
                    const SizedBox(height: KafuSpacing.md),
                    Row(
                      children: <Widget>[
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: colors.backgroundSecondary,
                          backgroundImage: _selectedAvatar != null
                              ? MemoryImage(_selectedAvatar!.bytes)
                              : null,
                          child: _selectedAvatar == null
                              ? Icon(
                                  Icons.groups_rounded,
                                  size: 32,
                                  color: colors.accent,
                                )
                              : null,
                        ),
                        const SizedBox(width: KafuSpacing.md),
                        Expanded(
                          child: Wrap(
                            spacing: KafuSpacing.sm,
                            runSpacing: KafuSpacing.sm,
                            children: <Widget>[
                              KafuButton(
                                key: const Key('create-group-pick-avatar'),
                                label: l10n.profilePickAvatar,
                                variant: KafuButtonVariant.secondary,
                                icon: Icons.photo_library_outlined,
                                onPressed: _isSubmitting ? null : _pickAvatar,
                              ),
                              if (_selectedAvatar != null)
                                KafuButton(
                                  key: const Key('create-group-clear-avatar'),
                                  label: l10n.commonDelete,
                                  variant: KafuButtonVariant.ghost,
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => setState(
                                          () => _selectedAvatar = null,
                                        ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: KafuSpacing.md),
              KafuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextFormField(
                      key: const Key('create-group-name-field'),
                      controller: _nameController,
                      enabled: !_isSubmitting,
                      maxLength: GroupRepository.maxGroupNameLength,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: l10n.groupNameLabel,
                        prefixIcon: const Icon(Icons.group_outlined),
                      ),
                      validator: (value) =>
                          GroupRepository.validateGroupName(value, l10n),
                      onFieldSubmitted: (_) => _submit(),
                    ),
                  ],
                ),
              ),
              if (_failure != null) ...<Widget>[
                const SizedBox(height: KafuSpacing.md),
                KafuCard(
                  key: const Key('create-group-error-card'),
                  borderColor: colors.error.withValues(alpha: 0.5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(Icons.error_outline_rounded, color: colors.error),
                      const SizedBox(width: KafuSpacing.sm),
                      Expanded(
                        child: Text(
                          _failure!.localizedMessage(l10n),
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
                key: const Key('create-group-submit-button'),
                label: l10n.groupCreateTitle,
                icon: Icons.check_rounded,
                isLoading: _isSubmitting,
                expand: true,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
