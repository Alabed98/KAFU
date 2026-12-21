import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/settings/models/settings_validators.dart';
import 'package:kafu/features/settings/providers/settings_providers.dart';
import 'package:kafu/features/settings/widgets/settings_feedback_banner.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:material_ui/material_ui.dart';

/// Change-password screen requiring re-authentication with the current
/// password before applying the new password (`AUTH-1`, `PRD §4.10`).
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _errorMessage;
  String? _successMessage;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _successMessage = null;
    });

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final failure = await ref
        .read(settingsControllerProvider.notifier)
        .changePassword(
          currentPassword: _currentPasswordController.text,
          newPassword: _newPasswordController.text,
        );
    if (!mounted) {
      return;
    }
    if (failure != null) {
      setState(() => _errorMessage = failure.localizedMessage(context.l10n));
      return;
    }

    _currentPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
    setState(
      () => _successMessage = context.l10n.settingsPasswordChangedMessage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isLoading = ref.watch(settingsControllerProvider).isLoading;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsPasswordTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: KafuSpacing.pagePadding,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_errorMessage != null) ...<Widget>[
                  SettingsFeedbackBanner(
                    key: const Key('change-password-error-banner'),
                    message: _errorMessage!,
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                if (_successMessage != null) ...<Widget>[
                  SettingsFeedbackBanner(
                    key: const Key('change-password-success-banner'),
                    message: _successMessage!,
                    isError: false,
                  ),
                  const SizedBox(height: KafuSpacing.md),
                ],
                TextFormField(
                  key: const Key('change-password-current-field'),
                  controller: _currentPasswordController,
                  enabled: !isLoading,
                  obscureText: _obscureCurrent,
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: l10n.settingsCurrentPasswordLabel,
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _obscureCurrent
                          ? l10n.authShowPassword
                          : l10n.authHidePassword,
                      onPressed: isLoading
                          ? null
                          : () => setState(
                              () => _obscureCurrent = !_obscureCurrent,
                            ),
                      icon: Icon(
                        _obscureCurrent
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (value) =>
                      SettingsValidators.validateCurrentPassword(value, l10n),
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('change-password-new-field'),
                  controller: _newPasswordController,
                  enabled: !isLoading,
                  obscureText: _obscureNew,
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.newPassword],
                  decoration: InputDecoration(
                    labelText: l10n.settingsNewPasswordLabel,
                    prefixIcon: const Icon(Icons.password_rounded),
                    suffixIcon: IconButton(
                      tooltip: _obscureNew
                          ? l10n.authShowPassword
                          : l10n.authHidePassword,
                      onPressed: isLoading
                          ? null
                          : () => setState(() => _obscureNew = !_obscureNew),
                      icon: Icon(
                        _obscureNew
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (value) => SettingsValidators.validateNewPassword(
                    value,
                    currentPassword: _currentPasswordController.text,
                    l10n: l10n,
                  ),
                ),
                const SizedBox(height: KafuSpacing.md),
                TextFormField(
                  key: const Key('change-password-confirm-field'),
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
                      SettingsValidators.validatePasswordConfirmation(
                        value,
                        newPassword: _newPasswordController.text,
                        l10n: l10n,
                      ),
                ),
                const SizedBox(height: KafuSpacing.lg),
                KafuButton(
                  key: const Key('change-password-submit-button'),
                  label: l10n.commonSave,
                  isLoading: isLoading,
                  expand: true,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
