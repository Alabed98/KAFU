import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('de')];

  /// No description provided for @appName.
  ///
  /// In de, this message translates to:
  /// **'KAFU'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In de, this message translates to:
  /// **'Deine private Freundesgruppe'**
  String get appTagline;

  /// No description provided for @navHome.
  ///
  /// In de, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navChat.
  ///
  /// In de, this message translates to:
  /// **'Chat'**
  String get navChat;

  /// No description provided for @navEvents.
  ///
  /// In de, this message translates to:
  /// **'Events'**
  String get navEvents;

  /// No description provided for @navFootball.
  ///
  /// In de, this message translates to:
  /// **'Fußball'**
  String get navFootball;

  /// No description provided for @navKafu.
  ///
  /// In de, this message translates to:
  /// **'KAFU'**
  String get navKafu;

  /// No description provided for @navOpenSettings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen öffnen'**
  String get navOpenSettings;

  /// No description provided for @commonLoading.
  ///
  /// In de, this message translates to:
  /// **'Wird geladen…'**
  String get commonLoading;

  /// No description provided for @commonRetry.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get commonRetry;

  /// No description provided for @commonCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get commonSave;

  /// No description provided for @commonContinue.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get commonContinue;

  /// No description provided for @commonBack.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get commonBack;

  /// No description provided for @commonClose.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get commonClose;

  /// No description provided for @commonConfirm.
  ///
  /// In de, this message translates to:
  /// **'Bestätigen'**
  String get commonConfirm;

  /// No description provided for @commonDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get commonDelete;

  /// No description provided for @commonCopy.
  ///
  /// In de, this message translates to:
  /// **'Kopieren'**
  String get commonCopy;

  /// No description provided for @commonCopied.
  ///
  /// In de, this message translates to:
  /// **'Kopiert'**
  String get commonCopied;

  /// No description provided for @commonEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts da'**
  String get commonEmptyTitle;

  /// No description provided for @commonEmptySubtitle.
  ///
  /// In de, this message translates to:
  /// **'Sobald es neue Inhalte gibt, erscheinen sie hier.'**
  String get commonEmptySubtitle;

  /// No description provided for @commonErrorTitle.
  ///
  /// In de, this message translates to:
  /// **'Etwas ist schiefgelaufen'**
  String get commonErrorTitle;

  /// No description provided for @commonErrorGeneric.
  ///
  /// In de, this message translates to:
  /// **'Bitte versuche es gleich noch einmal.'**
  String get commonErrorGeneric;

  /// No description provided for @commonPhaseBadge.
  ///
  /// In de, this message translates to:
  /// **'Phase {phase}'**
  String commonPhaseBadge(int phase);

  /// No description provided for @errorNetwork.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung möglich. Bitte prüfe dein Internet.'**
  String get errorNetwork;

  /// No description provided for @errorUnauthorized.
  ///
  /// In de, this message translates to:
  /// **'Bitte melde dich erneut an.'**
  String get errorUnauthorized;

  /// No description provided for @errorForbidden.
  ///
  /// In de, this message translates to:
  /// **'Du hast keine Berechtigung für diese Aktion.'**
  String get errorForbidden;

  /// No description provided for @errorGroupFull.
  ///
  /// In de, this message translates to:
  /// **'Diese Gruppe ist voll (maximal 10 Mitglieder).'**
  String get errorGroupFull;

  /// No description provided for @errorInviteInvalid.
  ///
  /// In de, this message translates to:
  /// **'Dieser Einladungscode ist ungültig, abgelaufen oder wurde widerrufen.'**
  String get errorInviteInvalid;

  /// No description provided for @errorLastAdmin.
  ///
  /// In de, this message translates to:
  /// **'Als einziger Admin musst du zuerst ein anderes Mitglied zum Admin ernennen.'**
  String get errorLastAdmin;

  /// No description provided for @authLoginTitle.
  ///
  /// In de, this message translates to:
  /// **'Anmelden'**
  String get authLoginTitle;

  /// No description provided for @authLoginSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Schön, dass du wieder da bist.'**
  String get authLoginSubtitle;

  /// No description provided for @authRegisterTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto erstellen'**
  String get authRegisterTitle;

  /// No description provided for @authRegisterSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Starte mit deiner privaten Gruppe bei KAFU.'**
  String get authRegisterSubtitle;

  /// No description provided for @authForgotPasswordTitle.
  ///
  /// In de, this message translates to:
  /// **'Passwort zurücksetzen'**
  String get authForgotPasswordTitle;

  /// No description provided for @authForgotPasswordSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Gib deine E-Mail-Adresse ein. Wir senden dir einen Link zum Zurücksetzen.'**
  String get authForgotPasswordSubtitle;

  /// No description provided for @authResetLinkSent.
  ///
  /// In de, this message translates to:
  /// **'Falls für diese E-Mail-Adresse ein Konto existiert, haben wir dir einen Link zum Zurücksetzen gesendet.'**
  String get authResetLinkSent;

  /// No description provided for @authEmailLabel.
  ///
  /// In de, this message translates to:
  /// **'E-Mail'**
  String get authEmailLabel;

  /// No description provided for @authPasswordLabel.
  ///
  /// In de, this message translates to:
  /// **'Passwort'**
  String get authPasswordLabel;

  /// No description provided for @authPasswordConfirmLabel.
  ///
  /// In de, this message translates to:
  /// **'Passwort bestätigen'**
  String get authPasswordConfirmLabel;

  /// No description provided for @authShowPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort anzeigen'**
  String get authShowPassword;

  /// No description provided for @authHidePassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort verbergen'**
  String get authHidePassword;

  /// No description provided for @authLoginButton.
  ///
  /// In de, this message translates to:
  /// **'Anmelden'**
  String get authLoginButton;

  /// No description provided for @authRegisterButton.
  ///
  /// In de, this message translates to:
  /// **'Registrieren'**
  String get authRegisterButton;

  /// No description provided for @authSendResetLink.
  ///
  /// In de, this message translates to:
  /// **'Link senden'**
  String get authSendResetLink;

  /// No description provided for @authForgotPasswordAction.
  ///
  /// In de, this message translates to:
  /// **'Passwort vergessen?'**
  String get authForgotPasswordAction;

  /// No description provided for @authNoAccountAction.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Konto? Registrieren'**
  String get authNoAccountAction;

  /// No description provided for @authHasAccountAction.
  ///
  /// In de, this message translates to:
  /// **'Bereits ein Konto? Anmelden'**
  String get authHasAccountAction;

  /// No description provided for @authBackToLogin.
  ///
  /// In de, this message translates to:
  /// **'Zurück zur Anmeldung'**
  String get authBackToLogin;

  /// No description provided for @validationEmailRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib deine E-Mail-Adresse ein.'**
  String get validationEmailRequired;

  /// No description provided for @validationEmailInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib eine gültige E-Mail-Adresse ein.'**
  String get validationEmailInvalid;

  /// No description provided for @validationPasswordRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib dein Passwort ein.'**
  String get validationPasswordRequired;

  /// No description provided for @validationNewPasswordRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib ein Passwort ein.'**
  String get validationNewPasswordRequired;

  /// No description provided for @validationPasswordMinLength.
  ///
  /// In de, this message translates to:
  /// **'Das Passwort muss mindestens {min} Zeichen lang sein.'**
  String validationPasswordMinLength(int min);

  /// No description provided for @validationPasswordConfirmRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte bestätige dein Passwort.'**
  String get validationPasswordConfirmRequired;

  /// No description provided for @validationPasswordMismatch.
  ///
  /// In de, this message translates to:
  /// **'Die Passwörter stimmen nicht überein.'**
  String get validationPasswordMismatch;

  /// No description provided for @validationCurrentPasswordRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib dein aktuelles Passwort ein.'**
  String get validationCurrentPasswordRequired;

  /// No description provided for @validationSettingsNewPasswordRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib ein neues Passwort ein.'**
  String get validationSettingsNewPasswordRequired;

  /// No description provided for @validationSettingsNewPasswordMinLength.
  ///
  /// In de, this message translates to:
  /// **'Das neue Passwort muss mindestens {min} Zeichen lang sein.'**
  String validationSettingsNewPasswordMinLength(int min);

  /// No description provided for @validationSettingsNewPasswordSame.
  ///
  /// In de, this message translates to:
  /// **'Das neue Passwort muss sich vom aktuellen unterscheiden.'**
  String get validationSettingsNewPasswordSame;

  /// No description provided for @validationSettingsPasswordConfirmRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte bestätige dein neues Passwort.'**
  String get validationSettingsPasswordConfirmRequired;

  /// No description provided for @validationDisplayNameRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib einen Anzeigenamen ein.'**
  String get validationDisplayNameRequired;

  /// No description provided for @validationDisplayNameMaxLength.
  ///
  /// In de, this message translates to:
  /// **'Der Anzeigename darf maximal {max} Zeichen lang sein.'**
  String validationDisplayNameMaxLength(int max);

  /// No description provided for @validationUsernameMinLength.
  ///
  /// In de, this message translates to:
  /// **'Der Benutzername muss mindestens {min} Zeichen lang sein.'**
  String validationUsernameMinLength(int min);

  /// No description provided for @validationUsernameMaxLength.
  ///
  /// In de, this message translates to:
  /// **'Der Benutzername darf maximal {max} Zeichen lang sein.'**
  String validationUsernameMaxLength(int max);

  /// No description provided for @validationUsernameChars.
  ///
  /// In de, this message translates to:
  /// **'Erlaubt sind Buchstaben, Zahlen sowie . _ - ohne Leerzeichen.'**
  String get validationUsernameChars;

  /// No description provided for @validationGroupNameRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib einen Gruppennamen ein.'**
  String get validationGroupNameRequired;

  /// No description provided for @validationGroupNameMaxLength.
  ///
  /// In de, this message translates to:
  /// **'Der Gruppenname darf maximal {max} Zeichen lang sein.'**
  String validationGroupNameMaxLength(int max);

  /// No description provided for @profileSetupTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil einrichten'**
  String get profileSetupTitle;

  /// No description provided for @profileSetupSubtitle.
  ///
  /// In de, this message translates to:
  /// **'So sehen dich die anderen in deiner Gruppe.'**
  String get profileSetupSubtitle;

  /// No description provided for @profileUsernameLabel.
  ///
  /// In de, this message translates to:
  /// **'Benutzername'**
  String get profileUsernameLabel;

  /// No description provided for @profileDisplayNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Anzeigename'**
  String get profileDisplayNameLabel;

  /// No description provided for @profileBirthdayLabel.
  ///
  /// In de, this message translates to:
  /// **'Geburtstag (optional)'**
  String get profileBirthdayLabel;

  /// No description provided for @profileBirthdayUnset.
  ///
  /// In de, this message translates to:
  /// **'Nicht festgelegt'**
  String get profileBirthdayUnset;

  /// No description provided for @profilePickAvatar.
  ///
  /// In de, this message translates to:
  /// **'Profilbild wählen'**
  String get profilePickAvatar;

  /// No description provided for @profileSaveButton.
  ///
  /// In de, this message translates to:
  /// **'Profil speichern'**
  String get profileSaveButton;

  /// No description provided for @profileSavedMessage.
  ///
  /// In de, this message translates to:
  /// **'Profil wurde gespeichert.'**
  String get profileSavedMessage;

  /// No description provided for @groupGateTitle.
  ///
  /// In de, this message translates to:
  /// **'Deine KAFU-Gruppe'**
  String get groupGateTitle;

  /// No description provided for @groupGateSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Erstelle eine neue private Gruppe für bis zu 10 Freunde oder tritt per Einladungscode bei.'**
  String get groupGateSubtitle;

  /// No description provided for @groupCreateTitle.
  ///
  /// In de, this message translates to:
  /// **'Gruppe erstellen'**
  String get groupCreateTitle;

  /// No description provided for @groupCreateSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Lege Namen und optionales Bild für eure Gruppe fest.'**
  String get groupCreateSubtitle;

  /// No description provided for @groupCreateAction.
  ///
  /// In de, this message translates to:
  /// **'Neue Gruppe erstellen'**
  String get groupCreateAction;

  /// No description provided for @groupJoinTitle.
  ///
  /// In de, this message translates to:
  /// **'Gruppe beitreten'**
  String get groupJoinTitle;

  /// No description provided for @groupJoinSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Gib den Einladungscode ein, den dir ein Admin geschickt hat.'**
  String get groupJoinSubtitle;

  /// No description provided for @groupJoinAction.
  ///
  /// In de, this message translates to:
  /// **'Per Einladungscode beitreten'**
  String get groupJoinAction;

  /// No description provided for @groupNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Gruppenname'**
  String get groupNameLabel;

  /// No description provided for @groupPhotoLabel.
  ///
  /// In de, this message translates to:
  /// **'Gruppenbild (optional)'**
  String get groupPhotoLabel;

  /// No description provided for @groupInviteCodeLabel.
  ///
  /// In de, this message translates to:
  /// **'Einladungscode'**
  String get groupInviteCodeLabel;

  /// No description provided for @groupInviteCodeHint.
  ///
  /// In de, this message translates to:
  /// **'Code oder Einladungslink'**
  String get groupInviteCodeHint;

  /// No description provided for @groupInviteRuleHint.
  ///
  /// In de, this message translates to:
  /// **'Einladungscodes sind 7 Tage gültig. Maximal 10 Mitglieder pro Gruppe.'**
  String get groupInviteRuleHint;

  /// No description provided for @groupManagementTitle.
  ///
  /// In de, this message translates to:
  /// **'Gruppenverwaltung'**
  String get groupManagementTitle;

  /// No description provided for @groupMembersTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder'**
  String get groupMembersTitle;

  /// No description provided for @groupMemberCount.
  ///
  /// In de, this message translates to:
  /// **'{count} von {max} Mitgliedern'**
  String groupMemberCount(int count, int max);

  /// No description provided for @groupMemberSelfLabel.
  ///
  /// In de, this message translates to:
  /// **'{name} (Du)'**
  String groupMemberSelfLabel(String name);

  /// No description provided for @groupInvitationsTitle.
  ///
  /// In de, this message translates to:
  /// **'Einladungen'**
  String get groupInvitationsTitle;

  /// No description provided for @groupInvitationsEmptySubtitle.
  ///
  /// In de, this message translates to:
  /// **'Erstelle einen Einladungscode, um Freunde in eure Gruppe einzuladen.'**
  String get groupInvitationsEmptySubtitle;

  /// No description provided for @groupCreateInvitation.
  ///
  /// In de, this message translates to:
  /// **'Einladungscode erstellen'**
  String get groupCreateInvitation;

  /// No description provided for @groupRevokeInvitation.
  ///
  /// In de, this message translates to:
  /// **'Widerrufen'**
  String get groupRevokeInvitation;

  /// No description provided for @groupInviteValidUntil.
  ///
  /// In de, this message translates to:
  /// **'Gültig bis {date}'**
  String groupInviteValidUntil(String date);

  /// No description provided for @groupInviteStatusActive.
  ///
  /// In de, this message translates to:
  /// **'Aktiv'**
  String get groupInviteStatusActive;

  /// No description provided for @groupInviteStatusExpired.
  ///
  /// In de, this message translates to:
  /// **'Abgelaufen'**
  String get groupInviteStatusExpired;

  /// No description provided for @groupInviteStatusRevoked.
  ///
  /// In de, this message translates to:
  /// **'Widerrufen'**
  String get groupInviteStatusRevoked;

  /// No description provided for @groupInviteRevokeConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Dieser Einladungscode wird sofort ungültig und kann nicht mehr für den Beitritt genutzt werden.'**
  String get groupInviteRevokeConfirmBody;

  /// No description provided for @groupRoleAdmin.
  ///
  /// In de, this message translates to:
  /// **'Admin'**
  String get groupRoleAdmin;

  /// No description provided for @groupRoleMember.
  ///
  /// In de, this message translates to:
  /// **'Mitglied'**
  String get groupRoleMember;

  /// No description provided for @groupPromoteAdmin.
  ///
  /// In de, this message translates to:
  /// **'Zum Admin ernennen'**
  String get groupPromoteAdmin;

  /// No description provided for @groupPromoteConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'{name} erhält Admin-Rechte und kann Einladungen, Gruppendaten und Mitglieder verwalten.'**
  String groupPromoteConfirmBody(String name);

  /// No description provided for @groupDemoteAdmin.
  ///
  /// In de, this message translates to:
  /// **'Admin-Rechte entfernen'**
  String get groupDemoteAdmin;

  /// No description provided for @groupDemoteConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'{name} wird wieder zu einem regulären Mitglied herabgestuft.'**
  String groupDemoteConfirmBody(String name);

  /// No description provided for @groupRemoveMember.
  ///
  /// In de, this message translates to:
  /// **'Mitglied entfernen'**
  String get groupRemoveMember;

  /// No description provided for @groupRemoveConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'{name} wird aus dieser Gruppe entfernt und verliert sofort den Zugriff auf Gruppendaten.'**
  String groupRemoveConfirmBody(String name);

  /// No description provided for @groupLeaveAction.
  ///
  /// In de, this message translates to:
  /// **'Gruppe verlassen'**
  String get groupLeaveAction;

  /// No description provided for @groupLeaveSoleMemberBody.
  ///
  /// In de, this message translates to:
  /// **'Du bist das einzige Mitglied dieser Gruppe. Wenn du sie verlässt, wird die Gruppe dauerhaft gelöscht.'**
  String get groupLeaveSoleMemberBody;

  /// No description provided for @groupLeaveLastAdminExtra.
  ///
  /// In de, this message translates to:
  /// **'Bist du hingegen das einzige Mitglied, wird die Gruppe beim Verlassen gelöscht.'**
  String get groupLeaveLastAdminExtra;

  /// No description provided for @groupLeaveConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Möchtest du diese Gruppe wirklich verlassen? Du kannst danach nur mit einem neuen Einladungscode wieder beitreten.'**
  String get groupLeaveConfirmBody;

  /// No description provided for @groupLeaveRuleHint.
  ///
  /// In de, this message translates to:
  /// **'Als letzter Admin musst du zuerst einen Nachfolger ernennen, wenn noch weitere Mitglieder in der Gruppe sind. Bist du allein, wird die Gruppe gelöscht.'**
  String get groupLeaveRuleHint;

  /// No description provided for @settingsTitle.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get settingsTitle;

  /// No description provided for @settingsProfileTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil bearbeiten'**
  String get settingsProfileTitle;

  /// No description provided for @settingsPasswordTitle.
  ///
  /// In de, this message translates to:
  /// **'Passwort ändern'**
  String get settingsPasswordTitle;

  /// No description provided for @settingsPasswordChangedMessage.
  ///
  /// In de, this message translates to:
  /// **'Dein Passwort wurde erfolgreich geändert.'**
  String get settingsPasswordChangedMessage;

  /// No description provided for @settingsCurrentPasswordLabel.
  ///
  /// In de, this message translates to:
  /// **'Aktuelles Passwort'**
  String get settingsCurrentPasswordLabel;

  /// No description provided for @settingsNewPasswordLabel.
  ///
  /// In de, this message translates to:
  /// **'Neues Passwort'**
  String get settingsNewPasswordLabel;

  /// No description provided for @settingsPrivacyTitle.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz'**
  String get settingsPrivacyTitle;

  /// No description provided for @settingsPrivacySubtitle.
  ///
  /// In de, this message translates to:
  /// **'EU-Datenverarbeitung (europe-west3), Datenminimierung und Löschrechte.'**
  String get settingsPrivacySubtitle;

  /// No description provided for @settingsPrivacyDraftBody.
  ///
  /// In de, this message translates to:
  /// **'Erstfassung (Phase 1): KAFU speichert nur notwendige Konto- und Profildaten in der EU-Region europe-west3. Du kannst dein Konto jederzeit hier löschen; die finale Datenschutzerklärung folgt vor dem Release.'**
  String get settingsPrivacyDraftBody;

  /// No description provided for @settingsMembersTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitgliederverwaltung'**
  String get settingsMembersTitle;

  /// No description provided for @settingsLogoutAction.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get settingsLogoutAction;

  /// No description provided for @settingsDeleteAccountAction.
  ///
  /// In de, this message translates to:
  /// **'Account löschen'**
  String get settingsDeleteAccountAction;

  /// No description provided for @settingsDeleteAccountWarning.
  ///
  /// In de, this message translates to:
  /// **'Deine persönlichen Daten und eigenen Medien werden entfernt. Nachrichten und Ausgaben bleiben anonymisiert erhalten, damit Verläufe und Salden stimmen.'**
  String get settingsDeleteAccountWarning;

  /// No description provided for @homeGreeting.
  ///
  /// In de, this message translates to:
  /// **'Hallo, {name}'**
  String homeGreeting(String name);

  /// No description provided for @homePhase1Title.
  ///
  /// In de, this message translates to:
  /// **'Gruppe ist startklar'**
  String get homePhase1Title;

  /// No description provided for @homePhase1Body.
  ///
  /// In de, this message translates to:
  /// **'Der Live-Aktivitätsfeed, das nächste Event, neueste Nachrichten und Schnellaktionen werden in Phase 2 freigeschaltet.'**
  String get homePhase1Body;

  /// No description provided for @chatPhase2Title.
  ///
  /// In de, this message translates to:
  /// **'Chat kommt in Phase 2'**
  String get chatPhase2Title;

  /// No description provided for @chatPhase2Body.
  ///
  /// In de, this message translates to:
  /// **'Gruppenchat, private Einzelchats, Medien und Live-Umfragen folgen im nächsten Ausbauschritt.'**
  String get chatPhase2Body;

  /// No description provided for @eventsPhase2Title.
  ///
  /// In de, this message translates to:
  /// **'Events kommen in Phase 2'**
  String get eventsPhase2Title;

  /// No description provided for @eventsPhase2Body.
  ///
  /// In de, this message translates to:
  /// **'Gemeinsame Treffen, Zu- und Absagen, Kommentare und der Gruppenkalender folgen in Phase 2.'**
  String get eventsPhase2Body;

  /// No description provided for @footballPhase3Title.
  ///
  /// In de, this message translates to:
  /// **'Fußball & Tippspiel kommen in Phase 3'**
  String get footballPhase3Title;

  /// No description provided for @footballPhase3Body.
  ///
  /// In de, this message translates to:
  /// **'Spielplan, Tippspiel bis zum Anpfiff, Ranglisten und Challenges werden in Phase 3 ergänzt.'**
  String get footballPhase3Body;

  /// No description provided for @kafuOverviewTitle.
  ///
  /// In de, this message translates to:
  /// **'KAFU-Bereich'**
  String get kafuOverviewTitle;

  /// No description provided for @kafuOverviewBody.
  ///
  /// In de, this message translates to:
  /// **'Verwalte hier deine Gruppe. Erinnerungsalbum, Geburtstage, Statistiken und die KAFU-Kasse folgen in Phase 4.'**
  String get kafuOverviewBody;

  /// No description provided for @kafuOpenGroupManagement.
  ///
  /// In de, this message translates to:
  /// **'Gruppenverwaltung öffnen'**
  String get kafuOpenGroupManagement;

  /// No description provided for @kafuModuleExpenses.
  ///
  /// In de, this message translates to:
  /// **'KAFU-Kasse'**
  String get kafuModuleExpenses;

  /// No description provided for @kafuModuleAlbum.
  ///
  /// In de, this message translates to:
  /// **'Erinnerungsalbum'**
  String get kafuModuleAlbum;

  /// No description provided for @kafuModuleBirthdays.
  ///
  /// In de, this message translates to:
  /// **'Geburtstage'**
  String get kafuModuleBirthdays;

  /// No description provided for @kafuModuleStats.
  ///
  /// In de, this message translates to:
  /// **'Statistiken'**
  String get kafuModuleStats;

  /// No description provided for @wave1RouteNoticeTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto- & Gruppen-Anbindung in Arbeit'**
  String get wave1RouteNoticeTitle;

  /// No description provided for @wave1RouteNoticeBody.
  ///
  /// In de, this message translates to:
  /// **'Diese Ansicht ist das vorbereitete Grundgerüst aus Phase 1 (Fundament) und wird im nächsten Schritt mit Firebase Auth und Cloud Functions verbunden.'**
  String get wave1RouteNoticeBody;

  /// No description provided for @homeMembersCount.
  ///
  /// In de, this message translates to:
  /// **'{count} Mitglieder'**
  String homeMembersCount(int count);

  /// No description provided for @homeQuickActionsTitle.
  ///
  /// In de, this message translates to:
  /// **'Schnellaktionen'**
  String get homeQuickActionsTitle;

  /// No description provided for @homeQuickActionCreateEvent.
  ///
  /// In de, this message translates to:
  /// **'Treffen erstellen'**
  String get homeQuickActionCreateEvent;

  /// No description provided for @homeQuickActionWriteMessage.
  ///
  /// In de, this message translates to:
  /// **'Nachricht schreiben'**
  String get homeQuickActionWriteMessage;

  /// No description provided for @homeNextEventTitle.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Event'**
  String get homeNextEventTitle;

  /// No description provided for @homeNextEventEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Kein Event geplant'**
  String get homeNextEventEmptyTitle;

  /// No description provided for @homeNextEventEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Erstelle das nächste Treffen für eure Gruppe.'**
  String get homeNextEventEmptyBody;

  /// No description provided for @homeNextEventOpenAction.
  ///
  /// In de, this message translates to:
  /// **'Details ansehen'**
  String get homeNextEventOpenAction;

  /// No description provided for @homeLatestMessagesTitle.
  ///
  /// In de, this message translates to:
  /// **'Neueste Nachrichten'**
  String get homeLatestMessagesTitle;

  /// No description provided for @homeLatestMessagesEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Nachrichten'**
  String get homeLatestMessagesEmptyTitle;

  /// No description provided for @homeLatestMessagesEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Schreibe die erste Nachricht im Gruppenchat.'**
  String get homeLatestMessagesEmptyBody;

  /// No description provided for @homeOpenGroupChatAction.
  ///
  /// In de, this message translates to:
  /// **'Gruppenchat öffnen'**
  String get homeOpenGroupChatAction;

  /// No description provided for @homeOpenPollsTitle.
  ///
  /// In de, this message translates to:
  /// **'Offene Umfragen'**
  String get homeOpenPollsTitle;

  /// No description provided for @homeOpenPollsEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine offenen Umfragen'**
  String get homeOpenPollsEmptyTitle;

  /// No description provided for @homeOpenPollsEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Starte im Chat eine Umfrage, wenn ihr etwas abstimmen wollt.'**
  String get homeOpenPollsEmptyBody;

  /// No description provided for @homeActivityFeedTitle.
  ///
  /// In de, this message translates to:
  /// **'Aktivitäten'**
  String get homeActivityFeedTitle;

  /// No description provided for @homeActivityFeedEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Aktivitäten'**
  String get homeActivityFeedEmptyTitle;

  /// No description provided for @homeActivityFeedEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Neue Events, Zusagen, Umfragen, Medien und Tipps erscheinen hier automatisch.'**
  String get homeActivityFeedEmptyBody;

  /// No description provided for @homeActivityLoadMore.
  ///
  /// In de, this message translates to:
  /// **'Ältere Aktivitäten laden'**
  String get homeActivityLoadMore;

  /// No description provided for @homeActivityPredictionLabel.
  ///
  /// In de, this message translates to:
  /// **'Tipp abgegeben'**
  String get homeActivityPredictionLabel;

  /// No description provided for @homeActivityFootballResultLabel.
  ///
  /// In de, this message translates to:
  /// **'Spiel ausgewertet'**
  String get homeActivityFootballResultLabel;

  /// No description provided for @homePhase3PreviewNote.
  ///
  /// In de, this message translates to:
  /// **'Restaurant-Voting und Fußball-Tippspiel folgen in Phase 3.'**
  String get homePhase3PreviewNote;

  /// No description provided for @chatTitle.
  ///
  /// In de, this message translates to:
  /// **'Chat'**
  String get chatTitle;

  /// No description provided for @chatGroupSectionTitle.
  ///
  /// In de, this message translates to:
  /// **'Gruppenchat'**
  String get chatGroupSectionTitle;

  /// No description provided for @chatGroupMainTitle.
  ///
  /// In de, this message translates to:
  /// **'Gruppenchat'**
  String get chatGroupMainTitle;

  /// No description provided for @chatGroupMainSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Alle Mitglieder deiner Gruppe'**
  String get chatGroupMainSubtitle;

  /// No description provided for @chatPrivateSectionTitle.
  ///
  /// In de, this message translates to:
  /// **'Private Chats'**
  String get chatPrivateSectionTitle;

  /// No description provided for @chatPrivateEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine privaten Chats'**
  String get chatPrivateEmptyTitle;

  /// No description provided for @chatPrivateEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Starte einen 1:1-Chat mit einem Gruppenmitglied.'**
  String get chatPrivateEmptyBody;

  /// No description provided for @chatStartPrivateAction.
  ///
  /// In de, this message translates to:
  /// **'Neuer Privatchat'**
  String get chatStartPrivateAction;

  /// No description provided for @chatStartPrivateTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglied auswählen'**
  String get chatStartPrivateTitle;

  /// No description provided for @chatStartPrivateEmpty.
  ///
  /// In de, this message translates to:
  /// **'Es sind noch keine weiteren Mitglieder in der Gruppe.'**
  String get chatStartPrivateEmpty;

  /// No description provided for @chatNoMessagesYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Nachrichten'**
  String get chatNoMessagesYet;

  /// No description provided for @chatMessageInputHint.
  ///
  /// In de, this message translates to:
  /// **'Nachricht schreiben…'**
  String get chatMessageInputHint;

  /// No description provided for @chatSendAction.
  ///
  /// In de, this message translates to:
  /// **'Senden'**
  String get chatSendAction;

  /// No description provided for @chatAttachMediaAction.
  ///
  /// In de, this message translates to:
  /// **'Medien oder Umfrage hinzufügen'**
  String get chatAttachMediaAction;

  /// No description provided for @chatAttachImageGallery.
  ///
  /// In de, this message translates to:
  /// **'Bild aus Galerie'**
  String get chatAttachImageGallery;

  /// No description provided for @chatAttachImageCamera.
  ///
  /// In de, this message translates to:
  /// **'Foto aufnehmen'**
  String get chatAttachImageCamera;

  /// No description provided for @chatAttachVideoGallery.
  ///
  /// In de, this message translates to:
  /// **'Video aus Galerie'**
  String get chatAttachVideoGallery;

  /// No description provided for @chatRecordVoiceAction.
  ///
  /// In de, this message translates to:
  /// **'Sprachnachricht aufnehmen'**
  String get chatRecordVoiceAction;

  /// No description provided for @chatStopRecordingAction.
  ///
  /// In de, this message translates to:
  /// **'Aufnahme senden'**
  String get chatStopRecordingAction;

  /// No description provided for @chatCancelRecordingAction.
  ///
  /// In de, this message translates to:
  /// **'Aufnahme abbrechen'**
  String get chatCancelRecordingAction;

  /// No description provided for @chatRecordingLabel.
  ///
  /// In de, this message translates to:
  /// **'Aufnahme läuft ({duration})'**
  String chatRecordingLabel(String duration);

  /// No description provided for @chatCreatePollAction.
  ///
  /// In de, this message translates to:
  /// **'Umfrage erstellen'**
  String get chatCreatePollAction;

  /// No description provided for @chatLoadOlderAction.
  ///
  /// In de, this message translates to:
  /// **'Ältere Nachrichten laden'**
  String get chatLoadOlderAction;

  /// No description provided for @chatLoadingOlder.
  ///
  /// In de, this message translates to:
  /// **'Ältere Nachrichten werden geladen…'**
  String get chatLoadingOlder;

  /// No description provided for @chatEmptyRoomTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Nachrichten'**
  String get chatEmptyRoomTitle;

  /// No description provided for @chatEmptyRoomBody.
  ///
  /// In de, this message translates to:
  /// **'Schreibe eine Nachricht, teile Medien oder starte eine Umfrage.'**
  String get chatEmptyRoomBody;

  /// No description provided for @chatMessageSending.
  ///
  /// In de, this message translates to:
  /// **'Wird gesendet…'**
  String get chatMessageSending;

  /// No description provided for @chatMessageFailed.
  ///
  /// In de, this message translates to:
  /// **'Senden fehlgeschlagen'**
  String get chatMessageFailed;

  /// No description provided for @chatMessageRetryAction.
  ///
  /// In de, this message translates to:
  /// **'Erneut senden'**
  String get chatMessageRetryAction;

  /// No description provided for @chatMessageDiscardAction.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get chatMessageDiscardAction;

  /// No description provided for @chatMessageEdited.
  ///
  /// In de, this message translates to:
  /// **'Bearbeitet'**
  String get chatMessageEdited;

  /// No description provided for @chatMessageDeleted.
  ///
  /// In de, this message translates to:
  /// **'Diese Nachricht wurde gelöscht.'**
  String get chatMessageDeleted;

  /// No description provided for @chatMessageAnonymizedAuthor.
  ///
  /// In de, this message translates to:
  /// **'Gelöschtes Mitglied'**
  String get chatMessageAnonymizedAuthor;

  /// No description provided for @chatMessagePinnedBanner.
  ///
  /// In de, this message translates to:
  /// **'Angepinnte Nachricht'**
  String get chatMessagePinnedBanner;

  /// No description provided for @chatMessagePinAction.
  ///
  /// In de, this message translates to:
  /// **'Anpinnen'**
  String get chatMessagePinAction;

  /// No description provided for @chatMessageUnpinAction.
  ///
  /// In de, this message translates to:
  /// **'Lösen'**
  String get chatMessageUnpinAction;

  /// No description provided for @chatMessageReplyAction.
  ///
  /// In de, this message translates to:
  /// **'Antworten'**
  String get chatMessageReplyAction;

  /// No description provided for @chatMessageEditAction.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get chatMessageEditAction;

  /// No description provided for @chatMessageDeleteAction.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get chatMessageDeleteAction;

  /// No description provided for @chatMessageDeleteConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'Nachricht löschen?'**
  String get chatMessageDeleteConfirmTitle;

  /// No description provided for @chatMessageDeleteConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Der Inhalt dieser Nachricht wird für alle Teilnehmer entfernt.'**
  String get chatMessageDeleteConfirmBody;

  /// No description provided for @chatMessageReactAction.
  ///
  /// In de, this message translates to:
  /// **'Reagieren'**
  String get chatMessageReactAction;

  /// No description provided for @chatReplyingTo.
  ///
  /// In de, this message translates to:
  /// **'Antwort an {name}'**
  String chatReplyingTo(String name);

  /// No description provided for @chatEditingMessage.
  ///
  /// In de, this message translates to:
  /// **'Nachricht bearbeiten'**
  String get chatEditingMessage;

  /// No description provided for @chatReadByCount.
  ///
  /// In de, this message translates to:
  /// **'Gelesen von {count}'**
  String chatReadByCount(int count);

  /// No description provided for @chatReadStatusSent.
  ///
  /// In de, this message translates to:
  /// **'Gesendet'**
  String get chatReadStatusSent;

  /// No description provided for @chatMediaImageLabel.
  ///
  /// In de, this message translates to:
  /// **'Bild'**
  String get chatMediaImageLabel;

  /// No description provided for @chatMediaVideoLabel.
  ///
  /// In de, this message translates to:
  /// **'Video'**
  String get chatMediaVideoLabel;

  /// No description provided for @chatMediaAudioLabel.
  ///
  /// In de, this message translates to:
  /// **'Sprachnachricht'**
  String get chatMediaAudioLabel;

  /// No description provided for @chatVideoOpenAction.
  ///
  /// In de, this message translates to:
  /// **'Video abspielen'**
  String get chatVideoOpenAction;

  /// No description provided for @chatAudioPlayAction.
  ///
  /// In de, this message translates to:
  /// **'Abspielen'**
  String get chatAudioPlayAction;

  /// No description provided for @chatAudioPauseAction.
  ///
  /// In de, this message translates to:
  /// **'Pausieren'**
  String get chatAudioPauseAction;

  /// No description provided for @pollTitle.
  ///
  /// In de, this message translates to:
  /// **'Umfrage'**
  String get pollTitle;

  /// No description provided for @pollCreateTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue Umfrage'**
  String get pollCreateTitle;

  /// No description provided for @pollQuestionLabel.
  ///
  /// In de, this message translates to:
  /// **'Frage'**
  String get pollQuestionLabel;

  /// No description provided for @pollQuestionHint.
  ///
  /// In de, this message translates to:
  /// **'Wohin geht es am Wochenende?'**
  String get pollQuestionHint;

  /// No description provided for @pollOptionsLabel.
  ///
  /// In de, this message translates to:
  /// **'Antwortmöglichkeiten'**
  String get pollOptionsLabel;

  /// No description provided for @pollOptionHint.
  ///
  /// In de, this message translates to:
  /// **'Option {number}'**
  String pollOptionHint(int number);

  /// No description provided for @pollAddOptionAction.
  ///
  /// In de, this message translates to:
  /// **'Option hinzufügen'**
  String get pollAddOptionAction;

  /// No description provided for @pollRemoveOptionAction.
  ///
  /// In de, this message translates to:
  /// **'Option entfernen'**
  String get pollRemoveOptionAction;

  /// No description provided for @pollCreateSubmit.
  ///
  /// In de, this message translates to:
  /// **'Umfrage senden'**
  String get pollCreateSubmit;

  /// No description provided for @pollClosedBadge.
  ///
  /// In de, this message translates to:
  /// **'Beendet'**
  String get pollClosedBadge;

  /// No description provided for @pollOpenBadge.
  ///
  /// In de, this message translates to:
  /// **'Offen'**
  String get pollOpenBadge;

  /// No description provided for @pollCloseAction.
  ///
  /// In de, this message translates to:
  /// **'Umfrage beenden'**
  String get pollCloseAction;

  /// No description provided for @pollCloseConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Beenden können keine Stimmen mehr abgegeben oder geändert werden.'**
  String get pollCloseConfirmBody;

  /// No description provided for @pollVoteCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Keine Stimmen} =1{1 Stimme} other{{count} Stimmen}}'**
  String pollVoteCount(int count);

  /// No description provided for @pollYourVoteBadge.
  ///
  /// In de, this message translates to:
  /// **'Deine Stimme'**
  String get pollYourVoteBadge;

  /// No description provided for @pollChangeVoteHint.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf eine Option, um deine Stimme abzugeben oder zu ändern.'**
  String get pollChangeVoteHint;

  /// No description provided for @eventsTitle.
  ///
  /// In de, this message translates to:
  /// **'Events'**
  String get eventsTitle;

  /// No description provided for @eventsTabUpcoming.
  ///
  /// In de, this message translates to:
  /// **'Anstehend'**
  String get eventsTabUpcoming;

  /// No description provided for @eventsTabCalendar.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get eventsTabCalendar;

  /// No description provided for @eventsTabPast.
  ///
  /// In de, this message translates to:
  /// **'Vergangen'**
  String get eventsTabPast;

  /// No description provided for @eventsCreateAction.
  ///
  /// In de, this message translates to:
  /// **'Event erstellen'**
  String get eventsCreateAction;

  /// No description provided for @eventsUpcomingEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine anstehenden Events'**
  String get eventsUpcomingEmptyTitle;

  /// No description provided for @eventsUpcomingEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Plane euer nächstes gemeinsames Treffen.'**
  String get eventsUpcomingEmptyBody;

  /// No description provided for @eventsPastEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine vergangenen Events'**
  String get eventsPastEmptyTitle;

  /// No description provided for @eventsPastEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Abgeschlossene Treffen erscheinen automatisch hier.'**
  String get eventsPastEmptyBody;

  /// No description provided for @eventsCalendarNoEventsForDay.
  ///
  /// In de, this message translates to:
  /// **'Keine Events an diesem Tag.'**
  String get eventsCalendarNoEventsForDay;

  /// No description provided for @eventsFilterAllCategories.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get eventsFilterAllCategories;

  /// No description provided for @eventCategoryDowntown.
  ///
  /// In de, this message translates to:
  /// **'Innenstadt'**
  String get eventCategoryDowntown;

  /// No description provided for @eventCategoryRestaurant.
  ///
  /// In de, this message translates to:
  /// **'Restaurant'**
  String get eventCategoryRestaurant;

  /// No description provided for @eventCategoryBar.
  ///
  /// In de, this message translates to:
  /// **'Bar'**
  String get eventCategoryBar;

  /// No description provided for @eventCategoryClub.
  ///
  /// In de, this message translates to:
  /// **'Club'**
  String get eventCategoryClub;

  /// No description provided for @eventCategoryFootball.
  ///
  /// In de, this message translates to:
  /// **'Fußball schauen'**
  String get eventCategoryFootball;

  /// No description provided for @eventCategoryPrivate.
  ///
  /// In de, this message translates to:
  /// **'Private Veranstaltung'**
  String get eventCategoryPrivate;

  /// No description provided for @eventCategoryOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get eventCategoryOther;

  /// No description provided for @eventCreateTitle.
  ///
  /// In de, this message translates to:
  /// **'Neues Event'**
  String get eventCreateTitle;

  /// No description provided for @eventEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Event bearbeiten'**
  String get eventEditTitle;

  /// No description provided for @eventTitleLabel.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get eventTitleLabel;

  /// No description provided for @eventTitleHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Freitagabend in der Altstadt'**
  String get eventTitleHint;

  /// No description provided for @eventDescriptionLabel.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung (optional)'**
  String get eventDescriptionLabel;

  /// No description provided for @eventDescriptionHint.
  ///
  /// In de, this message translates to:
  /// **'Details, Treffhinweise oder Dresscode'**
  String get eventDescriptionHint;

  /// No description provided for @eventCategoryLabel.
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get eventCategoryLabel;

  /// No description provided for @eventDateLabel.
  ///
  /// In de, this message translates to:
  /// **'Datum'**
  String get eventDateLabel;

  /// No description provided for @eventTimeLabel.
  ///
  /// In de, this message translates to:
  /// **'Uhrzeit'**
  String get eventTimeLabel;

  /// No description provided for @eventLocationLabel.
  ///
  /// In de, this message translates to:
  /// **'Treffpunkt'**
  String get eventLocationLabel;

  /// No description provided for @eventLocationHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Marktplatz oder Bar-Name'**
  String get eventLocationHint;

  /// No description provided for @eventBudgetLabel.
  ///
  /// In de, this message translates to:
  /// **'Budget in € (optional)'**
  String get eventBudgetLabel;

  /// No description provided for @eventBudgetHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. 25,00'**
  String get eventBudgetHint;

  /// No description provided for @eventSaveAction.
  ///
  /// In de, this message translates to:
  /// **'Event speichern'**
  String get eventSaveAction;

  /// No description provided for @eventDeleteAction.
  ///
  /// In de, this message translates to:
  /// **'Event löschen'**
  String get eventDeleteAction;

  /// No description provided for @eventDeleteConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'Event löschen?'**
  String get eventDeleteConfirmTitle;

  /// No description provided for @eventDeleteConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Das Event und zugehörige Erinnerungen werden dauerhaft entfernt.'**
  String get eventDeleteConfirmBody;

  /// No description provided for @eventDetailTitle.
  ///
  /// In de, this message translates to:
  /// **'Event-Details'**
  String get eventDetailTitle;

  /// No description provided for @eventCreatedBy.
  ///
  /// In de, this message translates to:
  /// **'Erstellt von {name}'**
  String eventCreatedBy(String name);

  /// No description provided for @eventBudgetValue.
  ///
  /// In de, this message translates to:
  /// **'Budget: {amount}'**
  String eventBudgetValue(String amount);

  /// No description provided for @eventBudgetNone.
  ///
  /// In de, this message translates to:
  /// **'Kein Budget angegeben'**
  String get eventBudgetNone;

  /// No description provided for @eventRsvpSectionTitle.
  ///
  /// In de, this message translates to:
  /// **'Deine Antwort'**
  String get eventRsvpSectionTitle;

  /// No description provided for @eventRsvpGoing.
  ///
  /// In de, this message translates to:
  /// **'Dabei'**
  String get eventRsvpGoing;

  /// No description provided for @eventRsvpMaybe.
  ///
  /// In de, this message translates to:
  /// **'Vielleicht'**
  String get eventRsvpMaybe;

  /// No description provided for @eventRsvpDeclined.
  ///
  /// In de, this message translates to:
  /// **'Nicht dabei'**
  String get eventRsvpDeclined;

  /// No description provided for @eventParticipantsTitle.
  ///
  /// In de, this message translates to:
  /// **'Teilnehmer'**
  String get eventParticipantsTitle;

  /// No description provided for @eventParticipantsCount.
  ///
  /// In de, this message translates to:
  /// **'{going} dabei · {maybe} vielleicht · {declined} abgesagt'**
  String eventParticipantsCount(int going, int maybe, int declined);

  /// No description provided for @eventParticipantsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Rückmeldungen.'**
  String get eventParticipantsEmpty;

  /// No description provided for @eventCommentsTitle.
  ///
  /// In de, this message translates to:
  /// **'Kommentare'**
  String get eventCommentsTitle;

  /// No description provided for @eventCommentInputHint.
  ///
  /// In de, this message translates to:
  /// **'Kommentar schreiben…'**
  String get eventCommentInputHint;

  /// No description provided for @eventCommentSendAction.
  ///
  /// In de, this message translates to:
  /// **'Kommentar senden'**
  String get eventCommentSendAction;

  /// No description provided for @eventCommentsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Kommentare zu diesem Event.'**
  String get eventCommentsEmpty;

  /// No description provided for @eventCommentDeleteConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Möchtest du diesen Kommentar wirklich löschen?'**
  String get eventCommentDeleteConfirmBody;

  /// No description provided for @eventRemindersTitle.
  ///
  /// In de, this message translates to:
  /// **'Erinnerungen'**
  String get eventRemindersTitle;

  /// No description provided for @eventRemindersScheduleHint.
  ///
  /// In de, this message translates to:
  /// **'Standardmäßig 24 Stunden und 2 Stunden vor Beginn (in deiner Ortszeit angezeigt).'**
  String get eventRemindersScheduleHint;

  /// No description provided for @eventReminder24hLabel.
  ///
  /// In de, this message translates to:
  /// **'24 h vorher: {dateTime}'**
  String eventReminder24hLabel(String dateTime);

  /// No description provided for @eventReminder2hLabel.
  ///
  /// In de, this message translates to:
  /// **'2 h vorher: {dateTime}'**
  String eventReminder2hLabel(String dateTime);

  /// No description provided for @eventRemindersPushPhase3Note.
  ///
  /// In de, this message translates to:
  /// **'Zeiten werden serverseitig synchronisiert; Push-Zustellung wird in Phase 3 aktiviert.'**
  String get eventRemindersPushPhase3Note;

  /// No description provided for @kafuMemberProfileTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitgliederprofil'**
  String get kafuMemberProfileTitle;

  /// No description provided for @kafuMemberJoinedAt.
  ///
  /// In de, this message translates to:
  /// **'Dabei seit {date}'**
  String kafuMemberJoinedAt(String date);

  /// No description provided for @kafuMemberStartPrivateChat.
  ///
  /// In de, this message translates to:
  /// **'Private Nachricht senden'**
  String get kafuMemberStartPrivateChat;

  /// No description provided for @kafuMemberStatsTitle.
  ///
  /// In de, this message translates to:
  /// **'Persönliche Statistiken'**
  String get kafuMemberStatsTitle;

  /// No description provided for @kafuMemberStatsPhase4Body.
  ///
  /// In de, this message translates to:
  /// **'Persönliche Statistiken aus gemeinsamen Events, Uploads, Tippspiel und Aktivitäten folgen in Phase 4 auf Basis echter Gruppendaten.'**
  String get kafuMemberStatsPhase4Body;

  /// No description provided for @kafuMemberNotFound.
  ///
  /// In de, this message translates to:
  /// **'Dieses Mitglied wurde in der Gruppe nicht gefunden.'**
  String get kafuMemberNotFound;

  /// No description provided for @kafuMembersSectionAction.
  ///
  /// In de, this message translates to:
  /// **'Profil ansehen'**
  String get kafuMembersSectionAction;

  /// No description provided for @homeQuickActionProposeRestaurant.
  ///
  /// In de, this message translates to:
  /// **'Restaurant vorschlagen'**
  String get homeQuickActionProposeRestaurant;

  /// No description provided for @homeQuickActionSubmitPrediction.
  ///
  /// In de, this message translates to:
  /// **'Tipp abgeben'**
  String get homeQuickActionSubmitPrediction;

  /// No description provided for @homeUpcomingMatchesTitle.
  ///
  /// In de, this message translates to:
  /// **'Anstehende Spiele'**
  String get homeUpcomingMatchesTitle;

  /// No description provided for @homeUpcomingMatchesEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine anstehenden Spiele'**
  String get homeUpcomingMatchesEmptyTitle;

  /// No description provided for @homeUpcomingMatchesEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Sobald neue Partien verfügbar sind, erscheinen sie hier.'**
  String get homeUpcomingMatchesEmptyBody;

  /// No description provided for @homeOpenFootballAction.
  ///
  /// In de, this message translates to:
  /// **'Zum Tippspiel'**
  String get homeOpenFootballAction;

  /// No description provided for @homeOpenRestaurantsAction.
  ///
  /// In de, this message translates to:
  /// **'Restaurant-Voting'**
  String get homeOpenRestaurantsAction;

  /// No description provided for @homeOpenRestaurantRoundsTitle.
  ///
  /// In de, this message translates to:
  /// **'Offene Restaurant-Runden'**
  String get homeOpenRestaurantRoundsTitle;

  /// No description provided for @homeOpenNotificationsAction.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen öffnen'**
  String get homeOpenNotificationsAction;

  /// No description provided for @restaurantsTitle.
  ///
  /// In de, this message translates to:
  /// **'Restaurant-Voting'**
  String get restaurantsTitle;

  /// No description provided for @restaurantsTabRounds.
  ///
  /// In de, this message translates to:
  /// **'Abstimmungen'**
  String get restaurantsTabRounds;

  /// No description provided for @restaurantsTabProposals.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge'**
  String get restaurantsTabProposals;

  /// No description provided for @restaurantsProposeAction.
  ///
  /// In de, this message translates to:
  /// **'Restaurant vorschlagen'**
  String get restaurantsProposeAction;

  /// No description provided for @restaurantsCreateRoundAction.
  ///
  /// In de, this message translates to:
  /// **'Runde starten'**
  String get restaurantsCreateRoundAction;

  /// No description provided for @restaurantsEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Restaurants vorgeschlagen'**
  String get restaurantsEmptyTitle;

  /// No description provided for @restaurantsEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Schlage das erste Restaurant für eure Gruppe vor.'**
  String get restaurantsEmptyBody;

  /// No description provided for @restaurantsRoundsEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine Abstimmungsrunden'**
  String get restaurantsRoundsEmptyTitle;

  /// No description provided for @restaurantsRoundsEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Starte eine Runde mit mindestens zwei vorgeschlagenen Restaurants.'**
  String get restaurantsRoundsEmptyBody;

  /// No description provided for @restaurantProposeTitle.
  ///
  /// In de, this message translates to:
  /// **'Restaurant vorschlagen'**
  String get restaurantProposeTitle;

  /// No description provided for @restaurantEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Restaurant bearbeiten'**
  String get restaurantEditTitle;

  /// No description provided for @restaurantNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get restaurantNameLabel;

  /// No description provided for @restaurantNameHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Trattoria Da Luigi'**
  String get restaurantNameHint;

  /// No description provided for @restaurantAddressLabel.
  ///
  /// In de, this message translates to:
  /// **'Adresse'**
  String get restaurantAddressLabel;

  /// No description provided for @restaurantAddressHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Hauptstraße 12, 60313 Frankfurt'**
  String get restaurantAddressHint;

  /// No description provided for @restaurantPriceLevelLabel.
  ///
  /// In de, this message translates to:
  /// **'Preisniveau'**
  String get restaurantPriceLevelLabel;

  /// No description provided for @restaurantPriceLevel1.
  ///
  /// In de, this message translates to:
  /// **'€ · Günstig'**
  String get restaurantPriceLevel1;

  /// No description provided for @restaurantPriceLevel2.
  ///
  /// In de, this message translates to:
  /// **'€€ · Mittel'**
  String get restaurantPriceLevel2;

  /// No description provided for @restaurantPriceLevel3.
  ///
  /// In de, this message translates to:
  /// **'€€€ · Gehoben'**
  String get restaurantPriceLevel3;

  /// No description provided for @restaurantPriceLevel4.
  ///
  /// In de, this message translates to:
  /// **'€€€€ · Exklusiv'**
  String get restaurantPriceLevel4;

  /// No description provided for @restaurantNotesLabel.
  ///
  /// In de, this message translates to:
  /// **'Infos & Hinweise (optional)'**
  String get restaurantNotesLabel;

  /// No description provided for @restaurantNotesHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Gute vegane Optionen, Reservierung empfohlen'**
  String get restaurantNotesHint;

  /// No description provided for @restaurantImagesLabel.
  ///
  /// In de, this message translates to:
  /// **'Bilder (optional, max. 5)'**
  String get restaurantImagesLabel;

  /// No description provided for @restaurantAddImageAction.
  ///
  /// In de, this message translates to:
  /// **'Bild hinzufügen'**
  String get restaurantAddImageAction;

  /// No description provided for @restaurantRemoveImageAction.
  ///
  /// In de, this message translates to:
  /// **'Bild entfernen'**
  String get restaurantRemoveImageAction;

  /// No description provided for @restaurantSaveAction.
  ///
  /// In de, this message translates to:
  /// **'Restaurant speichern'**
  String get restaurantSaveAction;

  /// No description provided for @restaurantDeleteAction.
  ///
  /// In de, this message translates to:
  /// **'Restaurant löschen'**
  String get restaurantDeleteAction;

  /// No description provided for @restaurantDeleteConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'Restaurant löschen?'**
  String get restaurantDeleteConfirmTitle;

  /// No description provided for @restaurantDeleteConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Dieser Restaurant-Vorschlag und zugehörige Bilder werden dauerhaft entfernt.'**
  String get restaurantDeleteConfirmBody;

  /// No description provided for @restaurantProposedBy.
  ///
  /// In de, this message translates to:
  /// **'Vorgeschlagen von {name}'**
  String restaurantProposedBy(String name);

  /// No description provided for @restaurantRoundCreateTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue Abstimmungsrunde'**
  String get restaurantRoundCreateTitle;

  /// No description provided for @restaurantRoundTitleLabel.
  ///
  /// In de, this message translates to:
  /// **'Titel der Runde'**
  String get restaurantRoundTitleLabel;

  /// No description provided for @restaurantRoundTitleHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Freitagabend Essen gehen'**
  String get restaurantRoundTitleHint;

  /// No description provided for @restaurantRoundSelectCandidatesLabel.
  ///
  /// In de, this message translates to:
  /// **'Restaurants auswählen (mind. 2)'**
  String get restaurantRoundSelectCandidatesLabel;

  /// No description provided for @restaurantRoundNeedTwoProposals.
  ///
  /// In de, this message translates to:
  /// **'Schlage zuerst mindestens zwei Restaurants vor, um eine Abstimmungsrunde zu starten.'**
  String get restaurantRoundNeedTwoProposals;

  /// No description provided for @restaurantRoundClosesAtLabel.
  ///
  /// In de, this message translates to:
  /// **'Abstimmung endet am'**
  String get restaurantRoundClosesAtLabel;

  /// No description provided for @restaurantRoundClosesDateLabel.
  ///
  /// In de, this message translates to:
  /// **'Enddatum'**
  String get restaurantRoundClosesDateLabel;

  /// No description provided for @restaurantRoundClosesTimeLabel.
  ///
  /// In de, this message translates to:
  /// **'Endzeit'**
  String get restaurantRoundClosesTimeLabel;

  /// No description provided for @restaurantRoundStartSubmit.
  ///
  /// In de, this message translates to:
  /// **'Abstimmung starten'**
  String get restaurantRoundStartSubmit;

  /// No description provided for @restaurantRoundDetailTitle.
  ///
  /// In de, this message translates to:
  /// **'Restaurant-Abstimmung'**
  String get restaurantRoundDetailTitle;

  /// No description provided for @restaurantRoundOpenBadge.
  ///
  /// In de, this message translates to:
  /// **'Offen'**
  String get restaurantRoundOpenBadge;

  /// No description provided for @restaurantRoundClosedBadge.
  ///
  /// In de, this message translates to:
  /// **'Beendet'**
  String get restaurantRoundClosedBadge;

  /// No description provided for @restaurantRoundClosesAtValue.
  ///
  /// In de, this message translates to:
  /// **'Endet: {dateTime}'**
  String restaurantRoundClosesAtValue(String dateTime);

  /// No description provided for @restaurantRoundClosedHint.
  ///
  /// In de, this message translates to:
  /// **'Diese Runde ist beendet. Stimmen können nicht mehr geändert werden.'**
  String get restaurantRoundClosedHint;

  /// No description provided for @restaurantRoundVoteHint.
  ///
  /// In de, this message translates to:
  /// **'Eine Stimme pro Person – du kannst deine Wahl bis zum Ende der Runde ändern.'**
  String get restaurantRoundVoteHint;

  /// No description provided for @restaurantRoundCloseAction.
  ///
  /// In de, this message translates to:
  /// **'Runde beenden'**
  String get restaurantRoundCloseAction;

  /// No description provided for @restaurantRoundCloseConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Beenden können keine Stimmen mehr abgegeben oder geändert werden.'**
  String get restaurantRoundCloseConfirmBody;

  /// No description provided for @restaurantRoundLeadingBadge.
  ///
  /// In de, this message translates to:
  /// **'Führend'**
  String get restaurantRoundLeadingBadge;

  /// No description provided for @restaurantRoundTiedLeadingBadge.
  ///
  /// In de, this message translates to:
  /// **'Gleichstand · Führend'**
  String get restaurantRoundTiedLeadingBadge;

  /// No description provided for @restaurantRoundTieBanner.
  ///
  /// In de, this message translates to:
  /// **'Aktuell Gleichstand – alle führenden Restaurants sind hervorgehoben.'**
  String get restaurantRoundTieBanner;

  /// No description provided for @restaurantRoundYourVoteBadge.
  ///
  /// In de, this message translates to:
  /// **'Deine Stimme'**
  String get restaurantRoundYourVoteBadge;

  /// No description provided for @restaurantRoundVoteCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Keine Stimmen} =1{1 Stimme} other{{count} Stimmen}}'**
  String restaurantRoundVoteCount(int count);

  /// No description provided for @restaurantRoundNotFound.
  ///
  /// In de, this message translates to:
  /// **'Diese Abstimmungsrunde wurde nicht gefunden.'**
  String get restaurantRoundNotFound;

  /// No description provided for @footballTitle.
  ///
  /// In de, this message translates to:
  /// **'Fußball'**
  String get footballTitle;

  /// No description provided for @footballTabMatches.
  ///
  /// In de, this message translates to:
  /// **'Spiele'**
  String get footballTabMatches;

  /// No description provided for @footballTabStandings.
  ///
  /// In de, this message translates to:
  /// **'Tabellen'**
  String get footballTabStandings;

  /// No description provided for @footballTabLeaderboard.
  ///
  /// In de, this message translates to:
  /// **'Rangliste'**
  String get footballTabLeaderboard;

  /// No description provided for @footballTabChallenges.
  ///
  /// In de, this message translates to:
  /// **'Challenges'**
  String get footballTabChallenges;

  /// No description provided for @footballCompetitionAll.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get footballCompetitionAll;

  /// No description provided for @footballCompetitionBundesliga.
  ///
  /// In de, this message translates to:
  /// **'Bundesliga'**
  String get footballCompetitionBundesliga;

  /// No description provided for @footballCompetitionChampionsLeague.
  ///
  /// In de, this message translates to:
  /// **'Champions League'**
  String get footballCompetitionChampionsLeague;

  /// No description provided for @footballMatchdayLabel.
  ///
  /// In de, this message translates to:
  /// **'Spieltag {matchday}'**
  String footballMatchdayLabel(int matchday);

  /// No description provided for @footballStatusScheduled.
  ///
  /// In de, this message translates to:
  /// **'Anstehend'**
  String get footballStatusScheduled;

  /// No description provided for @footballStatusLive.
  ///
  /// In de, this message translates to:
  /// **'Live'**
  String get footballStatusLive;

  /// No description provided for @footballStatusFinished.
  ///
  /// In de, this message translates to:
  /// **'Beendet (90\')'**
  String get footballStatusFinished;

  /// No description provided for @footballStatusPostponed.
  ///
  /// In de, this message translates to:
  /// **'Verlegt'**
  String get footballStatusPostponed;

  /// No description provided for @footballStatusCancelled.
  ///
  /// In de, this message translates to:
  /// **'Abgesagt'**
  String get footballStatusCancelled;

  /// No description provided for @footballMatchesEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine Spiele gefunden'**
  String get footballMatchesEmptyTitle;

  /// No description provided for @footballMatchesEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Für diesen Wettbewerb liegen aktuell keine Spiele vor.'**
  String get footballMatchesEmptyBody;

  /// No description provided for @footballMatchDetailTitle.
  ///
  /// In de, this message translates to:
  /// **'Spieldetails & Tipp'**
  String get footballMatchDetailTitle;

  /// No description provided for @footballMatchNotFound.
  ///
  /// In de, this message translates to:
  /// **'Dieses Spiel wurde nicht gefunden.'**
  String get footballMatchNotFound;

  /// No description provided for @footballKickoffLabel.
  ///
  /// In de, this message translates to:
  /// **'Anpfiff: {dateTime}'**
  String footballKickoffLabel(String dateTime);

  /// No description provided for @footballScore90Label.
  ///
  /// In de, this message translates to:
  /// **'Ergebnis nach 90 Min.'**
  String get footballScore90Label;

  /// No description provided for @footballYourPredictionTitle.
  ///
  /// In de, this message translates to:
  /// **'Dein Tipp'**
  String get footballYourPredictionTitle;

  /// No description provided for @footballPredictionHomeLabel.
  ///
  /// In de, this message translates to:
  /// **'Tore Heim'**
  String get footballPredictionHomeLabel;

  /// No description provided for @footballPredictionAwayLabel.
  ///
  /// In de, this message translates to:
  /// **'Tore Gast'**
  String get footballPredictionAwayLabel;

  /// No description provided for @footballPredictionSaveAction.
  ///
  /// In de, this message translates to:
  /// **'Tipp speichern'**
  String get footballPredictionSaveAction;

  /// No description provided for @footballPredictionUpdateAction.
  ///
  /// In de, this message translates to:
  /// **'Tipp ändern'**
  String get footballPredictionUpdateAction;

  /// No description provided for @footballPredictionSavedMessage.
  ///
  /// In de, this message translates to:
  /// **'Dein Tipp wurde gespeichert.'**
  String get footballPredictionSavedMessage;

  /// No description provided for @footballPredictionLockedHint.
  ///
  /// In de, this message translates to:
  /// **'Der Anpfiff ist erfolgt – Tipps sind ab jetzt gesperrt.'**
  String get footballPredictionLockedHint;

  /// No description provided for @footballPredictionCancelledHint.
  ///
  /// In de, this message translates to:
  /// **'Dieses Spiel wurde abgesagt und wird nicht gewertet.'**
  String get footballPredictionCancelledHint;

  /// No description provided for @footballPredictionNoneYet.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Tipp abgegeben'**
  String get footballPredictionNoneYet;

  /// No description provided for @footballPredictionValue.
  ///
  /// In de, this message translates to:
  /// **'Dein Tipp: {home}:{away}'**
  String footballPredictionValue(int home, int away);

  /// No description provided for @footballGroupPredictionsTitle.
  ///
  /// In de, this message translates to:
  /// **'Tipps der Gruppe'**
  String get footballGroupPredictionsTitle;

  /// No description provided for @footballForeignPredictionsHidden.
  ///
  /// In de, this message translates to:
  /// **'Fremde Tipps sind bis zum Anpfiff verdeckt und werden danach automatisch sichtbar.'**
  String get footballForeignPredictionsHidden;

  /// No description provided for @footballGroupPredictionsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Für dieses Spiel wurden noch keine Tipps abgegeben.'**
  String get footballGroupPredictionsEmpty;

  /// No description provided for @footballPointsBadge.
  ///
  /// In de, this message translates to:
  /// **'{points} Pkt.'**
  String footballPointsBadge(int points);

  /// No description provided for @footballPointsExactBadge.
  ///
  /// In de, this message translates to:
  /// **'Exakt · +5 Pkt.'**
  String get footballPointsExactBadge;

  /// No description provided for @footballPointsGoalDiffBadge.
  ///
  /// In de, this message translates to:
  /// **'Differenz · +3 Pkt.'**
  String get footballPointsGoalDiffBadge;

  /// No description provided for @footballPointsTendencyBadge.
  ///
  /// In de, this message translates to:
  /// **'Tendenz · +1 Pkt.'**
  String get footballPointsTendencyBadge;

  /// No description provided for @footballPointsZeroBadge.
  ///
  /// In de, this message translates to:
  /// **'0 Pkt.'**
  String get footballPointsZeroBadge;

  /// No description provided for @footballScoringRulesTitle.
  ///
  /// In de, this message translates to:
  /// **'Punkteregel (90 Min.)'**
  String get footballScoringRulesTitle;

  /// No description provided for @footballScoringRulesBody.
  ///
  /// In de, this message translates to:
  /// **'5 Pkt. exaktes Ergebnis · 3 Pkt. richtige Tordifferenz (auch bei anderem Unentschieden) · 1 Pkt. richtige Tendenz · 0 Pkt. falsch. Es zählt nur die höchste Stufe.'**
  String get footballScoringRulesBody;

  /// No description provided for @footballStandingsEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine Tabelle verfügbar'**
  String get footballStandingsEmptyTitle;

  /// No description provided for @footballStandingsEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Sobald Tabellendaten synchronisiert wurden, erscheinen sie hier.'**
  String get footballStandingsEmptyBody;

  /// No description provided for @footballStandingsColRank.
  ///
  /// In de, this message translates to:
  /// **'#'**
  String get footballStandingsColRank;

  /// No description provided for @footballStandingsColTeam.
  ///
  /// In de, this message translates to:
  /// **'Verein'**
  String get footballStandingsColTeam;

  /// No description provided for @footballStandingsColPlayed.
  ///
  /// In de, this message translates to:
  /// **'Sp'**
  String get footballStandingsColPlayed;

  /// No description provided for @footballStandingsColGoalDiff.
  ///
  /// In de, this message translates to:
  /// **'Diff'**
  String get footballStandingsColGoalDiff;

  /// No description provided for @footballStandingsColPoints.
  ///
  /// In de, this message translates to:
  /// **'Pkt'**
  String get footballStandingsColPoints;

  /// No description provided for @footballLeaderboardOverall.
  ///
  /// In de, this message translates to:
  /// **'Gesamt'**
  String get footballLeaderboardOverall;

  /// No description provided for @footballLeaderboardMatchday.
  ///
  /// In de, this message translates to:
  /// **'Spieltag'**
  String get footballLeaderboardMatchday;

  /// No description provided for @footballLeaderboardEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Rangliste'**
  String get footballLeaderboardEmptyTitle;

  /// No description provided for @footballLeaderboardEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Sobald die ersten Spiele ausgewertet wurden, erscheint hier eure Gruppen-Rangliste.'**
  String get footballLeaderboardEmptyBody;

  /// No description provided for @footballLeaderboardPoints.
  ///
  /// In de, this message translates to:
  /// **'{points} Pkt.'**
  String footballLeaderboardPoints(int points);

  /// No description provided for @footballLeaderboardStats.
  ///
  /// In de, this message translates to:
  /// **'{exact} exakt · {correct} richtig'**
  String footballLeaderboardStats(int exact, int correct);

  /// No description provided for @footballChallengesTitle.
  ///
  /// In de, this message translates to:
  /// **'Gruppen-Challenges'**
  String get footballChallengesTitle;

  /// No description provided for @footballChallengesEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Challenge-Daten'**
  String get footballChallengesEmptyTitle;

  /// No description provided for @footballChallengesEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Nach den ersten ausgewerteten Spielen füllen sich die Challenges automatisch.'**
  String get footballChallengesEmptyBody;

  /// No description provided for @footballChallengeBestMatchdayTitle.
  ///
  /// In de, this message translates to:
  /// **'Bester Spieltag'**
  String get footballChallengeBestMatchdayTitle;

  /// No description provided for @footballChallengeBestMatchdaySubtitle.
  ///
  /// In de, this message translates to:
  /// **'Höchste Punktzahl an einem einzelnen Spieltag'**
  String get footballChallengeBestMatchdaySubtitle;

  /// No description provided for @footballChallengeFirstTo100Title.
  ///
  /// In de, this message translates to:
  /// **'Zuerst 100 Punkte'**
  String get footballChallengeFirstTo100Title;

  /// No description provided for @footballChallengeFirstTo100Subtitle.
  ///
  /// In de, this message translates to:
  /// **'Wer knackt zuerst die 100-Punkte-Marke?'**
  String get footballChallengeFirstTo100Subtitle;

  /// No description provided for @footballChallengeMostExactTitle.
  ///
  /// In de, this message translates to:
  /// **'Meiste exakte Tipps'**
  String get footballChallengeMostExactTitle;

  /// No description provided for @footballChallengeMostExactSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Die meisten 5-Punkte-Volltreffer der Gruppe'**
  String get footballChallengeMostExactSubtitle;

  /// No description provided for @footballChallengeNoLeader.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Führender'**
  String get footballChallengeNoLeader;

  /// No description provided for @footballChallengeProgressTo100.
  ///
  /// In de, this message translates to:
  /// **'{points} / 100 Punkte'**
  String footballChallengeProgressTo100(int points);

  /// No description provided for @footballChallengeExactCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{0 exakte Tipps} =1{1 exakter Tipp} other{{count} exakte Tipps}}'**
  String footballChallengeExactCount(int count);

  /// No description provided for @footballDemoBadge.
  ///
  /// In de, this message translates to:
  /// **'DEMO-MODUS'**
  String get footballDemoBadge;

  /// No description provided for @footballDemoBannerTitle.
  ///
  /// In de, this message translates to:
  /// **'Demo-Modus aktiv (Beispieldaten)'**
  String get footballDemoBannerTitle;

  /// No description provided for @footballDemoBannerBody.
  ///
  /// In de, this message translates to:
  /// **'Es ist derzeit keine externe Fußball-API konfiguriert. Alle gezeigten Spiele, Tipps und Ranglisten sind lokale Beispieldaten und fließen niemals in echte Gruppen-Ranglisten ein.'**
  String get footballDemoBannerBody;

  /// No description provided for @footballDemoPreviewToggleLabel.
  ///
  /// In de, this message translates to:
  /// **'Demo-Ansicht'**
  String get footballDemoPreviewToggleLabel;

  /// No description provided for @footballDemoResetAction.
  ///
  /// In de, this message translates to:
  /// **'Demo zurücksetzen'**
  String get footballDemoResetAction;

  /// No description provided for @footballSyncAction.
  ///
  /// In de, this message translates to:
  /// **'Spiele aktualisieren'**
  String get footballSyncAction;

  /// No description provided for @footballSyncDemoNotice.
  ///
  /// In de, this message translates to:
  /// **'Keine Fußball-API konfiguriert – Demo-Modus bleibt aktiv.'**
  String get footballSyncDemoNotice;

  /// No description provided for @footballSyncCompletedMessage.
  ///
  /// In de, this message translates to:
  /// **'{count} Spiele aktualisiert.'**
  String footballSyncCompletedMessage(int count);

  /// No description provided for @footballRankLabel.
  ///
  /// In de, this message translates to:
  /// **'Platz {rank}'**
  String footballRankLabel(int rank);

  /// No description provided for @footballPredictionLockedBadge.
  ///
  /// In de, this message translates to:
  /// **'Gesperrt'**
  String get footballPredictionLockedBadge;

  /// No description provided for @footballPredictionOpenBadge.
  ///
  /// In de, this message translates to:
  /// **'Tipp offen'**
  String get footballPredictionOpenBadge;

  /// No description provided for @footballPredictionScorePending.
  ///
  /// In de, this message translates to:
  /// **'Auswertung nach Spielende'**
  String get footballPredictionScorePending;

  /// No description provided for @footballPredictionGoalError.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib gültige Tore (0–20) ein.'**
  String get footballPredictionGoalError;

  /// No description provided for @footballPredictionAfterKickoffError.
  ///
  /// In de, this message translates to:
  /// **'Der Anpfiff ist bereits erfolgt. Dein Tipp konnte nicht mehr gespeichert werden.'**
  String get footballPredictionAfterKickoffError;

  /// No description provided for @footballLeaderboardMatchdaySelectHint.
  ///
  /// In de, this message translates to:
  /// **'Spieltag auswählen'**
  String get footballLeaderboardMatchdaySelectHint;

  /// No description provided for @footballLeaderboardNoMatchdays.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Spieltage ausgewertet.'**
  String get footballLeaderboardNoMatchdays;

  /// No description provided for @footballChallengeAchievedBadge.
  ///
  /// In de, this message translates to:
  /// **'Erreicht!'**
  String get footballChallengeAchievedBadge;

  /// No description provided for @footballChallengeBestMatchdayDetail.
  ///
  /// In de, this message translates to:
  /// **'{points} Pkt. (Spieltag {matchday})'**
  String footballChallengeBestMatchdayDetail(int points, int matchday);

  /// No description provided for @footballStandingsColWon.
  ///
  /// In de, this message translates to:
  /// **'S'**
  String get footballStandingsColWon;

  /// No description provided for @footballStandingsColDrawn.
  ///
  /// In de, this message translates to:
  /// **'U'**
  String get footballStandingsColDrawn;

  /// No description provided for @footballStandingsColLost.
  ///
  /// In de, this message translates to:
  /// **'N'**
  String get footballStandingsColLost;

  /// No description provided for @footballDemoIsolationNote.
  ///
  /// In de, this message translates to:
  /// **'Demo-Tipps bleiben nur lokal und verändern keine echten Gruppen-Ranglisten.'**
  String get footballDemoIsolationNote;

  /// No description provided for @settingsNotificationsTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get settingsNotificationsTitle;

  /// No description provided for @settingsNotificationsSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Push-Mitteilungen einzeln pro Kategorie steuern.'**
  String get settingsNotificationsSubtitle;

  /// No description provided for @notificationsSettingsTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get notificationsSettingsTitle;

  /// No description provided for @notificationsMasterToggleTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen aktivieren'**
  String get notificationsMasterToggleTitle;

  /// No description provided for @notificationsMasterToggleSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Steuert alle Push- und In-App-Benachrichtigungen für dein Konto.'**
  String get notificationsMasterToggleSubtitle;

  /// No description provided for @notificationsCategoriesHeader.
  ///
  /// In de, this message translates to:
  /// **'Kategorien'**
  String get notificationsCategoriesHeader;

  /// No description provided for @notificationsSelfMuteNote.
  ///
  /// In de, this message translates to:
  /// **'Über deine eigenen Aktionen erhältst du keine Benachrichtigung.'**
  String get notificationsSelfMuteNote;

  /// No description provided for @notificationsCategoryChatTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue Nachrichten'**
  String get notificationsCategoryChatTitle;

  /// No description provided for @notificationsCategoryChatSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Gruppenchat und private Einzelchats'**
  String get notificationsCategoryChatSubtitle;

  /// No description provided for @notificationsCategoryInvitationTitle.
  ///
  /// In de, this message translates to:
  /// **'Einladungen'**
  String get notificationsCategoryInvitationTitle;

  /// No description provided for @notificationsCategoryInvitationSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Neue Gruppen-Einladungen und Beitritte'**
  String get notificationsCategoryInvitationSubtitle;

  /// No description provided for @notificationsCategoryEventChangeTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue & geänderte Events'**
  String get notificationsCategoryEventChangeTitle;

  /// No description provided for @notificationsCategoryEventChangeSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Wenn Treffen erstellt, geändert oder abgesagt werden'**
  String get notificationsCategoryEventChangeSubtitle;

  /// No description provided for @notificationsCategoryEventReminderTitle.
  ///
  /// In de, this message translates to:
  /// **'Event-Erinnerungen'**
  String get notificationsCategoryEventReminderTitle;

  /// No description provided for @notificationsCategoryEventReminderSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Automatisch 24 Stunden und 2 Stunden vor Beginn'**
  String get notificationsCategoryEventReminderSubtitle;

  /// No description provided for @notificationsCategoryPollTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue Umfragen'**
  String get notificationsCategoryPollTitle;

  /// No description provided for @notificationsCategoryPollSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Umfragen im Gruppenchat und Abstimmungen'**
  String get notificationsCategoryPollSubtitle;

  /// No description provided for @notificationsCategoryKickoffTitle.
  ///
  /// In de, this message translates to:
  /// **'Anpfiff-Erinnerungen'**
  String get notificationsCategoryKickoffTitle;

  /// No description provided for @notificationsCategoryKickoffSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Kurz vor Anpfiff an offene Tipps erinnern'**
  String get notificationsCategoryKickoffSubtitle;

  /// No description provided for @notificationsCategoryPredictionResultsTitle.
  ///
  /// In de, this message translates to:
  /// **'Tippspiel-Ergebnisse'**
  String get notificationsCategoryPredictionResultsTitle;

  /// No description provided for @notificationsCategoryPredictionResultsSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Punkte und Ranglisten-Updates nach Spielende'**
  String get notificationsCategoryPredictionResultsSubtitle;

  /// No description provided for @notificationsDevicePushTitle.
  ///
  /// In de, this message translates to:
  /// **'Push auf diesem Gerät'**
  String get notificationsDevicePushTitle;

  /// No description provided for @notificationsDevicePushEnableAction.
  ///
  /// In de, this message translates to:
  /// **'Gerät für Push registrieren'**
  String get notificationsDevicePushEnableAction;

  /// No description provided for @notificationsDevicePushRegistered.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät ist für Push-Benachrichtigungen registriert.'**
  String get notificationsDevicePushRegistered;

  /// No description provided for @notificationsDevicePushUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Push-Berechtigung nicht erteilt oder auf diesem Gerät nicht unterstützt.'**
  String get notificationsDevicePushUnavailable;

  /// No description provided for @notificationsInboxTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get notificationsInboxTitle;

  /// No description provided for @notificationsMarkAllReadAction.
  ///
  /// In de, this message translates to:
  /// **'Alle gelesen'**
  String get notificationsMarkAllReadAction;

  /// No description provided for @notificationsInboxEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Alles auf dem neuesten Stand'**
  String get notificationsInboxEmptyTitle;

  /// No description provided for @notificationsInboxEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Neue Hinweise zu Chat, Events, Umfragen und dem Tippspiel erscheinen hier.'**
  String get notificationsInboxEmptyBody;

  /// No description provided for @notificationsUnreadBadge.
  ///
  /// In de, this message translates to:
  /// **'{count} ungelesen'**
  String notificationsUnreadBadge(int count);

  /// No description provided for @notificationsDeepLinkError.
  ///
  /// In de, this message translates to:
  /// **'Das Ziel dieser Benachrichtigung konnte nicht geöffnet werden.'**
  String get notificationsDeepLinkError;

  /// No description provided for @notificationsMarkReadAction.
  ///
  /// In de, this message translates to:
  /// **'Als gelesen markieren'**
  String get notificationsMarkReadAction;

  /// No description provided for @notificationsAllMarkedReadMessage.
  ///
  /// In de, this message translates to:
  /// **'Alle Benachrichtigungen wurden als gelesen markiert.'**
  String get notificationsAllMarkedReadMessage;

  /// No description provided for @notificationsReadLabel.
  ///
  /// In de, this message translates to:
  /// **'Gelesen'**
  String get notificationsReadLabel;

  /// No description provided for @notificationsUnreadLabel.
  ///
  /// In de, this message translates to:
  /// **'Ungelesen'**
  String get notificationsUnreadLabel;

  /// No description provided for @notificationsSettingsSavedMessage.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungseinstellungen gespeichert.'**
  String get notificationsSettingsSavedMessage;

  /// No description provided for @notificationsOpenSettingsAction.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungseinstellungen'**
  String get notificationsOpenSettingsAction;

  /// No description provided for @notificationsDevicePushDisableAction.
  ///
  /// In de, this message translates to:
  /// **'Gerät abmelden'**
  String get notificationsDevicePushDisableAction;

  /// No description provided for @notificationsDevicePushDisabled.
  ///
  /// In de, this message translates to:
  /// **'Push-Benachrichtigungen sind auf diesem Gerät deaktiviert.'**
  String get notificationsDevicePushDisabled;

  /// No description provided for @notificationsLoadMoreAction.
  ///
  /// In de, this message translates to:
  /// **'Ältere Benachrichtigungen laden'**
  String get notificationsLoadMoreAction;

  /// No description provided for @appUpdateSectionTitle.
  ///
  /// In de, this message translates to:
  /// **'App & Updates'**
  String get appUpdateSectionTitle;

  /// No description provided for @appUpdateCurrentVersion.
  ///
  /// In de, this message translates to:
  /// **'Installierte Version: {version}'**
  String appUpdateCurrentVersion(String version);

  /// No description provided for @appUpdateVersionUnknown.
  ///
  /// In de, this message translates to:
  /// **'Installierte Version nicht verfügbar'**
  String get appUpdateVersionUnknown;

  /// No description provided for @appUpdateNotConfigured.
  ///
  /// In de, this message translates to:
  /// **'Update-Quelle nicht konfiguriert'**
  String get appUpdateNotConfigured;

  /// No description provided for @appUpdateNotConfiguredHint.
  ///
  /// In de, this message translates to:
  /// **'Dieser Build enthält keine GitHub-Update-Quelle. Neue Versionen müssen manuell installiert werden.'**
  String get appUpdateNotConfiguredHint;

  /// No description provided for @appUpdateUnsupported.
  ///
  /// In de, this message translates to:
  /// **'In-App-Updates sind nur unter Android verfügbar.'**
  String get appUpdateUnsupported;

  /// No description provided for @appUpdateIdle.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht nach Updates gesucht.'**
  String get appUpdateIdle;

  /// No description provided for @appUpdateCheckAction.
  ///
  /// In de, this message translates to:
  /// **'Nach Updates suchen'**
  String get appUpdateCheckAction;

  /// No description provided for @appUpdateChecking.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Updates …'**
  String get appUpdateChecking;

  /// No description provided for @appUpdateUpToDate.
  ///
  /// In de, this message translates to:
  /// **'Du nutzt die neueste Version.'**
  String get appUpdateUpToDate;

  /// No description provided for @appUpdateAvailableStatus.
  ///
  /// In de, this message translates to:
  /// **'Neue Version {version} verfügbar'**
  String appUpdateAvailableStatus(String version);

  /// No description provided for @appUpdateShowAction.
  ///
  /// In de, this message translates to:
  /// **'Update anzeigen'**
  String get appUpdateShowAction;

  /// No description provided for @appUpdateDialogTitle.
  ///
  /// In de, this message translates to:
  /// **'Update verfügbar'**
  String get appUpdateDialogTitle;

  /// No description provided for @appUpdateNewVersion.
  ///
  /// In de, this message translates to:
  /// **'Neue Version: {version}'**
  String appUpdateNewVersion(String version);

  /// No description provided for @appUpdateReleaseNotesTitle.
  ///
  /// In de, this message translates to:
  /// **'Neuerungen'**
  String get appUpdateReleaseNotesTitle;

  /// No description provided for @appUpdateNoReleaseNotes.
  ///
  /// In de, this message translates to:
  /// **'Keine Versionshinweise vorhanden.'**
  String get appUpdateNoReleaseNotes;

  /// No description provided for @appUpdateDownloadSize.
  ///
  /// In de, this message translates to:
  /// **'Downloadgröße: {size} MB'**
  String appUpdateDownloadSize(String size);

  /// No description provided for @appUpdateLaterAction.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get appUpdateLaterAction;

  /// No description provided for @appUpdateNowAction.
  ///
  /// In de, this message translates to:
  /// **'Jetzt aktualisieren'**
  String get appUpdateNowAction;

  /// No description provided for @appUpdateDownloading.
  ///
  /// In de, this message translates to:
  /// **'Wird heruntergeladen … {percent} %'**
  String appUpdateDownloading(int percent);

  /// No description provided for @appUpdatePermissionTitle.
  ///
  /// In de, this message translates to:
  /// **'Installation erlauben'**
  String get appUpdatePermissionTitle;

  /// No description provided for @appUpdatePermissionBody.
  ///
  /// In de, this message translates to:
  /// **'Damit KAFU das Update installieren kann, erlaube in den Android-Einstellungen „Unbekannte Apps installieren“ für KAFU und tippe danach auf „Installieren“.'**
  String get appUpdatePermissionBody;

  /// No description provided for @appUpdateOpenSettingsAction.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen öffnen'**
  String get appUpdateOpenSettingsAction;

  /// No description provided for @appUpdateInstallAction.
  ///
  /// In de, this message translates to:
  /// **'Installieren'**
  String get appUpdateInstallAction;

  /// No description provided for @appUpdateInstallStarted.
  ///
  /// In de, this message translates to:
  /// **'Der Android-Installer wurde geöffnet. Bestätige dort die Aktualisierung – deine Daten bleiben erhalten.'**
  String get appUpdateInstallStarted;

  /// No description provided for @appUpdateRetryAction.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get appUpdateRetryAction;

  /// No description provided for @appUpdateCloseAction.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get appUpdateCloseAction;

  /// No description provided for @appUpdateErrorVersionUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Die installierte Version konnte nicht ermittelt werden.'**
  String get appUpdateErrorVersionUnavailable;

  /// No description provided for @appUpdateErrorNoRelease.
  ///
  /// In de, this message translates to:
  /// **'Es wurde noch kein veröffentlichtes Release gefunden.'**
  String get appUpdateErrorNoRelease;

  /// No description provided for @appUpdateErrorRateLimited.
  ///
  /// In de, this message translates to:
  /// **'GitHub meldet zu viele Anfragen. Bitte später erneut versuchen.'**
  String get appUpdateErrorRateLimited;

  /// No description provided for @appUpdateErrorInvalidRelease.
  ///
  /// In de, this message translates to:
  /// **'Das Release hat ein ungültiges Format (erwartet z. B. v1.0.0+4).'**
  String get appUpdateErrorInvalidRelease;

  /// No description provided for @appUpdateErrorNoApk.
  ///
  /// In de, this message translates to:
  /// **'Das Release enthält keine APK-Datei.'**
  String get appUpdateErrorNoApk;

  /// No description provided for @appUpdateErrorUntrusted.
  ///
  /// In de, this message translates to:
  /// **'Die Download-Adresse ist nicht vertrauenswürdig und wurde blockiert.'**
  String get appUpdateErrorUntrusted;

  /// No description provided for @appUpdateErrorDownload.
  ///
  /// In de, this message translates to:
  /// **'Der Download ist fehlgeschlagen. Bitte erneut versuchen.'**
  String get appUpdateErrorDownload;

  /// No description provided for @appUpdateErrorChecksum.
  ///
  /// In de, this message translates to:
  /// **'Die Prüfsumme der heruntergeladenen Datei stimmt nicht. Die Datei wurde gelöscht.'**
  String get appUpdateErrorChecksum;

  /// No description provided for @appUpdateErrorInstall.
  ///
  /// In de, this message translates to:
  /// **'Die Installation konnte nicht gestartet werden.'**
  String get appUpdateErrorInstall;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
