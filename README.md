# KAFU

Private Social-App für Freundesgruppen (iOS und Android, maximal 10 Mitglieder pro Gruppe). KAFU vereint Gruppen- und Einzelchat, Medien, Eventplanung, Restaurant-Voting, Fußball-Tippspiel, Erinnerungsalbum und die gemeinsame KAFU-Kasse – ausschließlich im Dark Mode, ohne öffentliche Community und ohne fremde Profile.

Die fachlichen Anforderungen stehen verbindlich in [PRD.md](PRD.md), die Arbeits- und Sicherheitsregeln in [GEMINI.md](GEMINI.md).

---

## Tech-Stack

- **App (iOS & Android):** Flutter (`stable`), Dart mit Null Safety; Medien-Plugins (`image_picker`, `video_player`, `audioplayers`, `record`) hinter testbaren Service-Interfaces gekapselt
- **State Management:** Riverpod (`flutter_riverpod`)
- **Navigation:** GoRouter (`go_router`, feste 5-Tab-Navigation mit eigenen Navigationsstapeln)
- **Backend & Infrastruktur:** Firebase Auth, Cloud Firestore, Cloud Storage, Firebase Cloud Messaging (FCM), Cloud Functions (TypeScript, Node.js 22)
- **Region & Datenschutz:** EU-Region **`europe-west3`** (Frankfurt) für Firestore, Storage und Cloud Functions
- **Lokale Entwicklung & Tests:** Firebase Emulator Suite (`demo-kafu-local`)

---

## Aktueller Funktionsstand

- **Phase 1 – Fundament (getestet/fertig):** Auth (`AUTH-1..2`, `AUTH-3` Basis), Gruppen & Einladungen mit atomarem 10-Mitglieder-Limit (`GRP-1..3`), Dark-Mode-Designsystem, 5-Tab-Navigation, Einstellungen-Basis, Default-Deny Firestore-/Storage-Rules.
- **Phase 2 – Hauptfunktionen (getestet/fertig):** Home-Dashboard & serverseitiger Aktivitätsfeed (`HOME-1..4`), Gruppen- & private 1:1-Chats in Echtzeit inkl. Medien (Bilder, Videos, Sprachnachrichten), Reaktionen/Antworten/Bearbeiten/Löschen/Anpinnen, Lesestatus, Umfragen & Pagination/Retry (`CHAT-1..6`), Events mit 7 Kategorien, UTC-Speicherung/lokaler Anzeige, Kalender/Vergangenes, RSVP, Kommentaren & serverseitigen 24 h-/2 h-Erinnerungs-Hooks (`EVT-1..6` Basis), Mitgliederprofile & vollständige Gruppenverwaltung (`KAFU-1` Basis, `KAFU-2`), `AUTH-3`-Chat-Anonymisierung & Chat-Medien-Bereinigung.
- **Phase 3 – Erweiterungen ohne Restaurant-Voting (lokal & Emulator getestet):** Fußball & Tippspiel (`FB-1`–`FB-7`: Spielplan, Ergebnisse, Tabellen, Wettbewerbsfilter, deutlich gekennzeichneter & isolierter Demo-Modus `FB-3`, Tippspiel mit Serverzeit-Sperre & verdeckten fremden Tipps vor Anpfiff `FB-4`/`FB-5`, idempotente 5/3/1/0-Punkte-Engine inkl. Ergebniskorrektur & Spieltags-/Gesamtranglisten `FB-6`, 3 Challenges `FB-7`), Home-Erweiterungen (anstehende Spiele `HOME-2`, Schnellaktion „Tipp abgeben“ `HOME-3`, Tipp-Aktivitäten `HOME-4`), Benachrichtigungen & Push (`PRD §4.9`, `PRD §4.10`, `EVT-6`: Inbox `/notifications` mit Ungelesen-Badge, 7 einzeln abschaltbare Kategorien unter `/settings/notifications`, Deep-Link-Navigation, kein Self-Notify, `recipientUid`-Isolation, Stale-FCM-Token-Pruning, 24 h-/2 h-Event- & Anpfiff-Scheduler). *Zurückgestellt per Nutzerentscheidung (ADR-017):* Restaurant-Voting (`RES-1`–`RES-3`, `DoD-04`). *Offen für Cloud/Geräte:* Live-Fußball-API (`OFFEN-1`) und echte Push-Zustellung auf physischen Android-/iOS-Geräten.
- **Offen (Phasen 4–5):** KAFU-Kasse, Erinnerungsalbum, Statistiken, Geburtstags-Vorschau, echte Geräte-Push-Tests (FCM/APNs), Release-Builds & finales Audit. Details je Anforderungs-ID siehe [docs/PROGRESS.md](docs/PROGRESS.md).

---

## Projektstruktur

```text
lib/
  core/           Fehlerbehandlung, Hilfsfunktionen, Konstanten
  theme/          Dark-Mode-Designsystem (Farben, Typografie, 8-Punkt-Raster)
  routing/        GoRouter, Auth-/Gruppen-Guards, 5-Tab-Shell
  models/         Geteilte unveränderliche Datenmodelle
  services/       Firebase- und Plattformdienste
  repositories/   Geteilte Datenzugriffe
  providers/      Globale Riverpod-Provider
  widgets/        Wiederverwendbare UI-Komponenten (inkl. KAFU-Logo)
  l10n/           Deutsche Lokalisierung (vorbereitet für weitere Sprachen)
  features/<name>/
    models/  repositories/  providers/  screens/  widgets/
functions/        Cloud Functions (TypeScript, europe-west3) & Rules-/Functions-Tests
test/             Unit- und Widget-Tests
integration_test/ End-to-End-Tests gegen lokale Emulatoren
firestore.rules   Default-Deny Firestore Security Rules
storage.rules     Default-Deny Storage Security Rules
firestore.indexes.json
docs/             FIREBASE.md, PROGRESS.md, DECISIONS.md, IMPLEMENTATION_PLAN.md
```

Feature-Module: `auth`, `group`, `home`, `chat`, `events`, `restaurants`, `football`, `kafu`, `expenses`, `notifications`, `settings`.

---

## Voraussetzungen

Für die lokale Entwicklung werden benötigt:

1. **Flutter SDK (`stable`)** inkl. Dart SDK mit Null Safety (`flutter doctor -v`)
2. **Node.js 22+** und **npm** (für Cloud Functions und Emulator-Tests)
3. **Java Development Kit (JDK 21)** im `PATH` / `JAVA_HOME` (erforderlich für die Firebase Emulator Suite)
4. **Firebase CLI (`firebase-tools`)**: `npm install -g firebase-tools` (unter Windows PowerShell: `npm.cmd`)
5. **FlutterFire CLI** (optional für Cloud-Projekt-Bindung): `dart pub global activate flutterfire_cli`
6. **Android Studio & Android SDK** inkl. `ANDROID_HOME` und Android-Emulator
7. **Für iOS-Builds und iOS-Push-Tests:** macOS mit Xcode, CocoaPods und Apple Developer Konto (unter Windows/Linux nicht lokal ausführbar)

### Windows-PowerShell-Hinweis

Falls die PowerShell-ExecutionPolicy `.ps1`-Skripte blockiert, verwende statt `npm` / `firebase` direkt die `.cmd`-Wrapper:
- `npm.cmd` statt `npm`
- `npx.cmd` statt `npx`
- `firebase.cmd` statt `firebase`

---

## Lokale Installation & Einrichtung

1. **Umgebungsvariablen prüfen:**
   - `.env.example` enthält ausschließlich Platzhalter und lokale Standardwerte.
   - Falls lokale Überschreibungen nötig sind, kopiere `.env.example` nach `.env` (durch `.gitignore` vom Commit ausgeschlossen).
   - **Wichtig:** Echte Geheimnisse (z. B. `FOOTBALL_API_KEY`, APNs-Schlüssel) gehören **niemals** in die Flutter-App oder ins Git-Repository, sondern ausschließlich in den Google Cloud Secret Manager.

2. **Flutter-Abhängigkeiten installieren:**
   ```powershell
   flutter pub get
   ```

3. **Cloud-Functions-Abhängigkeiten installieren:**
   ```powershell
   npm.cmd --prefix functions install
   ```

4. **Cloud Functions bauen:**
   ```powershell
   npm.cmd --prefix functions run build
   ```

---

## Firebase-Einrichtung

- **Lokale Entwicklung (Standard):** Verwendet das lokale Demo-Projekt `demo-kafu-local` (in `.firebaserc` konfiguriert) vollständig offline gegen die Firebase Emulator Suite – ohne Cloud-Kosten und ohne Produktivdaten.
- **Cloud-Projekt (EU-Region `europe-west3`):** Alle notwendigen Schritte in der Firebase Console (EU-Region, Blaze-Tarif mit Budgetwarnungen, Auth, Firestore, Storage, Secret Manager, FCM/APNs, App Links / Universal Links) sind detailliert in [docs/FIREBASE.md](docs/FIREBASE.md) beschrieben.
- **Sicherheitsregel:** Ein Deployment in ein produktives Firebase-Projekt sowie das Aktivieren kostenpflichtiger Dienste (Blaze-Tarif, kostenpflichtige APIs) erfolgen niemals automatisch und nur nach ausdrücklicher Bestätigung.

---

## Firebase Emulator Suite starten

Vor dem Start der Emulatoren sicherstellen, dass Java 21 (`java -version`) im `PATH` liegt.

```powershell
firebase.cmd emulators:start
```

Standard-Ports der lokalen KAFU-Emulatoren (gemäß `firebase.json`):

| Dienst | Port |
|---|---|
| Firebase Authentication | `9099` |
| Cloud Firestore | `8080` |
| Cloud Functions (`europe-west3`) | `5001` |
| Cloud Storage | `9199` |
| Emulator UI (Browser) | `4000` (Standard) |

---

## App lokal starten

Starte die Flutter-App gegen die laufende Firebase Emulator Suite:

```powershell
flutter run --dart-define=USE_FIREBASE_EMULATORS=true
```

Hinweise:
- Auf dem **Android-Emulator** ist der Host-Rechner unter `10.0.2.2` erreichbar (im `FirebaseInitializer` für Android berücksichtigt; optional über `--dart-define=FIREBASE_EMULATOR_HOST=...` überschreibbar).
- Auf **iOS-Simulatoren** (macOS) wird `localhost` verwendet.

---

## Tests & Qualitätsprüfung

Vor Abschluss jeder Aufgabe müssen alle zutreffenden Prüfungen ohne Fehler und ohne Warnungen durchlaufen:

### Flutter & Dart

```powershell
dart format .
flutter analyze
flutter test
```

*(Stand Phase 1–3 ohne Restaurant-Voting: **225/225** Unit- und Widget-Tests grün, 0 Analyzer-Issues, 198 Dateien sauber formatiert.)*

### Cloud Functions & Security Rules (gegen Firebase Emulator Suite)

```powershell
npm.cmd --prefix functions run lint
npm.cmd --prefix functions run build
firebase.cmd emulators:exec --only auth,firestore,storage,functions "npm.cmd --prefix functions test"
```

*(Stand Phase 1–3: **56/56** Emulator-Tests grün über 9 Suiten – Phase 1: `groups.test.ts` 6/6, `rules.firestore.test.ts` 9/9, `rules.storage.test.ts` 4/4; Phase 2: `rules.firestore.phase2.test.ts` 7/7, `rules.storage.phase2.test.ts` 2/2, `phase2.functions.test.ts` 5/5; Phase 3: `football.scoring.test.ts` 12/12, `phase3.functions.test.ts` 6/6, `rules.phase3.test.ts` 5/5.)*

### Integrations-Tests (mit laufenden Emulatoren & gebootetem Gerät/Emulator)

```powershell
flutter test integration_test/phase1_auth_group_test.dart --dart-define=USE_FIREBASE_EMULATORS=true
flutter test integration_test/phase2_realtime_sync_test.dart --dart-define=USE_FIREBASE_EMULATORS=true
```

*Hinweis:* Erfordert zusätzlich zur laufenden Firebase Emulator Suite einen gestarteten Android-Emulator bzw. ein verbundenes physisches Android-/iOS-Gerät (unter macOS auch iOS-Simulator). Beide Suiten sind statisch geprüft (`flutter analyze` 0 Issues), aber lokal noch nicht auf einem physischen Gerät/Android-Emulator ausgeführt.

---

## Builds

### Android (lokal auf Windows, macOS oder Linux)

- **Release-Signatur lokal einrichten:**
  - Kopiere [android/key.properties.example](android/key.properties.example) nach `android/key.properties` und lege den dazugehörigen Upload-Keystore lokal unter `android/app/upload-keystore.jks` ab.
  - Beide Dateien sind über `.gitignore` ausgeschlossen und dürfen **niemals** ins Git-Repository eingecheckt werden (lokal sicher sichern!). Fehlt `android/key.properties` (z. B. nach einem frischen Clone), fällt der Release-Build sauber auf die Debug-Signatur zurück.
- **Debug-APK (Test):**
  ```powershell
  flutter build apk --debug
  ```
- **Release-APK (z. B. für GitHub Releases & In-Place-Updates):**
  ```powershell
  flutter build apk --release --dart-define=GITHUB_UPDATE_REPO=owner/repo --android-project-arg=kotlin.incremental=false
  ```
  *Hinweise:*
  - `--android-project-arg=kotlin.incremental=false` verhindert unter Windows Laufwerksgrenzen-Fehler des inkrementellen Kotlin-Compilers (z. B. Projekt auf `F:\`, Pub-/Gradle-Cache auf `C:\`).
  - **GitHub Releases In-App-Updater (Android):** Wird `GITHUB_UPDATE_REPO=owner/repo` beim Build mitgegeben, prüft KAFU beim App-Start (einmal je Sitzung) sowie manuell unter *Einstellungen → App & Updates* gegen `https://api.github.com/repos/<owner>/<repo>/releases/latest` (ohne Tokens/Secrets in der App; HTTPS & GitHub-Host-Allowlist inkl. Redirect-Prüfung). Ohne `--dart-define=GITHUB_UPDATE_REPO` bleibt der Updater still und zeigt ehrlich „Update-Quelle nicht konfiguriert“.
  - **Release-Format:** Tag im Format `v<major>.<minor>.<patch>+<build>` (z. B. `v1.0.0+4`, alternativ `1.0.0+4`, `v1.1.0`, `1.0.0-build.4`), angehängtes signiertes APK-Asset bevorzugt als `app-release.apk` (mit demselben Release-Keystore signiert wie die installierte Version für In-Place-Updates) und optional `SHA-256: <64-hex>` in den Release-Notizen zur Integritätsprüfung vor der Installation.
- **Release-AppBundle (Google Play):**
  ```powershell
  flutter build appbundle --release --android-project-arg=kotlin.incremental=false
  ```

### iOS (erfordert macOS & Xcode)

- **iOS-Builds sind unter Windows und Linux nicht möglich.**
- Auf einem macOS-Rechner (oder macOS-CI) mit installiertem Xcode, CocoaPods und Apple Developer Konto:
  ```bash
  flutter build ipa --release
  ```
- Für iOS-Push-Benachrichtigungen wird zusätzlich ein APNs-Auth-Key (`.p8`) in der Firebase Console benötigt (siehe [docs/FIREBASE.md](docs/FIREBASE.md)).

---

## Dokumentation

| Dokument | Inhalt |
|---|---|
| [PRD.md](PRD.md) | Produktanforderungen, Rollen, Datenmodell, Phasen und Definition of Done |
| [GEMINI.md](GEMINI.md) | Verbindliche Architektur-, Design-, Sicherheits-, Ehrlichkeit- und Testregeln |
| [docs/FIREBASE.md](docs/FIREBASE.md) | Alle erforderlichen Firebase-Console- und Cloud-Einstellungen |
| [docs/PROGRESS.md](docs/PROGRESS.md) | Umsetzungsstand aller 42 PRD-Anforderungs-IDs, Abschnitte und DoD-Kriterien |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Architektur- und Produktentscheidungen (ADR-Log) inkl. offener PRD-§11-Punkte |
| [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md) | Phasen-Roadmap (Phasen 1–5) und Detailplan für Phase 1 |
