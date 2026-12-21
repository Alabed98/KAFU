# KAFU – Implementierungsplan

Version 1.0 · Stand: 08.12.2026 · Basis: `PRD.md` (v1.0) & `GEMINI.md`

Dieses Dokument enthält die vollständige Analyse der lokalen Entwicklungsumgebung, der Anforderungen aus `PRD.md` und der verbindlichen Projektregeln aus `GEMINI.md`, das Betriebsmodell der 6 Projekt-Agenten, die vollständige Phasen-Roadmap (Phasen 1–5 gemäß PRD Abschnitt 8) inklusive 100-%-Anforderungsabdeckung sowie den detaillierten, schrittweisen Ausführungsplan für **Phase 1 (Fundament)**.

> **Hinweis:** Anforderungen in `PRD.md` werden nicht eigenmächtig geändert. Offene Entscheidungen und technische Festlegungen werden in `docs/DECISIONS.md` dokumentiert.

---

## 1. Umgebungs- und Voraussetzungsprüfung

Geprüft am **08.12.2026** auf der lokalen Windows-Entwicklungsmaschine (`F:\Projekte\KI-Apps\KAFU`) mittels ausschließlich lesender Befehle.

### 1.1 Exakte Prüfergebnisse

| Komponente | Status | Festgestellter Stand | Bewertung / Maßnahme |
|---|---|---|---|
| **Betriebssystem** | Eingeschränkt | `Microsoft Windows NT 10.0.26300.0` | Android-Entwicklung & Emulatoren lokal möglich. **iOS-Builds/Xcode/TestFlight lokal nicht möglich** (erfordert macOS + Xcode, vgl. PRD §10). |
| **Workspace-Zustand** | Leer (Pre-Scaffold) | Nur `PRD.md`, `GEMINI.md`, `.agents/agents/*.md` vorhanden; kein `pubspec.yaml`, kein `lib/`, kein `functions/`, kein `firebase.json` | Bereit für Phase 1 ab Schritt 1.1 (nach Toolchain-Setup). |
| **Git** | Teilweise bereit | `git version 2.43.0.windows.1` installiert; `F:\Projekte\KI-Apps\KAFU` ist **noch kein Git-Repository** (`.git` fehlt) | `git init` + initiales `.gitignore` als erster Schritt in Phase 1 (keine Historien-Umschreibung). |
| **Flutter SDK** | **Fehlt (Blocker)** | `flutter` / `flutter doctor` nicht ausführbar (`CommandNotFoundException`). `E:\Flutter\flutter\bin` ist zwar im `PATH` eingetragen, aber `E:\Flutter` existiert nicht; auch keine Installation unter `C:\flutter`, `C:\src\flutter`, `%USERPROFILE%\flutter`, `%USERPROFILE%\fvm` gefunden | **Vor Start von Phase 1 installieren:** Flutter (stable) installieren, `PATH` auf neuen `flutter\bin`-Pfad korrigieren, `flutter doctor -v` grün machen. |
| **Dart SDK** | **Fehlt (Blocker)** | `dart` nicht gefunden (wird mit Flutter SDK mitgeliefert) | Wird durch Installation des Flutter SDK (stable) behoben. |
| **Node.js & npm** | Bereit (mit PowerShell-Hinweis) | `node v22.20.0`, `npm.cmd 10.9.3`, `npx.cmd 10.9.3` unter `E:\Nodejs\` | Node 22 ist für Firebase Cloud Functions (TypeScript) geeignet. **PowerShell-Befund:** ExecutionPolicy steht überall auf `Undefined` (= `Restricted`), daher blockiert `npm` (`npm.ps1`) mit `PSSecurityException`. Lösung: `npm.cmd`/`npx.cmd` verwenden oder `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` setzen. |
| **Firebase CLI (`firebase-tools`)** | **Fehlt (Blocker für Emulatoren)** | `firebase` nicht im `PATH` und nicht in `%APPDATA%\npm` vorhanden | Installieren via `npm.cmd install -g firebase-tools`, anschließend `firebase --version` prüfen. |
| **FlutterFire CLI (`flutterfire`)** | **Fehlt** | `flutterfire` nicht gefunden; `%LOCALAPPDATA%\Pub\Cache\bin` existiert nicht | Nach Flutter-Installation aktivieren via `dart pub global activate flutterfire_cli` und `%LOCALAPPDATA%\Pub\Cache\bin` in `PATH` aufnehmen. |
| **Java (JDK für Firebase Emulatoren)** | **Nicht im `PATH`** | `java` nicht gefunden, `JAVA_HOME` leer. Android Studio bringt jedoch eine JBR mit: `C:\Program Files\Android\Android Studio\jbr\bin\java.exe` (`openjdk version "25.0.3"`) | Für die Firebase Emulator Suite (Firestore/Auth/Storage Emulatoren) wird Java 21+ im `PATH` benötigt. Empfehlung: **Temurin JDK 21 LTS** installieren und `JAVA_HOME` + `%JAVA_HOME%\bin` im `PATH` setzen (alternativ Kompatibilität mit Android Studio JBR 25 prüfen). |
| **Android Studio & Android SDK** | **Vorhanden (ENV fehlt)** | Android Studio unter `C:\Program Files\Android\Android Studio`; Android SDK unter `%LOCALAPPDATA%\Android\Sdk` mit `platforms` (`android-34`, `android-35`, `android-37.0`), `build-tools`, `cmdline-tools`, `emulator`, `platform-tools`, `system-images`, `licenses`. `ANDROID_HOME` / `ANDROID_SDK_ROOT` sind nicht gesetzt; `adb` nicht im `PATH` | `ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk` setzen und `%LOCALAPPDATA%\Android\Sdk\platform-tools` in `PATH` aufnehmen; danach `flutter doctor --android-licenses` prüfen. |
| **Docker** | Bereit (optional) | `Docker version 26.1.1, build 4cf5afa` | Optional für isolierte Tests/CI, für lokalen KAFU-Stack nicht zwingend erforderlich. |

### 1.2 Checkliste vor dem ersten Code-Schritt (Schritt 0)

Bevor Phase 1 im Code gestartet wird, müssen diese lokalen Voraussetzungen erfüllt sein:
1. Flutter SDK (`stable`) installieren und verwaisten `PATH`-Eintrag `E:\Flutter\flutter\bin` auf den tatsächlichen Installationspfad aktualisieren.
2. `ANDROID_HOME` (`%LOCALAPPDATA%\Android\Sdk`) sowie `%LOCALAPPDATA%\Android\Sdk\platform-tools` im `PATH` setzen.
3. JDK 21 LTS installieren (oder Android Studio JBR verifizieren) und `JAVA_HOME` + `%JAVA_HOME%\bin` im `PATH` setzen.
4. Firebase CLI installieren (`npm.cmd install -g firebase-tools`) und FlutterFire CLI aktivieren (`dart pub global activate flutterfire_cli` + Pub-Cache-`bin` im `PATH`).
5. Verifikation durch:
   ```powershell
   flutter doctor -v
   dart --version
   node --version
   npm.cmd --version
   firebase --version
   java -version
   ```
   Ziel: Flutter/Dart, Android Toolchain, Android Studio, Firebase CLI und Java ohne Blocker-Fehler; iOS-Toolchain bleibt auf Windows erwartungsgemäß nicht verfügbar und wird ehrlich als nicht lokal prüfbar dokumentiert.

---

## 2. Analyse von `PRD.md` und `GEMINI.md`

### 2.1 Verbindliche Architektur und Tech-Stack

- **Client-App (iOS & Android):** Flutter (`stable`), Dart mit Null Safety, **Riverpod** (State Management), **GoRouter** (Navigation inkl. Guards und getrennter Tab-Navigationsstapel), `flutter_localizations` (Deutsch, vorbereitet für weitere Sprachen).
- **Backend & Infrastruktur:** Firebase Auth (E-Mail/Passwort), Cloud Firestore, Cloud Storage, Firebase Cloud Messaging (FCM), Cloud Functions (**TypeScript**). Alle Ressourcen in einer **EU-Region** (Empfehlung: `europe-west3`, Frankfurt – in `docs/DECISIONS.md` festlegen).
- **Lokale Entwicklung & Tests:** Firebase Emulator Suite (Auth, Firestore, Functions, Storage).
- **Schichtenarchitektur (strikt):**
  `Screen → Provider → Repository → Service`
  - Widgets greifen **niemals** direkt auf Firebase zu.
  - Features importieren **keine** internen Dateien anderer Features; gemeinsam genutzter Code liegt in `lib/core/`, `lib/models/`, `lib/repositories/`, `lib/services/`, `lib/providers/`, `lib/theme/`, `lib/widgets/`.
  - Dateien möglichst **unter 300 Zeilen**; große Widgets gezielt aufteilen.
  - Modelle sind unveränderlich (immutable) mit typisierter Serialisierung.
  - Jede Datenansicht implementiert verbindlich **4 Zustände**: Lade-, Leer-, Fehler- und Erfolgszustand.
  - Streams und Controller werden sauber beendet; Listen sind paginiert; Fehler werden nie still verschluckt.
- **Ziel-Projektstruktur (gemäß `GEMINI.md`):**
  ```text
  lib/
    core/           # Fehler, Utils, Konstanten, Lokalisierung
    theme/          # Dark-Mode-Theme, Farben, Typografie, 8-pt-Abstände
    routing/        # GoRouter, Auth-/Group-Guards, 5-Tab-Shell
    models/         # Geteilte unveränderliche Modelle
    services/       # Firebase- und Plattformdienste
    repositories/   # Geteilte Datenzugriffe
    providers/      # Globale Riverpod-Provider
    widgets/        # Wiederverwendbare KAFU-Komponenten
    features/<name>/
      models/  repositories/  providers/  screens/  widgets/
  functions/        # TypeScript Cloud Functions (EU-Region)
  test/             # Unit- und Widget-Tests (+ Rules/Functions Tests)
  integration_test/ # End-to-End-/Emulator-Integrations-Tests
  firestore.rules
  storage.rules
  firestore.indexes.json
  docs/             # IMPLEMENTATION_PLAN.md, FIREBASE.md, PROGRESS.md, DECISIONS.md
  ```
  Features: `auth`, `group`, `home`, `chat`, `events`, `restaurants`, `football`, `kafu` (siehe Konflikt 2.3.1), `expenses`, `notifications`, `settings`.

### 2.2 Nicht verhandelbare Leitplanken

- **Design (PRD §5 & GEMINI.md):**
  - **Nur Dark Mode.** Farben ausschließlich über Theme-Tokens, keine inline Hex-Werte in Screens:
    - Hintergrund primär `#101114`, Hintergrund sekundär `#181A20`, Karte `#20232B`
    - Akzent `#FF7138`
    - Text primär `#F4F4F5`, Text sekundär `#A1A1AA`
    - Erfolg `#22C55E`, Warnung `#F59E0B`, Fehler `#EF4444`
  - 8-Punkt-Raster, abgerundete Karten und Buttons, dezente Schatten/Animationen, SafeArea, Touch-Ziele ab 48 px, Kontrast WCAG AA, skalierbare Systemschrift, eigenes KAFU-Logo mit Schriftzug, alle UI-Texte deutsch über Lokalisierung.
- **Sicherheit (PRD §6 & GEMINI.md – nicht verhandelbar):**
  - **Default Deny** in `firestore.rules` und `storage.rules`; niemals `allow read, write: if true` (auch nicht temporär).
  - Jeder Zugriff auf Gruppendaten prüft Gruppenmitgliedschaft; private Chats zusätzlich die direkte Teilnahme (`participantIds`), **ohne Admin-Bypass**.
  - **Server-only Writes (Cloud Functions):** Gruppenbeitritte, Rollenänderungen, Tippspiel-Punkte, Ranglisten, Challenges, Fußballdaten (`footballMatches`), Aktivitätsfeed (`activities`) und berechnete Salden.
  - **10-Mitglieder-Limit** in einer atomaren Firestore-Transaktion erzwingen (11. Mitglied wird auch bei parallelen Anfragen abgelehnt).
  - **Ausgaben:** Serverseitig geprüft – Beträge als Ganzzahl in Cent (EUR), Summe der Anteile exakt gleich Gesamtbetrag, alle Beteiligten sind Gruppenmitglieder.
  - **Fußball-Tipps:** Abgabe/Änderung nach Anpfiff anhand der **Serverzeit** ablehnen; fremde Tipps sind vor Anpfiff serverseitig nicht lesbar.
  - **Storage Rules:** Prüfen Mitgliedschaft, MIME-Type/Dateityp und Dateigröße (Medienlimits: Bild 10 MB, Video 100 MB, Sprachnachricht 5 Min. + Größenlimit).
  - **Secrets & DSGVO:** Geheimnisse ausschließlich im Secret Manager (nie in App/Repo); `.env.example` nur Platzhalter; echte `.env`-Dateien & Service-Account-Keys in `.gitignore`; keine PII, Nachrichteninhalte oder Tokens loggen; EU-Region.
- **Ehrlichkeit über den Stand (GEMINI.md):**
  - Keine statischen Attrappen, keine toten Buttons, keine erfundenen Spielstände/Statistiken.
  - Demo-Daten ausschließlich im sichtbar gekennzeichneten Demo-Modus (Fußball `FB-3`), strikt getrennt von echten Ranglisten.
  - Noch nicht implementierte Funktionen nicht als bedienbar darstellen.
  - „Fertig“ bedeutet implementiert **und** getestet; nicht lokal Testbares (z. B. iOS-Build unter Windows, Push ohne echtes Gerät) wird ausdrücklich benannt.
  - Tests werden niemals abgeschwächt, übersprungen oder gelöscht.

### 2.3 Identifizierte Konflikte, Spannungsfelder und offene Entscheidungen

Zwischen `PRD.md` und `GEMINI.md` gibt es keine harten Produktwidersprüche, jedoch **7 konkrete Spannungsfelder bzw. technische Klärungspunkte**, die vor bzw. während der Umsetzung sauber in `docs/DECISIONS.md` festgehalten werden müssen:

| Nr. | Thema | Feststellung (`PRD.md` vs. `GEMINI.md`) | Vorgeschlagener Umgang (ohne PRD-Änderung) |
|---|---|---|---|
| **K-1** | Feature-Ordnername `KAFU` vs. `kafu` | `GEMINI.md` listet das Feature als `KAFU` (Großbuchstaben), während Dart-Konventionen (`lowercase_with_underscores`) Kleinschreibung fordern und Großschreibung auf case-sensitiven Dateisystemen (Linux/CI) fehleranfällig ist. | Entscheidung in `docs/DECISIONS.md`: Verzeichnis `lib/features/kafu/` in Kleinschreibung verwenden; Produkt-/UI-Bezeichnung bleibt `KAFU`. |
| **K-2** | Fehlende Anforderungs-IDs bei §4.9 & §4.10 | PRD §4.1–§4.8 nutzen 42 explizite IDs (`AUTH-1..3`, `GRP-1..3`, `HOME-1..4`, `CHAT-1..6`, `EVT-1..6`, `RES-1..3`, `FB-1..7`, `KAFU-1..5`, `EXP-1..5`). **§4.9 Benachrichtigungen (P2)** und **§4.10 Einstellungen (P1)** sowie §2/§3/§5/§6 haben keine IDs. | Im Plan und in `docs/PROGRESS.md` explizit als `PRD §4.9` und `PRD §4.10` (sowie `PRD §2`, `§3`, `§5`, `§6`) führen, ohne eigenmächtig neue IDs ins `PRD.md` zu schreiben. |
| **K-3** | `EVT-6` (P1 Event-Push) vs. Push erst in Phase 3 | `EVT-6` („Erinnerungen per Push, 24 h und 2 h vorher“) steht unter P1/Events (Phase 2), während **Push (FCM)** in PRD §8 erst in **Phase 3** eingeplant ist. | Phase 2 implementiert Event-UTC-Speicherung, Reminder-Datenmodell und Änderungs-/Lösch-Hooks (inkl. Unit-Tests der Terminberechnung). Die echte FCM-Push-Zustellung für `EVT-6` und `§4.9` wird in Phase 3 aktiviert und auf Geräten getestet. |
| **K-4** | `HOME-2`/`HOME-3` vs. „keine toten Buttons“ | `HOME-2`/`HOME-3` (Phase 2) umfassen auch „Restaurant vorschlagen“, „Tipp abgeben“ und „anstehende Spiele“ (Phase 3). `GEMINI.md` verbietet unfertige/tote Buttons. | In Phase 2 zeigt Home nur bereits aktive Bereiche (nächstes Event, neueste Nachrichten, offene Chat-Umfragen; Schnellaktionen „Treffen erstellen“, „Nachricht schreiben“). Restaurant- und Fußball-Module/Schnellaktionen werden erst in Phase 3 freigeschaltet. |
| **K-5** | Phasenübergreifende Anforderungen (`AUTH-3`, `KAFU-1`, `KAFU-2`, `§4.10`) | `AUTH-3` (Account löschen inkl. Anonymisierung von Nachrichten & Ausgaben) ist P1/Phase 1, aber Chat kommt in Phase 2 und Ausgaben in Phase 4. Ähnlich enthält `KAFU-1` (P1 Profile) persönliche Statistiken (Phase 4). | Inkrementelle Erweiterung: Phase 1 baut Basis-`deleteAccount`, Basis-Einstellungen (`§4.10`) und Gruppenverwaltung (`KAFU-2`). Phase 2 ergänzt Chat-/Medien-Anonymisierung & Mitgliederprofile (`KAFU-1`). Phase 3/4 ergänzen Benachrichtigungs-Einstellungen, Ausgaben-Anonymisierung und volle Profil-Statistiken. |
| **K-6** | Sicherheitsdetails im Firestore-Datenmodell (PRD §7) | 1) **10-Mitglieder-Transaktion:** Firestore-Transaktionen sperren keine Collection-Counts → `groups/{groupId}` braucht ein servergepflegtes `memberCount` (und/oder `memberIds` max. 10).<br>2) **Verdeckte Tipps vor Anpfiff (`FB-5`):** Firestore Rules sind keine Query-Filter; fremde Tipps dürfen vor `kickoffAt` nicht lesbar sein → `kickoffAt` wird serverseitig auf dem Tipp-Dokument gespiegelt (und bei Spielverlegung per Server-Sync aktualisiert) **oder** fremde Tipps erst ab Anpfiff per Server-Read/Publish freigegeben.<br>3) **Benachrichtigungen unter `groups/{groupId}/notifications/{notificationId}`:** Muss zwingend `recipientUid == request.auth.uid` prüfen, damit keine privaten Chat-Hinweise an andere Mitglieder leaken.<br>4) **Ausgaben & Salden:** Ausgaben-Writes über Callable Functions mit Transaktion + servergeschriebene Salden (`groups/{groupId}/expenseSummary/current`). | Verbindlich durch `datenbank-experte` und `security-experte` im Schema-Design festhalten und in `docs/DECISIONS.md` dokumentieren. |
| **K-7** | Aktualisierte `.agents/agents/*.md` Dateien | Die ursprünglich vorhandenen Agentendateien waren noch auf ein reines natives Android-Projekt (Kotlin/Jetpack/Room) ausgerichtet und wurden gezielt auf KAFU (Flutter/Dart/Riverpod/GoRouter/Firebase für iOS & Android) umgestellt. | Dieser Plan spiegelt das aktualisierte KAFU-Agenten-Betriebsmodell (Abschnitt 3) deckungsgleich mit den 6 Dateien in `.agents/agents/` wider. |

#### Offene Produktentscheidungen (PRD §11 & `[Annahme]`-Punkte)
Vor den jeweiligen Phasen sind vom Nutzer zu bestätigen (Dokumentation in `docs/DECISIONS.md`):
1. **Fußball-API & Budget (vor Phase 3):** Anbieter (z. B. football-data.org, API-Football), Wettbewerbsabdeckung (Bundesliga, Champions League), Rate-Limits, Lizenz/Nutzungsbedingungen und Kosten.
2. **Verteilung (vor Phase 5):** Öffentliche Stores (App Store / Google Play) vs. TestFlight & Google Play Internal Testing.
3. **Bestätigung der 20 `[Annahme]`-Regeln aus `PRD.md`:** u. a. keine Mindestgruppengröße, keine E2E-Verschlüsselung in v1, Admin darf fremde Gruppeninhalte löschen, Letzter-Admin-Nachfolge/Gruppenlöschung, eine aktive Gruppe in UI v1 (Datenmodell multi-group-fähig), Anonymisierung bei `AUTH-3`, 7-Tage-Einladungscodes, änderbare Umfrage-/Restaurant-Stimmen, Event-Erinnerungen 24 h / 2 h, verdeckte Tipps vor Anpfiff (`FB-5`), Definition „Richtige Tipps“ (> 0 Punkte), 90-Minuten-Wertung ohne Verlängerung/Elfmeterschießen, Tie-Breaker in Ranglisten, Aktivitätsformel 30 Tage ohne Privatchats, EUR/Cent + Restcent-Verteilung nach Mitglieds-ID, Beglichen-Markierung (`EXP-5`), i18n-Vorbereitung, komprimierte Medien sowie Medienlimits (10 MB / 100 MB / 5 Min.).

---

## 3. Agenten-Betriebsmodell

Die 6 Projekt-Agenten aus `.agents/agents/` arbeiten arbeitsteilig nach dem KAFU-Tech-Stack (Flutter/Dart/Riverpod/GoRouter + Firebase für iOS & Android). Bei Zielkonflikten gilt strikt die Rangfolge:
**Sicherheit > Korrektheit > PRD-Treue > UX > Design > Geschwindigkeit**.

### 3.1 Rollen, Zuständigkeiten und Eigentumsgrenzen

| Agent | Rolle im KAFU-Projekt | Klare Zuständigkeit / Dateigrenzen | Darf nicht allein entscheiden / Grenzen |
|---|---|---|---|
| **`master`** | Projektleiter, Architekt & Orchestrator | Phasenplanung, Aufgabenzerlegung, Delegation, Konsistenzprüfung zwischen den Experten, Pflege von `docs/PROGRESS.md`, `docs/DECISIONS.md`, `README.md`, 6-Punkte-Phasenberichten, Einholen von Nutzerbestätigungen (Safety Gates). | Schreibt selten Produktcode; umgeht keine Security-/UX-Gates; ändert `PRD.md` nicht ohne Nutzerzustimmung. |
| **`ux-experte`** | UX-Architekt & Usability-/A11y-Prüfer | User Flows für alle 11 KAFU-Features, Informationsarchitektur (5-Tab-Navigation mit eigenen Stacks + Profil-Einstellungen), Definition der 4 UI-Zustände (Laden/Leer/Fehler/Erfolg), deutsche Microcopy & Lokalisierungsschlüssel (`l10n`), Barrierefreiheit (WCAG AA, 48-px-Touch-Ziele, Schriftgrößen-Skalierung), Ehrlichkeit/Demo-Modus-Kennzeichnung, UX-Review. | Definiert keine Firestore-Schema-Interna oder Security Rules; keine inline Styling-Implementierung im App-Code. |
| **`design-experte`** | Visueller UI- & Designsystem-Architekt | KAFU Dark-Mode-Designsystem (`lib/theme/`), exakte PRD-Farb-Tokens (keine inline Hex-Werte in Screens), Typografie-Skala, 8-Punkt-Raster, Formen/Radien, dezente Animationen, KAFU-Logo/Branding, wiederverwendbare UI-Basis-Komponenten (`lib/widgets/`), SafeArea & Responsivität für kleine/große iOS- & Android-Displays. | Greift nie auf Firebase/Repositories zu; ändert keine Geschäftslogik oder Security Rules. |
| **`datenbank-experte`** | Firestore-, Storage- & Datenmodell-Architekt | Datenmodell unter `groups/{groupId}` (PRD §7), Dokumentstrukturen & unveränderliche Schema-Verträge, `firestore.indexes.json`, Pagination- & Query-Design, Offline-Persistenz-Konzept, Transaktionsdesign (z. B. 10-Mitglieder-Limit, atomare Ausgaben/Salden, idempotente Spielauswertung), Storage-Pfadlayout, Datenminimierung & `AUTH-3`-Anonymisierung. | Implementiert keine UI-Screens; Security Rules werden immer gemeinsam mit `security-experte` abgenommen. |
| **`coding-experte`** | Senior Flutter-, Dart- & Cloud-Functions-Entwickler | Implementierung der Flutter-App (`lib/core/`, `lib/models/`, `lib/services/`, `lib/repositories/`, `lib/providers/`, `lib/routing/`, `lib/features/*`), TypeScript Cloud Functions (`functions/`), Umsetzung von `firestore.rules`, `storage.rules` und Emulator-Regeltests nach Vorgabe/Review von `security-experte`, Unit-, Widget- und Integrationstests (`test/`, `integration_test/`), Einhaltung von `< 300 Zeilen/Datei`, `dart format .`, `flutter analyze`, `flutter test`. | Keine Umgehung der Schichten (`Screen → Provider → Repository → Service`); keine ungetestete Geschäftslogik; keine Schwächung von Security Rules oder Tests. |
| **`security-experte`** | Defensiver Security- & Datenschutz-Reviewer (Gatekeeper) | Review & Härtung von `firestore.rules` und `storage.rules` (Default Deny), Prüfung aller Server-only Writes, Serverzeit-Tippsperre, privater Chat-Isolation, Ausgaben-Validierung, 10-Mitglieder-Transaktion, Secret Manager, `.env.example`/`.gitignore`, EU-Region (`europe-west3`), kein PII-/Token-/Nachrichten-Logging, Definition & Verifikation der Sicherheits-Emulator-Tests (mit Schweregrad-Bericht). | Arbeitet primär prüfend/defensiv; ändert Produktcode nur bei explizitem Auftrag; keine Tests gegen Produktivsysteme; gibt nie Secrets im Klartext aus. |

### 3.2 Standard-Workflow und Handoff-Gates pro Feature / Phase

```text
1. [master]          Prüft PRD-Abschnitt, klärt offene Entscheidungen, zerlegt Phase in kleine Schritte
        │
2. [ux-experte]      Definiert User Flow, 4 UI-Zustände, deutsche Copy/i18n-Keys, A11y-Anforderungen
   [design-experte]  (parallel) Definiert/erweitert Theme-Tokens & wiederverwendbare Komponenten
   [datenbank-exp.]  (parallel) Definiert Firestore-/Storage-Schema, Indizes, Transaktionen & Queries
        │  ──► Handoff-Gate A (Design & Schema-Konsistenz durch master geprüft)
        ▼
3. [coding-experte]  Implementiert Modelle, Services, Repositories, Provider, Screens, Cloud Functions & Tests
        │  ──► Handoff-Gate B (dart format . + flutter analyze + flutter test + Functions Build grün)
        ▼
4. [security-experte] Prüft Rules, Functions, Auth/Rollen, Secrets, Logging & Emulator-Regeltests
   [ux-experte]       (parallel) Prüft 4 Zustände, A11y, deutsche Copy, Ehrlichkeit (keine Attrappen)
        │  ──► Handoff-Gate C (Keine offenen Kritisch/Hoch-Findings; alle Pflicht-Tests grün)
        ▼
5. [master]          Aktualisiert docs/PROGRESS.md, docs/DECISIONS.md, README/FIREBASE.md & erstellt Phasenbericht
```

**Pflicht-Review-Regeln:**
- Jede Änderung an `firestore.rules`, `storage.rules`, Cloud Functions, Auth, Rollen, Tippspiel, Kasse, Storage oder Dependencies erfordert ein zwingendes Sign-off durch `security-experte`.
- Jeder neue Screen oder Flow erfordert ein Review durch `ux-experte` (4 Zustände, A11y, Copy, Ehrlichkeit) und `design-experte` (Theme-Tokens, 8-pt-Raster, Dark Mode).
- Jede neue Collection, Query oder Transaktion erfordert ein Sign-off durch `datenbank-experte` (inkl. `firestore.indexes.json` und Pagination).

---

## 4. Vollständige Phasen-Roadmap (PRD Abschnitt 8)

### 4.1 Gesamtübersicht der 100-%-Anforderungsabdeckung

Alle **42 expliziten PRD-IDs** sowie alle unnummerierten PRD-Abschnitte (§2, §3, §4.9, §4.10, §5, §6, §7, §9) sind vollständig zugeordnet:

| PRD-Bereich | IDs / Abschnitte | Primäre Phase | Erweiterung / Finalisierung |
|---|---|---|---|
| **Rollen & Navigation** | `PRD §2`, `PRD §3` | Phase 1 | Phase 2–4 (Feature-Integration), Phase 5 (A11y/Review) |
| **Design & NFR-Basis** | `PRD §5`, `PRD §6`, `PRD §7` | Phase 1 | Durchgehend alle Phasen; Performance/DSGVO-Audit Phase 5 |
| **4.1 Konto & Gruppe (P1)** | `AUTH-1`, `AUTH-2`, `AUTH-3`, `GRP-1`, `GRP-2`, `GRP-3` | Phase 1 | `AUTH-3` Anonymisierung erweitert in Phase 2 (Chat/Medien) & Phase 4 (Ausgaben) |
| **4.2 Home (P1)** | `HOME-1`, `HOME-2`, `HOME-3`, `HOME-4` | Phase 2 | `HOME-2`/`HOME-3`/`HOME-4` um Restaurant- & Fußball-Karten/Aktionen in Phase 3, Album/Kasse in Phase 4 erweitert |
| **4.3 Chat (P1)** | `CHAT-1`, `CHAT-2`, `CHAT-3`, `CHAT-4`, `CHAT-5`, `CHAT-6` | Phase 2 | Push-Auslieferung in Phase 3 |
| **4.4 Events (P1)** | `EVT-1`, `EVT-2`, `EVT-3`, `EVT-4`, `EVT-5`, `EVT-6` | Phase 2 (`EVT-1..5`, `EVT-6` Basis) | `EVT-6` echte FCM-Erinnerungen (24 h / 2 h) in Phase 3 |
| **4.5 Restaurant-Voting (P2)** | `RES-1`, `RES-2`, `RES-3` | Phase 3 | – |
| **4.6 Fußball (P2)** | `FB-1`, `FB-2`, `FB-3`, `FB-4`, `FB-5`, `FB-6`, `FB-7` | Phase 3 | – |
| **4.7 KAFU-Bereich (P1/P3)** | `KAFU-1`, `KAFU-2`, `KAFU-3`, `KAFU-4`, `KAFU-5` | Phase 1 (`KAFU-2` Basis), Phase 2 (`KAFU-1` Profile, `KAFU-2` komplett) | Phase 4 (`KAFU-3` Album, `KAFU-4` Geburtstage, `KAFU-5` Statistiken + `KAFU-1` persönliche Statistiken) |
| **4.8 KAFU-Kasse (P3)** | `EXP-1`, `EXP-2`, `EXP-3`, `EXP-4`, `EXP-5` | Phase 4 | – |
| **4.9 Benachrichtigungen (P2)** | `PRD §4.9` | Phase 3 | Phase 4 (optional Kassen-/Album-Hinweise falls vereinbart), Phase 5 (Gerätetest) |
| **4.10 Einstellungen (P1)** | `PRD §4.10` | Phase 1 (Basis: Profil, Passwort, Mitgliederverwaltung, Logout, Löschen) | Phase 3 (Benachrichtigungs-Schalter), Phase 5 (finale Datenschutzerklärung) |
| **Definition of Done** | `PRD §9` (alle 11 Punkte) | Phase 5 | Kontinuierliche Teilabnahme nach jeder Phase |

---

### 4.2 Phase 1 – Fundament

- **PRD-Ziel:** Setup, Firebase, Designsystem, Navigation, Auth, Gruppen, erste Security Rules.
- **Abnahmekriterium („Fertig, wenn“):** Zwei Konten sind in einer Gruppe; Regeltests grün.
- **Abgedeckte Anforderungen:** `AUTH-1`, `AUTH-2`, `AUTH-3` (Basis + Letzter-Admin-Regel), `GRP-1`, `GRP-2`, `GRP-3`, `KAFU-2` (Basis Gruppenverwaltung/Einladungen/Rollen), `PRD §2` (Rollen), `PRD §3` (5-Tab-Navigation + Profil-Einstellungen), `PRD §4.10` (Basis-Einstellungen), `PRD §5` (Designsystem), `PRD §6` (EU-Region, Architektur, Sicherheit-Basis), `PRD §7` (Basis-Schema `users`, `invitations`, `groups`, `groupMembers`).
- **Deliverables:**
  - Lauffähiges Flutter-Projektgerüst (Riverpod, GoRouter, i18n Deutsch) + KAFU Dark-Mode Designsystem & Logo.
  - Firebase-Konfiguration & Emulator-Suite-Setup + TypeScript Cloud Functions (`europe-west3`): `createGroup`, `createInvitation`, `revokeInvitation`, `joinGroupByInvite`, `updateMemberRole`, `removeMember`, `leaveGroup`, `deleteAccount`.
  - Default-Deny `firestore.rules` & `storage.rules` für Nutzer, Profile, Gruppen, Einladungen und Profil-/Gruppenbilder + `firestore.indexes.json`.
  - Auth-Screens, Profil-Setup/-Bearbeitung, Gruppen-Erstellung/-Beitritt, Basis-Einstellungen & Mitgliederverwaltung.
  - Basis-Dokumentation (`README.md`, `.env.example`, `docs/FIREBASE.md`, `docs/PROGRESS.md`, `docs/DECISIONS.md`).
- **Verantwortliche Agenten:**
  - Lead: `master` (Plan/Doku), `coding-experte` (App & Functions)
  - Support: `design-experte` (`lib/theme/`, `lib/widgets/`, Logo), `ux-experte` (Auth/Group/Nav Flows & Copy), `datenbank-experte` (Basis-Schema & Transaktionen)
  - Pflicht-Review: `security-experte` (Rules, Transaktion 10-Mitglieder-Limit, Secrets, Logging), `ux-experte` (4 Zustände, A11y)
- **Verifikation & Tests:**
  - `dart format .`, `flutter analyze`, `flutter test` (Unit-Tests für Modelle/Validierung; Widget-Tests für Auth-, Group-, Shell-Screens und 4 UI-Zustände).
  - Functions-Tests & Firestore/Storage-Regeltests gegen Emulatoren: Nichtmitglied geblockt, Mitglied erlaubt, Admin-Rechte, manipulierte Rolle geblockt, 11. Mitglied bei parallelen Anfragen abgelehnt, Einladung abgelaufen/widerrufen, Storage-Dateityp/-Größe.
  - Zwei-Konten-Abnahme gegen lokale Emulatoren.

---

### 4.3 Phase 2 – Hauptfunktionen

- **PRD-Ziel:** Home, Gruppen- und Privatchat, Profile, Events, Umfragen.
- **Abnahmekriterium („Fertig, wenn“):** Echtzeit-Sync zwischen zwei Geräten.
- **Abgedeckte Anforderungen:** `HOME-1`, `HOME-2` (Event, Nachrichten, Chat-Umfragen), `HOME-3` (Treffen erstellen, Nachricht schreiben), `HOME-4` (serverseitiger Aktivitätsfeed), `CHAT-1`, `CHAT-2`, `CHAT-3`, `CHAT-4`, `CHAT-5`, `CHAT-6`, `EVT-1`, `EVT-2`, `EVT-3`, `EVT-4`, `EVT-5`, `EVT-6` (UTC-Zeiten, Erinnerungs-Datenmodell & Änderungs-/Lösch-Hooks; Push-Versand folgt in Phase 3), `KAFU-1` (Mitgliederprofile + Beitrittsdatum), `KAFU-2` (vollständige Gruppeninfos im KAFU-Tab), `AUTH-3` (Erweiterung: Anonymisierung von Nachrichten & Bereinigung eigener Medien).
- **Deliverables:**
  - **Home (`features/home`):** Begrüßung, KAFU-Logo, Profilbild, Mitgliederzahl, nächstes Event, neueste Nachrichten, offene Chat-Umfragen, Schnellaktionen (nur fertige Features), serverseitiger Echtzeit-Aktivitätsfeed (`activities` via Cloud Functions Triggers).
  - **Chat (`features/chat`):** Gruppenchat + private 1:1-Chats in Echtzeit, Text/Emojis/Bilder/Videos/Sprachnachrichten (mit Medienkompression & Limits 10 MB / 100 MB / 5 Min.), Reaktionen, Antworten, Bearbeiten, Löschen (Autor; Admin nur in Gruppeninhalten, nie im Privatchat), Anpinnen, Zeitstempel & Lesestatus, Live-Umfragen (`polls/{pollId}/votes/{uid}`, 1 änderbare Stimme), Pagination älterer Nachrichten, Sende-/Fehlerstatus mit Retry.
  - **Events (`features/events`):** Event-Erstellung/-Bearbeitung/-Löschung (Ersteller/Admin), alle 7 Kategorien, UTC-Speicherung & lokale Anzeige, Antworten (Dabei / Vielleicht / Nicht dabei) + Teilnehmerliste mit Avataren, Kommentare, Kalenderübersicht & vergangene Events, Reminder-Metadaten-Hooks bei Update/Delete.
  - **Profile & Gruppeninfos (`features/kafu`):** Mitgliederliste & Profile mit Beitrittsdatum, Gruppenübersicht.
  - **Indizes & Rules:** Erweiterung `firestore.indexes.json` (Nachrichten nach Zeit, Events nach Datum, Aktivitäten nach Zeit), `firestore.rules` (strikte Privatchat-Isolation ohne Admin-Bypass, `activities` server-only), `storage.rules` (Chat-Medien).
- **Verantwortliche Agenten:**
  - Lead: `coding-experte`
  - Support: `datenbank-experte` (Pagination, Indizes, Chat/Event/Feed-Schema, `AUTH-3`-Anonymisierung), `ux-experte` (Chat/Event/Home-Flows, Retry-/Offline-Zustände), `design-experte` (Chat-Bubbles, Medien-Karten, Kalender, Event-Karten)
  - Pflicht-Review: `security-experte` (Privatchat-Regeln ohne Admin-Zugriff, Media-Storage-Rules, Server-only Feed), `ux-experte`
- **Verifikation & Tests:**
  - Emulator-Regeltests: fremder privater Chat für Nicht-Teilnehmer **und** Admins blockiert; fremde Nachricht bearbeiten blockiert; Admin darf Gruppen-Nachricht löschen, aber keine Privatchat-Nachricht; `activities` client-write blockiert; Storage-Limits.
  - Unit- & Widget-Tests: UTC→Lokal-Konvertierung, Umfragen-Stimmenänderung, Pagination, Sende-/Retry-Zustand, 4 UI-Zustände für Home/Chat/Events/Profile.
  - Zwei-Geräte-/Zwei-Emulator-Echtzeit-Sync-Test (Nachricht, Event, Zusage, Feed-Eintrag ohne Neustart).

---

### 4.4 Phase 3 – Erweiterungen

- **PRD-Ziel:** Restaurant-Voting, Fußball, Tippspiel, Ranglisten, Push.
- **Abnahmekriterium („Fertig, wenn“):** Punktetests grün; Push auf echten Geräten.
- **Abgedeckte Anforderungen:** `RES-1`, `RES-2`, `RES-3`, `FB-1`, `FB-2`, `FB-3`, `FB-4`, `FB-5`, `FB-6`, `FB-7` (inkl. vollständiger Punkteregel, 90-Minuten-Wertung, Spielabsage/-verlegung, Tie-Breaker, Idempotenz & Ergebniskorrektur), `PRD §4.9` (alle Benachrichtigungsarten, Einzelschalter, Deep-Link-Ziel, kein Self-Notify), `EVT-6` (vollständige Push-Erinnerungen 24 h / 2 h + Anpassung bei Änderung/Löschung), `PRD §4.10` (Benachrichtigungseinstellungen), `HOME-2`/`HOME-3`/`HOME-4` (Freischaltung von Restaurant-Abstimmungen, anstehenden Spielen & Schnellaktionen „Restaurant vorschlagen“, „Tipp abgeben“).
- **Deliverables:**
  - **Restaurant-Voting (`features/restaurants`):** Vorschläge (Name, Adresse, Bilder, Preisniveau, Infos), Abstimmungsrunden (`restaurantRounds/{roundId}/restaurantVotes/{uid}`), Live-Stimmenzahl, Hervorhebung Führender inkl. Gleichstand, 1 änderbare Stimme bis Rundenende (serverseitig geprüft).
  - **Fußball & Tippspiel (`features/football` + `functions/`):**
    - Backend-API-Adapter + Firestore-Cache (`footballMatches/{matchId}`, server-only), API-Key ausschließlich im Secret Manager.
    - Klar gekennzeichneter **Demo-Modus** (`FB-3`) ohne konfigurierte API, strikt getrennt von echten Ranglisten/Daten.
    - Tipps (`footballPredictions/{matchId_uid}`): Serverzeit-Sperre ab Anpfiff, fremde Tipps erst ab Anpfiff lesbar (`FB-5`), Verlegung aktualisiert Tippfrist.
    - Serverseitige, idempotente Punkte- & Ranglisten-Engine (`leaderboards/{scopeId}`, `challenges/{challengeId}`): 5/3/1/0-Regel (nur höchste Stufe), Unentschieden (2:2→5, 1:1→3), 90-Min.-Stand, Neuberechnung bei Ergebniskorrektur, Tie-Breaker (exakt → richtige Tipps → gleicher Platz), Challenges (bester Spieltag, zuerst 100 Punkte, meiste exakte Ergebnisse).
  - **Push-Benachrichtigungen (`features/notifications` + `functions/`):**
    - FCM-Token-Verwaltung in `users/{uid}/private/settings`, granulare Einzelschalter je Kategorie (`§4.9`), Deep-Link-Routing via GoRouter beim Antippen, Unterdrückung eigener Auslöser.
    - Scheduled Cloud Functions / Cloud Tasks für `EVT-6` (24 h / 2 h vorher; Aktualisierung/Stornierung bei Event-Änderung/-Löschung) und Anpfiff-Hinweise.
- **Verantwortliche Agenten:**
  - Lead: `coding-experte`
  - Support: `datenbank-experte` (`footballMatches`, `footballPredictions`, `leaderboards`, `challenges`, `restaurantRounds`, Indizes, Idempotenz), `ux-experte` (Tippspiel-/Demo-Modus-/Voting-Flows, Deep-Links), `design-experte` (Spielplan, Tabellen, Ranglisten, Challenges, Demo-Banner)
  - Pflicht-Review: `security-experte` (Secret Manager, Tipp nach Anpfiff, fremde Tipps vor Anpfiff, manipulierte Punkte/Ranglisten, `notifications`-Leseschutz), `ux-experte`
- **Verifikation & Tests:**
  - **Pflicht-Punktetests (`GEMINI.md`):** exakt (5), Tordifferenz (3), Tendenz (1), falsch (0), Unentschieden (2:2 vs. 1:1), keine Doppelwertung, wiederholte Berechnung (Idempotenz), Ergebniskorrektur, abgesagtes/verlegtes Spiel, Tie-Breaker, Challenges.
  - **Pflicht-Rechtetests (Emulator):** Tipp nach Anpfiff (Serverzeit) abgelehnt; fremder Tipp vor Anpfiff nicht lesbar; manipulierte Punkte/Ranglisten/Matches abgelehnt; Restaurant-Stimme nach Rundenende abgelehnt; fremde Notification nicht lesbar.
  - **Push-Test:** Emulator-/Unit-Tests für Filterlogik (Einzelschalter, kein Self-Notify, Deep-Link-Payload) **plus** echter End-to-End-Push-Test auf Android- und iOS-Geräten (iOS-Test erfordert macOS/Xcode + APNs; falls noch nicht verfügbar, ehrlich als offen dokumentieren).

---

### 4.5 Phase 4 – Zusatz

- **PRD-Ziel:** KAFU-Kasse, Album, Statistiken, Geburtstage.
- **Abnahmekriterium („Fertig, wenn“):** Ausgabentests grün.
- **Abgedeckte Anforderungen:** `EXP-1`, `EXP-2`, `EXP-3`, `EXP-4`, `EXP-5`, `KAFU-3`, `KAFU-4`, `KAFU-5`, `KAFU-1` (Vervollständigung persönlicher Statistiken), `AUTH-3` (Erweiterung: Ausgaben bleiben anonymisiert für stimmige Salden erhalten).
- **Deliverables:**
  - **KAFU-Kasse (`features/expenses` + `functions/`):**
    - Ausgaben erfassen (`EXP-1`), gleichmäßige oder individuelle Aufteilung (`EXP-2`), Ganzzahl-Cent in EUR, deterministische Restcent-Verteilung nach Mitglieds-ID (`10,00 € / 3 = 3,34 + 3,33 + 3,33`, `EXP-3`).
    - Serverseitige Prüfung per Callable Function + Transaktion: Cent als Ganzzahl, Summe der Anteile == Betrag, alle Beteiligten sind Mitglieder; serverseitige Saldenberechnung & minimaler Ausgleichsalgorithmus „wer zahlt wem wie viel“ (`EXP-4`).
    - Ausgleichszahlungen als beglichen erfassen (`settlements/{settlementId}`) inkl. vollständiger Historie (`EXP-5`).
  - **Erinnerungsalbum (`features/kafu`):** Bilder & Videos sortiert nach Datum und Event (`memories/{memoryId}`), Pagination, Medienlimits & Kompression (`KAFU-3`).
  - **Geburtstage (`features/kafu`):** Freiwillige Geburtstage aus Nutzerprofilen mit Vorschau auf anstehende Geburtstage (`KAFU-4`).
  - **Statistiken (`features/kafu` + `functions/`):** Gemeinsame Events, Bilder, bester Tipper, aktivstes Mitglied (30-Tage-Formel: Nachrichten + Uploads + Eventzusagen, **ohne** Privatchats), ausschließlich aus real gespeicherten Daten (`KAFU-5`) + persönliche Profilstatistiken (`KAFU-1`).
- **Verantwortliche Agenten:**
  - Lead: `coding-experte`
  - Support: `datenbank-experte` (`expenses`, `expenseParticipants`, `settlements`, `memories`, Aggregations-/Statistik-Design, `AUTH-3`-Ausgaben-Anonymisierung), `ux-experte` (Split-Eingabe, Ausgleichs-Flow, Album-Filter), `design-experte` (Kassen-Karten, Salden-Visualisierung, Album-Grid, Statistik-Karten)
  - Pflicht-Review: `security-experte` (serverseitige Ausgaben-Validierung, Server-only Salden, keine Privatchat-Daten in Statistiken, Album-Storage-Rules), `ux-experte`
- **Verifikation & Tests:**
  - **Pflicht-Kassentests (`GEMINI.md`):** gleichmäßige Aufteilung, individuelle Aufteilung, Restcents (inkl. 1000 Cent / 3 deterministisch nach Mitglieds-ID), Summe aller Salden == 0, Zahler nicht an eigener Ausgabe beteiligt, Ausgleichszahlungen (inkl. Teil-/Vollausgleich und minimale Überweisungsanzahl), Ablehnung ungültiger Anteile/Nichtmitglieder/Nicht-Ganzzahlen.
  - **Statistik- & Album-Tests:** Berechnung nur aus realen Daten, Privatchats strikt ausgeschlossen, 30-Tage-Fenster, Pagination & 4 UI-Zustände.
  - **Emulator-Regeltests:** Direkter Client-Write auf berechnete Salden/manipulierte Ausgaben blockiert.

---

### 4.6 Phase 5 – Release

- **PRD-Ziel:** Tests, Performance, Datenschutz, Builds, Doku.
- **Abnahmekriterium („Fertig, wenn“):** Definition of Done (PRD §9) erfüllt.
- **Abgedeckte Anforderungen:** Alle 11 Checkpunkte der `PRD §9` Definition of Done, `PRD §6` (Performance < 3 s Start, flüssiges Scrollen, Medienkompression, Offline-Lesbarkeit, Barrierefreiheit WCAG AA / 48 px / skalierbare Schrift, DSGVO-Check & finale Datenschutzerklärung in `§4.10`), finale Doku & Release-Builds.
- **Deliverables:**
  - Vollständige Test-Suite (Unit, Widget, Integration, Security Rules, Cloud Functions) grün ohne übersprungene Tests.
  - Performance-Profiling (Startzeit < 3 s auf Mittelklassegerät, Scroll-Frame-Timing, Bild-/Video-Kompression, Offline-Verhalten).
  - Vollständiger DSGVO- & Security-Abschlussaudit durch `security-experte` (EU-Region, Datenminimierung, `AUTH-3`-Löschung Ende-zu-Ende, Datenschutzerklärung, kein PII-/Token-Logging, Secret Manager, Release-Härtung).
  - A11y- & Responsivitäts-Abnahme durch `ux-experte` & `design-experte` (kleine/große Displays, große Systemschrift, Kontrast, TalkBack/VoiceOver-Semantik).
  - Signierte Release-Builds: Android (`.aab`/`.apk` lokal möglich) und iOS (`.ipa` / TestFlight auf macOS + Xcode erforderlich – klar ausweisen!).
  - Vollständige Abschlussdokumentation (`README.md`, `.env.example`, `docs/FIREBASE.md`, `docs/PROGRESS.md` auf 100 %, `docs/DECISIONS.md`).
- **Verantwortliche Agenten:**
  - Lead: `master` (DoD-Abnahme, Abschlussdoku, Release-Checkliste)
  - Support: `coding-experte` (Performance, Integrationstests, Builds), `datenbank-experte` (Index-/Query-Finalcheck, Backup/Export-Hinweise)
  - Pflicht-Review: `security-experte` (Final-Audit), `ux-experte` & `design-experte` (Final-A11y & Visual QA)
- **Verifikation & Tests:**
  - Alle `GEMINI.md`-Pflichtbefehle (`dart format .`, `flutter analyze`, `flutter test`, Functions- & Emulator-Regeltests) grün.
  - Vollständiger Abgleich aller 11 DoD-Punkte aus PRD §9; offene Punkte auf Windows (iOS-Release-Build, iOS-Push) werden transparent als macOS-Abhängigkeit markiert und nicht als „fertig“ deklariert, bevor sie tatsächlich gebaut und getestet wurden.

---

## 5. Detaillierter Ausführungsplan für Phase 1 (Fundament)

Phase 1 wird in **10 kleine, lauffähige Schritte** zerlegt. Nach jedem Codeschritt bleibt das Projekt kompilier- und startbar.

> **Vorbedingung:** Schritt 0 aus Abschnitt 1.2 (Flutter stable, Firebase CLI, FlutterFire CLI, JDK 21, `ANDROID_HOME`) ist abgeschlossen und `flutter doctor -v` ist grün.

### Schritt 1.1 – Repository-, Geheimnis- & Doku-Grundgerüst
- **Ziel:** Saubere Basis für Versionierung, Geheimnisschutz und Dokumentation (ohne produktive Credentials).
- **Dateien:**
  - `.gitignore` (Flutter/Dart, Android/iOS Build-Artefakte, `.env`, `.env.*` außer `.env.example`, Service-Account-JSONs, `firebase-debug.log`, `functions/node_modules/`, `functions/lib/`)
  - `.env.example` (nur Platzhalter: `FIREBASE_PROJECT_ID`, `FIREBASE_REGION=europe-west3`, `USE_FIREBASE_EMULATORS=true`, `FOOTBALL_API_BASE_URL`, `INVITE_LINK_HOST`)
  - `README.md` (Erstfassung: Voraussetzungen, Installation, Emulatoren, Start, Tests)
  - `docs/DECISIONS.md` (Initiale Entscheidungen: K-1 bis K-6, EU-Region `europe-west3`, Emulator-Setup)
  - `docs/PROGRESS.md` (Tracking-Tabelle aller 42 PRD-IDs + §2/§3/§4.9/§4.10/§5/§6)
  - `docs/FIREBASE.md` (Vorlage aller erforderlichen Konsolen-Einstellungen)
- **Agenten:** Lead `master` · Review `security-experte` (`.gitignore` & `.env.example`)
- **Akzeptanz-Gate:** `git status` (nach `git init` mit Nutzerbestätigung) zeigt sauberen Arbeitsbaum; keine echten Secrets enthalten.

### Schritt 1.2 – Flutter-Projektgerüst, Dependencies & Lokalisierung
- **Ziel:** Startbare Flutter-App mit kompletter `GEMINI.md`-Ordnerstruktur, geprüften stabilen Paketversionen und deutscher Lokalisierung.
- **Dateien:**
  - `pubspec.yaml` (vorab aktuelle stabile Versionen gegen pub.dev prüfen: `flutter_riverpod`, `go_router`, `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`, `cloud_functions`, `flutter_localizations`, `intl`; Dev: `flutter_lints`, `mocktail`/`fake_cloud_firestore` falls sinnvoll)
  - `analysis_options.yaml` (strenge Lints für Null Safety, `prefer_const_constructors`, keine Warnungen)
  - `l10n.yaml` + `lib/l10n/app_de.arb` (deutsche Basistexte; vorbereitet für weitere Sprachen)
  - `lib/main.dart`, `lib/app.dart`
  - Verzeichnisstruktur `lib/{core,theme,routing,models,services,repositories,providers,widgets,features/{auth,group,home,chat,events,restaurants,football,kafu,expenses,notifications,settings}}/`
  - `lib/core/errors/app_failure.dart`, `lib/core/constants/app_constants.dart`
- **Agenten:** Lead `coding-experte` · Support `ux-experte` (`app_de.arb` Schlüsselkonvention)
- **Akzeptanz-Gate:** `dart format .`, `flutter analyze`, `flutter test` grün; App startet fehlerfrei auf Android-Emulator.

### Schritt 1.3 – Firebase-Projektkonfiguration, Emulator Suite & Cloud-Functions-Grundgerüst
- **Ziel:** Lokale Entwicklung gegen Firebase Emulatoren (Auth, Firestore, Storage, Functions) mit EU-Region `europe-west3`.
- **Dateien:**
  - `firebase.json` (Emulatoren: Auth, Firestore, Functions, Storage; Rules- & Indizes-Pfade)
  - `.firebaserc` (Projekt-Alias ohne produktives Auto-Deploy)
  - `firestore.rules` (Initiales **Default-Deny**-Grundgerüst: `match /{document=**} { allow read, write: if false; }`)
  - `storage.rules` (Initiales **Default-Deny**-Grundgerüst)
  - `firestore.indexes.json` (Initiales leeres/valides Index-Manifest)
  - `functions/package.json`, `functions/tsconfig.json`, `functions/src/index.ts`, `functions/src/config/region.ts` (`europe-west3`), `functions/src/utils/logger.ts` (PII-freies Logging)
  - `lib/services/firebase_initializer.dart` (saubere Umschaltung lokaler Emulatoren via `--dart-define=USE_FIREBASE_EMULATORS=true`)
- **Agenten:** Lead `coding-experte` · Support `datenbank-experte` · Pflicht-Review `security-experte` (Default-Deny & EU-Region)
- **Akzeptanz-Gate:** `npm.cmd --prefix functions run build` grün; `firebase emulators:start` startet Auth/Firestore/Storage/Functions fehlerfrei; App verbindet sich im Emulator-Modus.

### Schritt 1.4 – KAFU Dark-Mode Designsystem & Basis-Widgets
- **Ziel:** Verbindliches Dark-Mode-Theme mit exakten PRD-Farb-Tokens, 8-Punkt-Raster, KAFU-Logo und wiederverwendbaren Zustands-Widgets.
- **Dateien:**
  - `lib/theme/kafu_colors.dart` (`#101114`, `#181A20`, `#20232B`, `#FF7138`, `#F4F4F5`, `#A1A1AA`, `#22C55E`, `#F59E0B`, `#EF4444`)
  - `lib/theme/kafu_spacing.dart` (8-Punkt-Raster: 8, 16, 24, 32, Radien)
  - `lib/theme/kafu_typography.dart` (skalierbare Textstile)
  - `lib/theme/kafu_theme.dart` (`ThemeData.dark()` ohne Light-Mode-Fallback)
  - `lib/widgets/kafu_logo.dart` (eigenes Logo mit Schriftzug `KAFU`)
  - `lib/widgets/kafu_card.dart`, `lib/widgets/kafu_button.dart` (Touch-Ziel >= 48 px)
  - `lib/widgets/async_state_view.dart` (standardisierte Lade-, Leer-, Fehler- mit Retry- und Erfolgsansicht)
  - `test/widgets/kafu_theme_test.dart`, `test/widgets/async_state_view_test.dart`
- **Agenten:** Lead `design-experte` · Implementierung `coding-experte` · Review `ux-experte` (Kontrast, 48 px, skalierbare Schrift, 4 Zustände)
- **Akzeptanz-Gate:** Keine inline Hex-Werte in Screens; Widget-Tests für Theme & alle 4 Zustände grün; `flutter analyze` & `flutter test` grün.

### Schritt 1.5 – GoRouter-Navigation, Auth-/Group-Guards & 5-Tab-Shell (`PRD §3`)
- **Ziel:** Feste Bottom-Navigation (**Home · Chat · Events · Fußball · KAFU**) mit eigenem Navigationsstapel je Tab, Profilbild-Zugang zu Einstellungen sowie Auth-/Group-Redirect-Guards.
- **Dateien:**
  - `lib/routing/app_routes.dart` (typisierte Routen-Konstanten)
  - `lib/routing/app_router.dart` (`GoRouter` + `StatefulShellRoute.indexedStack` für 5 Tabs + Redirects: unauthentifiziert → `/login`, ohne Gruppe → `/group-gate`, mit Gruppe → `/home`)
  - `lib/widgets/kafu_app_shell.dart` (Bottom-Nav mit SafeArea + AppBar-Profilbild → `/settings`)
  - Ehrliche Status-Ansichten (kein falscher Funktionsschein, keine toten Buttons) für die in Phase 2–4 folgenden Tabs (`Home`, `Chat`, `Events`, `Fußball`)
  - `test/routing/app_router_test.dart`
- **Agenten:** Lead `coding-experte` · Support `ux-experte` (Navigationskonzept & ehrliche Leer-/Status-Copy) · Support `design-experte` (Bottom-Nav-Styling)
- **Akzeptanz-Gate:** Tab-Wechsel erhält jeweiligen Navigationsstapel; Redirect-Guards per Widget-/Unit-Test verifiziert; keine toten Buttons.

### Schritt 1.6 – Authentifizierung, Profil & Basis-Einstellungen (`AUTH-1`, `AUTH-2`, Basis `AUTH-3`, Basis `PRD §4.10`)
- **Ziel:** Vollständiger E-Mail/Passwort-Auth-Flow, Nutzerprofil inkl. Profilbild-Upload in Storage, Basis-Einstellungen und Account-Löschung (Phase-1-Scope).
- **Dateien:**
  - `lib/models/user_profile.dart` (immutable, `uid`, `username`, `displayName`, `photoUrl`, `birthday?`, `createdAt`, `activeGroupId?`)
  - `lib/services/auth_service.dart`, `lib/services/storage_service.dart`
  - `lib/features/auth/repositories/auth_repository.dart`, `lib/features/auth/providers/auth_providers.dart`
  - `lib/features/auth/screens/{login_screen.dart,register_screen.dart,forgot_password_screen.dart,profile_setup_screen.dart}`
  - `lib/features/settings/screens/{settings_screen.dart,edit_profile_screen.dart,change_password_screen.dart}` (inkl. Logout, Account-Lösch-Bestätigungsdialog, Datenschutzinformationen als Erstfassung mit EU-Verarbeitungshinweis; juristische Finalisierung vor Release in Phase 5)
  - `functions/src/auth/deleteAccount.ts` (Callable Function: prüft Letzter-Admin-Regel aus PRD §2, entfernt `users/{uid}`, `users/{uid}/private/*`, eigene Storage-Profilbilder, bereinigt Mitgliedschaften und löscht Firebase-Auth-Nutzer; erweiterbar für Chat/Ausgaben-Anonymisierung in Phase 2 & 4)
  - `test/features/auth/` (Unit- & Widget-Tests für Login, Registrierung, Passwort-Reset/-Änderung, Profilbearbeitung, Fehlerzustände)
- **Agenten:** Lead `coding-experte` · Support `datenbank-experte` (`users/{uid}` Schema), `ux-experte` (Formular-UX, Fehlermeldungen, Bestätigungsdialoge) · Pflicht-Review `security-experte`
- **Akzeptanz-Gate:** Registrierung, Login, Logout, Passwort-Reset/-Änderung, Profilbild-Upload und Account-Löschung laufen gegen lokale Emulatoren; Tests grün.

### Schritt 1.7 – Gruppen, Einladungen & Rollenverwaltung (`GRP-1`, `GRP-2`, `GRP-3`, Basis `KAFU-2`, `PRD §2`)
- **Ziel:** Private Gruppe erstellen, Einladungscode/-link generieren & widerrufen, serverseitiger Beitritt mit atomarem 10-Mitglieder-Limit, Admin-Rollenverwaltung & Letzter-Admin-Schutz.
- **Dateien:**
  - `lib/models/{group.dart,group_member.dart,group_invitation.dart}` (immutable)
  - `lib/features/group/repositories/group_repository.dart`, `lib/features/group/providers/group_providers.dart`
  - `lib/features/group/screens/{group_gate_screen.dart,create_group_screen.dart,join_group_screen.dart}`
  - `lib/features/kafu/screens/group_management_screen.dart` (Gruppenname/-bild ändern für Admins, Mitgliederliste, Einladungen erstellen/kopieren/widerrufen, Admin ernennen, Mitglied entfernen, Gruppe verlassen)
  - `functions/src/groups/{createGroup.ts,createInvitation.ts,revokeInvitation.ts,joinGroupByInvite.ts,updateMemberRole.ts,removeMember.ts,leaveGroup.ts}`
    - `createInvitation`: erzeugt kryptografisch zufälligen Code (`crypto.randomBytes`), speichert nur **SHA-256-Hash** als Doc-ID unter `invitations/{codeHash}` mit `groupId`, `expiresAt` (+7 Tage), `revoked: false`.
    - `joinGroupByInvite`: atomare Firestore-Transaktion prüft Einladung (existent, `!revoked`, `expiresAt > now`), prüft `memberCount < 10`, prüft Nicht-Doppelmitgliedschaft, legt `groupMembers/{uid}` (`role: 'member'`, `joinedAt`) an und inkrementiert `memberCount`.
    - `leaveGroup` / `removeMember`: erzwingt PRD §2 (letzter Admin muss Nachfolger ernennen; ist er das einzige Mitglied, wird die Gruppe gelöscht).
  - `functions/test/groups.test.ts`
- **Agenten:** Lead `coding-experte` · Support `datenbank-experte` (Transaktion & `memberCount`-Lock) · Support `ux-experte` (Einladungs-/Beitritts- & Admin-Flows) · Pflicht-Review `security-experte`
- **Akzeptanz-Gate:** Zwei Konten können Gruppe erstellen, einladen und beitreten; parallele 10./11.-Mitglied-Anfragen lehnen das 11. Mitglied atomar ab; abgelaufene/widerrufene Codes scheitern; Letzter-Admin-Regel funktioniert.

### Schritt 1.8 – Security Rules (Firestore & Storage) & Emulator-Regeltestsuite
- **Ziel:** Produktivtaugliche Default-Deny-Rules für Phase 1 und automatisierte Emulator-Testsuite aller Sicherheitsregeln.
- **Dateien:**
  - `firestore.rules` (vollständige Phase-1-Regeln: Default Deny; `users/{uid}` nur für Eigenzugriff bzw. gemeinsame Gruppenmitglieder lesbar; `users/{uid}/private/*` strikt nur Eigenzugriff; `invitations/*` komplett für Client gesperrt; `groups/{groupId}` & `groupMembers/{uid}` nur für Mitglieder lesbar, Gruppen-Metadaten nur von Admins änderbar, `groupMembers`-Writes & `memberCount` komplett server-only)
  - `storage.rules` (Default Deny; Profilbilder unter `users/{uid}/avatar/{fileName}` max. 10 MB & `image/*`; Gruppenbilder unter `groups/{groupId}/avatar/{fileName}` nur Admin-Write, Mitglieder-Read, max. 10 MB & `image/*`)
  - `functions/test/rules.firestore.test.ts`, `functions/test/rules.storage.test.ts` (mit `@firebase/rules-unit-testing`)
- **Agenten:** Lead `security-experte` (Spezifikation & Review) · Implementierung `coding-experte` · Support `datenbank-experte`
- **Akzeptanz-Gate:** Alle Emulator-Regeltests grün:
  - Nichtmitglied kann keinerlei Gruppendaten oder Gruppenbilder lesen/schreiben.
  - Mitglied kann Gruppendaten lesen, aber keine Rollen ändern, kein `memberCount` manipulieren und sich nicht selbst zu einer fremden Gruppe hinzufügen.
  - Admin darf Gruppenname/-bild ändern, aber keine Rollen direkt per Client-Write setzen (nur über Cloud Function).
  - Storage lehnt unzulässige MIME-Types und Dateien > 10 MB ab.

### Schritt 1.9 – End-to-End-Verifikation Phase 1 (Zwei-Konten-Abnahme)
- **Ziel:** Nachweis des PRD-Abnahmekriteriums für Phase 1 gegen laufende Emulatoren.
- **Dateien:**
  - `integration_test/phase1_auth_group_test.dart` (Automatisierter Ablauf gegen Emulatoren: Konto A registriert sich → erstellt Gruppe → erstellt Einladungscode → Konto B registriert sich → tritt per Code bei → beide sehen Gruppe & Mitglieder; Konto C ohne Beitritt erhält keinen Zugriff).
- **Agenten:** Lead `coding-experte` · Review `ux-experte` & `security-experte`
- **Akzeptanz-Gate:** Alle Tests in `test/`, `functions/test/` und `integration_test/phase1_auth_group_test.dart` laufen ohne Fehler durch.

### Schritt 1.10 – Qualitäts-Gate, Doku-Update & Phasenbericht Phase 1
- **Ziel:** Sauberer Abschluss von Phase 1 gemäß `GEMINI.md`.
- **Pflichtbefehle:**
  ```powershell
  dart format .
  flutter analyze
  flutter test
  npm.cmd --prefix functions run lint
  npm.cmd --prefix functions run build
  firebase emulators:exec "npm.cmd --prefix functions test"
  ```
- **Dateien aktualisieren:** `docs/PROGRESS.md`, `docs/DECISIONS.md`, `docs/FIREBASE.md`, `README.md`.
- **Agenten:** Lead `master` · Sign-off `security-experte` & `ux-experte`
- **Abschluss-Deliverable:** 6-Punkte-Phasenbericht nach `GEMINI.md` (Implementiertes mit IDs, geänderte Dateien, Testergebnisse, Nicht-Getestetes/Bekannte Probleme, externe Konfigurationen, nächste Aufgaben für Phase 2).

---

## 6. Erforderliche externe Konfigurationen und Abhängigkeiten

Diese Konfigurationen liegen außerhalb des lokalen Repos und erfordern rechtzeitige Einrichtung (kostenpflichtige Dienste und produktive Deploys **nur nach ausdrücklicher Nutzerbestätigung** gemäß `GEMINI.md`!):

| Bereich | Erforderliche Maßnahme | Spätestens nötig vor | Hinweise / Risiken (PRD §10) |
|---|---|---|---|
| **Firebase-Projekt (EU)** | Projekt anlegen; Firestore, Storage & Cloud Functions verbindlich in **EU-Region (`europe-west3`)** konfigurieren; Dev-/Prod-Trennung empfohlen | Phase 1 (FlutterFire-Config) / spätestens vor Real-Device-Test | Region nachträglich nicht einfach änderbar. |
| **Firebase Blaze-Tarif** | Upgrade auf Blaze-Tarif + **Budgetwarnungen** (z. B. 5 €, 15 €, 30 €) einrichten | Vor erstem Cloud-Functions-Deploy / Storage-Nutzung | **Kostenpflichtig → Nutzerbestätigung Pflicht!** Lokale Phase-1-Entwicklung geht zunächst rein über Emulatoren. |
| **Firebase Authentication** | Sign-in-Provider **E-Mail/Passwort** aktivieren; E-Mail-Templates (Passwort-Reset) auf Deutsch anpassen | Phase 1 (ab erstem Cloud-Test) | In `docs/FIREBASE.md` dokumentieren. |
| **Secret Manager** | API-Keys (z. B. `FOOTBALL_API_KEY`) im Google Cloud Secret Manager ablegen und für Functions binden | Phase 3 (Fußball-API) | Niemals in App-Code, `.env` im Repo oder `firebase.json` speichern. |
| **Fußball-API** | Anbieter auswählen, Vertrag/Plan prüfen (Wettbewerbe Bundesliga & Champions League, Aktualität, Rate-Limits, Lizenz) | Phase 3 | Ohne API läuft die App sauber im gekennzeichneten **Demo-Modus** (`FB-3`). |
| **Einladungslinks (Deep Links)** | Eigene Domain oder Firebase Hosting für Android App Links (`assetlinks.json`) und iOS Universal Links (`apple-app-site-association`) | Phase 1 (Code-Fallback sofort) / Phase 5 (produktive Links) | Firebase Dynamic Links ist eingestellt (PRD §10). |
| **Push / FCM & APNs** | Android: `google-services.json` + FCM; iOS: Apple Developer Konto, APNs-Schlüssel (`.p8`) in Firebase hochladen, `GoogleService-Info.plist` | Phase 3 (Gerätetest Push) | Ohne echte Geräte & APNs-Key kein vollständiger iOS-Push-Nachweis. |
| **iOS Build-Umgebung** | macOS-Rechner (oder CI wie GitHub Actions macOS / Codemagic) mit Xcode & Apple Developer Account | Phase 3 (iOS-Push) / Phase 5 (Release-Build) | Auf aktuellem Windows-Host lokal **nicht** ausführbar. |
| **Android Signing & Store** | Upload-Keystore sicher (außerhalb Repo) erzeugen; Google Play Developer Account für Internal Testing / Release | Phase 5 | Keystore/Passwörter niemals ins Git committen. |

---

## 7. Dokumentations-Deliverables und Pflegeplan

Gemäß `GEMINI.md` werden folgende Dokumente aufgebaut und nach jeder größeren Änderung bzw. jedem Phasenabschluss aktuell gehalten:

| Datei | Inhalt | Erstfassung | Laufende Pflege |
|---|---|---|---|
| `README.md` | Voraussetzungen, Installation, Firebase-Einrichtung, Emulator-Start, App-Start, Tests, Builds | Phase 1 (Schritt 1.1) | Jede Phase |
| `.env.example` | Alle benötigten Umgebungsvariablen ausschließlich mit Platzhaltern (keine echten Secrets) | Phase 1 (Schritt 1.1) | Bei jeder neuen Variable (v. a. Phase 3) |
| `docs/FIREBASE.md` | Schritt-für-Schritt-Dokumentation aller Firebase-Konsolen-Einstellungen (EU-Region, Auth, Firestore, Storage, FCM, APNs, Secret Manager, Budgetwarnungen, Hosting/App-Links) | Phase 1 (Schritt 1.1) | Bei jeder neuen Firebase-Funktion |
| `docs/PROGRESS.md` | Vollständige Status-Matrix je PRD-Anforderungs-ID (alle 42 IDs + §2/§3/§4.9/§4.10/§5/§6/§9) mit Status (`Offen`, `In Arbeit`, `Implementiert`, `Getestet/Fertig`) | Phase 1 (Schritt 1.1) | Nach jedem abgeschlossenen Feature / jeder Phase |
| `docs/DECISIONS.md` | Architekturentscheidungen, Konfliktlösungen (K-1 bis K-7) und Bestätigungen der PRD-`[Annahme]`-Punkte mit Datum & Begründung | Phase 1 (Schritt 1.1) | Bei jeder neuen Entscheidung |
| **Phasenberichte** | Nach jeder Phase die 6 Pflichtpunkte aus `GEMINI.md`: 1) Implementiertes (mit IDs), 2) Dateien, 3) Getestetes + Ergebnis, 4) Nicht Getestetes & bekannte Probleme, 5) Externe Konfigurationen, 6) Nächste Aufgaben | Ende Phase 1 | Ende Phase 1–5 |

---

## 8. Bestätigungspflichtige Aktionen (Safety Gate)

Vor folgenden Aktionen wird gemäß `GEMINI.md` **immer** eine explizite Bestätigung des Nutzers eingeholt:
1. Unwiderrufliches Löschen von Daten oder Dateien.
2. Deployment in ein produktives Firebase-Projekt (`firebase deploy`).
3. Aktivierung kostenpflichtiger Dienste (z. B. Blaze-Tarif, kostenpflichtige Fußball-API, Apple Developer / Google Play Gebühren).
4. Umschreiben der Git-Historie (`rebase`, `force-push`, `reset --hard`).
5. Änderungen an Anforderungen in `PRD.md`.
