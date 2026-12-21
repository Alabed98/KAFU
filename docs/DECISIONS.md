# KAFU – Architektur- und Produktentscheidungen (DECISIONS)

Stand: 12.12.2026 · Basis: `PRD.md` (v1.0) & `GEMINI.md`

Dieses Dokument protokolliert alle verbindlichen technischen Festlegungen, Auflösungen von Spannungsfeldern zwischen `PRD.md` und `GEMINI.md` sowie offene Produktentscheidungen aus `PRD.md` Abschnitt 11. Anforderungen in `PRD.md` werden ohne ausdrückliche Nutzerzustimmung nicht verändert.

---

## Entscheidungsprotokoll (ADRs)

### ADR-001 (K-1): Feature-Verzeichnis `lib/features/kafu/` in Kleinschreibung
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** `GEMINI.md` führt die Feature-Liste als `auth`, `group`, `home`, `chat`, `events`, `restaurants`, `football`, `KAFU`, `expenses`, `notifications`, `settings`. Dart-Paket- und Dateikonventionen (`lowercase_with_underscores`) verlangen jedoch durchgehend kleingeschriebene Verzeichnis- und Dateinamen; Großschreibung führt auf case-sensitiven Dateisystemen (Linux/CI) leicht zu Importfehlern und Lint-Warnungen.
- **Entscheidung:** Das Feature-Verzeichnis wird als `lib/features/kafu/` (Kleinschreibung) angelegt. Produktname, Logo, Tab-Beschriftung und UI-Texte bleiben unverändert **`KAFU`**.
- **Auswirkungen:** Vollständige Konformität mit `dart analyze` / `flutter_lints` und plattformübergreifende Import-Sicherheit ohne Änderung der fachlichen Bedeutung.

---

### ADR-002 (K-2): Nachverfolgung unnummerierter PRD-Abschnitte ohne Änderung von `PRD.md`
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** `PRD.md` vergibt in §4.1–§4.8 genau 42 explizite IDs (`AUTH-1..3`, `GRP-1..3`, `HOME-1..4`, `CHAT-1..6`, `EVT-1..6`, `RES-1..3`, `FB-1..7`, `KAFU-1..5`, `EXP-1..5`), während §2 (Rollen), §3 (Navigation), §4.9 (Benachrichtigungen), §4.10 (Einstellungen), §5 (Design), §6 (Nicht-funktionale Anforderungen), §7 (Datenmodell) und §9 (Definition of Done) keine eigenen Kurz-IDs tragen.
- **Entscheidung:** `PRD.md` bleibt unverändert. In `docs/PROGRESS.md` und allen Phasenberichten werden die unnummerierten Bereiche explizit unter ihren Abschnittskennungen (`PRD §2`, `PRD §3`, `PRD §4.9`, `PRD §4.10`, `PRD §5`, `PRD §6`, `PRD §7`, `PRD §9`) mitgeführt.
- **Auswirkungen:** 100-%-Anforderungsabdeckung im Tracking ohne Eingriff in die Quelle der Wahrheit.

---

### ADR-003 (K-3): Zeitliche Aufteilung von `EVT-6` (Event-Erinnerungen per Push)
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** `EVT-6` (Push-Erinnerungen standardmäßig 24 h und 2 h vorher, Anpassung bei Event-Änderung/-Löschung) steht in `PRD.md` unter §4.4 Events (P1, Phase 2), während Firebase Cloud Messaging (Push) im Phasenplan (`PRD.md` §8) erst in **Phase 3** vorgesehen ist.
- **Entscheidung:**
  - **Phase 2:** Event-Zeiten werden konsequent in UTC gespeichert und lokal angezeigt; das Datenmodell für Erinnerungszeitpunkte (24 h / 2 h) sowie Änderungs- und Lösch-Hooks inkl. Unit-Tests der Terminberechnung werden implementiert.
  - **Phase 3:** Die tatsächliche FCM-Push-Auslieferung für `EVT-6` und `PRD §4.9` wird über Cloud Functions aktiviert und auf echten Geräten getestet.
- **Auswirkungen:** Keine Vorab-Attrappe für Push in Phase 2; `EVT-6` gilt erst nach erfolgreicher Phase-3-Push-Verifikation als „Getestet / Fertig“.

---

### ADR-004 (K-4): Ehrliche Home-Kacheln und Schnellaktionen (`HOME-2` / `HOME-3`)
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** `HOME-2` und `HOME-3` (Phase 2) sehen u. a. „anstehende Spiele“, „Restaurant vorschlagen“ und „Tipp abgeben“ vor, deren Ziel-Features erst in Phase 3 entstehen. `GEMINI.md` verbietet strikt tote Buttons und nicht bedienbare Attrappen.
- **Entscheidung:**
  - In **Phase 1** zeigen noch nicht umgesetzte Tabs (`Home`, `Chat`, `Events`, `Fußball`) ausschließlich ehrliche, klare Status-Hinweise ohne Schein-Interaktionen.
  - In **Phase 2** zeigt Home nur bereits funktionsfähige Module (nächstes Event, neueste Nachrichten, offene Chat-Umfragen, echter Aktivitätsfeed) und funktionierende Schnellaktionen („Treffen erstellen“, „Nachricht schreiben“).
  - In **Phase 3** werden Restaurant-Abstimmungen, anstehende Spiele sowie die Schnellaktionen „Restaurant vorschlagen“ und „Tipp abgeben“ freigeschaltet.
- **Auswirkungen:** Jeder sichtbare Button hat jederzeit eine echte, getestete Funktion.

---

### ADR-005 (K-5): Inkrementelle phasenübergreifende Umsetzung von `AUTH-3`, `KAFU-1`, `KAFU-2` und `PRD §4.10`
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** Einige P1-Anforderungen greifen auf Daten späterer Phasen zu: `AUTH-3` (Account löschen inkl. Anonymisierung von Nachrichten und Ausgaben), `KAFU-1` (Profile inkl. persönlicher Statistiken aus Phase 4) und `PRD §4.10` (Einstellungen inkl. Push-Schalter aus Phase 3 und finaler Datenschutzerklärung aus Phase 5).
- **Entscheidung:** Inkrementeller Ausbau ohne Verlust von Sicherheit oder Lauffähigkeit:
  - **Phase 1:** Basis-`deleteAccount` (Letzter-Admin-Regel, Löschung von `users/{uid}`, `users/{uid}/private/*`, eigenen Avataren, Mitgliedschaften und Firebase-Auth-Konto), Basis-`KAFU-2` (Gruppenname/-bild, Mitglieder, Einladungen, Rollen), Basis-`PRD §4.10` (Profil, Passwort, Mitgliederverwaltung, Datenschutz-Erstfassung, Logout, Account löschen).
  - **Phase 2:** Erweiterung von `AUTH-3` um Anonymisierung eigener Chat-Nachrichten und Bereinigung eigener Chat-Medien; Umsetzung von `KAFU-1` (Mitgliederprofile + Beitrittsdatum) und vollständigem `KAFU-2`.
  - **Phase 3:** Ergänzung der granularen Benachrichtigungseinstellungen (`PRD §4.9` / `§4.10`).
  - **Phase 4:** Erweiterung von `AUTH-3` um Anonymisierung von Ausgaben (Salden bleiben exakt erhalten) sowie Vervollständigung der persönlichen Statistiken in `KAFU-1` und `KAFU-5`.
  - **Phase 5:** Juristische/fachliche Finalisierung der Datenschutzerklärung und End-to-End-DSGVO-Audit.
- **Auswirkungen:** Jede Phase bleibt in sich konsistent, testbar und ehrlich im Fortschrittsstatus ausgewiesen.

---

### ADR-006 (K-6): Verbindliche Sicherheits- und Datenmodell-Verträge (`PRD §7`)
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** Mehrere nicht verhandelbare Sicherheitsanforderungen (`GRP-3`, `FB-4`, `FB-5`, `EXP-1..4`, `PRD §4.9`) erfordern eindeutige server-autoritative Schema-Festlegungen über die grobe Pfadübersicht in `PRD §7` hinaus.
- **Entscheidung:**
  1. **Atomares 10-Mitglieder-Limit (`GRP-3`):** `groups/{groupId}` führt ein ausschließlich serverseitig geschriebenes Feld `memberCount` (`int`). Alle Beitritte (`joinGroupByInvite`), Entfernungen (`removeMember`), Austritte (`leaveGroup`) und Account-Löschungen (`deleteAccount`) aktualisieren `memberCount` und `groupMembers/{uid}` in einer atomaren Firestore-Transaktion (`memberCount < 10`).
  2. **Einladungen (`GRP-2`):** Einladungscodes werden kryptografisch zufällig generiert; in `invitations/{codeHash}` wird ausschließlich der **SHA-256-Hash** gespeichert. `invitations/*` ist in `firestore.rules` für Clients zu 100 % gesperrt (`allow read, write: if false`). Admins listen aktive Einladungen ausschließlich über die Callable Function `listInvitations({ groupId })` (Metadaten ohne Klartext-Code).
  3. **Verdeckte Tipps vor Anpfiff (`FB-4` / `FB-5`):** Da Firestore Security Rules keine Query-Filter sind, wird der Anpfiffzeitpunkt (`kickoffAt`) serverseitig auf dem Tipp-Dokument gespiegelt (und bei Spielverlegung per Server-Sync aktualisiert) **oder** fremde Tipps erst ab Serverzeit `request.time >= kickoffAt` über Rules/Server freigegeben. Tipp-Abgaben und -Änderungen nach Anpfiff werden anhand der Serverzeit abgelehnt.
  4. **Benachrichtigungsschutz (`PRD §4.9`):** Dokumente unter `groups/{groupId}/notifications/{notificationId}` tragen zwingend `recipientUid`. `firestore.rules` erlauben das Lesen ausschließlich für `request.auth.uid == resource.data.recipientUid` (sowie geprüfte Gruppenmitgliedschaft), damit keine Hinweise auf private Chats an andere Mitglieder oder Admins leaken.
  5. **KAFU-Kasse (`EXP-1..5`):** Ausgaben- und Ausgleichs-Writes laufen über validierte Callable Functions mit Transaktion: Beträge ausschließlich als positive Ganzzahl in Cent (EUR), Summe der Anteile exakt gleich Gesamtbetrag, deterministische Restcent-Verteilung nach Mitglieds-ID, alle Beteiligten sind geprüfte Mitglieder der Gruppe. Berechnete Salden werden server-autoritativ geschrieben und sind für Clients schreibgeschützt.
  6. **Default Deny & Privatchat-Isolation:** `firestore.rules` und `storage.rules` starten mit Default Deny (`allow read, write: if false`). Private 1:1-Chats (`type == 'private'`) sind ausschließlich für `participantIds` les- und schreibbar – ausdrücklich **ohne Admin-Bypass**.
- **Auswirkungen:** Alle Sicherheitsanforderungen sind in automatisierten Emulator-Regeltests präzise prüfbar.

---

### ADR-007: Verbindliche EU-Region `europe-west3` (Frankfurt)
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** `PRD.md` §6 und `GEMINI.md` verlangen DSGVO-konforme Speicherung und Verarbeitung aller Ressourcen in der EU. Eine nachträgliche Regionsänderung von Firestore/Storage ist mit hohem Migrationsaufwand verbunden.
- **Entscheidung:** Sämtliche Firebase- und GCP-Ressourcen (Cloud Firestore, Cloud Storage, Cloud Functions v2) werden verbindlich in **`europe-west3` (Frankfurt, Deutschland)** betrieben. Alle Callable/Trigger Functions konfigurieren explizit `region: 'europe-west3'` (zentral definiert in `functions/src/config/region.ts`).
- **Auswirkungen:** Einheitliche EU-Datenhaltung, geringe Latenz für deutschsprachige Nutzergruppen, einfache Nachweisbarkeit im DSGVO-Audit.

---

### ADR-008: Emulator-first Entwicklung mit lokalem Projektalias `demo-kafu-local`
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** Cloud Functions und Cloud Storage erfordern in der Cloud den kostenpflichtigen Firebase Blaze-Tarif (`PRD.md` §10), dessen Aktivierung gemäß `GEMINI.md` erst nach ausdrücklicher Nutzerbestätigung erfolgen darf. Zudem verlangt `GEMINI.md` lokale Entwicklung und Tests gegen die Firebase Emulator Suite.
- **Entscheidung:**
  - `.firebaserc` nutzt lokal den Firebase-Demo-Projektalias **`demo-kafu-local`**, der von der Firebase Emulator Suite vollständig lokal ohne Cloud-Konto ausgeführt wird.
  - Die Flutter-App schaltet über `--dart-define=USE_FIREBASE_EMULATORS=true` gezielt auf die lokalen Emulatoren um (Auth `9099`, Firestore `8080`, Functions `5001`, Storage `9199`).
  - Kein automatisches Deployment in produktive Projekte; produktive Firebase-Konfiguration folgt erst nach Nutzerfreigabe gemäß `docs/FIREBASE.md`.
- **Auswirkungen:** Phase 1 kann vollständig lokal, kostenlos, reproduzierbar und sicher entwickelt und getestet werden.

---

### ADR-009 (K-7): Ausrichtung der Projekt-Agenten auf den KAFU-Tech-Stack
- **Datum:** 08.12.2026
- **Status:** Beschlossen
- **Kontext:** Die ursprünglichen Rollenbeschreibungen in `.agents/agents/*.md` waren auf ein natives Android-Projekt (Kotlin/Jetpack/Room) ausgerichtet und passten nicht zum KAFU-Stack (Flutter/Dart/Riverpod/GoRouter/Firebase für iOS & Android).
- **Entscheidung:** Alle 6 Projekt-Agenten (`master`, `ux-experte`, `design-experte`, `datenbank-experte`, `coding-experte`, `security-experte`) arbeiten nach den auf KAFU aktualisierten Rollenbeschreibungen und dem Handoff-Modell in `docs/IMPLEMENTATION_PLAN.md` §3. Bei Zielkonflikten gilt strikt: **Sicherheit > Korrektheit > PRD-Treue > UX > Design > Geschwindigkeit**.

---

### ADR-010: Verwendung von `package:material_ui/material_ui.dart` unter Flutter 3.50
- **Datum:** 09.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 1)
- **Kontext:** In der installierten stabilen Flutter-Version `3.50.2` (Dart `3.14.2`) ist der bisherige Import `package:flutter/material.dart` als veraltet markiert und erzeugt Analyzer-Hinweise, während `GEMINI.md` verbindlich 0 Fehler und 0 Warnungen bei `flutter analyze` fordert.
- **Entscheidung:** Alle neuen und bestehenden UI-Dateien der KAFU-App importieren verbindlich `package:material_ui/material_ui.dart` (`material_ui ^1.13.0` in `pubspec.yaml`) statt `package:flutter/material.dart`.
- **Auswirkungen:** `flutter analyze` läuft mit 0 Issues über alle Dateien in `lib/`, `test/` und `integration_test/`.

---

### ADR-011: 100 % server-only `invitations/*` mit Admin-Callable `listInvitations`
- **Datum:** 09.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 1)
- **Kontext:** Einladungen liegen gemäß `PRD §7` global unter `invitations/{codeHash}`. Ein direkter Client-Lesezugriff auf diese Collection (selbst eingeschränkt auf Admins) würde komplexe Cross-Collection-Listenregeln erfordern und birgt das Risiko von Metadaten- oder Hash-Leaks.
- **Entscheidung:** `invitations/{codeHash}` bleibt in `firestore.rules` vollständig für Clients gesperrt (`allow read, write: if false`). Gruppen-Admins verwalten Einladungen ausschließlich über validierte Cloud Functions (`europe-west3`): `createInvitation`, `listInvitations` (liefert ausschließlich nicht-geheime Metadaten wie `codeHash`, `createdAt`, `expiresAt`, `revoked` für die geprüfte Gruppe) und `revokeInvitation`. Ein benötigter Composite-Index (`groupId` + `createdAt`) ist in `firestore.indexes.json` versioniert.
- **Auswirkungen:** Minimale Angriffsfläche, konsistente serverseitige Rollenprüfung und einfache Testbarkeit in `rules.firestore.test.ts` und `groups.test.ts`.

---

### ADR-012: Cross-Service-Mitgliedschaftsprüfung & Rasterbild-MIME-Allowlist in `storage.rules`
- **Datum:** 09.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 1)
- **Kontext:** Ein einfaches `allow read: if request.auth != null` auf Nutzer-Avataren würde authentifizierten Nichtmitgliedern fremde Profilbilder zugänglich machen und widerspricht `PRD §1` („keine fremden Profile“) sowie `GEMINI.md`. Zudem erlaubt ein breites `image/.*`-Pattern auch `image/svg+xml` (XSS-Risiko bei direkter Browser-Auslieferung).
- **Entscheidung:**
  1. `storage.rules` nutzt Firebase Storage Rules v2 Cross-Service-Firestore-Lookups (`firestore.exists` / `firestore.get`):
     - `users/{uid}/avatar/{fileName}`: Schreiben nur für den Eigentümer (`request.auth.uid == uid`), Lesen nur für den Eigentümer oder Mitglieder derselben aktiven Gruppe (`sharesActiveGroup`).
     - `groups/{groupId}/avatar/{fileName}`: Lesen nur für Gruppenmitglieder (`groupMembers/{uid}`), Schreiben nur für Gruppen-Admins (`role == 'admin'`).
  2. Erlaubte Bild-MIME-Types werden strikt auf Rasterformate `image/(jpeg|jpg|png|webp|heic|heif)` bei maximal **10 MB** begrenzt; `image/svg+xml` sowie Nicht-Bildformate werden abgelehnt.
  3. Analog verlangt `firestore.rules` für optionale Bild-URLs (`photoUrl`) explizit `^(https://|http://|gs://).+`, um `javascript:`-URIs zu blockieren.
- **Auswirkungen:** Strikte Gruppenisolation auch auf Cloud-Storage-Ebene; vollständig in `rules.storage.test.ts` (4/4) und `rules.firestore.test.ts` (9/9) gegen Emulatoren getestet.

---

### ADR-013: Zentrale Ablage geteilter Repositories und Provider gegen Cross-Feature-Imports
- **Datum:** 09.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 1)
- **Kontext:** `GEMINI.md` untersagt strikt, dass ein Feature interne Dateien eines anderen Features importiert (z. B. `features/kafu` aus `features/group` oder `features/settings` aus `features/auth`). Gleichzeitig benötigen `auth`, `settings`, `group`, `kafu` und `routing` gemeinsamen Zugriff auf Session-, Profil- und Gruppenzustände.
- **Entscheidung:** Geteilte Datenzugriffe und Provider liegen verbindlich im Stammordner:
  - `lib/repositories/auth_repository.dart`, `lib/repositories/group_repository.dart`
  - `lib/providers/app_session_provider.dart`, `lib/providers/group_providers.dart`
  - Feature-Ordner importieren ausschließlich gemeinsame Stammordner (`lib/core/`, `lib/models/`, `lib/repositories/`, `lib/providers/`, `lib/theme/`, `lib/widgets/`, `lib/routing/`).
- **Auswirkungen:** Statisch nachgewiesene **0 Cross-Feature-Imports** über alle 62 nicht-generierten Dart-Dateien bei klarer Schichtenarchitektur (`Screen → Provider → Repository → Service`).

---

### ADR-014: Deterministische Chat-IDs, strikte Privatchat-Isolation ohne Admin-Bypass & Privatchat-Ausgrenzung im Aktivitätsfeed
- **Datum:** 09.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 2)
- **Kontext:** `CHAT-1`, `CHAT-3`, `HOME-4` und `GEMINI.md` verlangen einen eindeutigen Gruppenchat, duplikatfreie private 1:1-Chats mit strikter Teilnehmer-Isolation ohne Admin-Bypass sowie einen serverseitigen Aktivitätsfeed ohne Informationsabfluss aus privaten Chats.
- **Entscheidung:**
  1. **Deterministische Chat-IDs:** Der Gruppenchat erhält verbindlich die ID `group_main` (atomar bei `createGroup` initialisiert und über die Callable `ensureGroupChat` absicherbar). Private 1:1-Chats erhalten über `createOrGetPrivateChat` die deterministische ID `dm_<minUid>_<maxUid>` (lexikografisch sortiert, exakt zwei unterschiedliche geprüfte Gruppenmitglieder).
  2. **Strikte Privatchat-Isolation ohne Admin-Bypass:** Sowohl `firestore.rules` (Chat-Dokumente und `messages`) als auch `storage.rules` (`groups/{groupId}/chats/{chatId}/{messageId}/{fileName}`) erlauben bei `type == 'private'` Zugriffe ausschließlich für `request.auth.uid in participantIds` – ausdrücklich **ohne Admin-Bypass** für Lesen, Schreiben, Soft-Delete oder Medien-Löschung. Admin-Moderation (Soft-Delete und Medien-Löschung) ist strikt auf `group_main` (`type == 'group'`) beschränkt.
  3. **Privatchat-Ausgrenzung in `activities`:** Die serverseitigen Trigger `onGroupChatMessageActivity` und `onPollCreatedActivity` verarbeiten ausschließlich `chatId === 'group_main'` und ignorieren private `dm_*`-Chats vollständig, sodass weder Inhalte noch Metadaten privater Chats in den Aktivitätsfeed gelangen.
- **Auswirkungen:** Duplikatfreie 1:1-Chats ohne Race-Conditions und durchgängig testbare Privatsphäregrenzen über Firestore, Storage und Cloud Functions (verifiziert in `rules.firestore.phase2.test.ts`, `rules.storage.phase2.test.ts` und `phase2.functions.test.ts`).

---

### ADR-015: Serverseitige `EVT-6`-Erinnerungs-Hooks in `eventReminders/{eventId}` mit Loop-geschützter Summary-Spiegelung
- **Datum:** 09.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 2)
- **Kontext:** Gemäß ADR-003 werden in Phase 2 die UTC-Terminberechnung (24 h und 2 h vor Event-Start) sowie Änderungs- und Lösch-Hooks für `EVT-6` umgesetzt, während die echte FCM-Push-Auslieferung in Phase 3 folgt. Clients müssen geplante Erinnerungen anzeigen können, dürfen Erinnerungszeitpunkte und Versandstatus aber nicht selbst manipulieren.
- **Entscheidung:**
  1. Der Cloud-Functions-Trigger `onEventWritten` (`europe-west3`) berechnet über die reine Hilfsfunktion `computeEventReminders(startAt, now)` die UTC-Erinnerungszeitpunkte (`-24 h` / `-2 h`, Status `'scheduled'` bzw. `'past'`) und schreibt sie autoritativ in `groups/{groupId}/eventReminders/{eventId}` (in `firestore.rules` für Gruppenmitglieder lesbar, `allow write: if false`). Bei Löschung des Events wird das Erinnerungsdokument auf `cancelled: true` (`h24Status`/`h2Status: 'cancelled'`) gesetzt.
  2. Für direkten UI-Zugriff ohne Zusatzabfrage spiegelt `onEventWritten` eine schreibgeschützte Zusammenfassung auf `events/{eventId}.reminders` (Client-Schreibzugriff auf das Feld `reminders` ist in `firestore.rules` gesperrt). Ein deterministischer Vergleich (`remindersAlreadyMatch`) verhindert dabei zuverlässig Trigger-Schleifen beim Zurückschreiben auf dasselbe Event-Dokument.
- **Auswirkungen:** Saubere Trennung zwischen autoritativem Versandplan (Grundlage für Phase-3-FCM-Push) und UI-Anzeige bei nachgewiesener Schleifenfreiheit (verifiziert in `rules.firestore.phase2.test.ts` und `phase2.functions.test.ts`).

---

### ADR-016: Kapselung der Chat-Medien-Abhängigkeiten hinter injizierbaren Interfaces & 15-MB-Limit für Sprachnachrichten
- **Datum:** 09.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 2)
- **Kontext:** `CHAT-2` und `PRD §6` erfordern Bilder (≤ 10 MB), Videos (≤ 100 MB) und Sprachnachrichten (≤ 5 Minuten). Gemäß `GEMINI.md` müssen neue Abhängigkeiten gepflegt und kurz begründet sein. Zudem lassen sich native Medien-Plugins in Windows-Widget-Tests ohne Abstraktion nicht stabil ausführen, und Cloud Storage Rules können bei Sprachnachrichten nur Dateigrößen und MIME-Types, nicht aber die Audiodauer direkt validieren.
- **Entscheidung:**
  1. Für Chat-Medien werden die gepflegten Pakete `video_player: ^2.14.1` (offizielles Flutter-Plugin für Inline-/Vollbild-Videowiedergabe), `audioplayers: ^6.8.1` (plattformübergreifende Sprachnachricht-Wiedergabe) und `record: ^7.2.0` (AAC/M4A-Sprachaufnahme) aufgenommen; die Bild-/Video-Auswahl nutzt weiterhin `image_picker: ^1.2.4`.
  2. Alle Medien-Plugins werden hinter lazily instanziierten, per Riverpod injizierbaren Service-Interfaces (`ChatMediaPicker`, `VoiceMessageRecorder`, `AudioPlaybackController` in `lib/services/media_service.dart` / `lib/providers/media_providers.dart`) gekapselt, damit Unit- und Widget-Tests unter Windows ohne Hardware-Plattformkanäle deterministisch laufen.
  3. Ergänzend zum 5-Minuten-Dauerlimit (300 s) gilt für Sprachnachrichten eine Dateigrößenobergrenze von **15 MB** (clientseitig in `StorageService` und serverseitig in `storage.rules` erzwungen), die 5 Minuten AAC/M4A-Audio sicher abdeckt und zugleich vor übergroßen Uploads schützt.
- **Auswirkungen:** Testbare, plattformsichere Medien-Schicht (26 Foundation-Unit-Tests, 12 Chat-Widget-Tests, 2 Storage-Regeltests grün) bei voller Wahrung der PRD-Medienlimits.

---

### ADR-017: Umsetzung von Phase 3 ohne Restaurant-Voting (`RES-1`–`RES-3` zurückgestellt)
- **Datum:** 12.12.2026
- **Status:** Beschlossen (auf ausdrückliche Nutzerentscheidung umgesetzt)
- **Kontext:** Gemäß `PRD.md` §4.5 und §8 umfasst Phase 3 neben Fußball/Tippspiel (`FB-1`–`FB-7`) und Push-Benachrichtigungen (`PRD §4.9`, `PRD §4.10`, `EVT-6`) auch Restaurant-Voting (`RES-1`–`RES-3`, inkl. Home-Anteile in `HOME-2`/`HOME-3` und `DoD-04`). Der Nutzer hat ausdrücklich entschieden, Phase 3 **ohne** Restaurant-Voting durchzuführen.
- **Entscheidung:**
  1. `PRD.md` bleibt unverändert (Quelle der Wahrheit). `RES-1`–`RES-3`, die Restaurant-Anteile von `HOME-2`/`HOME-3` sowie `DoD-04` werden in `docs/PROGRESS.md` transparent als **Zurückgestellt (Nutzerentscheidung)** markiert.
  2. Gemäß `GEMINI.md` („keine toten Buttons“, „unwiderrufliches Löschen nur nach Bestätigung“) werden keinerlei Restaurant-UI, -Routen, -Schnellaktionen oder -Buttons in der App eingebunden (`app_router.dart` enthält keine `/restaurants`-Routen; `AppRoutes.resolveDeepLinkRoute` lehnt `/restaurants*` explizit ab; `HomeQuickActionsSection` bietet nur Event, Chat und „Tipp abgeben“). Bereits zuvor angelegte Backend-/Model-Scaffolding-Dateien (`restaurantActivityTriggers.ts`, `restaurant.dart` etc.) bleiben ohne stilles Löschen unangetastet.
- **Auswirkungen:** Ehrliche, vollständig funktionierende Oberfläche ohne Attrappen; saubere spätere Nachrüstbarkeit, falls Restaurant-Voting nachträglich gewünscht wird.

---

### ADR-018: Defense-in-Depth für den Fußball-Demo-Modus (`FB-3`) & 90-Minuten-Adapter-Normalisierung (`FB-1`/`FB-2`)
- **Datum:** 12.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 3)
- **Kontext:** Solange die Fußball-API-Wahl (`OFFEN-1`) aussteht und kein `FOOTBALL_API_KEY` konfiguriert ist, verlangt `FB-3` einen deutlich gekennzeichneten Demo-Modus, dessen Daten niemals in echte Ranglisten oder Challenges einfließen dürfen. Zudem fordert `PRD §4.6` verbindlich die Wertung nach 90 Minuten inkl. Nachspielzeit (ohne Verlängerung/Elfmeterschießen).
- **Entscheidung:**
  1. **Strikte Client-/Server-Isolation (`FB-3`):** Ohne echte Spiele in `footballMatches` (oder bei manuellem Demo-Vorschau-Schalter) arbeitet die App im sichtbar gekennzeichneten Demo-Modus (`DEMO-MODUS`-Banner und -Badges in Fußball & Home) ausschließlich auf lokalem In-Memory-Zustand (`FootballDemoState`). Serverseitig lehnen `submitFootballPrediction`, `recomputeGroupFootballInFirestore` und `processDueKickoffReminders` Dokumente mit `source === 'demo'` als Defense-in-Depth ab; `syncFootballData` liefert bei fehlendem `FOOTBALL_API_KEY` ehrlich `{ demoMode: true, syncedMatches: 0, message: 'api_not_configured' }` ohne Scheindaten in Firestore zu schreiben.
  2. **Atomare 90-Minuten-Auswertung (`resolveGoals90`):** `EnvFootballApiAdapter` liest `FOOTBALL_API_KEY` ausschließlich serverseitig (Secret Manager / `functions/.secret.local`, nie in der App) und zieht bei Spielen mit Verlängerung/Elfmeterschießen atomar `score.regularTime` vor `score.fullTime` heran.
  3. **Clock-Skew-sichere Regelabfrage (`FB-5`):** `FootballRepository.watchMatchPredictionsAfterKickoff` fragt fremde Tipps nach Anpfiff mit `kickoffCutoffUtc: match.kickoffAt` ab, sodass leichte lokale Uhrabweichungen des Clients keine falschen Ablehnungen gegen `request.time >= resource.data.kickoffAt` auslösen.
- **Auswirkungen:** Vollständig getestete Punkte- und Sicherheitslogik (`football.scoring.test.ts` 12/12, `phase3.functions.test.ts` 6/6, `rules.phase3.test.ts` 5/5) bei ehrlicher Kennzeichnung des Demo-Modus.

---

### ADR-019: Kapselung von FCM-Push (`PushMessagingClient` / `FcmMulticastSender`) & Startup-Race-Schutz (`PRD §4.9`, `EVT-6`)
- **Datum:** 12.12.2026
- **Status:** Beschlossen (umgesetzt in Phase 3)
- **Kontext:** Push-Benachrichtigungen (`PRD §4.9`, `PRD §4.10`, `EVT-6`) erfordern plattformübergreifende Testbarkeit unter Windows (ohne native APNs/FCM-Plattformkanäle), strikten Schutz vor Privatchat-Leaks (ADR-006 #4), automatische Bereinigung ungültiger FCM-Tokens sowie Schutz vor vorzeitiger Token-Registrierung beim App-Start.
- **Entscheidung:**
  1. **Injizierbare Interfaces:** Clientseitig kapselt `PushMessagingClient` (`lib/services/notification_service.dart`) `firebase_messaging` lazy und testbar (analog ADR-016); serverseitig kapselt `FcmMulticastSender` (`functions/src/notifications/notificationDispatcher.ts`) Firebase Admin Messaging inkl. automatischem Entfernen veralteter Tokens (`registration-token-not-registered`, `invalid-registration-token`, `mismatched-credential`).
  2. **Startup-Race-Schutz (`NotificationPushListener`):** Beim App-Start wartet `_syncBootstrap`, solange `notificationSettingsStreamProvider` noch lädt (`AsyncLoading`), bevor Berechtigungen angefordert oder FCM-Tokens registriert werden. So respektiert der Bootstrap zuverlässig ein gespeichertes `notificationsEnabled: false`.
  3. **Sicheres Deep-Linking & Schema-Härtung:** `AppRoutes.resolveDeepLinkRoute` validiert alle Push-/Inbox-Zielrouten gegen eine strikte Allowlist aktiver Phase-1–3-Routen (inkl. Ablehnung von `/restaurants*`, externen URIs und Pfad-Traversal). `firestore.rules` begrenzt `users/{uid}/private/settings` explizit via `hasOnly` auf `['notificationsEnabled','preferences','fcmTokens','email','createdAt','updatedAt']`, und `onEventWritten` bewahrt bereits versendete `EVT-6`-Reminder-Stati (`sent`) bei reinen Text-/Ortsänderungen ohne `startAt`-Änderung.
- **Auswirkungen:** Deterministische Testabdeckung (46 Notifications-/Settings-Flutter-Tests + Emulator-Trigger-/Scheduler-/Rules-Tests grün) und klare Abgrenzung, dass reale Geräte-Push-Zustellung (Android FCM / iOS APNs) erst nach Cloud-Projekt-Setup und physischem Gerätetest abgeschlossen ist.

---

### ADR-020: Splash-Auth-Guard & Android GitHub-Releases In-App-Updater
- **Datum:** 21.12.2026
- **Status:** Beschlossen (umgesetzt)
- **Kontext:** Beim App-Start muss verhindert werden, dass während der Auth-/Session-Prüfung (`AppSessionStatus.loading`) kurzzeitig geschützte App-Inhalte oder die 5-Tab-Shell aufblitzen. Zudem sollen künftige signierte Android-Release-APKs direkt aus der App über GitHub Releases aktualisiert werden können (In-Place-Update ohne Deinstallation, ohne zusätzliche pub.dev-Abhängigkeiten und ohne Secrets im Client).
- **Entscheidung:**
  1. **Splash-Auth-Guard:** `GoRouter` startet auf der internen Route `/splash` (`SplashScreen`, ohne Shell/Avatar/Firebase) und hält alle geschützten Ziele so lange auf `/splash`, bis der Auth-Status aufgelöst ist; erst danach erfolgt der Redirect auf `/login`, `/profile-setup`, `/group-gate` oder `/home`. `/splash` ist nicht per Deep-Link ansteuerbar.
  2. **Android GitHub-Releases In-App-Updater (ohne neue Pakete):** Die Update-Quelle wird ausschließlich per `--dart-define=GITHUB_UPDATE_REPO=owner/repo` konfiguriert (Standard leer → ehrlicher Zustand „Update-Quelle nicht konfiguriert“, kein stiller Fallback, keine Tokens im Client). Der Service (`AppUpdateService`) kontaktiert nur HTTPS-URLs vertrauenswürdiger GitHub-Hosts (`api.github.com`, `github.com`, `objects.githubusercontent.com`, `release-assets.githubusercontent.com`), prüft jeden Redirect-Hop, lädt das APK-Asset (bevorzugt `app-release.apk`) mit Fortschritt in `cacheDir/updates/`, verifiziert optionale SHA-256-Prüfsummen und räumt bei Fehlern auf.
  3. **Nativer Android-Kanal (`com.kafu.kafu/app_update`) & `FileProvider`:** `MainActivity.kt` stellt `getAppVersion`, `getUpdateCacheDir`, `canInstallPackages`, `openInstallSettings`, `installApk` und `computeSha256` bereit; `FileProvider` gibt ausschließlich `cacheDir/updates/` frei, und `installApk` prüft kanonischen Pfad, `.apk`-Endung sowie `REQUEST_INSTALL_PACKAGES`. Die Signaturprüfung beim In-Place-Update erfolgt durch das Android-System.
- **Auswirkungen:** Kein Flash geschützter Screens beim Start; 100 % lokal und offline testbarer Updater über injizierbare HTTP-/Plattform-Interfaces; iOS/Desktop zeigen ehrlich an, dass In-App-Updates nur unter Android verfügbar sind.

---

## Offene Entscheidungen (`PRD.md` Abschnitt 11 & `[Annahme]`-Punkte)

Diese Produktentscheidungen liegen beim Nutzer und werden hier festgehalten, sobald sie bestätigt sind:

| Nr. | Thema | Quelle | Spätestens nötig vor | Status | Hinweise |
|---|---|---|---|---|---|
| **OFFEN-1** | **Fußball-API & Budget** (Anbieter, Wettbewerbsabdeckung Bundesliga & CL, Aktualität, Rate-Limits, Lizenz/Preis) | PRD §11 (1), §10 | Live-Betrieb Phase 3 (`FB-1`, `FB-2`) | Offen (Nutzerentscheidung ausstehend) | Adapter (`EnvFootballApiAdapter`), Cache (`footballMatches`/`footballStandings`) und `syncFootballData` sind implementiert & getestet; ohne `FOOTBALL_API_KEY` läuft das Tippspiel im gekennzeichneten Demo-Modus (`FB-3`, ADR-018), strikt getrennt von echten Ranglisten. |
| **OFFEN-2** | **Verteilungsweg** (Öffentliche Stores App Store / Google Play vs. nur TestFlight & Google Play Internal Testing) | PRD §11 (2), §10 | Phase 5 (Release-Builds) | Offen (Nutzerentscheidung ausstehend) | Beeinflusst Store-Review-Checklisten, Datenschutz-Labels und Signing-Prozess. |
| **OFFEN-3** | **Bestätigung der `[Annahme]`-Regeln aus `PRD.md`** (u. a. 90-Minuten-Wertung ohne Verlängerung/Elfmeterschießen, verdeckte Tipps vor Anpfiff `FB-5`, „Richtige Tipps“ > 0 Punkte, Tie-Breaker in Ranglisten, keine Mindestgruppengröße, keine E2E-Verschlüsselung in v1, Admin-Löschrecht auf Gruppeninhalte, Letzter-Admin-Regel, 1 aktive Gruppe in UI v1 bei multi-group-fähigem Datenmodell, Anonymisierung bei `AUTH-3`, 7-Tage-Einladungscodes, änderbare Stimmen in Umfragen & Restaurant-Voting, Event-Erinnerungen 24 h / 2 h, 30-Tage-Aktivitätsformel ohne Privatchats, EUR/Cent + Restcent-Verteilung nach Mitglieds-ID, Beglichen-Markierung `EXP-5`, i18n-Vorbereitung, Medienkompression & Limits 10 MB / 100 MB / 5 Min.) | PRD §11 (3) | Phase 1–4 (jeweils vor betroffener Phase) | Offen (vorerst gemäß PRD-Annahmen umgesetzt) | Änderungen an bestätigten Annahmen werden als neue ADRs dokumentiert und nach Nutzerzustimmung im PRD angepasst. |
| **OFFEN-4** | **Eigene Domain vs. Firebase Hosting für Einladungslinks** (App Links / Universal Links, da Firebase Dynamic Links eingestellt ist) | PRD §10, `GRP-2` | Phase 5 (produktive Deep Links) | Offen (Code-Beitritt funktioniert ab Phase 1 sofort) | `INVITE_LINK_HOST` in `.env.example` vorbereitet; technische Schritte in `docs/FIREBASE.md`. |
