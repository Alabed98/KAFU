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

/// Join-group-by-invite screen accepting raw invite codes or invite URLs (GRP-2/3).
class JoinGroupScreen extends ConsumerStatefulWidget {
  const JoinGroupScreen({super.key, this.initialCode});

  /// Optional pre-filled code (e.g. from a deep link).
  final String? initialCode;

  @override
  ConsumerState<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends ConsumerState<JoinGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;

  bool _isSubmitting = false;
  AppFailure? _failure;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(text: widget.initialCode ?? '');
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  String? _validateInviteInput(String? raw) {
    final extracted = GroupRepository.extractInviteCode(raw ?? '');
    if (extracted.isEmpty) {
      return context.l10n.errorInviteInvalid;
    }
    return null;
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
          .joinGroupByInvite(_codeController.text);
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
        () => _failure = const UnknownFailure(debugCode: 'join-group-error'),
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
      appBar: AppBar(title: Text(l10n.groupJoinTitle)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: KafuSpacing.pagePadding,
            children: <Widget>[
              Text(
                l10n.groupJoinSubtitle,
                style: textTheme.bodyLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: KafuSpacing.lg),
              KafuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextFormField(
                      key: const Key('join-group-code-field'),
                      controller: _codeController,
                      enabled: !_isSubmitting,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: l10n.groupInviteCodeLabel,
                        hintText: l10n.groupInviteCodeHint,
                        prefixIcon: const Icon(Icons.vpn_key_outlined),
                        suffixIcon: _codeController.text.isNotEmpty
                            ? IconButton(
                                tooltip: l10n.commonDelete,
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: _isSubmitting
                                    ? null
                                    : () {
                                        _codeController.clear();
                                        setState(() => _failure = null);
                                      },
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: _validateInviteInput,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: KafuSpacing.sm),
                    Text(
                      l10n.groupInviteRuleHint,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (_failure != null) ...<Widget>[
                const SizedBox(height: KafuSpacing.md),
                KafuCard(
                  key: const Key('join-group-error-card'),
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
                key: const Key('join-group-submit-button'),
                label: l10n.groupJoinTitle,
                icon: Icons.login_rounded,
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
