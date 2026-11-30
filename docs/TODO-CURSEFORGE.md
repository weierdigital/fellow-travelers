# Weggefährten auf CurseForge: To-do

Ziel: eine runde, schlanke Sache. Wenig Fenster, gute Standards, nichts Aufdringliches.

## Was die besten Addons anders machen

Vergleich mit Details!, DBM/BigWigs, Plater, Raider.IO, Auctionator, Elitist Group (bewertet Mitspieler, am nächsten dran)

| Top-Addons | Weggefährten heute |
|---|---|
| Englisch als Grundsprache, Deutsch/Französisch als Übersetzung | nur Deutsch |
| Ein klarer Einstieg (Minikartenknopf > ein Hauptfenster) | 4 Fenster mit eigenem Stil (Gruppe, Profil, Chronik, Einstellungen) |
| Einheitlicher Look, meist Blizzard-Rahmen + ScrollBox | Mischung aus BasicFrame, PortraitFrame, eigenen Chips |
| Standards zurückhaltend: nichts geht an Fremde ohne Zustimmung | Botenrabe flüstert ab Werk, 1 Stern kann ignorieren |
| Projektseite: 1 Satz Nutzen, 3-5 Screenshots, kurze Featureliste, FAQ | README auf Deutsch, keine Bilder |
| Erster Start: eine Chatzeile „/xy zum Öffnen“ | fehlt |
| Fehlerfrei mit BugSack, keine Debugbefehle für Nutzer | `/wf test`, `/wf gruss` öffentlich |

## Blocker (vor dem ersten Upload)

- [ ] **Spielversion klären:** Gibt es auf CurseForge eine Version für WoW: Forever (Interface 16001)? Ohne sie kein
      Upload. Sonst nur GitHub-Release oder Wago.
- [x] **Englisch als Grundsprache:** alle Texte in eine Tabelle `L` (Locales/enUS.lua, deDE.lua, frFR.lua), Sprache
      nach `GetLocale()`. Grußtexte gibt es schon in 3 Sprachen.
- [x] **Standards entschärfen:** Botenrabe aus (Opt-in), automatisches Ignorieren aus, 1-Stern-Flüstern ganz raus oder nur
      manuell. Grund: negative Flüsternachrichten an Fremde bringen Meldungen und schlechte Bewertungen.
- [x] **Fenster neu:** siehe unten (0.5.0, im Spiel noch prüfen).

## Fenster: neuer Aufbau (simpel)

- [x] **Ein Hauptfenster** mit Tabs unten (wie Charakterfenster): `Gruppe` · `Chronik` · `Einstellungen`
- [x] **Profil** bleibt eigenes Fenster, aber im selben Stil (Porträt, Sterne, Sprache, Verlauf)
- [x] Ein Rahmen für alle: `PortraitFrameTemplate` (Scrollen noch mit `UIPanelScrollFrameTemplate`)
- [x] Eine Zeile je Spieler auch in der 5er-Gruppe, Markierungen über Marken-Knopf mit Menü
- [x] Feste Größen, kein Springen der Höhe; Position merken für alle Fenster
- [x] Mockups vorher abstimmen (ein Bild je Fenster), dann umsetzen

## Projektseite

- [x] Logo 400x400: `docs/curseforge/logo.png` (mit Codex erstellt)
- [ ] Screenshots (docs/screenshots): Gruppe-Reiter und Rechtsklick auf sich selbst da; noch: Gruppe-Reiter mit
      0.8.0 (Namen ohne „-“, ein paar Sterne gesetzt), Chronik, Profil eines Beispielspielers, Tooltip mit Sternen,
      Farbmarken im Gruppenfinder. Keine echten fremden Spielernamen.
- [x] Beschreibung englisch zuerst, Deutsch darunter: `docs/curseforge/description.md`
- [ ] Kategorien: Group, Chat & Communication
- [x] Changelog englisch (Workflow nimmt den Abschnitt der Version)

## Feinschliff

- [x] Erster Start: eine Chatzeile mit `/wf` und Minikartenknopf
- [ ] `/wf` ohne Argument öffnet Hauptfenster, `/wf help` listet Befehle; `test`/`gruss` hinter `/wf debug`
- [x] Minikartenknopf am Kartenrand, optional ausblendbar
- [ ] Datenbank begrenzen: alte Treffen ohne Bewertung nach X Tagen löschen (Prune prüfen)
- [ ] Einmal mit BugSack/BugGrabber durch Dungeon und Raid spielen

## Wettbewerb (Stand 30.11.2026)

- **Kehet's Fellowship** (direkter Mitbewerber, v2.9.0, 57 Downloads, Forever/MoP Classic/Classic Era, nur Englisch):
  Wertung -2 bis +2, Notiz, Tags; Fenster beim Verlassen der Gruppe; Chatmeldung + **Ton** bei bekannten Spielern
  (Ton: alle/Gilde/Freunde); Tooltip; **Liste sortierbar nach jeder Spalte, Suche in Name/Klasse/Tags/Notiz**;
  **automatischer Tag „Vote-kicked“** samt Grund; `/fellow add <Name> <Wertung>`; Ausgabe auch in Raidwarnung,
  DBM/BigWigs/MSBT/Parrot; Minikartenknopf.
- **Fellowship Ledger** (anderes Thema: Fortschritt leveln/Dungeons, mit Freunden geteilt, 652 Downloads,
  Forever/Retail): nur als Vorbild für **Export als Text**, **Demo-Daten für Screenshots** (`/fl fake`),
  19 Screenshots, klare Datenschutz-Sätze auf der Seite.
- **Unser Vorsprung:** Chronik je Treffen (Datum, Dungeon, Level, Rolle, alte Namen), Sterne im Gruppenfinder
  und in „LFG - How It Should Be“, Einladungen mit Wertung, Sterne im Chat, Gruppen-Check, Raid-Ansicht,
  Botenrabe in 3 Sprachen und 3 Stilen, Oberfläche EN/DE/FR.

### Übernehmen (schlank)

- [x] Ton beim Beitritt bekannter Spieler (gut/schlecht), Option
- [x] Chronik: Suche auch in Notiz, Markierungen, Klasse; Sortierung (zuletzt, Sterne, Name, Treffen)
- [x] Automatische Markierung „rausgewählt“ bei Vote-Kick (im Spiel prüfen, ob Forever `LFG_BOOT_PROPOSAL_UPDATE` liefert)
- [x] Export und Import als Text (Sicherung, Umzug auf anderen Rechner)
- [x] `/wf demo`: Beispieldaten nur zur Ansicht (für Screenshots), nichts wird gespeichert
- [ ] Classic Era / MoP Classic: prüfen, ob Menü-API und Gruppenfinder dort gehen (mehrere Interface-Nummern)

### Runde 2 (Vergleich mit 12 weiteren Addons, 30.11.2026)

Am nächsten dran: MythicFriendRater (Retail), SquadRank, McAwesome Reviews, PugCheck, Worth Remembering,
GroupNotes, Dossier Forever (alle mit Forever-Version außer MFR).

- ~~Rolle zählt~~ (verworfen: es geht um den Menschen, nicht ums Können): Tooltip/Profil „als Tank 5, als Schaden 2“ (Einträge haben die Rolle schon)
- [x] Nur wer lange genug dabei war: Bewerten erst ab z. B. 5 Minuten zusammen oder einem gemeinsamen Boss
- [x] Offene Bewertungen: übersprungene Gruppen der letzten 24 h bleiben im Gruppe-Reiter wählbar
- [x] Vorzeitig gegangen: im Gruppe-Reiter kennzeichnen und „Leaver“ anbieten (nie automatisch)
- [x] Bewerbungen auf deine Gruppe (Forever: Spielerliste und Flüstern in LFG HISB, plus `WeggefaehrtenAPI`): Sterne an den Bewerbern in „LFG - How It Should Be“ (Requests.lua prüfen)
- [x] Gruppenliste: Farbmarke an Gruppen mit Lieblingen/Gemiedenen (nicht nur Tooltip)
- ~~Tastenkürzel~~ (verworfen): und `/wf rate target 5`
- Twinks erkennen: geht nicht automatisch (WoW zeigt fremde Accounts nicht), daher nicht

## Nächster Patch

- [ ] `Shots.lua` (Screenshot-Rundgang `/wf shots`) wieder entfernen: Datei, Zeile in der TOC, Befehl in Core.lua,
      Test `test_screenshot_tour`

## Bewusst nicht

- Kein Datenaustausch zwischen Spielern, keine Online-Datenbank
- Keine Bibliotheken (Ace3 usw.), solange es ohne geht
