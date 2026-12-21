import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/features/auth/models/auth_validators.dart';
import 'package:kafu/features/auth/providers/auth_providers.dart';
import 'package:kafu/features/auth/widgets/auth_feedback_banner.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/services/storage_service.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/async_state_view.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Initial profile setup screen for users whose `users/{uid}` document is
/// missing or incomplete (`AUTH-2`).
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();

  DateTime? _birthday;
  AvatarUploadData? _selectedAvatar;
  String? _errorMessage;
  bool _initializedFromSession = false;

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  void _syncInitialFields(AppSessionState session) {
    if (_initializedFromSession) {
      return;
    }
    final profile = session.profile;
    if (profile != null) {
      _displayNameController.text = profile.displayName;
      _usernameController.text = profile.username;
      _birthday = profile.birthday;
    }
    _initializedFromSession = true;
  }

  Future<void> _pickAvatar() async {
    setState(() => _errorMessage = null);
    try {
      final picked = await ref.read(authAvatarPickerProvider)();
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
      setState(
        () => _birthday = DateTime.utc(
          selected.year,
          selected.month,
          selected.day,
        ),
      );
    }
  }

  Future<void> _submit(String uid) async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final failure = await ref
        .read(authActionControllerProvider.notifier)
        .completeProfileSetup(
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final session = ref.watch(appSessionProvider);
    final isLoading = ref.watch(authActionControllerProvider).isLoading;

    _syncInitialFields(session);

    final uid = session.uid;
    final existingPhotoUrl = session.profile?.photoUrl;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileSetupTitle)),
      body: SafeArea(
        child: uid == null || uid.isEmpty
            ? AsyncStateView(
                status: AsyncViewStatus.empty,
                emptyTitle: l10n.errorUnauthorized,
                emptySubtitle: l10n.profileSetupSubtitle,
                builder: (_) => const SizedBox.shrink(),
              )
            : SingleChildScrollView(
                padding: KafuSpacing.pagePadding,
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        l10n.profileSetupSubtitle,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: KafuSpacing.lg),
                      if (_errorMessage != null) ...<Widget>[
                        AuthFeedbackBanner(
                          key: const Key('profile-setup-error-banner'),
                          message: _errorMessage!,
                        ),
                        const SizedBox(height: KafuSpacing.md),
                      ],
                      Center(
                        child: Column(
                          children: <Widget>[
                            CircleAvatar(
                              radius: 44,
                              backgroundColor: colors.surfaceCard,
                              backgroundImage: _selectedAvatar != null
                                  ? MemoryImage(_selectedAvatar!.bytes)
                                  : (existingPhotoUrl != null &&
                                            existingPhotoUrl.isNotEmpty
                                        ? NetworkImage(existingPhotoUrl)
                                              as ImageProvider<Object>
                                        : null),
                              child:
                                  _selectedAvatar == null &&
                                      (existingPhotoUrl == null ||
                                          existingPhotoUrl.isEmpty)
                                  ? Icon(
                                      Icons.person_outline_rounded,
                                      size: 40,
                                      color: colors.accent,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: KafuSpacing.sm),
                            KafuButton(
                              key: const Key('profile-setup-avatar-button'),
                              label: l10n.profilePickAvatar,
                              variant: KafuButtonVariant.secondary,
                              icon: Icons.photo_library_outlined,
                              onPressed: isLoading ? null : _pickAvatar,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: KafuSpacing.lg),
                      TextFormField(
                        key: const Key('profile-setup-display-name-field'),
                        controller: _displayNameController,
                        enabled: !isLoading,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: l10n.profileDisplayNameLabel,
                          prefixIcon: const Icon(Icons.badge_outlined),
                        ),
                        validator: (value) =>
                            AuthValidators.validateDisplayName(value, l10n),
                      ),
                      const SizedBox(height: KafuSpacing.md),
                      TextFormField(
                        key: const Key('profile-setup-username-field'),
                        controller: _usernameController,
                        enabled: !isLoading,
                        textInputAction: TextInputAction.done,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: l10n.profileUsernameLabel,
                          prefixIcon: const Icon(Icons.alternate_email_rounded),
                        ),
                        validator: (value) =>
                            AuthValidators.validateUsername(value, l10n),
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
                                        : AuthValidators.formatBirthday(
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
                                  'profile-setup-clear-birthday-button',
                                ),
                                tooltip: l10n.commonDelete,
                                onPressed: isLoading
                                    ? null
                                    : () => setState(() => _birthday = null),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            IconButton(
                              key: const Key(
                                'profile-setup-pick-birthday-button',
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
                        key: const Key('profile-setup-submit-button'),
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
