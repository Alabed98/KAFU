import 'package:kafu/l10n/generated/app_localizations.dart';

/// Base class for typed, user-safe application failures.
///
/// Never store raw tokens, credentials, or PII in [debugCode] or [message].
sealed class AppFailure implements Exception {
  const AppFailure({this.debugCode});

  /// Optional non-sensitive error code for diagnostics.
  final String? debugCode;

  /// Returns a user-facing localized error message.
  String localizedMessage(AppLocalizations l10n);

  @override
  String toString() =>
      debugCode == null ? '$runtimeType' : '$runtimeType($debugCode)';
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({super.debugCode});

  @override
  String localizedMessage(AppLocalizations l10n) => l10n.errorNetwork;
}

final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure({super.debugCode});

  @override
  String localizedMessage(AppLocalizations l10n) => l10n.errorUnauthorized;
}

final class ForbiddenFailure extends AppFailure {
  const ForbiddenFailure({super.debugCode});

  @override
  String localizedMessage(AppLocalizations l10n) => l10n.errorForbidden;
}

final class GroupFullFailure extends AppFailure {
  const GroupFullFailure({super.debugCode});

  @override
  String localizedMessage(AppLocalizations l10n) => l10n.errorGroupFull;
}

final class InvalidInvitationFailure extends AppFailure {
  const InvalidInvitationFailure({super.debugCode});

  @override
  String localizedMessage(AppLocalizations l10n) => l10n.errorInviteInvalid;
}

final class LastAdminFailure extends AppFailure {
  const LastAdminFailure({super.debugCode});

  @override
  String localizedMessage(AppLocalizations l10n) => l10n.errorLastAdmin;
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(this.message, {super.debugCode});

  final String message;

  @override
  String localizedMessage(AppLocalizations l10n) => message;
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure({super.debugCode});

  @override
  String localizedMessage(AppLocalizations l10n) => l10n.commonErrorGeneric;
}

/// Non-sensitive reasons for a failed GitHub Releases in-app update.
enum AppUpdateFailureReason {
  notConfigured,
  versionUnavailable,
  noRelease,
  rateLimited,
  invalidRelease,
  noApkAsset,
  untrustedSource,
  downloadFailed,
  checksumMismatch,
  installPermissionMissing,
  installFailed,
}

/// Typed failure of the Android in-app updater (`ADR-020`).
final class AppUpdateFailure extends AppFailure {
  const AppUpdateFailure(this.reason, {super.debugCode});

  final AppUpdateFailureReason reason;

  @override
  String localizedMessage(AppLocalizations l10n) => switch (reason) {
    AppUpdateFailureReason.notConfigured => l10n.appUpdateNotConfigured,
    AppUpdateFailureReason.versionUnavailable =>
      l10n.appUpdateErrorVersionUnavailable,
    AppUpdateFailureReason.noRelease => l10n.appUpdateErrorNoRelease,
    AppUpdateFailureReason.rateLimited => l10n.appUpdateErrorRateLimited,
    AppUpdateFailureReason.invalidRelease => l10n.appUpdateErrorInvalidRelease,
    AppUpdateFailureReason.noApkAsset => l10n.appUpdateErrorNoApk,
    AppUpdateFailureReason.untrustedSource => l10n.appUpdateErrorUntrusted,
    AppUpdateFailureReason.downloadFailed => l10n.appUpdateErrorDownload,
    AppUpdateFailureReason.checksumMismatch => l10n.appUpdateErrorChecksum,
    AppUpdateFailureReason.installPermissionMissing =>
      l10n.appUpdatePermissionBody,
    AppUpdateFailureReason.installFailed => l10n.appUpdateErrorInstall,
  };

  @override
  bool operator ==(Object other) =>
      other is AppUpdateFailure && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;
}
