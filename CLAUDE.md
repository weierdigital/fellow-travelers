# Weggefährten – Projektnotizen

WoW-Addon für **WoW: Forever** (Retail-Engine 12.x, `## Interface: 16001`): eigene 1-5-Sterne-Bewertungen,
Markierungen und Notizen zu Mitspielern, als Chronik pro Spieler. Sichtbar im Tooltip und im Gruppenfinder.
Nur lokal, keine Daten an andere Spieler. Kein Arbeitsstand in dieser Datei.

## Aufbau

- `addon/Weggefaehrten/` liegt per Junction in `_forever_\Interface\AddOns\Weggefaehrten`. Ladereihenfolge = TOC.
  - `Core.lua`: Namespace, Events (`ns:On`), DB `WeggefaehrtenDB`, Identität (`ns:Resolve`/`ns:Find`), Chronik (`ns:Rate`, `ns:AddMeeting`, `ns:Summary`), Slash `/wf`.
  - `Tooltip.lua`: Unit-Tooltip und Gruppenfinder (Leiter-Tooltip, Sterne hinter Namen in Liste/Bewerbern).
  - `Editor.lua`: kleines Bewertungsfenster (Sterne/Markierungen speichern sofort, Notiz mit Enter, Position gemerkt)
    und gemeinsame Bausteine (`ns:Window`, `ns:StarPicker`, `ns:Check`, `ns:Button`).
  - `Menu.lua`: Rechtsklick-Menü (`Menu.ModifyMenu`, `MENU_UNIT_*`): nur ein Knopf „Bewerten“, kein Untermenü.
  - `Group.lua`: Gruppe beobachten (Treffen, Beitrittswarnung), Fenster „Gruppe bewerten“ nach dem Dungeon.
  - `Chronik.lua`: Chronik-Fenster mit Suche, Zeitleiste, Optionen.

## Regeln

- **Identität:** Schlüssel ist die GUID, sobald bekannt; Name-Realm (Realm ohne Leerzeichen) ist der Index für den
  Gruppenfinder, der nur Namen liefert. Gleiche GUID mit neuem Namen = Umbenennung (`p.old`). Gleicher Name mit
  anderer GUID = anderer Spieler. Die Indizes werden beim Laden gebaut, nie gespeichert.
- **Chronik statt Überschreiben:** jede Bewertung ist ein Eintrag. Nur innerhalb von 30 Minuten oder derselben
  Gruppe wird der letzte Eintrag ergänzt.
- **Geheime Werte (12.x):** Namen, GUIDs, Level vor Vergleich/Speichern mit `ns.Secret`/`ns.Clean` prüfen.
- **WoW-Schrift:** keine Zeichen →, ≈, ★, … in Texten; Sterne sind Texturen (`ns.Stars`).
- Texte auf Deutsch, einfach.
- SavedVariables nie schreiben, solange WoW läuft.

## Testen

```bash
.venv/Scripts/python -m pytest -q tests
```

`tests/conftest.py` lädt die echten Lua-Dateien in Lua 5.1 (lupa) mit nachgebauter WoW-API (`WOW_STUBS`).
venv neu: `py -3.12 -m venv .venv` und `.venv/Scripts/python -m pip install -r requirements-dev.txt`.
Alles im Spiel kann nur der Spieler prüfen (neues Addon: WoW neu starten, danach reicht `/reload`).
