# Weggefährten – Projektnotizen

WoW-Addon für **WoW: Forever** (Retail-Engine 12.x, `## Interface: 16001`): eigene 1-5-Sterne-Bewertungen,
Markierungen und Notizen zu Mitspielern, als Chronik pro Spieler. Sichtbar im Tooltip und im Gruppenfinder.
Nur lokal, keine Daten an andere Spieler. Kein Arbeitsstand in dieser Datei.

## Aufbau

- `addon/Weggefaehrten/` liegt per Junction in `_forever_\Interface\AddOns\Weggefaehrten`. Ladereihenfolge = TOC.
  - `Core.lua`: Namespace, Events (`ns:On`), DB `WeggefaehrtenDB`, Identität (`ns:Resolve`/`ns:Find`), Chronik (`ns:Rate`, `ns:AddMeeting`, `ns:Summary`), Slash `/wf`.
  - `Tooltip.lua`: Zeilen im Spieler-Tooltip (`ns:AddTooltipLines`).
  - `Finder.lua`: Gruppenfinder. **Forever nutzt den Classic-Gruppenfinder** (`LFGParentFrame`/`LFGBrowseFrame`,
    keine Bewerbungen), nicht Retails `LFGListFrame`. Anbindung bewusst ohne Blizzard-Funktionsnamen: Einträge sind
    Frames im Finder mit `resultID` (Feld oder Listendaten), Name über `C_LFGList.GetSearchResultInfo().leaderName`;
    Tooltip über `Show`-Hook, Sterne in der Liste per Abfrage alle 0,4 s, solange der Finder offen ist.
    `/wf diag` schreibt den echten Aufbau nach `WeggefaehrtenDB.diag` (nach `/reload` lesbar).
  - Farbmarken (`ns:Verdict`, `ns:MarkFrame` in `Finder.lua`): Streifen links am Eintrag, rot vor grün vor blau.
    Schnittstelle für andere Addons: `WeggefaehrtenAPI.GetRating` (Core.lua).
  - `LFG.lua`: Anbindung an das Fremd-Addon „LFG - How It Should Be“ (`LFGEnhanced`): `hooksecurefunc` auf
    `LFGEnhanced.PopulateListingTooltip(tooltip, entry)` ergänzt Sterne/Markierungen/Notiz bekannter Anführer und
    Mitglieder. Nur lesen, an dem Addon nichts ändern; fehlt es, passiert nichts (`## OptionalDeps`).
  - `Locales.lua`, `L_deDE.lua`, `L_frFR.lua`: Sprache der Oberfläche (siehe Regeln).
  - `Daten.lua`: Export/Import als Text (`ns:ExportText`/`ns:ImportText`, Format `FT1`, Felder mit `~`, `%XX`;
    Import führt nie Code aus, ergänzt nur) und Beispieldaten `/wf demo` (`ns.demo`: tauscht `db.players` und
    `ns.session` nur im Speicher; `PLAYER_LOGOUT` stellt zurück, darum steht die Datei vor `Group.lua`).
  - `GrussStile.lua`: Texte der Botenrabe-Stile rp/pro.
  - `Minimap.lua`: Minikartenknopf ohne Bibliothek (außen auf dem Rand, Winkel `minimapAngle`, Option `minimapButton`),
    Symbol Atlas `socialqueuing-icon-group`, sonst `Achievement_GuildPerk_EverybodysFriend`.
  - `Main.lua`: Hauptfenster (`PortraitFrameTemplate`, 720x520, Reiter unten `PanelTabButtonTemplate`). Module melden
    sich mit `ns:AddTab(id, label, build, show)` an; `ns:ShowTab`, `ns:ToggleMain`, `ns:CloseMain`, `ns:SetSubtitle`.
  - `Editor.lua`: gemeinsame Bausteine (`ns:StarPicker`, `ns:Check`, `ns:Button`, `ns:Chip`) und das
    Profilfenster (Rechtsklick, Chronik; `PortraitFrameTemplate`): Porträt/Klasse, Bewertung (Logik von `Row.lua` per
    `ns:RowMixin`/`ns:RowWidgets`), Sprache, Verlauf aller Einträge. Sterne/Markierungen/Sprache speichern sofort,
    Notiz mit Enter, Position gemerkt.
  - `Row.lua`: die Bewertungslogik (`ns:RowMixin`, `row:Load`/`row:Save`) und die kompakte Zeile des Gruppe-Reiters
    (`ns:CompactRow`, Spalten `ns.COLS`): Rolle, Name (Klick = Chronik), Vorgeschichte, Sprache, Sterne, Notiz,
    Marken-Knopf (Menü über `MenuUtil.CreateContextMenu`, gute Markierungen nur passend zur Rolle, `ns.TagFits`).
    Speichert nur Geändertes; mit `entry` wird genau dieser Chronik-Eintrag bearbeitet. Knopf DE/EN/FR wechselt die
    Sprache des Spielers.
  - `Menu.lua`: Rechtsklick-Menü (`Menu.ModifyMenu`, `MENU_UNIT_*`): nur ein Knopf „Bewerten“, kein Untermenü. Auf dich selbst (`MENU_UNIT_SELF` oder eigene Gruppeneinheit): „Gruppe/Raid bewerten“.
  - `Group.lua`: Gruppe beobachten (Treffen, Beitrittswarnung) und Reiter „Gruppe“ (nach dem Dungeon von selbst):
    je Spieler eine kompakte Zeile, nach Rolle sortiert, scrollt; gespeichert mit „Speichern“ und beim Schließen.
    Tab springt zur nächsten Notiz. Raid (`s.raid`, `ns:IsRaidContact`): der Addon flüstert nie von selbst.
    Beitritt bewerteter Spieler: Ton (`ns:JoinSound`), bei 1-2 Sternen im Raid Rückfrage-Fenster an den Raidleiter
    (`ns:OfferTellLeader`, nie ohne Bestätigung). Vote-Kick: `LFG_BOOT_PROPOSAL_UPDATE` merkt Ziel und Grund, beim
    nächsten Roster-Update ohne das Ziel Markierung `kicked` (`ns:MarkKicked`).
    Bewertbar (`ns:Eligible`): ab `ns.MIN_TOGETHER` (300 s, in Tests 0) zusammen oder gemeinsamer Boss
    (`ENCOUNTER_END`), Mitglieder tragen `joined`/`left`/`early`/`boss`. Frühere Gruppen: `ns.recent` /
    `ns:RecentGroups()` (24 h, in `db.group.recent` über /reload), Auswahl oben im Reiter. „Früh weg“ = gegangen im
    Dungeon vor `s.done` (Abschluss oder Verlassen); nur Hinweis, nie automatisch markiert.
    Die Gruppe (`ns.session`) übersteht `/reload`: bei `PLAYER_LOGOUT` nach `db.group`, beim Laden zurück, wenn ein
    Mitspieler wieder da ist (max. 3 h). Nach dem Dungeon fragt es nur, wenn noch jemand unbewertet ist.
  - **Dein Kreis** (`info.circle` aus `ns:CircleOf`: Gilde, WoW-Freund, Battle.net-Freund): nicht im Gruppe-Reiter
    (außer Option `rateCircle`), keine Warnung, kein Ton, kein Wiedersehen, kein Treffen, kein Brief, nicht im
    Gruppen-Check. Twinks nur bei Battle.net-Freunden über `p.bnet` (BattleTag), `ns:AltsOf`.
  - **Einfache Standards:** kein Fenster nach dem Dungeon (`afterDungeon` aus), Raidleiter-Rückfrage aus; einmalige
    Tipps über `ns:Hint(id, text, max)` (`db.hints`).
  - `Gruss.lua`: Botenrabe. Jede Sterne-Bewertung über `ns:Rate` legt einen Brief in `ns.outbox` (neuester Stand je
    Spieler); geflüstert wird beim Schließen des Editors/„Speichern“ im Gruppenfenster (spätestens nach 20 s), in einer
    Instanz erst nach dem Verlassen, im Kampf danach. Standard nur bei 5 und 1 Stern (`greetMid` für 2-4).
    Texte kurz und locker im Chat-Ton, 3-5 positiv, 1-2 höflich ohne Wertung der Person und ohne Sterne zu nennen
    (nichts Meldbares). Nur über Person und Spiel reden, nie über den Run-Verlauf („kein Tod“, „lief smooth“):
    das Addon weiß nicht, ob gewiped wurde. Einmal pro Gruppe bzw. 30 min (`p.greet`). `ignoreOneStar`: 1 Stern danach ignorieren.
    `/wf gruss` zeigt Beispiele nur lokal, `/wf gruss leeren` verwirft wartende Briefe.
    **Sprache:** `p.lang` (`en`/`fr`, nil = Deutsch, `ns.LANGS`, `ns.Lang`, `ns:SetLang`) gilt dauerhaft je Spieler;
    alle Texte stehen je Sprache in `ns.GREET_TEXTS` (auch `REUNION` für Wiedersehen). Neue Sprache: Tabelle dort und
    Eintrag in `ns.LANGS`. Dungeonnamen nur im deutschen Text. Spieler mit Sprache fallen nie beim Aufräumen weg.
  - `Wiedersehen.lua`: Gruppen-Check (eine Zeile kurz nach dem Bilden einer Gruppe, `/wf check`) und Wiedersehen
    (Meldung bei 4-5 Sternen, bei 5 Sternen Flüstern höchstens alle 6 h, nie im Kampf). Startaufstellung (erste 5 s)
    meldet nur der Check.
  - `Social.lua`: Sterne im Chat (Nachrichtenfilter), Meldung bei Gruppeneinladungen, Selbsttest `/wf test`.
  - `Chronik.lua`: Reiter „Chronik“ mit Suche, Filtern (Bewertet, Lieblinge, Gemieden, Zuletzt), Zeitleiste
    (Einträge einzeln bearbeiten/löschen).
  - `Settings.lua`: Reiter „Optionen“ und dieselben Häkchen im Spielmenü (Settings-API, Canvas). Neue Optionen in
    `SECTIONS` eintragen, Standardwert in `ns.DEFAULTS`. Ab Werk still: nichts flüstert oder ignoriert von selbst.
- **Datenpflege:** Treffen am selben Tag im selben Dungeon werden gebündelt (`n`); unbewertete Spieler ohne
  Kontakt seit `pruneDays` (Standard 90) fallen beim Laden weg. Bewertete bleiben immer.

## Regeln

- **Identität:** Schlüssel ist die GUID, sobald bekannt; Name-Realm (Realm ohne Leerzeichen) ist der Index für den
  Gruppenfinder, der nur Namen liefert. Gleiche GUID mit neuem Namen = Umbenennung (`p.old`). Gleicher Name mit
  anderer GUID = anderer Spieler. Die Indizes werden beim Laden gebaut, nie gespeichert.
- **Chronik statt Überschreiben:** jede Bewertung ist ein Eintrag. Nur innerhalb von 30 Minuten oder derselben
  Gruppe wird der letzte Eintrag ergänzt.
- **Kein Taint:** Blizzard-Globals nie neu zuweisen (auch nicht `X = X or {}`), nur eigene Schlüssel eintragen
  (`StaticPopupDialogs.WEGGEFAEHRTEN_*`). Der Test `test_never_overwrites_blizzard_globals` erlaubt nur eigene Namen.
  Geblockte Aktionen landen in `WeggefaehrtenDB.blocked` und im Selbsttest.
- **Geheime Werte (12.x):** Namen, GUIDs, Level vor Vergleich/Speichern mit `ns.Secret`/`ns.Clean` prüfen.
- **WoW-Schrift:** keine Zeichen →, ≈, ★, … in Texten; Sterne sind Texturen (`ns.Stars`).
- **Name:** „Fellow Travelers“ (englisch, Projektseite), deutsch „Weggefährten“ (`ns.TITLE`, `## Title-deDE`).
  Ordner, SavedVariables und `/wf` bleiben `Weggefaehrten`.
- **Sprache der Oberfläche:** im Code stehen englische Texte als `L["..."]` (`Locales.lua`), Übersetzungen in
  `L_deDE.lua` und `L_frFR.lua` (Schlüssel = englischer Text). Neuer Text = Eintrag in beiden Dateien; der Test
  `test_every_ui_text_has_german_and_french` prüft das. Feste Tabellen (Markierungen, Sterne, Rollen) übersetzt
  `ns:ApplyLocale` einmal nach dem Laden. Sprache: Option `uiLang` (Automatisch = Spielsprache), gilt nach `/reload`.
  Texte einfach halten. Selbsttest/Diagnose nur Englisch.
- **Botenrabe-Stile:** `greetStyle` = relaxed (Grundtexte `Gruss.lua`), rp, pro (`GrussStile.lua`, je de/en/fr).
  Fehlende Teile fallen auf die Grundtexte zurück. Spieler ohne Sprache (`p.lang` nil = „Unbekannt“) bekommen Englisch.
  Auswahl immer per `ns:Dropdown`/`ns:ChoiceMenu` (MenuUtil, Punkte), nicht durchklicken.
- SavedVariables nie schreiben, solange WoW läuft.

## Veröffentlichen

- **Immer nach `docs/RELEASING.md`** (englisch): Versionsregeln, Reihenfolge, Prüfung, Fehlerfall. Kurz: Tests grün,
  im Spiel prüfen, CHANGELOG-Abschnitt auf Englisch, Version in der TOC, Commit + Push, dann Tag `vX.Y.Z` pushen;
  `release.yml` baut, legt das GitHub-Release an und lädt zu CurseForge (Projekt 1842910, Forever 1.60.1).
  Nie zusätzlich von Hand hochladen. Neue Lua-Datei immer in die TOC.
- Doku auf GitHub englisch (README, CHANGELOG, docs/); diese Datei bleibt deutsch. Pläne in `docs/ROADMAP.md`.
- Texte für die CurseForge-Seite: `docs/curseforge/` (Bilder höchstens 849 px breit, nur Beispieldaten).

## Testen

```bash
.venv/Scripts/python -m pytest -q tests
```

`tests/conftest.py` lädt die echten Lua-Dateien in Lua 5.1 (lupa) mit nachgebauter WoW-API (`WOW_STUBS`).
venv neu: `py -3.12 -m venv .venv` und `.venv/Scripts/python -m pip install -r requirements-dev.txt`.
Alles im Spiel kann nur der Spieler prüfen (neues Addon: WoW neu starten, danach reicht `/reload`).
