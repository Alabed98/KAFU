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

/// Email/password registration screen creating the user account and initial
/// profile (`AUTH-1`, `AUTH-2`).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _errorMessage;

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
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
        .register(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: _displayNameController.text.trim(),
          username: _usernameController.text.trim(),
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
      appBar: AppBar(title: Text(l10n.authRegisterTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: KafuSpacing.pagePadding,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Center(child: KafuLogo(size: KafuLogoSize.regular)),
                const SizedBox(height: KafuSpacing.sm),
                Text(
                  l10n.authRegisterSubtitle,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: KafuSpacing.lg),
                if (_errorMessage != null) ...<Widget>[
                  AuthFeedbackBanner(
                    key: const Key('register-error-banner'),
                    message: _errorMessage!,
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                TextFormField(
                  key: const Key('register-display-name-field'),
                  controller: _displayNameController,
                  enabled: !isLoading,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const <String>[AutofillHints.name],
                  decoration: InputDecoration(
                    labelText: l10n.profileDisplayNameLabel,
                    prefixIcon: const Icon(Icons.badge_outlined),
                  ),
                  validator: (value) =>
                      AuthValidators.validateDisplayName(value, l10n),
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('register-username-field'),
                  controller: _usernameController,
                  enabled: !isLoading,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const <String>[AutofillHints.username],
                  decoration: InputDecoration(
                    labelText: l10n.profileUsernameLabel,
                    prefixIcon: const Icon(Icons.alternate_email_rounded),
                  ),
                  validator: (value) =>
                      AuthValidators.validateUsername(value, l10n),
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('register-email-field'),
                  controller: _emailController,
                  enabled: !isLoading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const <String>[AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: l10n.authEmailLabel,
                    prefixIcon: const Icon(Icons.mail_outline_rounded),
                  ),
                  validator: (value) =>
                      AuthValidators.validateEmail(value, l10n),
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('register-password-field'),
                  controller: _passwordController,
                  enabled: !isLoading,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.newPassword],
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
                      AuthValidators.validateNewPassword(value, l10n),
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('register-confirm-password-field'),
                  controller: _confirmPasswordController,
                  enabled: !isLoading,
                  obscureText: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: l10n.authPasswordConfirmLabel,
                    prefixIcon: const Icon(Icons.lock_reset_rounded),
                    suffixIcon: IconButton(
                      tooltip: _obscureConfirm
                          ? l10n.authShowPassword
                          : l10n.authHidePassword,
                      onPressed: isLoading
                          ? null
                          : () => setState(
                              () => _obscureConfirm = !_obscureConfirm,
                            ),
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (value) =>
                      AuthValidators.validatePasswordConfirmation(
                        value,
                        password: _passwordController.text,
                        l10n: l10n,
                      ),
                ),
                const SizedBox(height: KafuSpacing.lg),
                KafuButton(
                  key: const Key('register-submit-button'),
                  label: l10n.authRegisterButton,
                  isLoading: isLoading,
                  expand: true,
                  onPressed: _submit,
                ),
                const SizedBox(height: KafuSpacing.sm),
                KafuButton(
                  key: const Key('register-login-link'),
                  label: l10n.authHasAccountAction,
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
