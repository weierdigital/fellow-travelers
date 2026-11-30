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
- [ ] **Englisch als Grundsprache:** alle Texte in eine Tabelle `L` (Locales/enUS.lua, deDE.lua, frFR.lua), Sprache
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

- [ ] Logo 400x400 (Buch/Rabe), passend zum Icon in der TOC
- [ ] 4 Screenshots: Gruppe bewerten, Profil, Chronik, Tooltip mit Sternen
- [ ] Beschreibung englisch zuerst (kurz), Deutsch darunter
- [ ] Kategorien: Group, Chat & Communication
- [ ] Changelog englisch (Workflow nimmt den Abschnitt der Version)

## Feinschliff

- [ ] Erster Start: eine Chatzeile mit `/wf` und Minikartenknopf
- [ ] `/wf` ohne Argument öffnet Hauptfenster, `/wf help` listet Befehle; `test`/`gruss` hinter `/wf debug`
- [ ] Minikartenknopf optional ausblendbar (Addon-Kompartiment gibt es schon)
- [ ] Datenbank begrenzen: alte Treffen ohne Bewertung nach X Tagen löschen (Prune prüfen)
- [ ] Einmal mit BugSack/BugGrabber durch Dungeon und Raid spielen

## Bewusst nicht

- Kein Datenaustausch zwischen Spielern, keine Online-Datenbank
- Keine Bibliotheken (Ace3 usw.), solange es ohne geht
