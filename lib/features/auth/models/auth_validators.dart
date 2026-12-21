import 'package:kafu/l10n/generated/app_localizations.dart';

/// Pure input validators for KAFU authentication and profile setup forms
/// (`AUTH-1`, `AUTH-2`, aligned with `firestore.rules`).
abstract final class AuthValidators {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _usernameRegex = RegExp(r'^[a-zA-Z0-9._-]+$');

  static const int minPasswordLength = 8;
  static const int minUsernameLength = 2;
  static const int maxUsernameLength = 30;
  static const int maxDisplayNameLength = 60;

  static String? validateEmail(String? value, [AppLocalizations? l10n]) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return l10n?.validationEmailRequired ??
          'Bitte gib deine E-Mail-Adresse ein.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return l10n?.validationEmailInvalid ??
          'Bitte gib eine gültige E-Mail-Adresse ein.';
    }
    return null;
  }

  static String? validateLoginPassword(
    String? value, [
    AppLocalizations? l10n,
  ]) {
    if (value == null || value.isEmpty) {
      return l10n?.validationPasswordRequired ?? 'Bitte gib dein Passwort ein.';
    }
    return null;
  }

  static String? validateNewPassword(String? value, [AppLocalizations? l10n]) {
    if (value == null || value.isEmpty) {
      return l10n?.validationNewPasswordRequired ??
          'Bitte gib ein Passwort ein.';
    }
    if (value.length < minPasswordLength) {
      return l10n?.validationPasswordMinLength(minPasswordLength) ??
          'Das Passwort muss mindestens $minPasswordLength Zeichen lang sein.';
    }
    return null;
  }

  static String? validatePasswordConfirmation(
    String? value, {
    required String password,
    AppLocalizations? l10n,
  }) {
    if (value == null || value.isEmpty) {
      return l10n?.validationPasswordConfirmRequired ??
          'Bitte bestätige dein Passwort.';
    }
    if (value != password) {
      return l10n?.validationPasswordMismatch ??
          'Die Passwörter stimmen nicht überein.';
    }
    return null;
  }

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

  static String formatBirthday(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString().padLeft(4, '0');
    return '$day.$month.$year';
  }
}
