import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/settings/models/settings_validators.dart';
import 'package:kafu/features/settings/providers/settings_providers.dart';
import 'package:kafu/features/settings/widgets/profile_avatar_section.dart';
import 'package:kafu/features/settings/widgets/settings_feedback_banner.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Edit-profile screen for updating display name, username, birthday, and
/// avatar (`AUTH-2`, `PRD §4.10`).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();

  DateTime? _birthday;
  AvatarUploadData? _selectedAvatar;
  String? _errorMessage;
  String? _successMessage;
  bool _initialized = false;

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  void _syncInitialProfile(AppSessionState session) {
    if (_initialized) {
      return;
    }
    final profile = session.profile;
    if (profile != null) {
      _displayNameController.text = profile.displayName;
      _usernameController.text = profile.username;
      _birthday = profile.birthday;
    }
    _initialized = true;
  }

  Future<void> _pickAvatar() async {
    setState(() {
      _errorMessage = null;
      _successMessage = null;
    });
    try {
      final picked = await ref.read(settingsAvatarPickerProvider)();
      if (!mounted || picked == null) {
        return;
      }
      StorageService.validateAvatar(
        bytes: picked.bytes,
        fileName: picked.fileName,
        contentType: picked.contentType,
      );
      setState(() => _selectedAvatar = picked);
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _errorMessage = failure.localizedMessage(context.l10n));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = context.l10n.commonErrorGeneric);
      }
    }
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final initial = _birthday?.toLocal() ?? DateTime(now.year - 25, 1, 1);
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (selected != null && mounted) {
      setState(() {
        _birthday = DateTime.utc(selected.year, selected.month, selected.day);
        _successMessage = null;
      });
    }
  }

  Future<void> _submit(String uid) async {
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
        .updateProfile(
          uid: uid,
          displayName: _displayNameController.text.trim(),
          username: _usernameController.text.trim(),
          birthday: _birthday,
          clearBirthday: _birthday == null,
          avatar: _selectedAvatar,
        );
    if (!mounted) {
      return;
    }
    if (failure != null) {
      setState(() => _errorMessage = failure.localizedMessage(context.l10n));
      return;
    }

    setState(() {
      _selectedAvatar = null;
      _successMessage = context.l10n.profileSavedMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final session = ref.watch(appSessionProvider);
    final isLoading = ref.watch(settingsControllerProvider).isLoading;

    _syncInitialProfile(session);

    final uid = session.uid;
    final existingPhotoUrl = session.profile?.photoUrl;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsProfileTitle)),
      body: SafeArea(
        child: uid == null || uid.isEmpty
            ? AsyncStateView(
                status: AsyncViewStatus.empty,
                emptyTitle: l10n.errorUnauthorized,
                emptySubtitle: l10n.commonEmptySubtitle,
                builder: (_) => const SizedBox.shrink(),
              )
            : SingleChildScrollView(
                padding: KafuSpacing.pagePadding,
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_errorMessage != null) ...<Widget>[
                        SettingsFeedbackBanner(
                          key: const Key('edit-profile-error-banner'),
                          message: _errorMessage!,
                        ),
                        const SizedBox(height: KafuSpacing.md),
                      ],
                      if (_successMessage != null) ...<Widget>[
                        SettingsFeedbackBanner(
                          key: const Key('edit-profile-success-banner'),
                          message: _successMessage!,
                          isError: false,
                        ),
                        const SizedBox(height: KafuSpacing.md),
                      ],
                      ProfileAvatarSection(
                        selectedAvatar: _selectedAvatar,
                        existingPhotoUrl: existingPhotoUrl,
                        isLoading: isLoading,
                        onPickAvatar: _pickAvatar,
                      ),
                      const SizedBox(height: KafuSpacing.lg),
                      TextFormField(
                        key: const Key('edit-profile-display-name-field'),
                        controller: _displayNameController,
                        enabled: !isLoading,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: l10n.profileDisplayNameLabel,
                          prefixIcon: const Icon(Icons.badge_outlined),
                        ),
                        validator: (value) =>
                            SettingsValidators.validateDisplayName(value, l10n),
                      ),
                      const SizedBox(height: KafuSpacing.md),
                      TextFormField(
                        key: const Key('edit-profile-username-field'),
                        controller: _usernameController,
                        enabled: !isLoading,
                        textInputAction: TextInputAction.done,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: l10n.profileUsernameLabel,
                          prefixIcon: const Icon(Icons.alternate_email_rounded),
                        ),
                        validator: (value) =>
                            SettingsValidators.validateUsername(value, l10n),
                      ),
                      const SizedBox(height: KafuSpacing.md),
                      KafuCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: KafuSpacing.md,
                          vertical: KafuSpacing.sm,
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.cake_outlined, color: colors.accent),
                            const SizedBox(width: KafuSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    l10n.profileBirthdayLabel,
                                    style: textTheme.bodySmall,
                                  ),
                                  Text(
                                    _birthday == null
                                        ? l10n.profileBirthdayUnset
                                        : SettingsValidators.formatBirthday(
                                            _birthday!,
                                          ),
                                    style: textTheme.bodyLarge,
                                  ),
                                ],
                              ),
                            ),
                            if (_birthday != null)
                              IconButton(
                                key: const Key(
                                  'edit-profile-clear-birthday-button',
                                ),
                                tooltip: l10n.commonDelete,
                                onPressed: isLoading
                                    ? null
                                    : () => setState(() => _birthday = null),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            IconButton(
                              key: const Key(
                                'edit-profile-pick-birthday-button',
                              ),
                              tooltip: l10n.profileBirthdayLabel,
                              onPressed: isLoading ? null : _pickBirthday,
                              icon: const Icon(Icons.calendar_today_outlined),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: KafuSpacing.lg),
                      KafuButton(
                        key: const Key('edit-profile-submit-button'),
                        label: l10n.profileSaveButton,
                        isLoading: isLoading,
                        expand: true,
                        onPressed: () => _submit(uid),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
