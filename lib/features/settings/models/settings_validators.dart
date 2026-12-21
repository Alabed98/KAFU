import 'package:kafu/l10n/generated/app_localizations.dart';

/// Pure input validators for profile editing and password updates
/// (`AUTH-1`, `AUTH-2`, `PRD §4.10`, aligned with `firestore.rules`).
abstract final class SettingsValidators {
  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9._-]+$');

  static const int minPasswordLength = 8;
  static const int minUsernameLength = 2;
  static const int maxUsernameLength = 30;
  static const int maxDisplayNameLength = 60;

  static String? validateDisplayName(String? value, [AppLocalizations? l10n]) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return l10n?.validationDisplayNameRequired ??
          'Bitte gib einen Anzeigenamen ein.';
    }
    if (trimmed.length > maxDisplayNameLength) {
      return l10n?.validationDisplayNameMaxLength(maxDisplayNameLength) ??
          'Der Anzeigename darf maximal $maxDisplayNameLength Zeichen lang sein.';
    }
    return null;
  }

  static String? validateUsername(String? value, [AppLocalizations? l10n]) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length < minUsernameLength) {
      return l10n?.validationUsernameMinLength(minUsernameLength) ??
          'Der Benutzername muss mindestens $minUsernameLength Zeichen lang sein.';
    }
    if (trimmed.length > maxUsernameLength) {
      return l10n?.validationUsernameMaxLength(maxUsernameLength) ??
          'Der Benutzername darf maximal $maxUsernameLength Zeichen lang sein.';
    }
    if (!_usernameRegex.hasMatch(trimmed)) {
      return l10n?.validationUsernameChars ??
          'Erlaubt sind Buchstaben, Zahlen sowie . _ - ohne Leerzeichen.';
    }
    return null;
  }

  static String? validateCurrentPassword(
    String? value, [
    AppLocalizations? l10n,
  ]) {
    if (value == null || value.isEmpty) {
      return l10n?.validationCurrentPasswordRequired ??
          'Bitte gib dein aktuelles Passwort ein.';
    }
    return null;
  }

  static String? validateNewPassword(
    String? value, {
    required String currentPassword,
    AppLocalizations? l10n,
  }) {
    if (value == null || value.isEmpty) {
      return l10n?.validationSettingsNewPasswordRequired ??
          'Bitte gib ein neues Passwort ein.';
    }
    if (value.length < minPasswordLength) {
      return l10n?.validationSettingsNewPasswordMinLength(minPasswordLength) ??
          'Das neue Passwort muss mindestens $minPasswordLength Zeichen lang sein.';
    }
    if (value == currentPassword) {
      return l10n?.validationSettingsNewPasswordSame ??
          'Das neue Passwort muss sich vom aktuellen unterscheiden.';
    }
    return null;
  }

  static String? validatePasswordConfirmation(
    String? value, {
    required String newPassword,
    AppLocalizations? l10n,
  }) {
    if (value == null || value.isEmpty) {
      return l10n?.validationSettingsPasswordConfirmRequired ??
          'Bitte bestätige dein neues Passwort.';
    }
    if (value != newPassword) {
      return l10n?.validationPasswordMismatch ??
          'Die Passwörter stimmen nicht überein.';
    }
    return null;
  }

  static String formatBirthday(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString().padLeft(4, '0');
    return '$day.$month.$year';
  }
}
