# Changelog

## 0.10.0

Fellow Travelers now does exactly one thing: remember who you enjoy playing with. It never sends anything.

- **Removed the raven:** no more whispers after a rating, no reunion whispers, no whisper styles, no automatic
  ignore list. With it goes the whisper language per player (group column and profile section).
- **Removed the raid-leader heads-up** popup.
- **One notice option instead of four:** *Tell me who I know when a group forms or someone joins* covers the group
  check, the warning at 1-2 stars, the reunion line and the sound. Still only for you, on by default.
- Meetings are always written into the chronicle, and unrated players without contact for 90 days are always
  removed (rated players stay forever). Both options are gone.
- Options now fit on one page: 6 checkboxes, language and data.
- `/wf greet` is gone. Existing data (including stored languages) is kept and still exported.

## 0.9.3

- **Simpler windows:** the whisper language (group rows and profile) only shows when the raven is turned on.
  Without it, the profile history moves up.
- **Options** are grouped into *Basics*, *More* and *Raven*.
- The tag *Vote-kicked* is no longer offered as a button; the addon sets it by itself (you can still remove it).
- Chronicle: *Delete player* is now a small link instead of a big button next to *Profile / Rate*.
- Group tab: the column *before* is now called *History*.

## 0.9.2

- The CurseForge files for 0.9.0 and 0.9.1 were tagged for Retail by mistake. This version is the same addon,
  correctly tagged for **WoW: Forever 1.60.1**, so the CurseForge app offers it to Forever players.

## 0.9.1

- Fix: a wipe no longer counts as the end of a dungeon. Releasing your spirit to the graveyard outside used to open
  the rating window; now nothing pops up during the corpse run.
- The rating window (if enabled) now comes when the dungeon is completed, when you leave it alive, or when you
  leave the group.
- Internal cleanup of unused code.

## 0.9.0

- **Guild and friends are left out:** guild members, WoW friends and Battle.net friends no longer show up for rating
  in the Group tab, and they trigger no sounds, warnings, reunion lines, raven whispers or chronicle entries. You can
  still rate them by right-click. Option: *Also rate guild members and friends in the group tab*.
- **Alts of Battle.net friends** are recognized automatically: tooltip and profile show "same player: …".
- **Quiet by default:** no window pops up after a dungeon any more; instead a short chat tip the first three times.
  Turn the window back on under Options. The raid-leader heads-up is now off by default.
- **Gentle start:** one-time tips after the first dungeon and the first rating.
- Documentation on GitHub is now in English.

## 0.8.1

- Fix: the tooltip in Blizzard's group finder now also finds rated leaders whose character was already known by
  GUID (before, it often showed nothing).

## 0.8.0

- **Only people who were really there:** group mates can be rated after 5 minutes together or after a boss you
  killed together. Players you already rated stay visible.
- **Earlier groups (24 h):** "Not now" no longer loses anything. The Group tab has a picker with your recent groups
  and how many you rated; it survives /reload.
- **Left early:** anyone who leaves a dungeon halfway is marked in the Group tab and the Tags button suggests
  "Leaver?". Nothing is set automatically.
- **Color marks in the group finder:** green (a favorite is in the group), red (someone you avoid), blue (someone you
  know). Works in Blizzard's group finder and in "LFG - How It Should Be" (groups, players looking for a group,
  whispers to you).
- **API for other addons:** `WeggefaehrtenAPI.GetRating("Name-Realm")` returns stars, label, note and verdict.
- Options in two columns with wrapping text. Chronicle: sort button moved, header no longer overlaps. Names from your
  own realm no longer end in "-".

## 0.7.0

- **Language "Unknown"** is the default for new players; the raven then whispers in English.
- **Dropdowns instead of click-through:** whisper language (group row and profile), raven style and addon language.
- **Minimap button** on the edge of the minimap with a group icon: left-click opens, right-click options, drag to
  move. Can be hidden in the options.

## 0.6.0

- **New name:** "Fellow Travelers" (German clients still show "Weggefährten"). Folder and saved data stay the same.
- **English first**, plus German and French. Options > Addon language: Automatic (game language), English,
  Deutsch, Français. Applies after /reload.
- **Raven styles:** Relaxed, Roleplay or Competitive, each in English, German and French (`/wf greet en rp`).
- **Sound** when someone you rated joins (only you hear it) instead of a big on-screen text.
- **Raid:** when someone with 1-2 stars joins, a popup asks whether to whisper the raid leader a short heads-up.
  You see the text first; nothing is sent without your click.
- **Vote-kick:** vote-kicked players get the tag "Vote-kicked", the reason becomes the note.
- **Chronicle:** search also finds notes, tags, class and dungeon; sort by recent, stars, name or meetings.
- **Export/Import** as text (`/wf export`, `/wf import`): back up or move your data, nothing is deleted.
- **Example data** (`/wf demo`) for screenshots: kept in memory only, never saved, no whispers.
- `/wf rate <name> <1-5> [note]`, a short welcome line on first start, English slash commands.

## 0.5.0

- **One main window** with tabs: Group, Chronicle, Options.
- **Group tab:** one line per player (role, name, history, language, stars, note, tags), sorted by role, scrolls.
- **Quiet by default:** raven whispers, auto-ignore and reunion whispers are off until you turn them on.
- **"LFG - How It Should Be":** your ratings of the leader and members in its group list tooltip.

## 0.4.0

- **Profile window** like the character frame: portrait, rating, whisper language and the full history.
- **Language per player** (English, German, French) for the raven's whispers, kept for every meeting.
- **Right-click yourself:** rate your group or raid. Compact raid view. No automatic whispers in raids.

## 0.3.0

- Rate the whole group in one window after a dungeon, chronicle filters, group check, reunion notice,
  the raven (short whisper after rating), settings in the game menu.

## 0.2.0

- Group finder stars and tooltip, stars in chat, invite notices, self test.

## 0.1.0

- First version: stars, tags and notes as a chronicle per player.
