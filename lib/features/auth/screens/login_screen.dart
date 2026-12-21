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
import 'package:kafu/widgets/kafu_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Email/password sign-in screen (`AUTH-1`).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final failure = await ref
        .read(authActionControllerProvider.notifier)
        .signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
    if (!mounted) {
      return;
    }
    if (failure != null) {
      setState(() => _errorMessage = failure.localizedMessage(context.l10n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final isLoading = ref.watch(authActionControllerProvider).isLoading;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: KafuSpacing.pagePadding,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: KafuSpacing.md),
                const Center(
                  child: KafuLogo(size: KafuLogoSize.large, showTagline: true),
                ),
                const SizedBox(height: KafuSpacing.lg),
                Text(
                  l10n.authLoginSubtitle,
                  style: textTheme.titleMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: KafuSpacing.lg),
                if (_errorMessage != null) ...<Widget>[
                  AuthFeedbackBanner(
                    key: const Key('login-error-banner'),
                    message: _errorMessage!,
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                TextFormField(
                  key: const Key('login-email-field'),
                  controller: _emailController,
                  enabled: !isLoading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.email],
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: l10n.authEmailLabel,
                    prefixIcon: const Icon(Icons.mail_outline_rounded),
                  ),
                  validator: (value) =>
                      AuthValidators.validateEmail(value, l10n),
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('login-password-field'),
                  controller: _passwordController,
                  enabled: !isLoading,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const <String>[AutofillHints.password],
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: l10n.authPasswordLabel,
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword
                          ? l10n.authShowPassword
                          : l10n.authHidePassword,
                      onPressed: isLoading
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (value) =>
                      AuthValidators.validateLoginPassword(value, l10n),
                ),
                const SizedBox(height: KafuSpacing.lg),
                KafuButton(
                  key: const Key('login-submit-button'),
                  label: l10n.authLoginButton,
                  isLoading: isLoading,
                  expand: true,
                  onPressed: _submit,
                ),
                const SizedBox(height: KafuSpacing.sm),
                KafuButton(
                  key: const Key('login-register-link'),
                  label: l10n.authNoAccountAction,
                  variant: KafuButtonVariant.secondary,
                  expand: true,
                  onPressed: isLoading
                      ? null
                      : () => context.go(AppRoutes.register),
                ),
                const SizedBox(height: KafuSpacing.sm),
                KafuButton(
                  key: const Key('login-forgot-password-link'),
                  label: l10n.authForgotPasswordAction,
                  variant: KafuButtonVariant.ghost,
                  expand: true,
                  onPressed: isLoading
                      ? null
                      : () => context.go(AppRoutes.forgotPassword),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
