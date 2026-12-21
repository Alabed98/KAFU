# KAFU – Product Requirements Document (PRD)

Version 1.0 · Stand: 08.12.2026 · Status: Entwurf

Dieses Dokument legt fest, **was** gebaut wird. Die Arbeitsregeln für den Agenten stehen in `GEMINI.md`.
Mit **[Annahme]** markierte Punkte standen nicht in den ursprünglichen Anforderungen und können geändert werden.

---

## 1. Produkt

KAFU ist eine private Social-App für eine Freundesgruppe (iOS und Android). Sie vereint Chat, Medien, Eventplanung, Restaurant-Voting, Fußball-Tippspiel, Erinnerungen und gemeinsame Ausgaben. Es gibt keine öffentliche Community und keine fremden Profile.

**Zielgruppe:** Gruppen mit typischerweise 5–10 Mitgliedern. Maximal 10; eine Mindestgröße wird nicht erzwungen **[Annahme]**.

**Ziel:** Eine echte Freundesgruppe kann die App täglich benutzen. Kein Prototyp, keine vorgetäuschten Funktionen.

**Nicht-Ziele (v1):** öffentliche Profile, Werbung, In-App-Zahlungen oder echter Geldtransfer, Web-App, Sprach-/Videoanrufe, Ende-zu-Ende-Verschlüsselung **[Annahme]**, Karten-/Restaurant-API.

## 2. Rollen

| Rolle | Rechte |
|---|---|
| Admin | Einladungen erstellen/widerrufen, Mitglieder entfernen, Admins ernennen, Gruppendaten ändern, fremde Inhalte löschen **[Annahme]** |
| Mitglied | Inhalte erstellen, eigene Inhalte bearbeiten/löschen, abstimmen, tippen |

- Der Ersteller der Gruppe ist erster Admin.
- Der letzte Admin kann erst gehen, nachdem er einen Nachfolger ernannt hat. Ist er das einzige Mitglied, wird die Gruppe gelöscht **[Annahme]**.
- Die Oberfläche zeigt in v1 eine aktive Gruppe; das Datenmodell erlaubt mehrere **[Annahme]**.

## 3. Navigation

Feste Bottom-Navigation: **Home · Chat · Events · Fußball · KAFU**. Jeder Tab behält seinen eigenen Navigationsstapel. Einstellungen sind über das Profilbild erreichbar.

## 4. Funktionale Anforderungen

Priorität: **P1** Kern, **P2** Erweiterung, **P3** Zusatz. Alle Punkte gehören zu v1.

### 4.1 Konto und Gruppe (P1)
- AUTH-1: Registrierung, Login, Logout, Passwort zurücksetzen und ändern (E-Mail/Passwort).
- AUTH-2: Profil mit Profilbild, Benutzername, Anzeigename, optionalem Geburtstag.
- AUTH-3: Account löschen in der App. Persönliche Daten und eigene Medien werden entfernt; Nachrichten und Ausgaben bleiben anonymisiert erhalten, damit Verläufe und Salden stimmen **[Annahme]**.
- GRP-1: Private Gruppe mit Name und Bild erstellen.
- GRP-2: Beitritt nur per Einladungscode oder -link. Codes sind zufällig, laufen nach 7 Tagen ab und sind widerrufbar **[Annahme]**.
- GRP-3: Beitritt wird serverseitig geprüft; das 11. Mitglied wird auch bei gleichzeitigen Anfragen abgelehnt.

**Abnahme:** Zwei Geräte können sich registrieren, eine Gruppe erstellen und beitreten. Nichtmitglieder erhalten keinerlei Gruppendaten.

### 4.2 Home (P1)
- HOME-1: Begrüßung, KAFU-Logo, Profilbild, Mitgliederzahl.
- HOME-2: Nächstes Event, neueste Nachrichten, offene Abstimmungen, anstehende Spiele.
- HOME-3: Schnellaktionen: Treffen erstellen, Nachricht schreiben, Restaurant vorschlagen, Tipp abgeben.
- HOME-4: Aktivitätsfeed aus echten Daten (z. B. neues Event, Bild-Upload, Tipp, Zusagen).

**Abnahme:** Jede Aktion erscheint ohne Neustart im Feed der anderen Mitglieder. Leere Zustände sind gestaltet.

### 4.3 Chat (P1)
- CHAT-1: Gruppenchat und private Einzelchats in Echtzeit.
- CHAT-2: Text, Emojis, Bilder, Videos, Sprachnachrichten.
- CHAT-3: Reaktionen, Antworten, Bearbeiten, Löschen, Anpinnen.
- CHAT-4: Zeitstempel und Lesestatus.
- CHAT-5: Umfragen (z. B. Ja / Nein / Vielleicht) mit Live-Ergebnis; eine Stimme pro Person, änderbar **[Annahme]**.
- CHAT-6: Pagination älterer Nachrichten; sichtbarer Sende- und Fehlerstatus mit erneutem Senden.
- Bearbeiten und Löschen nur durch den Autor (Löschen zusätzlich durch Admins in Gruppeninhalten). Private Chats sind nur für die zwei Beteiligten lesbar, auch nicht für Admins.

### 4.4 Events (P1)
- EVT-1: Titel, Beschreibung, Datum, Uhrzeit, Treffpunkt, optionales Budget, Ersteller.
- EVT-2: Kategorien: Innenstadt, Restaurant, Bar, Club, Fußball schauen, Private Veranstaltung, Sonstiges.
- EVT-3: Antwort Dabei / Vielleicht / Nicht dabei, Teilnehmerliste mit Profilbildern.
- EVT-4: Bearbeiten und Löschen (Ersteller oder Admin), Kommentare.
- EVT-5: Kalenderübersicht und vergangene Events.
- EVT-6: Erinnerungen per Push, standardmäßig 24 h und 2 h vorher **[Annahme]**.

**Abnahme:** Zeiten werden in UTC gespeichert und lokal angezeigt. Bei Änderung oder Löschung werden Erinnerungen angepasst.

### 4.5 Restaurant-Voting (P2)
- RES-1: Vorschlag mit Name, Adresse, Bildern, Preisniveau und Infos.
- RES-2: Abstimmungsrunde mit Stimmenzahl; Führender wird hervorgehoben, bei Gleichstand alle Führenden.
- RES-3: Eine Stimme pro Person und Runde, änderbar bis zum Ende der Runde **[Annahme]**.

### 4.6 Fußball (P2)
- FB-1: Bundesliga, Champions League, weitere Wettbewerbe je nach API: Spielplan, Ergebnisse, Tabellen.
- FB-2: Daten kommen aus einer externen API über das Backend mit Zwischenspeicher. Der API-Schlüssel liegt nie in der App.
- FB-3: Ohne konfigurierte API: deutlich gekennzeichneter **Demo-Modus**. Demo-Daten fließen nicht in echte Ranglisten ein.
- FB-4: Ein Tipp pro Mitglied und Spiel, änderbar bis zum Anpfiff (Serverzeit).
- FB-5: Fremde Tipps sind erst ab Anpfiff sichtbar **[Annahme]**.
- FB-6: Ranglisten pro Spieltag und gesamt: Platz, Profilbild, Name, Punkte, Anzahl richtiger Tipps.
- FB-7: Challenges: bester Spieltag, zuerst 100 Punkte, meiste exakte Ergebnisse.

#### Punkteregel
Es zählt nur die höchste zutreffende Stufe, Punkte werden nie addiert.

| Fall | Punkte | Beispiel bei Ergebnis 2:1 |
|---|---|---|
| Exaktes Ergebnis | 5 | 2:1 |
| Richtige Tordifferenz mit gleichem Sieger | 3 | 3:2 |
| Richtige Tendenz | 1 | 3:0 |
| Falsch | 0 | 1:1 |

- Unentschieden: Bei Ergebnis 2:2 bringt der Tipp 2:2 fünf Punkte, der Tipp 1:1 drei Punkte.
- „Richtige Tipps“ = alle Tipps mit mehr als 0 Punkten **[Annahme]**.
- Gewertet wird der Stand nach 90 Minuten inklusive Nachspielzeit, ohne Verlängerung und Elfmeterschießen **[Annahme]**.
- Abgesagte Spiele werden nicht gewertet; verlegte Spiele bekommen eine neue Frist.
- Gleichstand in der Rangliste: mehr exakte Ergebnisse, dann mehr richtige Tipps, sonst gleicher Platz **[Annahme]**.
- Die Berechnung läuft serverseitig und ist idempotent. Korrigiert die API ein Ergebnis, wird neu berechnet.

### 4.7 KAFU-Bereich (P3, Profile und Gruppeninfos P1)
- KAFU-1: Mitgliederprofile mit Beitrittsdatum und persönlichen Statistiken.
- KAFU-2: Gruppenname, Gruppenbild, Mitglieder, Einladungen, Admins.
- KAFU-3: Erinnerungsalbum für Bilder und Videos, sortiert nach Datum und Event.
- KAFU-4: Freiwillige Geburtstage mit Vorschau.
- KAFU-5: Statistiken (gemeinsame Events, Bilder, bester Tipper, aktivstes Mitglied), ausschließlich aus gespeicherten Daten. Aktivität = Nachrichten + Uploads + Eventzusagen der letzten 30 Tage; private Chats zählen nicht **[Annahme]**.

### 4.8 KAFU-Kasse (P3)
- EXP-1: Ausgabe mit Titel, Betrag, Zahler, Beteiligten, Datum.
- EXP-2: Gleichmäßige oder individuelle Aufteilung. Die Summe der Anteile entspricht exakt dem Betrag.
- EXP-3: Beträge als ganze Cent, Währung EUR **[Annahme]**. Restcents werden in fester Reihenfolge (nach Mitglieds-ID) verteilt: 10,00 € / 3 = 3,34 + 3,33 + 3,33.
- EXP-4: Salden und Ausgleichsvorschläge „wer zahlt wem wie viel“ mit möglichst wenigen Überweisungen.
- EXP-5: Zahlung als beglichen erfassen **[Annahme]**; vollständige Historie.

### 4.9 Benachrichtigungen (P2)
Neue Nachricht, Einladung, neues oder geändertes Event, Erinnerung, neue Umfrage, Anpfiff, Tippspiel-Ergebnisse. Jede Art ist einzeln abschaltbar. Antippen öffnet das passende Ziel. Der Auslöser erhält keine Benachrichtigung über die eigene Aktion.

### 4.10 Einstellungen (P1)
Profil, Profilbild, Anzeigename, Benachrichtigungen, Passwort, Datenschutzinformationen, Mitgliederverwaltung (Admins), Abmelden, Account löschen.

## 5. Design

| Token | Wert |
|---|---|
| Hintergrund primär | `#101114` |
| Hintergrund sekundär | `#181A20` |
| Karte | `#20232B` |
| Akzent | `#FF7138` |
| Text primär | `#F4F4F5` |
| Text sekundär | `#A1A1AA` |
| Erfolg | `#22C55E` |
| Warnung | `#F59E0B` |
| Fehler | `#EF4444` |

Nur Dark Mode. Minimalistisch, abgerundete Karten und Buttons, dezente Schatten und Animationen, einheitliche Abstände (8-Punkt-Raster), wiederverwendbare Komponenten, eigenes Logo mit Schriftzug KAFU. Oberflächensprache Deutsch, für weitere Sprachen vorbereitet **[Annahme]**.

## 6. Nicht-funktionale Anforderungen

- **Architektur:** Flutter, Dart, Riverpod, GoRouter; Firebase Auth, Firestore, Storage, Cloud Messaging, Cloud Functions.
- **Sicherheit:** Zugriff nur für Gruppenmitglieder; Punkte, Salden, Rollen und Beitritte nicht frei vom Client änderbar; alle Eingaben validiert.
- **Datenschutz (DSGVO):** EU-Region (z. B. `europe-west3`) für Firestore, Storage und Functions; Datenminimierung; Löschfunktion; Datenschutzerklärung.
- **Performance:** Start unter 3 s auf Mittelklassegeräten, flüssiges Scrollen, komprimierte Medien **[Annahme]**.
- **Medienlimits [Annahme]:** Bild 10 MB, Video 100 MB, Sprachnachricht 5 Minuten.
- **Offline:** Zuletzt geladene Inhalte bleiben lesbar; ausstehende Aktionen sind erkennbar.
- **Barrierefreiheit:** ausreichender Kontrast, Touch-Ziele ab 48 px, skalierbare Schrift.

## 7. Datenmodell

Gruppendaten liegen unter der Gruppe, damit Zugriffsregeln einfach und prüfbar bleiben.

```
users/{uid}
  private/settings            Benachrichtigungen, FCM-Tokens
invitations/{codeHash}        groupId, expiresAt, revoked
footballMatches/{matchId}     global, nur Server schreibt
groups/{groupId}
  groupMembers/{uid}          role, joinedAt
  chats/{chatId}              type, participantIds
    messages/{messageId}
  polls/{pollId}/votes/{uid}
  events/{eventId}            responses/{uid}, comments/{commentId}
  restaurants/{restaurantId}
  restaurantRounds/{roundId}/restaurantVotes/{uid}
  footballPredictions/{matchId_uid}
  leaderboards/{scopeId}      nur Server schreibt
  challenges/{challengeId}
  expenses/{expenseId}/expenseParticipants/{uid}
  settlements/{settlementId}
  activities/{activityId}     nur Server schreibt
  memories/{memoryId}
  notifications/{notificationId}
```

Indizes werden in `firestore.indexes.json` versioniert, mindestens für Nachrichten nach Zeit, Events nach Datum, Tipps nach Spiel und Mitglied.

## 8. Phasen

| Phase | Inhalt | Fertig, wenn |
|---|---|---|
| 1 Fundament | Setup, Firebase, Designsystem, Navigation, Auth, Gruppen, erste Security Rules | Zwei Konten sind in einer Gruppe; Regeltests grün |
| 2 Hauptfunktionen | Home, Gruppen- und Privatchat, Profile, Events, Umfragen | Echtzeit-Sync zwischen zwei Geräten |
| 3 Erweiterungen | Restaurant-Voting, Fußball, Tippspiel, Ranglisten, Push | Punktetests grün; Push auf echten Geräten |
| 4 Zusatz | KAFU-Kasse, Album, Statistiken, Geburtstage | Ausgabentests grün |
| 5 Release | Tests, Performance, Datenschutz, Builds, Doku | Definition of Done erfüllt |

## 9. Definition of Done

- [ ] Registrierung, Login, Gruppenerstellung und Einladung funktionieren
- [ ] Chat synchronisiert in Echtzeit
- [ ] Events und Teilnahmeantworten funktionieren
- [ ] Restaurants können vorgeschlagen und gewählt werden
- [ ] Tippspiel, Punkte und Ranglisten sind korrekt
- [ ] Bild- und Video-Upload funktioniert
- [ ] KAFU-Kasse rechnet centgenau
- [ ] Push funktioniert auf iOS und Android
- [ ] Daten bleiben dauerhaft gespeichert
- [ ] Security Rules sind getestet
- [ ] Release-Builds für iOS und Android sind erfolgreich

## 10. Abhängigkeiten und Risiken

| Thema | Hinweis |
|---|---|
| Firebase-Tarif | Cloud Functions und Cloud Storage benötigen den Blaze-Tarif (Zahlungsart nötig). Budgetwarnungen einrichten. |
| Fußball-API | Anbieter noch offen. Vor der Wahl Wettbewerbe, Aktualität, Anfragelimits, Preis und Nutzungsbedingungen prüfen. |
| iOS | Build nur mit macOS und Xcode; Apple-Developer-Konto und APNs-Schlüssel für Push und Verteilung. |
| Android | Google-Play-Konto für die Verteilung über den Store. |
| Einladungslinks | Eigene Domain oder Hosting für App Links / Universal Links. Firebase Dynamic Links ist eingestellt. |
| Medienkosten | Videos treiben Speicher- und Datenkosten; Limits und Kompression einhalten. |

## 11. Offene Entscheidungen

1. Welche Fußball-API und welches Budget?
2. Verteilung über öffentliche Stores oder nur TestFlight und interne Tests?
3. Passen die mit **[Annahme]** markierten Regeln, vor allem Wertung nach 90 Minuten und verdeckte Tipps?
