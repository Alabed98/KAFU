# KAFU – Fortschrittsübersicht (PROGRESS)

Stand: 12.12.2026 · Basis: `PRD.md` (v1.0) & `GEMINI.md`

Diese Matrix verfolgt den verbindlichen Umsetzungsstand aller **42 expliziten PRD-Anforderungs-IDs**, aller **unnummerierten PRD-Abschnitte** (`§2`, `§3`, `§4.9`, `§4.10`, `§5`, `§6`, `§7`) sowie aller **11 Punkte der Definition of Done (`PRD §9`)**.

## Status-Legende

- **Offen:** Noch nicht begonnen.
- **In Arbeit:** Aktuell in Umsetzung.
- **Implementiert:** Code vorhanden, aber noch nicht vollständig verifiziert/getestet.
- **Teilweise (Phase-1-/Phase-2-Basis getestet):** Phasenübergreifende Anforderung, deren jeweilige Phasen-Basis vollständig implementiert und getestet ist; Erweiterungen folgen in späteren Phasen.
- **Zurückgestellt (Nutzerentscheidung):** Bewusst aus dem aktuellen Phasenumfang ausgeklammert (ohne Änderung an `PRD.md` und ohne tote Buttons/Platzhalter in der UI; siehe `docs/DECISIONS.md`).
- **Getestet/Fertig:** Gemäß `GEMINI.md` sowohl vollständig implementiert **als auch** automatisiert und fachlich getestet. Nicht lokal Testbares (z. B. iOS-Build/APNs ohne macOS/Xcode, reale Geräte-Push-Zustellung ohne Cloud-Projekt/Gerät, Live-Fußball-API ohne `FOOTBALL_API_KEY`, `integration_test` ohne gebootetes physisches Gerät bzw. Android-Emulator) wird ausdrücklich als offen benannt und niemals als vollständig getestet ausgewiesen.

> **Ehrlicher Verifikationsstand (Phase 1 + Phase 2 + Phase 3 ohne Restaurant-Voting, 12.12.2026):**
> - **Flutter-Qualitäts-Gate:** `dart format --output=none --set-exit-if-changed .` (198 Dateien, 0 Änderungen), `flutter analyze` (0 Fehler/Warnungen/Infos), `flutter test` (**225/225 Tests grün**, 0 übersprungen).
> - **Firebase-Backend & Security Rules (Emulatoren):** `npm.cmd --prefix functions run lint` (0), `build` (0), `firebase.cmd emulators:exec --only auth,firestore,storage,functions "npm.cmd --prefix functions test"` (**56/56 Tests grün über 9 Suiten**: Phase 1 – `groups.test.ts` 6/6, `rules.firestore.test.ts` 9/9, `rules.storage.test.ts` 4/4; Phase 2 – `rules.firestore.phase2.test.ts` 7/7, `rules.storage.phase2.test.ts` 2/2, `phase2.functions.test.ts` 5/5; Phase 3 – `football.scoring.test.ts` 12/12, `phase3.functions.test.ts` 6/6, `rules.phase3.test.ts` 5/5).
> - **Offen / Nicht lokal ausgeführt:**
>   1. **Restaurant-Voting (`RES-1`–`RES-3`, DoD-04):** Auf ausdrückliche Nutzerentscheidung in Phase 3 zurückgestellt (ADR-017; 0 Restaurant-UI/-Routen/-Buttons aktiv).
>   2. **Live-Fußball-API (`OFFEN-1`):** `FOOTBALL_API_KEY` ist noch nicht produktiv konfiguriert; die App läuft ehrlich im gekennzeichneten **Demo-Modus (`FB-3`)**; der Adapter-/Sync-Pfad ist über Mocks und Emulator-Tests verifiziert.
>   3. **Reale Geräte-Push-Zustellung (FCM Android & APNs iOS):** Client-Bootstrap (`PushMessagingClient`) und Server-Dispatcher (`FcmMulticastSender`) sind gegen Mocks/Emulatoren getestet, jedoch erfordert echte Push-Zustellung ein produktives/Dev-Firebase-Projekt, physische Geräte sowie für iOS **macOS + Xcode + APNs-Key**.
>   4. **Geräte-Integrations-Tests:** `integration_test/phase1_auth_group_test.dart` und `integration_test/phase2_realtime_sync_test.dart` sind statisch geprüft (`flutter analyze` 0 Issues), aber noch nicht auf einem gebooteten physischen Android-/iOS-Gerät bzw. Android-Emulator ausgeführt.

---

## Phasenübersicht (`PRD §8`)

| Phase | Inhalt | Abnahmekriterium („Fertig, wenn“) | Status |
|---|---|---|---|
| **Phase 1 – Fundament** | Setup, Firebase, Designsystem, Navigation, Auth, Gruppen, erste Security Rules | Zwei Konten sind in einer Gruppe; Regeltests grün | **Getestet/Fertig** *(86 Flutter- + 19 Emulator-Backend-/Rules-Tests grün; Live-Android-Emulator-Run von `integration_test/phase1_auth_group_test.dart` ausstehend)* |
| **Phase 2 – Hauptfunktionen** | Home, Gruppen- und Privatchat, Profile, Events, Umfragen | Echtzeit-Sync zwischen zwei Geräten | **Getestet/Fertig** *(163 Flutter- + 33 Emulator-Backend-/Rules-Tests inkl. Live-Zwei-Client-`onSnapshot`-Sync grün; Geräte-Ausführung von `integration_test/phase2_realtime_sync_test.dart` sowie iOS-Builds/APNs ohne macOS/Xcode ausstehend)* |
| **Phase 3 – Erweiterungen** | Restaurant-Voting *(zurückgestellt, ADR-017)*, Fußball, Tippspiel, Ranglisten, Push | Punktetests grün; Push auf echten Geräten | **Teilweise / Ohne Restaurant-Voting getestet** *(225/225 Flutter- + 56/56 Emulator-Tests inkl. aller Pflicht-Punkte-, Trigger- & Rules-Tests grün; offen: `RES-1`–`RES-3` zurückgestellt, Live-Fußball-API `OFFEN-1`, reale iOS-/Android-Push-Zustellung auf echten Geräten)* |
| **Phase 4 – Zusatz** | KAFU-Kasse, Album, Statistiken, Geburtstage | Ausgabentests grün | Offen |
| **Phase 5 – Release** | Tests, Performance, Datenschutz, Builds, Doku | Definition of Done (`PRD §9`) erfüllt | Offen |

---

## 1. Explizite PRD-Anforderungen (42 IDs)

### 4.1 Konto und Gruppe (P1)

| ID | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `AUTH-1` | Registrierung, Login, Logout, Passwort zurücksetzen & ändern (E-Mail/Passwort) | Phase 1 | **Getestet/Fertig** | `AuthService`, `AuthRepository`, Login/Register/Forgot/Change-Password-Screens; verifiziert durch 86 Flutter-Tests (`auth_repository_test`: 11, `auth_screens_test`: 10, `settings_screens_test`: 7) |
| `AUTH-2` | Profil mit Profilbild, Benutzername, Anzeigename, optionalem Geburtstag | Phase 1 | **Getestet/Fertig** | `UserProfile`, `ProfileSetupScreen`, `EditProfileScreen`, `StorageService` (≤ 10 MB Rasterbilder); verifiziert durch Flutter-Tests + 4 Storage- & 9 Firestore-Regeltests |
| `AUTH-3` | Account löschen in der App; persönliche Daten & eigene Medien entfernen; Nachrichten/Ausgaben anonymisiert erhalten | Phase 1 (Basis), Phase 2 & 4 (Erw.) | **Teilweise (Phase-1+2-Basis getestet)** | Phase 1+2 fertig & getestet: Callable `deleteAccount` (Letzter-Admin-Schutz, Löschen von `users/{uid}`, `private/*`, Avataren, Mitgliedschaften & Auth-Konto) sowie Phase-2-Chat-Anonymisierung (`anonymizeUserChats`: `deleted_user` / `Gelöschtes Mitglied`, `isAnonymized: true`) und Löschung eigener Chat-Medien aus Storage (verifiziert in `phase2.functions.test.ts`). Offen: Ausgaben-Anonymisierung (Phase 4) |
| `GRP-1` | Private Gruppe mit Name und Bild erstellen | Phase 1 | **Getestet/Fertig** | Callable `createGroup` (`europe-west3`), `CreateGroupScreen`, Storage-Gruppenbild; verifiziert durch `group_repository_test` (14), `group_screens_test` (5), `groups.test.ts` (6) & Storage-/Firestore-Rules-Tests |
| `GRP-2` | Beitritt nur per Einladungscode oder -link (zufällig, 7 Tage gültig, widerrufbar) | Phase 1 | **Getestet/Fertig** | SHA-256-Hash in server-only `invitations/{codeHash}`, Callables `createInvitation` / `listInvitations` / `revokeInvitation` / `joinGroupByInvite`, `/group-join?code=` Route; verifiziert durch 19 Functions-/Rules-Tests + Flutter-Tests (produktive Domain/App-Links in Phase 5) |
| `GRP-3` | Beitritt serverseitig geprüft; 11. Mitglied auch bei gleichzeitigen Anfragen abgelehnt | Phase 1 | **Getestet/Fertig** | Atomare Transaktion mit fail-closed `memberCount < 10`; paralleler 10./11.-Mitglied-Beitritt live in `groups.test.ts` (6/6) + `rules.firestore.test.ts` (9/9) gegen Emulatoren verifiziert |

### 4.2 Home (P1)

| ID | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `HOME-1` | Begrüßung, KAFU-Logo, Profilbild, Mitgliederzahl | Phase 2 | **Getestet/Fertig** | `HomeScreen` & `HomeHeaderCard` mit Begrüßung, KAFU-Logo, Profilbild, Mitgliederzahl und allen 4 Zuständen; verifiziert in `home_screen_test.dart` (12/12) |
| `HOME-2` | Nächstes Event, neueste Nachrichten, offene Abstimmungen, anstehende Spiele | Phase 2 (Basis), Phase 3 (Erw.) | **Teilweise (Phase-2+3-Fußball getestet; Restaurant zurückgestellt)** | Nächstes Event (`HomeNextEventCard`), neueste Nachrichten (`HomeLatestMessagesCard`), offene Chat-Umfragen (`HomeOpenPollsCard`) & anstehende Spiele (`HomeUpcomingMatchesCard` inkl. `DEMO-MODUS`-Badge & Lade/Leer/Fehler/Erfolg) verifiziert (`home_screen_test.dart`: 17/17). Restaurant-Abstimmungen zurückgestellt (ADR-017) |
| `HOME-3` | Schnellaktionen: Treffen erstellen, Nachricht schreiben, Restaurant vorschlagen, Tipp abgeben | Phase 2 (Basis), Phase 3 (Erw.) | **Teilweise (Phase-2+3-Fußball getestet; Restaurant zurückgestellt)** | Funktionierende Schnellaktionen „Treffen erstellen“ (`/events/create`), „Nachricht schreiben“ (`/chat/group_main`) & „Tipp abgeben“ (`/football`) ohne tote Buttons (`home_screen_test.dart`: 17/17, `app_router_test.dart`: 18/18). „Restaurant vorschlagen“ zurückgestellt (ADR-017) |
| `HOME-4` | Aktivitätsfeed aus echten Daten (serverseitig geschrieben) | Phase 2 (Basis), Phase 3/4 (Erw.) | **Teilweise (Phase-2+3-Basis getestet)** | Serverseitige `activities`-Trigger für Events, RSVPs, Umfragen, Gruppenchat-Nachrichten/-Medien (ohne Privatchat-Leak) & `prediction_submitted` (ohne Tipp-Leak vor Anpfiff; `submitFootballPrediction`) + paginierter Live-Feed (`HomeActivityRow`, `ActivityType.predictionSubmitted` & sichere Deep-Links); verifiziert in `phase3.functions.test.ts`, `rules.firestore.phase2.test.ts` & `home_screen_test.dart`. Phase-4-Trigger folgen |

### 4.3 Chat (P1)

| ID | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `CHAT-1` | Gruppenchat und private Einzelchats in Echtzeit (Privatchat strikt nur 2 Beteiligte, auch nicht Admins) | Phase 2 | **Getestet/Fertig** | Gruppenchat (`group_main`, `ensureGroupChat`) & 1:1-Privatchats (`dm_<min>_<max>`, `createOrGetPrivateChat`) in Echtzeit (`ChatScreen`, `ChatRoomScreen`); strikte Privatchat-Isolation ohne Admin-Bypass (ADR-014) verifiziert in `rules.firestore.phase2.test.ts` (7/7), `rules.storage.phase2.test.ts` (2/2), `phase2.functions.test.ts` (Live-Zwei-Client-`onSnapshot`-Sync) & `chat_screen_test.dart` / `chat_room_screen_test.dart` (12/12) |
| `CHAT-2` | Text, Emojis, Bilder, Videos, Sprachnachrichten | Phase 2 | **Getestet/Fertig** | Text, Emoji-Tray, Bilder (≤ 10 MB Raster, SVG abgelehnt), Videos (≤ 100 MB, `video_player`) & Sprachnachrichten (≤ 5 Min. / 15 MB, `record` + `audioplayers`) über `StorageService` & `media_service.dart` (ADR-016); verifiziert in `phase2_models_test.dart`, `phase2_repositories_test.dart` (26/26), `chat_room_screen_test.dart` & `rules.storage.phase2.test.ts` (2/2) |
| `CHAT-3` | Reaktionen, Antworten, Bearbeiten, Löschen (Autor; Admin nur in Gruppeninhalten), Anpinnen | Phase 2 | **Getestet/Fertig** | Reaktionen, Antworten, Bearbeiten (nur Autor), Löschen (Autor; Admin-Soft-Delete strikt nur in `group_main`, nie in Privatchats) & Anpinnen (`ChatMessageActionsSheet`, `ChatPinnedBanner`); verifiziert in `firestore.rules`, `rules.firestore.phase2.test.ts` & `chat_room_screen_test.dart` |
| `CHAT-4` | Zeitstempel und Lesestatus | Phase 2 | **Getestet/Fertig** | Lokale Zeitstempel (`chat_formatters.dart`) und Lesestatus (`readBy`, eigenes `uid`-Update über `markMessageRead`); verifiziert in `rules.firestore.phase2.test.ts` & `chat_room_screen_test.dart` |
| `CHAT-5` | Umfragen mit Live-Ergebnis; eine Stimme pro Person, änderbar | Phase 2 | **Getestet/Fertig** | Gruppenchat-Umfragen (`CreatePollSheet`, `ChatPollCard`, `polls/{pollId}/votes/{uid}`) mit Live-Ergebnissen, einer änderbaren Stimme pro Person & Sperrung nach Schließen; verifiziert in `phase2_models_test.dart`, `phase2_repositories_test.dart`, `chat_room_screen_test.dart` & `rules.firestore.phase2.test.ts` |
| `CHAT-6` | Pagination älterer Nachrichten; sichtbarer Sende- und Fehlerstatus mit erneutem Senden | Phase 2 | **Getestet/Fertig** | Cursor-Pagination älterer Nachrichten (`loadOlderMessages`) sowie sichtbarer Sende-/Fehlerstatus mit erneutem Senden & Verwerfen (`ChatPendingBubble`, `retryPendingMessage`, `dismissPendingMessage`); verifiziert in `phase2_repositories_test.dart` & `chat_room_screen_test.dart` |

### 4.4 Events (P1)

| ID | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `EVT-1` | Titel, Beschreibung, Datum, Uhrzeit (UTC gespeichert, lokal angezeigt), Treffpunkt, optionales Budget, Ersteller | Phase 2 | **Getestet/Fertig** | `GroupEvent`, `EventFormScreen`, `EventDetailScreen` (UTC gespeichert, lokal angezeigt, optionales EUR-Budget in Cent); verifiziert in `phase2_models_test.dart`, `phase2_repositories_test.dart`, `events_screen_test.dart` & `event_form_screen_test.dart` (16/16 Events-Widget-Tests) |
| `EVT-2` | 7 Kategorien: Innenstadt, Restaurant, Bar, Club, Fußball schauen, Private Veranstaltung, Sonstiges | Phase 2 | **Getestet/Fertig** | Alle 7 Kategorien im `EventCategorySelector` & `EventCard` inkl. Composite-Index (`category` + `startAt`); verifiziert in `events_screen_test.dart` & `event_form_screen_test.dart` |
| `EVT-3` | Antwort Dabei / Vielleicht / Nicht dabei, Teilnehmerliste mit Profilbildern | Phase 2 | **Getestet/Fertig** | RSVP unter `events/{eventId}/responses/{uid}` (eigene `uid`-Isolation) & gruppierte Teilnehmerliste mit Profilbildern (`EventRsvpSection`); verifiziert in `event_detail_screen_test.dart`, `rules.firestore.phase2.test.ts` & `phase2.functions.test.ts` (Live-Zwei-Client-Sync) |
| `EVT-4` | Bearbeiten und Löschen (Ersteller oder Admin), Kommentare | Phase 2 | **Getestet/Fertig** | Bearbeiten & Löschen (nur Ersteller/Admin, Bestätigungsdialog) sowie Echtzeit-Kommentare (`events/{eventId}/comments/{commentId}`, Löschen durch Autor/Admin); verifiziert in `event_detail_screen_test.dart` & `rules.firestore.phase2.test.ts` |
| `EVT-5` | Kalenderübersicht und vergangene Events | Phase 2 | **Getestet/Fertig** | Kommende / Kalender (`EventCalendarView`, lokale Tagesgruppierung) / Vergangene Events in `EventsScreen`; verifiziert in `phase2_models_test.dart` & `events_screen_test.dart` |
| `EVT-6` | Erinnerungen per Push (24 h und 2 h vorher), Anpassung bei Änderung/Löschung | Phase 2 (Basis), Phase 3 (Push) | **Teilweise (Backend & Client lokal getestet; Real-Device-Push offen)** | UTC-24 h-/2 h-Berechnung, `onEventWritten`-Hooks inkl. Bewahrung von `sent`-Status bei reinen Text-/Ortsänderungen & Reset bei `startAt`-Änderung, `dispatchDueEventReminders` (`processDueEventReminders` idempotent, schließt Absagen/gelöschte Events aus) und Client-Push-Bootstrap in `phase3.functions.test.ts` (6/6) & `push_bootstrap_test.dart` grün. Echte FCM-/APNs-Zustellung auf physischen Geräten steht noch aus (DoD-08) |

### 4.5 Restaurant-Voting (P2)

| ID | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `RES-1` | Vorschlag mit Name, Adresse, Bildern, Preisniveau und Infos | Phase 3 | **Zurückgestellt (Nutzerentscheidung)** | Gemäß Nutzervorgabe (12.12.2026, ADR-017) nicht Teil des Phase-3-Umfangs; keine UI/Routen/Buttons exponiert |
| `RES-2` | Abstimmungsrunde mit Stimmenzahl; Führender hervorgehoben, bei Gleichstand alle Führenden | Phase 3 | **Zurückgestellt (Nutzerentscheidung)** | Gemäß Nutzervorgabe (12.12.2026, ADR-017) zurückgestellt; `PRD.md` unverändert |
| `RES-3` | Eine Stimme pro Person und Runde, änderbar bis zum Rundenende | Phase 3 | **Zurückgestellt (Nutzerentscheidung)** | Gemäß Nutzervorgabe (12.12.2026, ADR-017) zurückgestellt |

### 4.6 Fußball (P2)

| ID | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `FB-1` | Bundesliga, Champions League, weitere Wettbewerbe: Spielplan, Ergebnisse, Tabellen | Phase 3 | **Teilweise (UI, Cache & Demo-Modus getestet; Live-API `OFFEN-1`)** | `FootballScreen` (Spiele, Tabellen, Wettbewerbsfilter BL/CL/weitere), `FootballMatchDetailScreen`, `footballMatches` & `footballStandings` verifiziert (`football_screen_test.dart` 7/7, `phase3_models_test.dart`, `phase3_repositories_test.dart`, `phase3.functions.test.ts`). Produktive Live-API wartet auf Anbieterwahl (`OFFEN-1`) |
| `FB-2` | Externe API über Backend mit Zwischenspeicher; API-Schlüssel nie in der App (Secret Manager) | Phase 3 | **Teilweise (Adapter & Cache getestet; Produktiv-API-Key `OFFEN-1`)** | `syncFootballData` (`europe-west3`) + `EnvFootballApiAdapter` (`FOOTBALL_API_KEY` ausschließlich serverseitig, atomare 90-Min.-`resolveGoals90`-Normalisierung) + server-only `footballMatches`/`footballStandings` verifiziert in `football.scoring.test.ts` (12/12), `phase3.functions.test.ts` (6/6) & `rules.phase3.test.ts` (5/5). Produktiver API-Key im Secret Manager folgt nach `OFFEN-1` |
| `FB-3` | Deutlich gekennzeichneter Demo-Modus ohne API; strikt getrennt von echten Ranglisten | Phase 3 | **Getestet/Fertig** | Deutliches `DEMO-MODUS`-Banner/-Badge in Fußball & Home, isolierter In-Memory-Zustand (`FootballDemoState`), serverseitige Ablehnung von `source === 'demo'` in `submitFootballPrediction`, `recomputeGroupFootball` & `processDueKickoffReminders` (ADR-018); verifiziert in `football_screen_test.dart`, `home_screen_test.dart` & `phase3.functions.test.ts` |
| `FB-4` | Ein Tipp pro Mitglied und Spiel, änderbar bis zum Anpfiff (Serverzeit) | Phase 3 | **Getestet/Fertig** | Server-autoritative Callable `submitFootballPrediction` (`europe-west3`) prüft Mitgliedschaft, Tore `0..20`, Serverzeit `< kickoffAt`, lehnt `cancelled`/`live`/`finished`/`demo` ab; verlegte Spiele aktualisieren `kickoffAt` via `onFootballMatchWritten`; UI sperrt ab Anpfiff & zeigt Serverfehler (`football_match_detail_screen_test.dart` 7/7, `phase3.functions.test.ts` 6/6, `rules.phase3.test.ts` 5/5) |
| `FB-5` | Fremde Tipps erst ab Anpfiff sichtbar | Phase 3 | **Getestet/Fertig** | `firestore.rules` sperren fremde Tipps vor `request.time >= kickoffAt` (inkl. Admin & Probe nicht existierender Docs); `watchMatchPredictionsAfterKickoff` nutzt `kickoffCutoffUtc: match.kickoffAt`; UI blendet fremde Tipps vor Anpfiff mit Hinweis aus und zeigt sie ab Anpfiff (`rules.phase3.test.ts` 5/5, `football_match_detail_screen_test.dart` 7/7) |
| `FB-6` | Ranglisten pro Spieltag und gesamt (Platz, Avatar, Name, Punkte, richtige Tipps) + 5/3/1/0-Punkte-Engine | Phase 3 | **Getestet/Fertig** | Reine, idempotente Server-Engine (`scoringEngine.ts`, `recomputeGroupFootball`, `onFootballMatchWritten`): 5/3/1/0, Unentschieden `2:2` vs `1:1 = 3`, 90 Min. + Nachspielzeit, keine Doppelwertung, Ergebniskorrektur, Absage/Stornierung, Tie-Breaker (`Punkte → Exakte → Richtige → geteilter Platz 1, 1, 3`); alle Pflicht-Punktetests grün (`football.scoring.test.ts` 12/12, `phase3.functions.test.ts` 6/6, `rules.phase3.test.ts` 5/5, `football_screen_test.dart` 7/7) |
| `FB-7` | Challenges: bester Spieltag, zuerst 100 Punkte, meiste exakte Ergebnisse | Phase 3 | **Getestet/Fertig** | Server-autoritative Berechnung (`challengesEngine.ts`, `groups/{groupId}/challenges/{best_matchday|first_to_100|most_exact}`, chronologischer Sieger + ehrlicher Fortschritt vor 100 Punkten) & Challenges-Tab verifiziert in `football.scoring.test.ts` (12/12), `rules.phase3.test.ts` (5/5) & `football_screen_test.dart` (7/7) |

### 4.7 KAFU-Bereich (P3; Profile & Gruppeninfos P1)

| ID | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `KAFU-1` | Mitgliederprofile mit Beitrittsdatum und persönlichen Statistiken | Phase 2 (Profile), Phase 4 (Statistiken) | **Teilweise (Phase-2-Basis getestet)** | `MemberProfileScreen` (`/kafu/members/:uid`) mit Profilbild, Rolle, lokalem Beitrittsdatum, optionalem Geburtstag, 1:1-Privatchat-CTA & ehrlichem Phase-4-Hinweis verifiziert (`member_profile_screen_test.dart`: 8/8, `app_router_test.dart`). Persönliche Statistiken folgen in Phase 4 (ADR-005) |
| `KAFU-2` | Gruppenname, Gruppenbild, Mitglieder, Einladungen, Admins | Phase 1 (Basis), Phase 2 (Komplett) | **Getestet/Fertig** | Vollständige Gruppenübersicht & -verwaltung (`KafuTabScreen`, `GroupManagementScreen`: Gruppenname/-bild, Mitgliederverzeichnis mit Profil-Links zu `/kafu/members/:uid`, Einladungen erstellen/widerrufen, Admin-Rollen, Entfernen/Verlassen); verifiziert durch `kafu_tab_screen_test.dart` (4/4), `group_management_screen_test.dart` (4/4), `member_profile_screen_test.dart` (8/8) & Emulator-Tests |
| `KAFU-3` | Erinnerungsalbum für Bilder und Videos, sortiert nach Datum und Event | Phase 4 | Offen | `memories/{memoryId}` |
| `KAFU-4` | Freiwillige Geburtstage mit Vorschau | Phase 4 | Offen | Datenfeld `birthday?` bereits im Phase-1-Profil (`AUTH-2`) |
| `KAFU-5` | Statistiken (gemeinsame Events, Bilder, bester Tipper, aktivstes Mitglied – 30 Tage ohne Privatchats) | Phase 4 | Offen | Ausschließlich aus real gespeicherten Daten |

### 4.8 KAFU-Kasse (P3)

| ID | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `EXP-1` | Ausgabe mit Titel, Betrag, Zahler, Beteiligten, Datum | Phase 4 | Offen | Serverseitige Validierung |
| `EXP-2` | Gleichmäßige oder individuelle Aufteilung; Summe der Anteile exakt gleich Betrag | Phase 4 | Offen | Pflicht-Kassentests |
| `EXP-3` | Beträge als ganze Cent (EUR); deterministische Restcent-Verteilung nach Mitglieds-ID | Phase 4 | Offen | `10,00 € / 3 = 3,34 + 3,33 + 3,33` |
| `EXP-4` | Salden (Summe = 0) und Ausgleichsvorschläge mit möglichst wenigen Überweisungen | Phase 4 | Offen | Server-autoritative Berechnung |
| `EXP-5` | Zahlung als beglichen erfassen; vollständige Historie | Phase 4 | Offen | `settlements/{settlementId}` |

---

## 2. Übergreifende & unnummerierte PRD-Abschnitte

| Abschnitt | Anforderung (Kurzfassung) | Phase | Status | Hinweise / Tests |
|---|---|---|---|---|
| `PRD §2` | Rollenmodell (Admin, Mitglied, Ersteller = 1. Admin, Letzter-Admin-Nachfolge/Gruppenlöschung, 1 aktive Gruppe in UI bei multi-group-fähigem Modell) | Phase 1 (Gruppen- & Adminregeln), Phase 2 (Inhaltsmoderation) | **Getestet/Fertig** | Gruppen-, Admin- & Phase-2-Inhaltsmoderationsregeln vollständig umgesetzt (Cloud Functions, `firestore.rules`, `storage.rules`: Admin-Löschrecht auf Gruppenchat-Nachrichten/-Medien, Events & Kommentare; ausdrücklich **kein** Admin-Bypass in privaten 1:1-Chats) und mit 33 Emulator- + 163 Flutter-Tests verifiziert |
| `PRD §3` | Feste Bottom-Navigation (**Home · Chat · Events · Fußball · KAFU**) mit eigenem Navigationsstapel je Tab; Einstellungen übers Profilbild | Phase 1 (Basis), Phase 2–3 (Subrouten) | **Getestet/Fertig** | GoRouter `StatefulShellRoute.indexedStack` inkl. Phase-2- & Phase-3-Subrouten (`/football/matches/:matchId`, `/notifications`, `/settings/notifications`, Glocke mit Ungelesen-Badge in `KafuAppShell`), sicherer `resolveDeepLinkRoute`-Allowlist (ohne `/restaurants*`), Auth-/Group-Guards; verifiziert in `app_router_test.dart` (18/18) |
| `PRD §4.9` | Benachrichtigungen (P2): Nachricht, Einladung, Event neu/geändert, Erinnerung, Umfrage, Anpfiff, Tippspiel-Ergebnis; einzeln abschaltbar, Deep-Link, kein Self-Notify | Phase 3 | **Teilweise (Lokal & Emulatoren getestet; Real-Device-Push offen)** | Alle 7 Kategorien einzeln abschaltbar (`NotificationSettingsScreen`), Inbox (`/notifications`, paginiert, gelesen/alle gelesen), Deep-Link-Navigation (`NotificationPushListener` inkl. Startup-Race-Schutz, ADR-019), kein Self-Notify, `recipientUid`+Mitgliedschafts-Isolation ohne Admin-Bypass & ohne Privatchat-/Code-Leaks, Stale-FCM-Token-Pruning; verifiziert in `phase3.functions.test.ts` (6/6), `rules.phase3.test.ts` (5/5) & 46 Notifications-/Settings-Flutter-Tests. Offen: echte Push-Zustellung auf Android/iOS-Geräten (DoD-08) |
| `PRD §4.10` | Einstellungen (P1): Profil, Profilbild, Anzeigename, Benachrichtigungen, Passwort, Datenschutzinformationen, Mitgliederverwaltung (Admins), Abmelden, Account löschen | Phase 1 (Basis), Phase 3 (Push-Schalter), Phase 5 (Datenschutz final) | **Teilweise (Phase-1+3-Umfang getestet)** | Phase 1+3 fertig & getestet: Profil, Profilbild, Anzeigename, Benachrichtigungs-Einstellungen (`/settings/notifications` mit Master- + 7 Einzelschaltern & Geräte-Push-Steuerung), Passwort ändern, Datenschutz-Erstfassung (EU), Mitgliederverwaltung (Admins), Abmelden (inkl. Best-Effort-FCM-Token-Entfernung), Account löschen (`settings_screens_test.dart`, `notification_settings_screen_test.dart`). Offen: finale Datenschutzerklärung (Phase 5) |
| `PRD §5` | Dark-Mode-Only-Designsystem (alle 9 Farb-Tokens, keine inline Hex-Werte), 8-Punkt-Raster, abgerundete Karten/Buttons, KAFU-Logo, deutsche Lokalisierung (i18n-fähig) | Phase 1 (Basis), Phase 2–3 (Erw.) | **Getestet/Fertig** | `lib/theme/*`, `lib/widgets/*`, `lib/l10n/app_de.arb`; 0 inline Hex-Werte in `lib/features/**`, 0 `flutter/material.dart`-Imports (ADR-010), 0 hartcodierte UI-Strings in Phase-1–3-Screens, alle Theme-/Widget-Tests grün |
| `PRD §6` | Nicht-funktionale Anforderungen: Architektur (Riverpod/GoRouter/Firebase), Default-Deny-Sicherheit, DSGVO/EU-Region (`europe-west3`), Performance (< 3 s Start), Medienlimits (10 MB / 100 MB / 5 Min.), Offline-Lesbarkeit, Barrierefreiheit (≥ 48 px, Kontrast, skalierbare Schrift) | Phase 1 (Basis) bis Phase 5 (Audit) | **Teilweise (Phase-1–3-Basis getestet)** | Phase 1–3 fertig & getestet: Schichtenarchitektur (0 Cross-Feature-Imports, 0 direkte Firebase-Imports in Screens/Widgets), Default-Deny Rules, `europe-west3` (alle 25 Functions inkl. Phase-3-Callables, Trigger & Scheduler), PII-/Token-freies Logging (`safeLogger`), alle Medienlimits (ADR-016), ≥ 48 px Touch-Ziele & skalierbare Schrift in allen Phase-3-Screens. Offen: Album-Medien (Phase 4), Performance-/Offline-/DSGVO-Finalaudit (Phase 5) |
| `PRD §7` | Datenmodell unter `groups/{groupId}` & globale Collections; versionierte Indizes in `firestore.indexes.json` | Phase 1 (Basis) bis Phase 4 | **Teilweise (Phase-1–3-Umfang getestet)** | Phase 1–3 fertig & getestet: Phase-1+2-Collections sowie `footballMatches/{matchId}`, `footballStandings/{competitionId}`, `groups/{groupId}/footballPredictions/{matchId_uid}`, `leaderboards/{scopeId}`, `challenges/{challengeId}`, `notifications/{notificationId}` + alle benötigten Composite- & CollectionGroup-Indizes in `firestore.indexes.json`. Offen: Kasse & Album (Phase 4); Restaurant-Collections zurückgestellt (ADR-017) |

---

## 3. Definition of Done (`PRD §9` – 11 Punkte)

| Nr. | Kriterium (`PRD §9`) | Zielphase | Status | Nachweis / Bemerkung |
|---|---|---|---|---|
| DoD-01 | Registrierung, Login, Gruppenerstellung und Einladung funktionieren | Phase 1 | **Teilweise (Phase-1-Basis getestet)** | Phase-1-Unit-/Widget-Tests & 19 Phase-1-Emulator-Functions-/Rules-Tests (inkl. Zwei-Konten- & 10./11.-Mitglied-Szenarien) grün. `integration_test/phase1_auth_group_test.dart` ist implementiert & statisch geprüft (`flutter analyze` 0 Issues), aber Ausführung auf einem gebooteten physischen Gerät/Android-Emulator steht noch aus. |
| DoD-02 | Chat synchronisiert in Echtzeit | Phase 2 | **Teilweise (Phase-2-Basis getestet)** | Live-Zwei-Client-`onSnapshot`-Sync gegen Firebase Emulatoren grün (`phase2.functions.test.ts`: 5/5) + 12 Chat-Widget-Tests + 7 Firestore-/2 Storage-Phase-2-Regeltests. `integration_test/phase2_realtime_sync_test.dart` ist implementiert & statisch geprüft (`flutter analyze` 0 Issues), aber Ausführung auf einem gebooteten physischen Gerät/Android-Emulator steht noch aus. |
| DoD-03 | Events und Teilnahmeantworten funktionieren | Phase 2 | **Getestet/Fertig** | Events (7 Kategorien, UTC-Speicherung & lokale Anzeige, Kalender & vergangene Events), RSVP (`Dabei`/`Vielleicht`/`Nicht dabei`), Kommentare, Berechtigungen & `EVT-6`-Erinnerungs-Hooks in 16 Events-Widget-Tests, 26 Foundation-Unit-Tests, `rules.firestore.phase2.test.ts` & `phase2.functions.test.ts` (inkl. Live-Zwei-Client-Sync) grün. *(Echter FCM-Push für `EVT-6` siehe DoD-08 / Phase 3.)* |
| DoD-04 | Restaurants können vorgeschlagen und gewählt werden | Phase 3 | **Zurückgestellt (Nutzerentscheidung)** | Auf ausdrücklichen Nutzerwunsch (12.12.2026, ADR-017) nicht in Phase 3 umgesetzt; `PRD.md` unverändert |
| DoD-05 | Tippspiel, Punkte und Ranglisten sind korrekt | Phase 3 | **Getestet/Fertig** *(Demo-Modus; Live-API `OFFEN-1`)* | Alle Pflicht-Punktetests (`football.scoring.test.ts`: 12/12), E2E-Emulator-Tests (`phase3.functions.test.ts`: 6/6), Security-Rules-Tests (`rules.phase3.test.ts`: 5/5) & 40 Football-Flutter-Tests grün. Produktive Live-API wartet auf Anbieterentscheidung (`OFFEN-1`) |
| DoD-06 | Bild- und Video-Upload funktioniert | Phase 2 / 4 | **Teilweise (Phase-2-Basis getestet)** | Phase 1+2 fertig & getestet: Avatar-Upload (≤ 10 MB Raster) sowie Chat-Bild- (≤ 10 MB, SVG abgelehnt), Video- (≤ 100 MB) & Sprachnachricht-Upload (≤ 5 Min. / 15 MB) inkl. `uploaderUid`-Metadaten & Privatchat-Isolation in `storage.rules`, `rules.storage.phase2.test.ts` (2/2), `phase2_repositories_test.dart` & `chat_room_screen_test.dart`. Offen: Erinnerungsalbum-Uploads (Phase 4) & physischer Gerätetest |
| DoD-07 | KAFU-Kasse rechnet centgenau | Phase 4 | Offen | Alle Pflicht-Kassentests grün |
| DoD-08 | Push funktioniert auf iOS und Android | Phase 3 / 5 | **Teilweise (Lokal & Emulatoren getestet; echte Geräte offen)** | Client-Bootstrap, 7 Kategorie-Toggles, Deep-Linking, Server-Dispatcher, Stale-Token-Pruning & `EVT-6`-/Anpfiff-Scheduler lokal in 46 Flutter-Tests + Emulator-Tests verifiziert. Echte Push-Zustellung erfordert Cloud-Firebase-Projekt, physische Android-/iOS-Geräte & APNs-Key (macOS + Xcode für iOS) |
| DoD-09 | Daten bleiben dauerhaft gespeichert | Phase 1–5 | Offen | Persistenz- und Offline-Verifikation über alle Phasen |
| DoD-10 | Security Rules sind getestet | Phase 1–5 | **Teilweise (Phase-1–3-Umfang getestet)** | Phase 1–3: 20 Firestore-Regeltests (`rules.firestore.test.ts` 9/9, `rules.firestore.phase2.test.ts` 7/7, `rules.phase3.test.ts` 4/4 Firestore-Tests) & 7 Storage-Regeltests (`rules.storage.test.ts` 4/4, `rules.storage.phase2.test.ts` 2/2, `rules.phase3.test.ts` 1/1 Storage-Test) gegen Emulatoren grün; Erweiterung für Kasse/Album in Phase 4 |
| DoD-11 | Release-Builds für iOS und Android sind erfolgreich | Phase 5 | Offen | Android-Build lokal möglich; iOS-Build erfordert zwingend macOS + Xcode (unter Windows nicht ausführbar) |
