# Fellow Travelers

**Remember who you enjoy playing with, and who you'd rather not.**

Rate the people you group with: 1 to 5 stars, a few tags like "Friendly / helpful" or "AFK", and a private note.
Fellow Travelers shows it wherever you meet players again: in tooltips, in chat, in the group finder and the moment
someone joins your group. Everything stays on your computer.

![Group tab](../screenshots/group-tab.png)

## Why it's different

- **A chronicle, not just a score.** Every meeting and rating is kept with date, dungeon, level and role, even
  after a player renames.
- **Right where you decide.** Stars and color marks in the group finder (green: a favorite is in this group,
  red: someone you avoid), also in *LFG - How It Should Be*.
- **Made for people, not for meters.** It's about friendliness and teamwork, not DPS.
- **Quiet by default.** No pop-ups, nothing is sent to anyone unless you turn it on.
- **Your guild and friends are left out.** No rating spam for the people you play with every day;
  alts of Battle.net friends are recognized.

## Features

- **Rate your group after a dungeon** in one window: one line per player, stars, tags, note. Only people who
  were really there (5 minutes or a boss together). Skipped groups stay available for 24 hours.
- **Right-click a player** > Rate: profile with portrait, rating, whisper language and full history.
  **Right-click yourself** > Rate group or raid.
- **Group check:** when a group forms, one line tells you who you know.
- **Reunion and warning:** a sound and a chat line when a favorite or someone you avoid joins. In a raid you can
  send the raid leader a short heads-up, always with a confirmation first.
- **Left early and vote-kicks:** players who leave mid-dungeon are marked so you can decide; vote-kicked players
  get a tag automatically.
- **Stars in chat** in front of rated players, also in the LFG channels.
- **Optional raven:** a short, friendly whisper after a 5-star rating, in the player's language (English, German,
  French) and your style (Relaxed, Roleplay, Competitive). Never in raids.
- **Chronicle** with search (name, note, tag, class, dungeon), filters and sorting.
- **Export / Import** as text to back up or move your data.
- English, German and French interface.

## Screenshots

| | |
|---|---|
| ![Chronicle](../screenshots/chronicle.png) | ![Profile](../screenshots/profile.png) |
| ![Tooltip](../screenshots/tooltip.png) | ![Chat](../screenshots/chat.png) |
| ![Options](../screenshots/options.png) | |

## Commands

| Command | What it does |
|---|---|
| `/wf` | open the main window |
| `/wf group` | rate your current or last group |
| `/wf <name>` | find a player |
| `/wf rate <name> <1-5> [note]` | rate by command |
| `/wf check` | who do you know in this group? |
| `/wf options` | options |
| `/wf export` / `/wf import` | back up / restore |

## Privacy

No data leaves your computer. No sync, no online database, no hidden messages to other players. Whispers only go
out if you enable the raven or confirm a heads-up to your raid leader.

## For addon authors

`WeggefaehrtenAPI.GetRating("Name-Realm")` returns `stars, label, note, verdict` (`avoid`, `fav`, `known` or nil).

---

## Deutsch

**Merk dir, mit wem du gerne spielst und mit wem lieber nicht.** Bewerte Mitspieler mit 1 bis 5 Sternen,
Markierungen und einer Notiz. Sichtbar im Tooltip, im Chat, im Gruppenfinder und sobald jemand in deine Gruppe
kommt. Oberfläche auf Deutsch, Englisch und Französisch; im deutschen Spiel heißt das Addon „Weggefährten“.
