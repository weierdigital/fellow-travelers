# Fellow Travelers (Weggefährten)

**Merk dir, mit wem du gerne spielst und mit wem lieber nicht.**
Bewerte Mitspieler mit 1 bis 5 Sternen, setze Markierungen wie „Guter Tank“ oder „AFK“ und schreib dir eine Notiz.
Weggefährten zeigt dir das überall, wo du Spieler triffst: im Tooltip, im Chat, im Gruppenfinder und sobald jemand
in deine Gruppe kommt.

Alles bleibt auf deinem Rechner. Es werden keine Daten an andere Spieler oder Server geschickt.

![Gruppe bewerten](docs/screenshots/group-tab.png)

## Funktionen

- **Gruppe bewerten nach dem Dungeon:** Ein Fenster, alle Mitspieler, auch die, die schon gegangen sind.
  Sterne, Markierungen und Notiz direkt je Zeile, dazu was du schon über den Spieler weißt.
- **Bewerten per Rechtsklick** auf Porträt, Gruppen- oder Chatnamen: Profilfenster mit Bewertung und Verlauf aller
  früheren Treffen.
- **Chronik:** Jede Bewertung ist ein Eintrag mit Datum, Dungeon, Level und Rolle. Filter für Lieblinge, Gemiedene
  und zuletzt Getroffene, Suche nach Namen (auch alten Namen nach einer Umbenennung).
- **Gruppen-Check:** Beim Bilden einer Gruppe eine Zeile: wen kennst du, Durchschnitt, Lieblinge, Gemiedene.
- **Wiedersehen und Warnung:** Grüne Meldung, wenn ein Liebling dazukommt. Raidwarnung, wenn jemand mit 1-2 Sternen
  beitritt oder dich einlädt.
- **Sterne im Chat und im Gruppenfinder** vor bewerteten Spielern.
- **Mit „LFG - How It Should Be“:** deine Bewertung im Tooltip seiner Gruppenliste.
- **Botenrabe (optional, ab Werk aus):** Nach deiner Bewertung ein kurzes, freundliches Flüstern bei 5 Sternen, ein höfliches bei
  1 Stern. Im Dungeon erst nach dem Verlassen. 1 Stern kann den Spieler auf deine Ignorierliste setzen.
- **Sprache je Spieler:** Deutsch, Englisch oder Französisch. Der Botenrabe flüstert in dieser Sprache, sie bleibt
  für alle weiteren Treffen gespeichert.

## Für Addon-Autoren

`WeggefaehrtenAPI.GetRating("Name-Realm")` liefert `stars, label, note, verdict` (verdict: `avoid`, `fav`, `known`
oder nil). Nur lesen, keine Daten verlassen den Rechner.

## Bedienung

| Was | Wie |
|---|---|
| Hauptfenster (Gruppe · Chronik · Optionen) | `/wf` oder Linksklick auf den Addon-Knopf an der Minikarte |
| Optionen | Rechtsklick auf den Addon-Knopf, `/wf optionen` oder Esc > Optionen > AddOns |
| Gruppe bewerten | kommt nach dem Dungeon von selbst, sonst Rechtsklick auf dich selbst oder `/wf gruppe` |
| Gruppen-Check | `/wf check` |
| Spieler suchen | `/wf <Name>` |
| Beispiel-Flüstern ansehen | `/wf gruss` (nur für dich sichtbar) |
| Selbsttest | `/wf test` |

## Häufige Fragen

**Sehen andere meine Bewertungen?** Nein. Alles steht nur in deinen SavedVariables.

**Was schreibt der Botenrabe?** Kurze, lockere Sätze. Bei 1 Stern nichts über die Person und keine Sterne, nur ein
höfliches „war nicht ganz unser Tag, mach's gut“. Mit `/wf gruss` siehst du Beispiele; ausschalten in den Einstellungen.

**Unterstützte Clients:** gebaut und getestet für WoW: Forever (Interface 16001). Oberfläche auf Englisch, Deutsch oder Französisch (Optionen > Sprache des Addons).

---

## English

**Fellow Travelers** (German: Weggefährten) lets you rate the players you meet with 1-5 stars, tags and a note, and shows your
rating in tooltips, chat, the group finder and when someone joins your group. After a dungeon one window lets you rate
the whole group. Optional: a short whisper for 5-star players in their language (English, German, French) and your style (relaxed,
roleplay, competitive). Data stays local. Interface in English, German or French.

---

## Entwicklung

- Code: `addon/Weggefaehrten/` (Ladereihenfolge = TOC). Projektregeln in `CLAUDE.md`.
- Tests (Lua 5.1 über lupa mit nachgebauter WoW-API):
  `py -3.12 -m venv .venv`, `.venv/Scripts/python -m pip install -r requirements-dev.txt`,
  `.venv/Scripts/python -m pytest -q tests`
- Release-Zip bauen: `python tools/build.py` > `dist/Weggefaehrten-<Version>.zip`
- Release: Version in TOC und `CHANGELOG.md` erhöhen, Tag `v<Version>` pushen. Der Workflow `release.yml` testet,
  baut, legt ein GitHub-Release an und lädt zu CurseForge hoch, sobald `CF_PROJECT_ID` gesetzt ist.

Lizenz: MIT, siehe `LICENSE`.
