# Changelog

## 0.8.0

- **Nur wer wirklich dabei war:** bewerten lassen sich Mitspieler ab 5 Minuten zusammen oder nach einem gemeinsam
  besiegten Boss. Schon Bewertete bleiben sichtbar.
- **Frühere Gruppen (24 Std.):** „Nicht jetzt“ verliert nichts mehr. Oben im Gruppe-Reiter eine Auswahl der letzten
  Gruppen mit Stand „x von y bewertet“; übersteht /reload.
- **Früh weg:** wer den Dungeon mittendrin verlässt, ist im Gruppe-Reiter markiert, der Marken-Knopf zeigt „Leaver?“.
  Gesetzt wird nichts automatisch.
- **Farbmarke im Gruppenfinder:** grün (Liebling dabei), rot (Gemiedener dabei), blau (bekannt). Im Blizzard-Finder
  und in „LFG - How It Should Be“ (Gruppen, Spieler auf Gruppensuche, Flüsternachrichten).
- **Schnittstelle für andere Addons:** `WeggefaehrtenAPI.GetRating("Name-Realm")`.
- **Optionen in zwei Spalten**, lange Texte brechen um. Chronik: Sortierknopf unten links, Kopfzeile läuft nicht
  mehr in den Knopf. Namen vom eigenen Realm ohne „-“ am Ende.

## 0.7.0

- **Sprache „Unbekannt“** ist der Standard für neue Spieler: der Botenrabe flüstert dann auf Englisch. Spieler,
  bei denen du nie eine Sprache gewählt hast, bekommen jetzt Englisch statt Deutsch.
- **Auswahl per Dropdown** statt Durchklicken: Sprache im Gruppe-Reiter und im Profil, Stil des Botenraben und
  Sprache des Addons in den Optionen.
- **Minikartenknopf** am Rand der Minikarte mit Gruppensymbol: Linksklick öffnet, Rechtsklick Optionen, Ziehen
  verschiebt ihn um die Karte. In den Optionen ausblendbar. Gruppensymbol auch im Hauptfenster und in der Addon-Liste.

## 0.6.0

- **Neuer Name:** „Fellow Travelers“, im deutschen Spiel weiter „Weggefährten“. Ordner und gespeicherte Daten
  bleiben `Weggefaehrten`.
- **Englisch als Grundsprache**, dazu Deutsch und Französisch. Optionen > Sprache des Addons: Automatisch (wie das
  Spiel), English, Deutsch, Français. Gilt nach /reload.
- **Botenrabe-Stile:** Entspannt, Rollenspiel oder Ehrgeizig, je auf Deutsch, Englisch und Französisch.
  `/wf gruss en rp` zeigt Beispiele.
- Spieler ohne eigene Sprache bekommen Flüstern in der Sprache der Oberfläche.
- Slash-Befehle auch auf Englisch: `/wf group`, `/wf options`, `/wf greet`.
- **Ton** beim Beitritt bewerteter Spieler (gut/schlecht, nur für dich). Der große Text in der Bildschirmmitte ist weg.
- **Raid:** kommt jemand mit 1-2 Sternen dazu, fragt ein Fenster, ob der Raidleiter einen Hinweis bekommt (Text
  wird vorher gezeigt, je Spieler einmal). In der 5er-Gruppe weiter nur die Warnung im Chat für dich.
- **Rausgewählt:** wer per Abstimmung aus der Gruppe fliegt, bekommt die Markierung „Rausgewählt“, Grund als Notiz.
- **Chronik:** Suche auch in Notiz, Markierungen, Klasse und Dungeon; Sortierung nach Zuletzt, Sternen, Name, Treffen.
- **Export/Import** als Text (Optionen oder `/wf export`, `/wf import`): sichern, umziehen, nichts wird gelöscht.
- **Beispieldaten** (`/wf demo`) für Screenshots: nur im Speicher, nie gespeichert, kein Flüstern.
- `/wf rate <Name> <1-5> [Notiz]` bewertet per Befehl. Beim ersten Start eine kurze Begrüßung im Chat.

## 0.5.0

- **Ein Hauptfenster** mit Reitern unten: Gruppe · Chronik · Optionen. Ersetzt Gruppenfenster, Chronikfenster und
  Einstellungsfenster. Feste Größe, verschiebbar, Position wird gemerkt.
- **Gruppe-Reiter:** eine Zeile je Spieler, in der 5er-Gruppe wie im Raid: Rolle, Name, Vorgeschichte, Sprache,
  Sterne, Notiz, Marken. Sortiert nach Tank, Heiler, Schaden; viele Spieler scrollen.
- **Marken-Knopf:** zeigt gesetzte Markierungen, Klick öffnet die Auswahl (gute nur passend zur Rolle).
- **Profil schmaler**, Markierungen umbrechen. Knopf „Testgruß“ wieder entfernt. Überschriften-Linien laufen nicht
  mehr durch Hinweistexte.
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
