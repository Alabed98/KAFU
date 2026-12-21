import 'package:flutter/widgets.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';

/// Convenience accessor for localized KAFU strings.
extension KafuL10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
