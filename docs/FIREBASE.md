# KAFU – Firebase-Konsolen- & Cloud-Konfiguration

Stand: 12.12.2026 · Zielregion: **`europe-west3` (Frankfurt, EU)**

Dieses Dokument beschreibt alle externen Firebase- und Google-Cloud-Einstellungen, die für den produktiven bzw. Cloud-gestützten Betrieb von KAFU erforderlich sind.

> **Wichtiger Sicherheits- und Kostenhinweis (`GEMINI.md`):**
> - Für die lokale Entwicklung und alle automatisierten Tests in Phase 1 wird ausschließlich die **Firebase Emulator Suite** mit dem lokalen Demo-Projekt **`demo-kafu-local`** verwendet.
> - **Kein Upgrade auf den Blaze-Tarif, keine Aktivierung kostenpflichtiger Dienste und kein Deployment in ein produktives Firebase-Projekt ohne ausdrückliche vorherige Bestätigung des Nutzers!**
> - Es wird dringend empfohlen, zwei getrennte Firebase-Projekte anzulegen: **`kafu-dev`** (Entwicklung/Staging) und **`kafu-prod`** (Produktion).

---

## 1. Firebase-Projekt anlegen & EU-Region festlegen

1. In der [Firebase Console](https://console.firebase.google.com/) ein neues Projekt anlegen (z. B. `kafu-dev` bzw. `kafu-prod`).
2. **Google Analytics:** Aus Gründen der DSGVO-Datenminimierung standardmäßig **deaktivieren** (nur aktivieren, falls explizit gewünscht und in der Datenschutzerklärung abgedeckt).
3. **Standard-Ressourcenstandort (GCP Resource Location):** Verbindlich auf **`europe-west3` (Frankfurt)** setzen.
   - *Achtung:* Die Firestore- und Standard-Bucket-Region lässt sich nachträglich nicht einfach ändern. Vor der ersten Datenbank-Erstellung prüfen!

---

## 2. Blaze-Tarif & Budgetwarnungen (vor erstem Cloud-Deploy)

Cloud Functions (v2) und Cloud Storage erfordern den **Blaze-Tarif** (Pay-as-you-go, inkl. kostenlosem Kontingent).

1. Erst nach Nutzerbestätigung im Projekt unter **Nutzung und Abrechnung → Details und Einstellungen** auf den **Blaze-Tarif** wechseln.
2. **Pflicht: Budgetwarnungen einrichten** (Google Cloud Console → **Abrechnung → Budgets und Warnungen**):
   - Monatliches Budget festlegen (z. B. **15 €** oder **30 €**).
   - E-Mail-Alarme bei **25 %**, **50 %**, **90 %** und **100 %** des Budgets aktivieren.
   - Kosten besonders für **Cloud Storage Bandbreite/Speicher** (Videos, siehe `PRD §10`) und **Cloud Functions Aufrufe** beobachten.

---

## 3. Firebase Authentication

1. Unter **Build → Authentication → Erste Schritte** aktivieren.
2. **Anmeldemethode:** Ausschließlich **E-Mail/Passwort** aktivieren (`AUTH-1`). E-Mail-Link-Anmeldung ohne Passwort deaktiviert lassen, sofern nicht gesondert beschlossen.
3. **E-Mail-Vorlagen (Templates):** Unter **Authentication → Vorlagen** die Sprache auf **Deutsch** stellen und folgende Vorlagen auf KAFU anpassen:
   - Passwort zurücksetzen
   - E-Mail-Adresse ändern (falls genutzt)
   - Absendername auf `KAFU` setzen.
4. **Sicherheitseinstellungen (Authentication → Einstellungen):**
   - **Schutz vor Konto-Enumeration (Email Enumeration Protection)** aktiviert lassen.
   - **Autorisierte Domains:** Nur benötigte Domains (z. B. `localhost` für Dev, eigene Einladungs-Domain für Prod) zulassen.

---

## 4. Cloud Firestore

1. Unter **Build → Firestore Database → Datenbank erstellen**:
   - Standort verbindlich: **`europe-west3` (Frankfurt)**.
   - Modus: **Produktionsmodus** (Default Deny).
2. **Security Rules:** Ausschließlich über die versionierte Datei `firestore.rules` aus dem Repository ausrollen (niemals manuell in der Konsole auf `allow read, write: if true` stellen!).
3. **Indizes:** Ausschließlich über die versionierte Datei `firestore.indexes.json` verwalten (mindestens Nachrichten nach Zeit, Events nach Datum, Tipps nach Spiel und Mitglied, Aktivitäten nach Zeit).
4. **Backups (ab Phase 5 / Produktion):** Geplante Firestore-Backups in einem EU-Bucket (`europe-west3`) in Betracht ziehen; DSGVO-Aufbewahrungsfristen beachten.

---

## 5. Cloud Storage

1. Unter **Build → Storage → Erste Schritte**:
   - Standort verbindlich: **`europe-west3` (Frankfurt)**.
   - Modus: **Produktionsmodus** (Default Deny).
2. **Storage Rules:** Ausschließlich über die versionierte Datei `storage.rules` aus dem Repository ausrollen.
   - Prüft Authentifizierung, Gruppenmitgliedschaft (bzw. Chat-Teilnahme bei privaten Chats), zulässige MIME-Types und maximale Dateigrößen (`PRD §6`: Bild ≤ 10 MB, Video ≤ 100 MB, Sprachnachricht ≤ 5 Min.).
3. **CORS / Lifecycle:** Kein öffentlicher Bucket-Zugriff; optionale Lifecycle-Regeln nur für temporäre Upload-Reste, nicht für Erinnerungsalbum-Medien.

---

## 6. Cloud Functions (TypeScript, Gen 2)

1. Laufzeit: **Node.js 22**, TypeScript-Build in `functions/`.
2. Region: Alle Functions deklarieren explizit **`europe-west3`** (`functions/src/config/region.ts`).
3. **IAM / Service Account:** Principle of Least Privilege; nur für tatsächlich benötigte Dienste (Firestore, Auth, Storage, Secret Manager, FCM) berechtigen.
4. **Logging:** In Cloud Logging niemals PII (E-Mail, Geburtstag), Nachrichteninhalte, Klartext-Einladungscodes oder Auth-/FCM-Tokens protokollieren (umgesetzt über `functions/src/utils/logger.ts`).
5. **Cloud Functions (Phasen 1–3, alle in `europe-west3`):**
   - **Phase 1 (Auth/Gruppen):** `createGroup`, `createInvitation`, `listInvitations`, `revokeInvitation`, `joinGroupByInvite`, `updateMemberRole`, `removeMember`, `leaveGroup`, `deleteAccount`.
   - **Phase 2 (Chat/Events/Aktivitäten):** `ensureGroupChat`, `createOrGetPrivateChat`, `onEventWritten`, `onEventCreatedActivity`, `onEventRsvpActivity`, `onPollCreatedActivity`, `onGroupChatMessageActivity`.
   - **Phase 3 (Fußball/Push/Scheduler):** `submitFootballPrediction`, `syncFootballData`, `recalculateGroupFootball`, `onFootballMatchWritten`, `onInvitationCreatedNotification`, `dispatchDueEventReminders` (Cloud Scheduler, alle 15 Min., `Europe/Berlin`), `dispatchDueKickoffReminders` (Cloud Scheduler, alle 10 Min., `Europe/Berlin`). *(Hinweis: `onRestaurantProposedActivity` / `onRestaurantRoundCreatedActivity` existieren als unveränderte Scaffolding-Trigger; Restaurant-Voting ist per Nutzerentscheidung ADR-017 in Phase 3 zurückgestellt.)*
6. **Cloud Scheduler (für `EVT-6` & Anpfiff-Push):**
   - In der Google Cloud Console die **Cloud Scheduler API** aktivieren (wird von `onSchedule` in `europe-west3` benötigt; im Blaze-Tarif sind 3 Jobs/Monat kostenlos).
   - Zeitzone der Scheduler-Jobs: `Europe/Berlin` (konfiguriert in `functions/src/notifications/reminderSchedulers.ts`).

---

## 7. Google Cloud Secret Manager (ab Phase 3)

Geheimnisse dürfen **niemals** in der Flutter-App, in Client-Bundles, in `firebase.json` oder im Git-Repository liegen.

1. In der Google Cloud Console die **Secret Manager API** aktivieren.
2. Geheimnisse per Firebase CLI (bevorzugt) oder Cloud Console anlegen:
   ```powershell
   firebase.cmd functions:secrets:set FOOTBALL_API_KEY
   ```
3. Den Cloud-Functions-Service-Account mit der Rolle **`Secret Manager Secret Accessor`** (`roles/secretmanager.secretAccessor`) nur für die benötigten Secrets berechtigen.
4. In Cloud Functions v2 das Secret explizit per `secrets: ['FOOTBALL_API_KEY']` (oder `defineSecret`) beim Produktiv-Deploy binden und optional `FOOTBALL_API_BASE_URL` (Standard: `https://api.football-data.org/v4`) als Functions-Umgebungsvariable setzen.
5. **Lokal (Emulator):** Für lokale Entwicklung mit einer Sandbox-API eine nicht versionierte Datei `functions/.secret.local` verwenden (in `.gitignore`). Ohne konfigurierten Schlüssel liefert `syncFootballData` sauber `{ demoMode: true, syncedMatches: 0, message: 'api_not_configured' }` und das Tippspiel läuft automatisch im gekennzeichneten **Demo-Modus (`FB-3`)**.

---

## 8. Firebase Cloud Messaging (FCM) & Apple APNs (ab Phase 3)

### Android (FCM)
1. Android-App in den Firebase-Projekteinstellungen mit der endgültigen Application ID (z. B. `de.kafu.app`) registrieren.
2. `google-services.json` herunterladen und unter `android/app/google-services.json` ablegen (für Produktiv-/Dev-Trennung sauber verwalten; keine Service-Account-Keys verwechseln).
3. SHA-1 und SHA-256 Fingerprints (Debug und Release/Play App Signing) hinterlegen (auch nötig für Android App Links).
4. Ab Android 13 (API 33) Laufzeitberechtigung `POST_NOTIFICATIONS` über die App anfordern.

### iOS (FCM + APNs)
1. Erfordert ein aktives **Apple Developer Konto** sowie **macOS + Xcode**.
2. iOS-App in Firebase mit der endgültigen Bundle ID registrieren und `GoogleService-Info.plist` in Xcode unter `ios/Runner/` einbinden.
3. Im Apple Developer Portal unter **Certificates, Identifiers & Profiles → Keys** einen **APNs Authentication Key (`.p8`)** erstellen und sicher außerhalb des Git-Repositories aufbewahren.
4. In der Firebase Console unter **Projekteinstellungen → Cloud Messaging → Apple-App-Konfiguration** hochladen:
   - `.p8`-Schlüsseldatei
   - **Key ID**
   - **Team ID**
5. In Xcode für das Target `Runner` die Capabilities **Push Notifications** und **Background Modes (Remote notifications)** aktivieren.

---

## 9. Einladungslinks: App Links & Universal Links (`GRP-2`, `PRD §10`)

Da **Firebase Dynamic Links eingestellt** ist, werden Einladungslinks über **Android App Links** und **iOS Universal Links** auf einer eigenen Domain oder über **Firebase Hosting** bereitgestellt (Host konfigurierbar über `INVITE_LINK_HOST`, z. B. `https://invite.kafu.example.com/join/<code>`).

### Hosting-Dateien (HTTPS zwingend, ohne Redirects)
1. **Android (`/.well-known/assetlinks.json`):**
   - Verknüpft die Domain mit dem Android-Paketnamen und den SHA-256-Zertifikats-Fingerprints (Debug + Release/Play App Signing).
   - Im `AndroidManifest.xml` einen `intent-filter` mit `android:autoVerify="true"` für die Domain hinterlegen.
2. **iOS (`/.well-known/apple-app-site-association`):**
   - Ohne Dateiendung, Content-Type `application/json`.
   - Enthält `applinks.details` mit `<TEAM_ID>.<BUNDLE_ID>` und den Pfaden `["/join/*"]`.
   - In Xcode die Capability **Associated Domains** mit `applinks:<INVITE_LINK_HOST>` hinzufügen.
3. **Fallback-Webseite:** Unter `/join/*` eine einfache statische Info-Seite (ohne Geheimnisse/Gruppendaten!) anzeigen, die auf die App-Installation und die manuelle Eingabe des Einladungscodes hinweist.

---

## 10. FlutterFire-Einbindung (für reale Cloud-Projekte)

Sobald ein reales Firebase-Projekt (`kafu-dev` / `kafu-prod`) eingerichtet ist:

1. Bei Firebase anmelden:
   ```powershell
   firebase.cmd login
   ```
2. Plattformkonfiguration erzeugen:
   ```powershell
   flutterfire configure --project=<FIREBASE_PROJECT_ID> --platforms=android,ios
   ```
3. Prüfen, dass:
   - keine Service-Account-Schlüssel (`*service-account*.json`, `*adminsdk*.json`) im Repository liegen,
   - `firebase.json` und `.firebaserc` lokal weiterhin sicher gegen `demo-kafu-local` getestet werden können,
   - produktive Deployments (`firebase.cmd deploy`) niemals unbeabsichtigt ausgelöst werden.

---

## 11. Lokale Firebase Emulator Suite

Die lokale Entwicklung läuft komplett ohne Cloud-Anbindung:

- Projektalias in `.firebaserc`: `demo-kafu-local`
- Ports in `firebase.json`:
  - Auth: `9099`
  - Firestore: `8080`
  - Functions: `5001`
  - Storage: `9199`
  - Emulator UI: `4000` (Standard)
- Start: `firebase.cmd emulators:start`
- Automatisierte Tests: `firebase.cmd emulators:exec --only auth,firestore,storage,functions "npm.cmd --prefix functions test"`

---

## 12. Checkliste vor Cloud-Betrieb & Release

- [ ] Firebase-Projekt(e) (`kafu-dev` / `kafu-prod`) angelegt, Region verbindlich `europe-west3`
- [ ] Blaze-Tarif nur nach Nutzerbestätigung aktiviert & Budgetwarnungen eingerichtet
- [ ] Auth E-Mail/Passwort aktiviert & deutsche E-Mail-Vorlagen gepflegt
- [ ] Default-Deny `firestore.rules`, `storage.rules` und `firestore.indexes.json` getestet und ausgerollt
- [ ] Alle Cloud Functions in `europe-west3` deployed; kein PII-/Token-Logging
- [ ] Cloud Scheduler API aktiviert (`dispatchDueEventReminders` & `dispatchDueKickoffReminders` in `europe-west3`)
- [ ] `FOOTBALL_API_KEY` (falls API gewählt, `OFFEN-1`) ausschließlich im Secret Manager gespeichert
- [ ] Android `google-services.json` + SHA-256 hinterlegt; FCM getestet
- [ ] iOS `GoogleService-Info.plist` + APNs `.p8` (Key ID & Team ID) hinterlegt; Push auf echtem iOS-Gerät getestet
- [ ] `assetlinks.json` und `apple-app-site-association` per HTTPS unter `INVITE_LINK_HOST` erreichbar
- [ ] Datenschutzerklärung (DSGVO, EU-Verarbeitung, Account-Löschung `AUTH-3`) finalisiert und in der App verlinkt
