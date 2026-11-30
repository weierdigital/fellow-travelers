# Changelog

## 0.5.0

- **Ein Hauptfenster** mit Reitern unten: Gruppe · Chronik · Optionen. Ersetzt Gruppenfenster, Chronikfenster und
  Einstellungsfenster. Feste Größe, verschiebbar, Position wird gemerkt.
- **Gruppe-Reiter:** eine Zeile je Spieler, in der 5er-Gruppe wie im Raid: Rolle, Name, Vorgeschichte, Sprache,
  Sterne, Notiz, Marken. Sortiert nach Tank, Heiler, Schaden; viele Spieler scrollen.
- **Marken-Knopf:** zeigt gesetzte Markierungen, Klick öffnet die Auswahl (gute nur passend zur Rolle).
- **Profil schmaler**, Markierungen umbrechen, Knopf „Testgruß“.
- **Ab Werk still:** Botenrabe, Ignorieren bei 1 Stern und Wiedersehens-Flüstern sind aus (in den Optionen an).
- **LFG - How It Should Be:** deine Bewertung von Anführer und Mitgliedern im Tooltip seiner Gruppenliste.
- Minikartenknopf: Linksklick öffnet (in der Gruppe den Gruppe-Reiter), Rechtsklick die Optionen.

## 0.4.0

- **Profilfenster** statt schmaler Leiste: Porträt, Name, Klasse wie im Charakterfenster. Darunter Bewertung,
  Sprache und der **Verlauf** aller früheren Treffen und Bewertungen (einzeln bearbeiten/löschen).
- **Sprache je Spieler:** Deutsch, Englisch oder Französisch. Botenrabe und Wiedersehens-Gruß flüstern in dieser
  Sprache. Bleibt gespeichert für alle weiteren Treffen; im Gruppenfenster per Knopf DE/EN/FR umschaltbar.
- `/wf gruss en` bzw. `/wf gruss fr` zeigt Beispiele in der Sprache.
- **Testgruß** im Profilfenster: flüstert sofort einen Beispieltext in der Sprache des Spielers (mit Rückfrage).
- **Rechtsklick auf dich selbst**: „Gruppe bewerten“ bzw. „Raid bewerten (N)“ öffnet das Gruppenfenster.
- **Raidfenster kompakt**: ab 6 Leuten eine Zeile je Spieler (Name, Sprache, Sterne, Notiz) in zwei Spalten,
  sortiert nach Tank, Heiler, Schaden. Markierungen dort per Rechtsklick > Bewerten.
- **Im Raid kein automatisches Flüstern**: kein Botenrabe-Gruß nach der Bewertung, kein Wiedersehens-Gruß.
  Ignorieren bei 1 Stern und der Testgruß von Hand gehen weiter.

## 0.3.0

- **Gruppe bewerten in einem Fenster:** Sterne, Markierungen und Notiz direkt je Spieler, dazu die Vorgeschichte
  („3x getroffen, zuletzt 4 Sterne“). Kein Zusatzfenster mehr, die Höhe passt sich der Gruppe an, Tab springt zur
  nächsten Notiz.
- **Rechtsklick-Fenster im selben Look** wie das Gruppenfenster, speichert weiter sofort.
- **Chronik mit Filtern:** Bewertet, Lieblinge, Gemieden, Zuletzt.
- **Gruppen-Check:** Beim Bilden einer Gruppe eine Zeile, wen du kennst (`/wf check`).
- **Wiedersehen:** Meldung, wenn jemand mit 4-5 Sternen dazukommt; bei 5 Sternen auf Wunsch ein kurzes Flüstern.
- **Botenrabe:** Nach der Bewertung ein kurzes Flüstern bei 5 und 1 Stern (2-4 optional), im Dungeon erst nach dem
  Verlassen. 1 Stern optional auf die Ignorierliste.
- **Einstellungen im Spielmenü** (Esc > Optionen > AddOns), Addon-Knopf: Rechtsklick öffnet sie.
- Gruppe und wartende Briefe überstehen `/reload`.

## 0.2.0

- Gruppenfinder (Classic-Finder in Forever): Sterne in der Liste und im Tooltip.
- Sterne im Chat, Meldung bei Gruppeneinladungen, Selbsttest `/wf test`.

## 0.1.0

- Erste Version: Sterne, Markierungen und Notizen als Chronik je Spieler.
