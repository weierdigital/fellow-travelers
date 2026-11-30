<p align="center"><img src="docs/curseforge/logo.png" width="160" alt="Fellow Travelers logo"></p>

<h1 align="center">Fellow Travelers</h1>

<p align="center"><b>Remember who you enjoy playing with, and who you'd rather not.</b></p>

<p align="center">
  <a href="https://github.com/weierdigital/fellow-travelers/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/weierdigital/fellow-travelers"></a>
  <a href="https://github.com/weierdigital/fellow-travelers/actions/workflows/ci.yml"><img alt="Tests" src="https://github.com/weierdigital/fellow-travelers/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="WoW: Forever" src="https://img.shields.io/badge/WoW-Forever%201.60.1-blue">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-green"></a>
</p>

A World of Warcraft addon for **WoW: Forever**. Rate the people you group with: 1 to 5 stars, a few tags like
"Friendly / helpful" or "AFK", and a private note. Fellow Travelers shows it wherever you meet players again: in
tooltips, in chat, in the group finder and the moment someone joins your group. Everything stays on your computer.

![Group tab](docs/screenshots/group-tab.png)

Download: [CurseForge](https://www.curseforge.com/wow/addons/fellow-travelers) or the
[latest release](https://github.com/weierdigital/fellow-travelers/releases) here on GitHub.

## Screenshots

| Chronicle | Profile |
|---|---|
| ![Chronicle](docs/screenshots/chronicle.png) | ![Profile](docs/screenshots/profile.png) |
| **Tooltip** | **Chat** |
| ![Tooltip](docs/screenshots/tooltip.png) | ![Chat](docs/screenshots/chat.png) |

## Features

- **Rate your group** in one window: one line per player with stars, tags and note. Only people who were really
  there (5 minutes or a boss together); skipped groups stay available for 24 hours.
- **Right-click a player > Rate** opens a profile with portrait, rating, whisper language and full history.
  **Right-click yourself > Rate group.**
- **Chronicle:** every meeting and rating with date, dungeon, level and role. Search, filters, sorting.
- **Group finder:** stars and color marks (green: favorite, red: someone you avoid), also in
  *LFG - How It Should Be*. Stars in chat.
- **Group check, reunion and warning** when known players join, with a sound only you hear.
- **Guild and friends are left out** of rating and notices, so you are not asked to rate the people you play with
  every day. Alts of Battle.net friends are recognized automatically.
- **Optional raven:** a short friendly whisper after a 5-star rating, in English, German or French, in a relaxed,
  roleplay or competitive style. Off by default, never in raids.
- **Export / import** as text. English, German and French interface.

## Quiet by default

After installing, nothing pops up and nothing is sent. You get a welcome line, a short tip after your first
dungeons and one after your first rating. Everything else (window after every dungeon, raven, raid-leader
heads-up) is opt-in under Options.

## Commands

| Command | What it does |
|---|---|
| `/wf` | open the main window (also: minimap button) |
| `/wf group` | rate your current or last group |
| `/wf <name>` | find a player |
| `/wf rate <name> <1-5> [note]` | rate by command |
| `/wf check` | who do you know in this group? |
| `/wf options` | options (also Esc > Options > AddOns) |
| `/wf export` / `/wf import` | back up / restore |
| `/wf demo` | example data for a look around (nothing is saved) |

## FAQ

**Can others see my ratings?** No. Everything stays in your SavedVariables. No sync, no online database.

**What does the raven write?** Short, casual lines. At 1 star nothing about the person and no stars, only a polite
goodbye. `/wf greet` shows examples. Off by default.

**Supported clients:** built and tested for WoW: Forever (Interface 16001).

## For addon authors

`WeggefaehrtenAPI.GetRating("Name-Realm")` returns `stars, label, note, verdict` (`avoid`, `fav`, `known` or nil).
Read-only.

## Development

- Code: `addon/Weggefaehrten/` (load order = TOC). Agent and project rules: `CLAUDE.md` (German).
- Tests (Lua 5.1 via lupa with a stubbed WoW API):
  `py -3.12 -m venv .venv`, `.venv/Scripts/python -m pip install -r requirements-dev.txt`,
  `.venv/Scripts/python -m pytest -q tests`
- Releasing: see [docs/RELEASING.md](docs/RELEASING.md). Plans: [docs/ROADMAP.md](docs/ROADMAP.md).

License: MIT, see `LICENSE`.

---

## Deutsch

**Merk dir, mit wem du gerne spielst und mit wem lieber nicht.** Bewerte Mitspieler mit 1 bis 5 Sternen,
Markierungen und einer Notiz. Sichtbar im Tooltip, im Chat, im Gruppenfinder und sobald jemand in deine Gruppe
kommt. Im deutschen Spiel heißt das Addon „Weggefährten“, die Oberfläche ist dann deutsch.
