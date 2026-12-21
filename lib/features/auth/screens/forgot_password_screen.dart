import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/auth/models/auth_validators.dart';
import 'package:kafu/features/auth/providers/auth_providers.dart';
import 'package:kafu/features/auth/widgets/auth_feedback_banner.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:material_ui/material_ui.dart';

/// Password reset screen sending a Firebase Auth reset email (`AUTH-1`).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  String? _errorMessage;
  bool _resetSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _resetSent = false;
    });

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final failure = await ref
        .read(authActionControllerProvider.notifier)
        .sendPasswordResetEmail(email: _emailController.text.trim());
    if (!mounted) {
      return;
    }
    if (failure != null) {
      setState(() => _errorMessage = failure.localizedMessage(context.l10n));
      return;
    }
    setState(() => _resetSent = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final isLoading = ref.watch(authActionControllerProvider).isLoading;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.authForgotPasswordTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: KafuSpacing.pagePadding,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.authForgotPasswordSubtitle,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: KafuSpacing.lg),
                if (_errorMessage != null) ...<Widget>[
                  AuthFeedbackBanner(
                    key: const Key('forgot-error-banner'),
                    message: _errorMessage!,
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                if (_resetSent) ...<Widget>[
                  AuthFeedbackBanner(
                    key: const Key('forgot-success-banner'),
                    isError: false,
                    message: l10n.authResetLinkSent,
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                TextFormField(
                  key: const Key('forgot-email-field'),
                  controller: _emailController,
                  enabled: !isLoading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  autofillHints: const <String>[AutofillHints.email],
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: l10n.authEmailLabel,
                    prefixIcon: const Icon(Icons.mail_outline_rounded),
                  ),
                  validator: (value) =>
                      AuthValidators.validateEmail(value, l10n),
                ),
                const SizedBox(height: KafuSpacing.lg),
                KafuButton(
                  key: const Key('forgot-submit-button'),
                  label: l10n.authSendResetLink,
                  isLoading: isLoading,
                  expand: true,
                  onPressed: _submit,
                ),
                const SizedBox(height: KafuSpacing.sm),
                KafuButton(
                  key: const Key('forgot-back-to-login-button'),
                  label: l10n.authBackToLogin,
                  variant: KafuButtonVariant.secondary,
                  expand: true,
                  onPressed: isLoading
                      ? null
                      : () => context.go(AppRoutes.login),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
