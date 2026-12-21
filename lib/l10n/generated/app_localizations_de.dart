// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appName => 'KAFU';

  @override
  String get appTagline => 'Deine private Freundesgruppe';

  @override
  String get navHome => 'Home';

  @override
  String get navChat => 'Chat';

  @override
  String get navEvents => 'Events';

  @override
  String get navFootball => 'Fußball';

  @override
  String get navKafu => 'KAFU';

  @override
  String get navOpenSettings => 'Einstellungen öffnen';

  @override
  String get commonLoading => 'Wird geladen…';

  @override
  String get commonRetry => 'Erneut versuchen';

  @override
  String get commonCancel => 'Abbrechen';

  @override
  String get commonSave => 'Speichern';

  @override
  String get commonContinue => 'Weiter';

  @override
  String get commonBack => 'Zurück';

  @override
  String get commonClose => 'Schließen';

  @override
  String get commonConfirm => 'Bestätigen';

  @override
  String get commonDelete => 'Löschen';

  @override
  String get commonCopy => 'Kopieren';

  @override
  String get commonCopied => 'Kopiert';

  @override
  String get commonEmptyTitle => 'Noch nichts da';

  @override
  String get commonEmptySubtitle =>
      'Sobald es neue Inhalte gibt, erscheinen sie hier.';

  @override
  String get commonErrorTitle => 'Etwas ist schiefgelaufen';

  @override
  String get commonErrorGeneric => 'Bitte versuche es gleich noch einmal.';

  @override
  String commonPhaseBadge(int phase) {
    return 'Phase $phase';
  }

  @override
  String get errorNetwork =>
      'Keine Verbindung möglich. Bitte prüfe dein Internet.';

  @override
  String get errorUnauthorized => 'Bitte melde dich erneut an.';

  @override
  String get errorForbidden => 'Du hast keine Berechtigung für diese Aktion.';

  @override
  String get errorGroupFull => 'Diese Gruppe ist voll (maximal 10 Mitglieder).';

  @override
  String get errorInviteInvalid =>
      'Dieser Einladungscode ist ungültig, abgelaufen oder wurde widerrufen.';

  @override
  String get errorLastAdmin =>
      'Als einziger Admin musst du zuerst ein anderes Mitglied zum Admin ernennen.';

  @override
  String get authLoginTitle => 'Anmelden';

  @override
  String get authLoginSubtitle => 'Schön, dass du wieder da bist.';

  @override
  String get authRegisterTitle => 'Konto erstellen';

  @override
  String get authRegisterSubtitle =>
      'Starte mit deiner privaten Gruppe bei KAFU.';

  @override
  String get authForgotPasswordTitle => 'Passwort zurücksetzen';

  @override
  String get authForgotPasswordSubtitle =>
      'Gib deine E-Mail-Adresse ein. Wir senden dir einen Link zum Zurücksetzen.';

  @override
  String get authResetLinkSent =>
      'Falls für diese E-Mail-Adresse ein Konto existiert, haben wir dir einen Link zum Zurücksetzen gesendet.';

  @override
  String get authEmailLabel => 'E-Mail';

  @override
  String get authPasswordLabel => 'Passwort';

  @override
  String get authPasswordConfirmLabel => 'Passwort bestätigen';

  @override
  String get authShowPassword => 'Passwort anzeigen';

  @override
  String get authHidePassword => 'Passwort verbergen';

  @override
  String get authLoginButton => 'Anmelden';

  @override
  String get authRegisterButton => 'Registrieren';

  @override
  String get authSendResetLink => 'Link senden';

  @override
  String get authForgotPasswordAction => 'Passwort vergessen?';

  @override
  String get authNoAccountAction => 'Noch kein Konto? Registrieren';

  @override
  String get authHasAccountAction => 'Bereits ein Konto? Anmelden';

  @override
  String get authBackToLogin => 'Zurück zur Anmeldung';

  @override
  String get validationEmailRequired => 'Bitte gib deine E-Mail-Adresse ein.';

  @override
  String get validationEmailInvalid =>
      'Bitte gib eine gültige E-Mail-Adresse ein.';

  @override
  String get validationPasswordRequired => 'Bitte gib dein Passwort ein.';

  @override
  String get validationNewPasswordRequired => 'Bitte gib ein Passwort ein.';

  @override
  String validationPasswordMinLength(int min) {
    return 'Das Passwort muss mindestens $min Zeichen lang sein.';
  }

  @override
  String get validationPasswordConfirmRequired =>
      'Bitte bestätige dein Passwort.';

  @override
  String get validationPasswordMismatch =>
      'Die Passwörter stimmen nicht überein.';

  @override
  String get validationCurrentPasswordRequired =>
      'Bitte gib dein aktuelles Passwort ein.';

  @override
  String get validationSettingsNewPasswordRequired =>
      'Bitte gib ein neues Passwort ein.';

  @override
  String validationSettingsNewPasswordMinLength(int min) {
    return 'Das neue Passwort muss mindestens $min Zeichen lang sein.';
  }

  @override
  String get validationSettingsNewPasswordSame =>
      'Das neue Passwort muss sich vom aktuellen unterscheiden.';

  @override
  String get validationSettingsPasswordConfirmRequired =>
      'Bitte bestätige dein neues Passwort.';

  @override
  String get validationDisplayNameRequired =>
      'Bitte gib einen Anzeigenamen ein.';

  @override
  String validationDisplayNameMaxLength(int max) {
    return 'Der Anzeigename darf maximal $max Zeichen lang sein.';
  }

  @override
  String validationUsernameMinLength(int min) {
    return 'Der Benutzername muss mindestens $min Zeichen lang sein.';
  }

  @override
  String validationUsernameMaxLength(int max) {
    return 'Der Benutzername darf maximal $max Zeichen lang sein.';
  }

  @override
  String get validationUsernameChars =>
      'Erlaubt sind Buchstaben, Zahlen sowie . _ - ohne Leerzeichen.';

  @override
  String get validationGroupNameRequired => 'Bitte gib einen Gruppennamen ein.';

  @override
  String validationGroupNameMaxLength(int max) {
    return 'Der Gruppenname darf maximal $max Zeichen lang sein.';
  }

  @override
  String get profileSetupTitle => 'Profil einrichten';

  @override
  String get profileSetupSubtitle =>
      'So sehen dich die anderen in deiner Gruppe.';

  @override
  String get profileUsernameLabel => 'Benutzername';

  @override
  String get profileDisplayNameLabel => 'Anzeigename';

  @override
  String get profileBirthdayLabel => 'Geburtstag (optional)';

  @override
  String get profileBirthdayUnset => 'Nicht festgelegt';

  @override
  String get profilePickAvatar => 'Profilbild wählen';

  @override
  String get profileSaveButton => 'Profil speichern';

  @override
  String get profileSavedMessage => 'Profil wurde gespeichert.';

  @override
  String get groupGateTitle => 'Deine KAFU-Gruppe';

  @override
  String get groupGateSubtitle =>
      'Erstelle eine neue private Gruppe für bis zu 10 Freunde oder tritt per Einladungscode bei.';

  @override
  String get groupCreateTitle => 'Gruppe erstellen';

  @override
  String get groupCreateSubtitle =>
      'Lege Namen und optionales Bild für eure Gruppe fest.';

  @override
  String get groupCreateAction => 'Neue Gruppe erstellen';

  @override
  String get groupJoinTitle => 'Gruppe beitreten';

  @override
  String get groupJoinSubtitle =>
      'Gib den Einladungscode ein, den dir ein Admin geschickt hat.';

  @override
  String get groupJoinAction => 'Per Einladungscode beitreten';

  @override
  String get groupNameLabel => 'Gruppenname';

  @override
  String get groupPhotoLabel => 'Gruppenbild (optional)';

  @override
  String get groupInviteCodeLabel => 'Einladungscode';

  @override
  String get groupInviteCodeHint => 'Code oder Einladungslink';

  @override
  String get groupInviteRuleHint =>
      'Einladungscodes sind 7 Tage gültig. Maximal 10 Mitglieder pro Gruppe.';

  @override
  String get groupManagementTitle => 'Gruppenverwaltung';

  @override
  String get groupMembersTitle => 'Mitglieder';

  @override
  String groupMemberCount(int count, int max) {
    return '$count von $max Mitgliedern';
  }

  @override
  String groupMemberSelfLabel(String name) {
    return '$name (Du)';
  }

  @override
  String get groupInvitationsTitle => 'Einladungen';

  @override
  String get groupInvitationsEmptySubtitle =>
      'Erstelle einen Einladungscode, um Freunde in eure Gruppe einzuladen.';

  @override
  String get groupCreateInvitation => 'Einladungscode erstellen';

  @override
  String get groupRevokeInvitation => 'Widerrufen';

  @override
  String groupInviteValidUntil(String date) {
    return 'Gültig bis $date';
  }

  @override
  String get groupInviteStatusActive => 'Aktiv';

  @override
  String get groupInviteStatusExpired => 'Abgelaufen';

  @override
  String get groupInviteStatusRevoked => 'Widerrufen';

  @override
  String get groupInviteRevokeConfirmBody =>
      'Dieser Einladungscode wird sofort ungültig und kann nicht mehr für den Beitritt genutzt werden.';

  @override
  String get groupRoleAdmin => 'Admin';

  @override
  String get groupRoleMember => 'Mitglied';

  @override
  String get groupPromoteAdmin => 'Zum Admin ernennen';

  @override
  String groupPromoteConfirmBody(String name) {
    return '$name erhält Admin-Rechte und kann Einladungen, Gruppendaten und Mitglieder verwalten.';
  }

  @override
  String get groupDemoteAdmin => 'Admin-Rechte entfernen';

  @override
  String groupDemoteConfirmBody(String name) {
    return '$name wird wieder zu einem regulären Mitglied herabgestuft.';
  }

  @override
  String get groupRemoveMember => 'Mitglied entfernen';

  @override
  String groupRemoveConfirmBody(String name) {
    return '$name wird aus dieser Gruppe entfernt und verliert sofort den Zugriff auf Gruppendaten.';
  }

  @override
  String get groupLeaveAction => 'Gruppe verlassen';

  @override
  String get groupLeaveSoleMemberBody =>
      'Du bist das einzige Mitglied dieser Gruppe. Wenn du sie verlässt, wird die Gruppe dauerhaft gelöscht.';

  @override
  String get groupLeaveLastAdminExtra =>
      'Bist du hingegen das einzige Mitglied, wird die Gruppe beim Verlassen gelöscht.';

  @override
  String get groupLeaveConfirmBody =>
      'Möchtest du diese Gruppe wirklich verlassen? Du kannst danach nur mit einem neuen Einladungscode wieder beitreten.';

  @override
  String get groupLeaveRuleHint =>
      'Als letzter Admin musst du zuerst einen Nachfolger ernennen, wenn noch weitere Mitglieder in der Gruppe sind. Bist du allein, wird die Gruppe gelöscht.';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsProfileTitle => 'Profil bearbeiten';

  @override
  String get settingsPasswordTitle => 'Passwort ändern';

  @override
  String get settingsPasswordChangedMessage =>
      'Dein Passwort wurde erfolgreich geändert.';

  @override
  String get settingsCurrentPasswordLabel => 'Aktuelles Passwort';

  @override
  String get settingsNewPasswordLabel => 'Neues Passwort';

  @override
  String get settingsPrivacyTitle => 'Datenschutz';

  @override
  String get settingsPrivacySubtitle =>
      'EU-Datenverarbeitung (europe-west3), Datenminimierung und Löschrechte.';

  @override
  String get settingsPrivacyDraftBody =>
      'Erstfassung (Phase 1): KAFU speichert nur notwendige Konto- und Profildaten in der EU-Region europe-west3. Du kannst dein Konto jederzeit hier löschen; die finale Datenschutzerklärung folgt vor dem Release.';

  @override
  String get settingsMembersTitle => 'Mitgliederverwaltung';

  @override
  String get settingsLogoutAction => 'Abmelden';

  @override
  String get settingsDeleteAccountAction => 'Account löschen';

  @override
  String get settingsDeleteAccountWarning =>
      'Deine persönlichen Daten und eigenen Medien werden entfernt. Nachrichten und Ausgaben bleiben anonymisiert erhalten, damit Verläufe und Salden stimmen.';

  @override
  String homeGreeting(String name) {
    return 'Hallo, $name';
  }

  @override
  String get homePhase1Title => 'Gruppe ist startklar';

  @override
  String get homePhase1Body =>
      'Der Live-Aktivitätsfeed, das nächste Event, neueste Nachrichten und Schnellaktionen werden in Phase 2 freigeschaltet.';

  @override
  String get chatPhase2Title => 'Chat kommt in Phase 2';

  @override
  String get chatPhase2Body =>
      'Gruppenchat, private Einzelchats, Medien und Live-Umfragen folgen im nächsten Ausbauschritt.';

  @override
  String get eventsPhase2Title => 'Events kommen in Phase 2';

  @override
  String get eventsPhase2Body =>
      'Gemeinsame Treffen, Zu- und Absagen, Kommentare und der Gruppenkalender folgen in Phase 2.';

  @override
  String get footballPhase3Title => 'Fußball & Tippspiel kommen in Phase 3';

  @override
  String get footballPhase3Body =>
      'Spielplan, Tippspiel bis zum Anpfiff, Ranglisten und Challenges werden in Phase 3 ergänzt.';

  @override
  String get kafuOverviewTitle => 'KAFU-Bereich';

  @override
  String get kafuOverviewBody =>
      'Verwalte hier deine Gruppe. Erinnerungsalbum, Geburtstage, Statistiken und die KAFU-Kasse folgen in Phase 4.';

  @override
  String get kafuOpenGroupManagement => 'Gruppenverwaltung öffnen';

  @override
  String get kafuModuleExpenses => 'KAFU-Kasse';

  @override
  String get kafuModuleAlbum => 'Erinnerungsalbum';

  @override
  String get kafuModuleBirthdays => 'Geburtstage';

  @override
  String get kafuModuleStats => 'Statistiken';

  @override
  String get wave1RouteNoticeTitle => 'Konto- & Gruppen-Anbindung in Arbeit';

  @override
  String get wave1RouteNoticeBody =>
      'Diese Ansicht ist das vorbereitete Grundgerüst aus Phase 1 (Fundament) und wird im nächsten Schritt mit Firebase Auth und Cloud Functions verbunden.';

  @override
  String homeMembersCount(int count) {
    return '$count Mitglieder';
  }

  @override
  String get homeQuickActionsTitle => 'Schnellaktionen';

  @override
  String get homeQuickActionCreateEvent => 'Treffen erstellen';

  @override
  String get homeQuickActionWriteMessage => 'Nachricht schreiben';

  @override
  String get homeNextEventTitle => 'Nächstes Event';

  @override
  String get homeNextEventEmptyTitle => 'Kein Event geplant';

  @override
  String get homeNextEventEmptyBody =>
      'Erstelle das nächste Treffen für eure Gruppe.';

  @override
  String get homeNextEventOpenAction => 'Details ansehen';

  @override
  String get homeLatestMessagesTitle => 'Neueste Nachrichten';

  @override
  String get homeLatestMessagesEmptyTitle => 'Noch keine Nachrichten';

  @override
  String get homeLatestMessagesEmptyBody =>
      'Schreibe die erste Nachricht im Gruppenchat.';

  @override
  String get homeOpenGroupChatAction => 'Gruppenchat öffnen';

  @override
  String get homeOpenPollsTitle => 'Offene Umfragen';

  @override
  String get homeOpenPollsEmptyTitle => 'Keine offenen Umfragen';

  @override
  String get homeOpenPollsEmptyBody =>
      'Starte im Chat eine Umfrage, wenn ihr etwas abstimmen wollt.';

  @override
  String get homeActivityFeedTitle => 'Aktivitäten';

  @override
  String get homeActivityFeedEmptyTitle => 'Noch keine Aktivitäten';

  @override
  String get homeActivityFeedEmptyBody =>
      'Neue Events, Zusagen, Umfragen, Medien und Tipps erscheinen hier automatisch.';

  @override
  String get homeActivityLoadMore => 'Ältere Aktivitäten laden';

  @override
  String get homeActivityPredictionLabel => 'Tipp abgegeben';

  @override
  String get homeActivityFootballResultLabel => 'Spiel ausgewertet';

  @override
  String get homePhase3PreviewNote =>
      'Restaurant-Voting und Fußball-Tippspiel folgen in Phase 3.';

  @override
  String get chatTitle => 'Chat';

  @override
  String get chatGroupSectionTitle => 'Gruppenchat';

  @override
  String get chatGroupMainTitle => 'Gruppenchat';

  @override
  String get chatGroupMainSubtitle => 'Alle Mitglieder deiner Gruppe';

  @override
  String get chatPrivateSectionTitle => 'Private Chats';

  @override
  String get chatPrivateEmptyTitle => 'Noch keine privaten Chats';

  @override
  String get chatPrivateEmptyBody =>
      'Starte einen 1:1-Chat mit einem Gruppenmitglied.';

  @override
  String get chatStartPrivateAction => 'Neuer Privatchat';

  @override
  String get chatStartPrivateTitle => 'Mitglied auswählen';

  @override
  String get chatStartPrivateEmpty =>
      'Es sind noch keine weiteren Mitglieder in der Gruppe.';

  @override
  String get chatNoMessagesYet => 'Noch keine Nachrichten';

  @override
  String get chatMessageInputHint => 'Nachricht schreiben…';

  @override
  String get chatSendAction => 'Senden';

  @override
  String get chatAttachMediaAction => 'Medien oder Umfrage hinzufügen';

  @override
  String get chatAttachImageGallery => 'Bild aus Galerie';

  @override
  String get chatAttachImageCamera => 'Foto aufnehmen';

  @override
  String get chatAttachVideoGallery => 'Video aus Galerie';

  @override
  String get chatRecordVoiceAction => 'Sprachnachricht aufnehmen';

  @override
  String get chatStopRecordingAction => 'Aufnahme senden';

  @override
  String get chatCancelRecordingAction => 'Aufnahme abbrechen';

  @override
  String chatRecordingLabel(String duration) {
    return 'Aufnahme läuft ($duration)';
  }

  @override
  String get chatCreatePollAction => 'Umfrage erstellen';

  @override
  String get chatLoadOlderAction => 'Ältere Nachrichten laden';

  @override
  String get chatLoadingOlder => 'Ältere Nachrichten werden geladen…';

  @override
  String get chatEmptyRoomTitle => 'Noch keine Nachrichten';

  @override
  String get chatEmptyRoomBody =>
      'Schreibe eine Nachricht, teile Medien oder starte eine Umfrage.';

  @override
  String get chatMessageSending => 'Wird gesendet…';

  @override
  String get chatMessageFailed => 'Senden fehlgeschlagen';

  @override
  String get chatMessageRetryAction => 'Erneut senden';

  @override
  String get chatMessageDiscardAction => 'Verwerfen';

  @override
  String get chatMessageEdited => 'Bearbeitet';

  @override
  String get chatMessageDeleted => 'Diese Nachricht wurde gelöscht.';

  @override
  String get chatMessageAnonymizedAuthor => 'Gelöschtes Mitglied';

  @override
  String get chatMessagePinnedBanner => 'Angepinnte Nachricht';

  @override
  String get chatMessagePinAction => 'Anpinnen';

  @override
  String get chatMessageUnpinAction => 'Lösen';

  @override
  String get chatMessageReplyAction => 'Antworten';

  @override
  String get chatMessageEditAction => 'Bearbeiten';

  @override
  String get chatMessageDeleteAction => 'Löschen';

  @override
  String get chatMessageDeleteConfirmTitle => 'Nachricht löschen?';

  @override
  String get chatMessageDeleteConfirmBody =>
      'Der Inhalt dieser Nachricht wird für alle Teilnehmer entfernt.';

  @override
  String get chatMessageReactAction => 'Reagieren';

  @override
  String chatReplyingTo(String name) {
    return 'Antwort an $name';
  }

  @override
  String get chatEditingMessage => 'Nachricht bearbeiten';

  @override
  String chatReadByCount(int count) {
    return 'Gelesen von $count';
  }

  @override
  String get chatReadStatusSent => 'Gesendet';

  @override
  String get chatMediaImageLabel => 'Bild';

  @override
  String get chatMediaVideoLabel => 'Video';

  @override
  String get chatMediaAudioLabel => 'Sprachnachricht';

  @override
  String get chatVideoOpenAction => 'Video abspielen';

  @override
  String get chatAudioPlayAction => 'Abspielen';

  @override
  String get chatAudioPauseAction => 'Pausieren';

  @override
  String get pollTitle => 'Umfrage';

  @override
  String get pollCreateTitle => 'Neue Umfrage';

  @override
  String get pollQuestionLabel => 'Frage';

  @override
  String get pollQuestionHint => 'Wohin geht es am Wochenende?';

  @override
  String get pollOptionsLabel => 'Antwortmöglichkeiten';

  @override
  String pollOptionHint(int number) {
    return 'Option $number';
  }

  @override
  String get pollAddOptionAction => 'Option hinzufügen';

  @override
  String get pollRemoveOptionAction => 'Option entfernen';

  @override
  String get pollCreateSubmit => 'Umfrage senden';

  @override
  String get pollClosedBadge => 'Beendet';

  @override
  String get pollOpenBadge => 'Offen';

  @override
  String get pollCloseAction => 'Umfrage beenden';

  @override
  String get pollCloseConfirmBody =>
      'Nach dem Beenden können keine Stimmen mehr abgegeben oder geändert werden.';

  @override
  String pollVoteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Stimmen',
      one: '1 Stimme',
      zero: 'Keine Stimmen',
    );
    return '$_temp0';
  }

  @override
  String get pollYourVoteBadge => 'Deine Stimme';

  @override
  String get pollChangeVoteHint =>
      'Tippe auf eine Option, um deine Stimme abzugeben oder zu ändern.';

  @override
  String get eventsTitle => 'Events';

  @override
  String get eventsTabUpcoming => 'Anstehend';

  @override
  String get eventsTabCalendar => 'Kalender';

  @override
  String get eventsTabPast => 'Vergangen';

  @override
  String get eventsCreateAction => 'Event erstellen';

  @override
  String get eventsUpcomingEmptyTitle => 'Keine anstehenden Events';

  @override
  String get eventsUpcomingEmptyBody =>
      'Plane euer nächstes gemeinsames Treffen.';

  @override
  String get eventsPastEmptyTitle => 'Noch keine vergangenen Events';

  @override
  String get eventsPastEmptyBody =>
      'Abgeschlossene Treffen erscheinen automatisch hier.';

  @override
  String get eventsCalendarNoEventsForDay => 'Keine Events an diesem Tag.';

  @override
  String get eventsFilterAllCategories => 'Alle';

  @override
  String get eventCategoryDowntown => 'Innenstadt';

  @override
  String get eventCategoryRestaurant => 'Restaurant';

  @override
  String get eventCategoryBar => 'Bar';

  @override
  String get eventCategoryClub => 'Club';

  @override
  String get eventCategoryFootball => 'Fußball schauen';

  @override
  String get eventCategoryPrivate => 'Private Veranstaltung';

  @override
  String get eventCategoryOther => 'Sonstiges';

  @override
  String get eventCreateTitle => 'Neues Event';

  @override
  String get eventEditTitle => 'Event bearbeiten';

  @override
  String get eventTitleLabel => 'Titel';

  @override
  String get eventTitleHint => 'z. B. Freitagabend in der Altstadt';

  @override
  String get eventDescriptionLabel => 'Beschreibung (optional)';

  @override
  String get eventDescriptionHint => 'Details, Treffhinweise oder Dresscode';

  @override
  String get eventCategoryLabel => 'Kategorie';

  @override
  String get eventDateLabel => 'Datum';

  @override
  String get eventTimeLabel => 'Uhrzeit';

  @override
  String get eventLocationLabel => 'Treffpunkt';

  @override
  String get eventLocationHint => 'z. B. Marktplatz oder Bar-Name';

  @override
  String get eventBudgetLabel => 'Budget in € (optional)';

  @override
  String get eventBudgetHint => 'z. B. 25,00';

  @override
  String get eventSaveAction => 'Event speichern';

  @override
  String get eventDeleteAction => 'Event löschen';

  @override
  String get eventDeleteConfirmTitle => 'Event löschen?';

  @override
  String get eventDeleteConfirmBody =>
      'Das Event und zugehörige Erinnerungen werden dauerhaft entfernt.';

  @override
  String get eventDetailTitle => 'Event-Details';

  @override
  String eventCreatedBy(String name) {
    return 'Erstellt von $name';
  }

  @override
  String eventBudgetValue(String amount) {
    return 'Budget: $amount';
  }

  @override
  String get eventBudgetNone => 'Kein Budget angegeben';

  @override
  String get eventRsvpSectionTitle => 'Deine Antwort';

  @override
  String get eventRsvpGoing => 'Dabei';

  @override
  String get eventRsvpMaybe => 'Vielleicht';

  @override
  String get eventRsvpDeclined => 'Nicht dabei';

  @override
  String get eventParticipantsTitle => 'Teilnehmer';

  @override
  String eventParticipantsCount(int going, int maybe, int declined) {
    return '$going dabei · $maybe vielleicht · $declined abgesagt';
  }

  @override
  String get eventParticipantsEmpty => 'Noch keine Rückmeldungen.';

  @override
  String get eventCommentsTitle => 'Kommentare';

  @override
  String get eventCommentInputHint => 'Kommentar schreiben…';

  @override
  String get eventCommentSendAction => 'Kommentar senden';

  @override
  String get eventCommentsEmpty => 'Noch keine Kommentare zu diesem Event.';

  @override
  String get eventCommentDeleteConfirmBody =>
      'Möchtest du diesen Kommentar wirklich löschen?';

  @override
  String get eventRemindersTitle => 'Erinnerungen';

  @override
  String get eventRemindersScheduleHint =>
      'Standardmäßig 24 Stunden und 2 Stunden vor Beginn (in deiner Ortszeit angezeigt).';

  @override
  String eventReminder24hLabel(String dateTime) {
    return '24 h vorher: $dateTime';
  }

  @override
  String eventReminder2hLabel(String dateTime) {
    return '2 h vorher: $dateTime';
  }

  @override
  String get eventRemindersPushPhase3Note =>
      'Zeiten werden serverseitig synchronisiert; Push-Zustellung wird in Phase 3 aktiviert.';

  @override
  String get kafuMemberProfileTitle => 'Mitgliederprofil';

  @override
  String kafuMemberJoinedAt(String date) {
    return 'Dabei seit $date';
  }

  @override
  String get kafuMemberStartPrivateChat => 'Private Nachricht senden';

  @override
  String get kafuMemberStatsTitle => 'Persönliche Statistiken';

  @override
  String get kafuMemberStatsPhase4Body =>
      'Persönliche Statistiken aus gemeinsamen Events, Uploads, Tippspiel und Aktivitäten folgen in Phase 4 auf Basis echter Gruppendaten.';

  @override
  String get kafuMemberNotFound =>
      'Dieses Mitglied wurde in der Gruppe nicht gefunden.';

  @override
  String get kafuMembersSectionAction => 'Profil ansehen';

  @override
  String get homeQuickActionProposeRestaurant => 'Restaurant vorschlagen';

  @override
  String get homeQuickActionSubmitPrediction => 'Tipp abgeben';

  @override
  String get homeUpcomingMatchesTitle => 'Anstehende Spiele';

  @override
  String get homeUpcomingMatchesEmptyTitle => 'Keine anstehenden Spiele';

  @override
  String get homeUpcomingMatchesEmptyBody =>
      'Sobald neue Partien verfügbar sind, erscheinen sie hier.';

  @override
  String get homeOpenFootballAction => 'Zum Tippspiel';

  @override
  String get homeOpenRestaurantsAction => 'Restaurant-Voting';

  @override
  String get homeOpenRestaurantRoundsTitle => 'Offene Restaurant-Runden';

  @override
  String get homeOpenNotificationsAction => 'Benachrichtigungen öffnen';

  @override
  String get restaurantsTitle => 'Restaurant-Voting';

  @override
  String get restaurantsTabRounds => 'Abstimmungen';

  @override
  String get restaurantsTabProposals => 'Vorschläge';

  @override
  String get restaurantsProposeAction => 'Restaurant vorschlagen';

  @override
  String get restaurantsCreateRoundAction => 'Runde starten';

  @override
  String get restaurantsEmptyTitle => 'Noch keine Restaurants vorgeschlagen';

  @override
  String get restaurantsEmptyBody =>
      'Schlage das erste Restaurant für eure Gruppe vor.';

  @override
  String get restaurantsRoundsEmptyTitle => 'Keine Abstimmungsrunden';

  @override
  String get restaurantsRoundsEmptyBody =>
      'Starte eine Runde mit mindestens zwei vorgeschlagenen Restaurants.';

  @override
  String get restaurantProposeTitle => 'Restaurant vorschlagen';

  @override
  String get restaurantEditTitle => 'Restaurant bearbeiten';

  @override
  String get restaurantNameLabel => 'Name';

  @override
  String get restaurantNameHint => 'z. B. Trattoria Da Luigi';

  @override
  String get restaurantAddressLabel => 'Adresse';

  @override
  String get restaurantAddressHint => 'z. B. Hauptstraße 12, 60313 Frankfurt';

  @override
  String get restaurantPriceLevelLabel => 'Preisniveau';

  @override
  String get restaurantPriceLevel1 => '€ · Günstig';

  @override
  String get restaurantPriceLevel2 => '€€ · Mittel';

  @override
  String get restaurantPriceLevel3 => '€€€ · Gehoben';

  @override
  String get restaurantPriceLevel4 => '€€€€ · Exklusiv';

  @override
  String get restaurantNotesLabel => 'Infos & Hinweise (optional)';

  @override
  String get restaurantNotesHint =>
      'z. B. Gute vegane Optionen, Reservierung empfohlen';

  @override
  String get restaurantImagesLabel => 'Bilder (optional, max. 5)';

  @override
  String get restaurantAddImageAction => 'Bild hinzufügen';

  @override
  String get restaurantRemoveImageAction => 'Bild entfernen';

  @override
  String get restaurantSaveAction => 'Restaurant speichern';

  @override
  String get restaurantDeleteAction => 'Restaurant löschen';

  @override
  String get restaurantDeleteConfirmTitle => 'Restaurant löschen?';

  @override
  String get restaurantDeleteConfirmBody =>
      'Dieser Restaurant-Vorschlag und zugehörige Bilder werden dauerhaft entfernt.';

  @override
  String restaurantProposedBy(String name) {
    return 'Vorgeschlagen von $name';
  }

  @override
  String get restaurantRoundCreateTitle => 'Neue Abstimmungsrunde';

  @override
  String get restaurantRoundTitleLabel => 'Titel der Runde';

  @override
  String get restaurantRoundTitleHint => 'z. B. Freitagabend Essen gehen';

  @override
  String get restaurantRoundSelectCandidatesLabel =>
      'Restaurants auswählen (mind. 2)';

  @override
  String get restaurantRoundNeedTwoProposals =>
      'Schlage zuerst mindestens zwei Restaurants vor, um eine Abstimmungsrunde zu starten.';

  @override
  String get restaurantRoundClosesAtLabel => 'Abstimmung endet am';

  @override
  String get restaurantRoundClosesDateLabel => 'Enddatum';

  @override
  String get restaurantRoundClosesTimeLabel => 'Endzeit';

  @override
  String get restaurantRoundStartSubmit => 'Abstimmung starten';

  @override
  String get restaurantRoundDetailTitle => 'Restaurant-Abstimmung';

  @override
  String get restaurantRoundOpenBadge => 'Offen';

  @override
  String get restaurantRoundClosedBadge => 'Beendet';

  @override
  String restaurantRoundClosesAtValue(String dateTime) {
    return 'Endet: $dateTime';
  }

  @override
  String get restaurantRoundClosedHint =>
      'Diese Runde ist beendet. Stimmen können nicht mehr geändert werden.';

  @override
  String get restaurantRoundVoteHint =>
      'Eine Stimme pro Person – du kannst deine Wahl bis zum Ende der Runde ändern.';

  @override
  String get restaurantRoundCloseAction => 'Runde beenden';

  @override
  String get restaurantRoundCloseConfirmBody =>
      'Nach dem Beenden können keine Stimmen mehr abgegeben oder geändert werden.';

  @override
  String get restaurantRoundLeadingBadge => 'Führend';

  @override
  String get restaurantRoundTiedLeadingBadge => 'Gleichstand · Führend';

  @override
  String get restaurantRoundTieBanner =>
      'Aktuell Gleichstand – alle führenden Restaurants sind hervorgehoben.';

  @override
  String get restaurantRoundYourVoteBadge => 'Deine Stimme';

  @override
  String restaurantRoundVoteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Stimmen',
      one: '1 Stimme',
      zero: 'Keine Stimmen',
    );
    return '$_temp0';
  }

  @override
  String get restaurantRoundNotFound =>
      'Diese Abstimmungsrunde wurde nicht gefunden.';

  @override
  String get footballTitle => 'Fußball';

  @override
  String get footballTabMatches => 'Spiele';

  @override
  String get footballTabStandings => 'Tabellen';

  @override
  String get footballTabLeaderboard => 'Rangliste';

  @override
  String get footballTabChallenges => 'Challenges';

  @override
  String get footballCompetitionAll => 'Alle';

  @override
  String get footballCompetitionBundesliga => 'Bundesliga';

  @override
  String get footballCompetitionChampionsLeague => 'Champions League';

  @override
  String footballMatchdayLabel(int matchday) {
    return 'Spieltag $matchday';
  }

  @override
  String get footballStatusScheduled => 'Anstehend';

  @override
  String get footballStatusLive => 'Live';

  @override
  String get footballStatusFinished => 'Beendet (90\')';

  @override
  String get footballStatusPostponed => 'Verlegt';

  @override
  String get footballStatusCancelled => 'Abgesagt';

  @override
  String get footballMatchesEmptyTitle => 'Keine Spiele gefunden';

  @override
  String get footballMatchesEmptyBody =>
      'Für diesen Wettbewerb liegen aktuell keine Spiele vor.';

  @override
  String get footballMatchDetailTitle => 'Spieldetails & Tipp';

  @override
  String get footballMatchNotFound => 'Dieses Spiel wurde nicht gefunden.';

  @override
  String footballKickoffLabel(String dateTime) {
    return 'Anpfiff: $dateTime';
  }

  @override
  String get footballScore90Label => 'Ergebnis nach 90 Min.';

  @override
  String get footballYourPredictionTitle => 'Dein Tipp';

  @override
  String get footballPredictionHomeLabel => 'Tore Heim';

  @override
  String get footballPredictionAwayLabel => 'Tore Gast';

  @override
  String get footballPredictionSaveAction => 'Tipp speichern';

  @override
  String get footballPredictionUpdateAction => 'Tipp ändern';

  @override
  String get footballPredictionSavedMessage => 'Dein Tipp wurde gespeichert.';

  @override
  String get footballPredictionLockedHint =>
      'Der Anpfiff ist erfolgt – Tipps sind ab jetzt gesperrt.';

  @override
  String get footballPredictionCancelledHint =>
      'Dieses Spiel wurde abgesagt und wird nicht gewertet.';

  @override
  String get footballPredictionNoneYet => 'Noch kein Tipp abgegeben';

  @override
  String footballPredictionValue(int home, int away) {
    return 'Dein Tipp: $home:$away';
  }

  @override
  String get footballGroupPredictionsTitle => 'Tipps der Gruppe';

  @override
  String get footballForeignPredictionsHidden =>
      'Fremde Tipps sind bis zum Anpfiff verdeckt und werden danach automatisch sichtbar.';

  @override
  String get footballGroupPredictionsEmpty =>
      'Für dieses Spiel wurden noch keine Tipps abgegeben.';

  @override
  String footballPointsBadge(int points) {
    return '$points Pkt.';
  }

  @override
  String get footballPointsExactBadge => 'Exakt · +5 Pkt.';

  @override
  String get footballPointsGoalDiffBadge => 'Differenz · +3 Pkt.';

  @override
  String get footballPointsTendencyBadge => 'Tendenz · +1 Pkt.';

  @override
  String get footballPointsZeroBadge => '0 Pkt.';

  @override
  String get footballScoringRulesTitle => 'Punkteregel (90 Min.)';

  @override
  String get footballScoringRulesBody =>
      '5 Pkt. exaktes Ergebnis · 3 Pkt. richtige Tordifferenz (auch bei anderem Unentschieden) · 1 Pkt. richtige Tendenz · 0 Pkt. falsch. Es zählt nur die höchste Stufe.';

  @override
  String get footballStandingsEmptyTitle => 'Keine Tabelle verfügbar';

  @override
  String get footballStandingsEmptyBody =>
      'Sobald Tabellendaten synchronisiert wurden, erscheinen sie hier.';

  @override
  String get footballStandingsColRank => '#';

  @override
  String get footballStandingsColTeam => 'Verein';

  @override
  String get footballStandingsColPlayed => 'Sp';

  @override
  String get footballStandingsColGoalDiff => 'Diff';

  @override
  String get footballStandingsColPoints => 'Pkt';

  @override
  String get footballLeaderboardOverall => 'Gesamt';

  @override
  String get footballLeaderboardMatchday => 'Spieltag';

  @override
  String get footballLeaderboardEmptyTitle => 'Noch keine Rangliste';

  @override
  String get footballLeaderboardEmptyBody =>
      'Sobald die ersten Spiele ausgewertet wurden, erscheint hier eure Gruppen-Rangliste.';

  @override
  String footballLeaderboardPoints(int points) {
    return '$points Pkt.';
  }

  @override
  String footballLeaderboardStats(int exact, int correct) {
    return '$exact exakt · $correct richtig';
  }

  @override
  String get footballChallengesTitle => 'Gruppen-Challenges';

  @override
  String get footballChallengesEmptyTitle => 'Noch keine Challenge-Daten';

  @override
  String get footballChallengesEmptyBody =>
      'Nach den ersten ausgewerteten Spielen füllen sich die Challenges automatisch.';

  @override
  String get footballChallengeBestMatchdayTitle => 'Bester Spieltag';

  @override
  String get footballChallengeBestMatchdaySubtitle =>
      'Höchste Punktzahl an einem einzelnen Spieltag';

  @override
  String get footballChallengeFirstTo100Title => 'Zuerst 100 Punkte';

  @override
  String get footballChallengeFirstTo100Subtitle =>
      'Wer knackt zuerst die 100-Punkte-Marke?';

  @override
  String get footballChallengeMostExactTitle => 'Meiste exakte Tipps';

  @override
  String get footballChallengeMostExactSubtitle =>
      'Die meisten 5-Punkte-Volltreffer der Gruppe';

  @override
  String get footballChallengeNoLeader => 'Noch kein Führender';

  @override
  String footballChallengeProgressTo100(int points) {
    return '$points / 100 Punkte';
  }

  @override
  String footballChallengeExactCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exakte Tipps',
      one: '1 exakter Tipp',
      zero: '0 exakte Tipps',
    );
    return '$_temp0';
  }

  @override
  String get footballDemoBadge => 'DEMO-MODUS';

  @override
  String get footballDemoBannerTitle => 'Demo-Modus aktiv (Beispieldaten)';

  @override
  String get footballDemoBannerBody =>
      'Es ist derzeit keine externe Fußball-API konfiguriert. Alle gezeigten Spiele, Tipps und Ranglisten sind lokale Beispieldaten und fließen niemals in echte Gruppen-Ranglisten ein.';

  @override
  String get footballDemoPreviewToggleLabel => 'Demo-Ansicht';

  @override
  String get footballDemoResetAction => 'Demo zurücksetzen';

  @override
  String get footballSyncAction => 'Spiele aktualisieren';

  @override
  String get footballSyncDemoNotice =>
      'Keine Fußball-API konfiguriert – Demo-Modus bleibt aktiv.';

  @override
  String footballSyncCompletedMessage(int count) {
    return '$count Spiele aktualisiert.';
  }

  @override
  String footballRankLabel(int rank) {
    return 'Platz $rank';
  }

  @override
  String get footballPredictionLockedBadge => 'Gesperrt';

  @override
  String get footballPredictionOpenBadge => 'Tipp offen';

  @override
  String get footballPredictionScorePending => 'Auswertung nach Spielende';

  @override
  String get footballPredictionGoalError =>
      'Bitte gib gültige Tore (0–20) ein.';

  @override
  String get footballPredictionAfterKickoffError =>
      'Der Anpfiff ist bereits erfolgt. Dein Tipp konnte nicht mehr gespeichert werden.';

  @override
  String get footballLeaderboardMatchdaySelectHint => 'Spieltag auswählen';

  @override
  String get footballLeaderboardNoMatchdays =>
      'Noch keine Spieltage ausgewertet.';

  @override
  String get footballChallengeAchievedBadge => 'Erreicht!';

  @override
  String footballChallengeBestMatchdayDetail(int points, int matchday) {
    return '$points Pkt. (Spieltag $matchday)';
  }

  @override
  String get footballStandingsColWon => 'S';

  @override
  String get footballStandingsColDrawn => 'U';

  @override
  String get footballStandingsColLost => 'N';

  @override
  String get footballDemoIsolationNote =>
      'Demo-Tipps bleiben nur lokal und verändern keine echten Gruppen-Ranglisten.';

  @override
  String get settingsNotificationsTitle => 'Benachrichtigungen';

  @override
  String get settingsNotificationsSubtitle =>
      'Push-Mitteilungen einzeln pro Kategorie steuern.';

  @override
  String get notificationsSettingsTitle => 'Benachrichtigungen';

  @override
  String get notificationsMasterToggleTitle => 'Benachrichtigungen aktivieren';

  @override
  String get notificationsMasterToggleSubtitle =>
      'Steuert alle Push- und In-App-Benachrichtigungen für dein Konto.';

  @override
  String get notificationsCategoriesHeader => 'Kategorien';

  @override
  String get notificationsSelfMuteNote =>
      'Über deine eigenen Aktionen erhältst du keine Benachrichtigung.';

  @override
  String get notificationsCategoryChatTitle => 'Neue Nachrichten';

  @override
  String get notificationsCategoryChatSubtitle =>
      'Gruppenchat und private Einzelchats';

  @override
  String get notificationsCategoryInvitationTitle => 'Einladungen';

  @override
  String get notificationsCategoryInvitationSubtitle =>
      'Neue Gruppen-Einladungen und Beitritte';

  @override
  String get notificationsCategoryEventChangeTitle => 'Neue & geänderte Events';

  @override
  String get notificationsCategoryEventChangeSubtitle =>
      'Wenn Treffen erstellt, geändert oder abgesagt werden';

  @override
  String get notificationsCategoryEventReminderTitle => 'Event-Erinnerungen';

  @override
  String get notificationsCategoryEventReminderSubtitle =>
      'Automatisch 24 Stunden und 2 Stunden vor Beginn';

  @override
  String get notificationsCategoryPollTitle => 'Neue Umfragen';

  @override
  String get notificationsCategoryPollSubtitle =>
      'Umfragen im Gruppenchat und Abstimmungen';

  @override
  String get notificationsCategoryKickoffTitle => 'Anpfiff-Erinnerungen';

  @override
  String get notificationsCategoryKickoffSubtitle =>
      'Kurz vor Anpfiff an offene Tipps erinnern';

  @override
  String get notificationsCategoryPredictionResultsTitle =>
      'Tippspiel-Ergebnisse';

  @override
  String get notificationsCategoryPredictionResultsSubtitle =>
      'Punkte und Ranglisten-Updates nach Spielende';

  @override
  String get notificationsDevicePushTitle => 'Push auf diesem Gerät';

  @override
  String get notificationsDevicePushEnableAction =>
      'Gerät für Push registrieren';

  @override
  String get notificationsDevicePushRegistered =>
      'Dieses Gerät ist für Push-Benachrichtigungen registriert.';

  @override
  String get notificationsDevicePushUnavailable =>
      'Push-Berechtigung nicht erteilt oder auf diesem Gerät nicht unterstützt.';

  @override
  String get notificationsInboxTitle => 'Benachrichtigungen';

  @override
  String get notificationsMarkAllReadAction => 'Alle gelesen';

  @override
  String get notificationsInboxEmptyTitle => 'Alles auf dem neuesten Stand';

  @override
  String get notificationsInboxEmptyBody =>
      'Neue Hinweise zu Chat, Events, Umfragen und dem Tippspiel erscheinen hier.';

  @override
  String notificationsUnreadBadge(int count) {
    return '$count ungelesen';
  }

  @override
  String get notificationsDeepLinkError =>
      'Das Ziel dieser Benachrichtigung konnte nicht geöffnet werden.';

  @override
  String get notificationsMarkReadAction => 'Als gelesen markieren';

  @override
  String get notificationsAllMarkedReadMessage =>
      'Alle Benachrichtigungen wurden als gelesen markiert.';

  @override
  String get notificationsReadLabel => 'Gelesen';

  @override
  String get notificationsUnreadLabel => 'Ungelesen';

  @override
  String get notificationsSettingsSavedMessage =>
      'Benachrichtigungseinstellungen gespeichert.';

  @override
  String get notificationsOpenSettingsAction =>
      'Benachrichtigungseinstellungen';

  @override
  String get notificationsDevicePushDisableAction => 'Gerät abmelden';

  @override
  String get notificationsDevicePushDisabled =>
      'Push-Benachrichtigungen sind auf diesem Gerät deaktiviert.';

  @override
  String get notificationsLoadMoreAction => 'Ältere Benachrichtigungen laden';

  @override
  String get appUpdateSectionTitle => 'App & Updates';

  @override
  String appUpdateCurrentVersion(String version) {
    return 'Installierte Version: $version';
  }

  @override
  String get appUpdateVersionUnknown => 'Installierte Version nicht verfügbar';

  @override
  String get appUpdateNotConfigured => 'Update-Quelle nicht konfiguriert';

  @override
  String get appUpdateNotConfiguredHint =>
      'Dieser Build enthält keine GitHub-Update-Quelle. Neue Versionen müssen manuell installiert werden.';

  @override
  String get appUpdateUnsupported =>
      'In-App-Updates sind nur unter Android verfügbar.';

  @override
  String get appUpdateIdle => 'Noch nicht nach Updates gesucht.';

  @override
  String get appUpdateCheckAction => 'Nach Updates suchen';

  @override
  String get appUpdateChecking => 'Suche nach Updates …';

  @override
  String get appUpdateUpToDate => 'Du nutzt die neueste Version.';

  @override
  String appUpdateAvailableStatus(String version) {
    return 'Neue Version $version verfügbar';
  }

  @override
  String get appUpdateShowAction => 'Update anzeigen';

  @override
  String get appUpdateDialogTitle => 'Update verfügbar';

  @override
  String appUpdateNewVersion(String version) {
    return 'Neue Version: $version';
  }

  @override
  String get appUpdateReleaseNotesTitle => 'Neuerungen';

  @override
  String get appUpdateNoReleaseNotes => 'Keine Versionshinweise vorhanden.';

  @override
  String appUpdateDownloadSize(String size) {
    return 'Downloadgröße: $size MB';
  }

  @override
  String get appUpdateLaterAction => 'Später';

  @override
  String get appUpdateNowAction => 'Jetzt aktualisieren';

  @override
  String appUpdateDownloading(int percent) {
    return 'Wird heruntergeladen … $percent %';
  }

  @override
  String get appUpdatePermissionTitle => 'Installation erlauben';

  @override
  String get appUpdatePermissionBody =>
      'Damit KAFU das Update installieren kann, erlaube in den Android-Einstellungen „Unbekannte Apps installieren“ für KAFU und tippe danach auf „Installieren“.';

  @override
  String get appUpdateOpenSettingsAction => 'Einstellungen öffnen';

  @override
  String get appUpdateInstallAction => 'Installieren';

  @override
  String get appUpdateInstallStarted =>
      'Der Android-Installer wurde geöffnet. Bestätige dort die Aktualisierung – deine Daten bleiben erhalten.';

  @override
  String get appUpdateRetryAction => 'Erneut versuchen';

  @override
  String get appUpdateCloseAction => 'Schließen';

  @override
  String get appUpdateErrorVersionUnavailable =>
      'Die installierte Version konnte nicht ermittelt werden.';

  @override
  String get appUpdateErrorNoRelease =>
      'Es wurde noch kein veröffentlichtes Release gefunden.';

  @override
  String get appUpdateErrorRateLimited =>
      'GitHub meldet zu viele Anfragen. Bitte später erneut versuchen.';

  @override
  String get appUpdateErrorInvalidRelease =>
      'Das Release hat ein ungültiges Format (erwartet z. B. v1.0.0+4).';

  @override
  String get appUpdateErrorNoApk => 'Das Release enthält keine APK-Datei.';

  @override
  String get appUpdateErrorUntrusted =>
      'Die Download-Adresse ist nicht vertrauenswürdig und wurde blockiert.';

  @override
  String get appUpdateErrorDownload =>
      'Der Download ist fehlgeschlagen. Bitte erneut versuchen.';

  @override
  String get appUpdateErrorChecksum =>
      'Die Prüfsumme der heruntergeladenen Datei stimmt nicht. Die Datei wurde gelöscht.';

  @override
  String get appUpdateErrorInstall =>
      'Die Installation konnte nicht gestartet werden.';
}
