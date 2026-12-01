# Roadmap

Fellow Travelers does one thing: help you remember who you enjoy playing with. Everything else is out of scope.
Keep it simple: a new user installs it, plays, and can rate people without being flooded by windows or messages.

## Milestone 0.9.0 – Quiet by default, friends and guild

### Concept

**Your circle (guild members, WoW friends, Battle.net friends)**
- You already know them, and you play with them often. Rating them after every dungeon would be rating spam.
- They are **left out** of the Group tab, the after-dungeon count, the group check, join sounds, warnings,
  reunion lines and the meeting log.
- You can still rate them any time by hand (right-click > Rate); their rating shows like everyone else's.
- One option brings them back into the Group tab: *Also rate guild members and friends* (off).

**Alts (twinks)**
- WoW does not tell you which characters belong to the same account. There is one exception: when a
  **Battle.net friend** is online, the game reveals their BattleTag for that character.
- So alts are linked **automatically, only for Battle.net friends**: tooltip and profile show
  "Same player: …". Ratings stay per character. No manual linking (keep it simple).

**Simple defaults, gentle introduction**
- No window pops up after a dungeon by default. Instead, a short chat tip the first three times.
- One-time tips: a welcome line on first login, a tip after the first dungeon, a tip after the first rating.
- Nothing pops up unless the player turns it on. Since 0.10 the addon never whispers or ignores anyone.

### To-dos

- [x] Detect the circle per group member: guild (`UnitIsInMyGuild`), WoW friend (`C_FriendList.IsFriend`),
      Battle.net friend (`C_BattleNet.GetAccountInfoByGUID`)
- [x] Leave the circle out of Group tab, counts, group check, sounds, warnings, reunion, meeting log
- [x] Option *Also rate guild members and friends* (off)
- [x] Store the BattleTag of Battle.net friends' characters; show alts in tooltip and profile
- [x] Defaults: no auto window after dungeons
- [x] One-time tips (welcome, first dungeon, first rating)
- [x] Documentation in English (README, roadmap, releasing guide)
- [x] Release via tag, automatic upload to CurseForge

## Milestone 0.10.0 – One thing, done well

- Removed the raven (whispers, styles, whisper language, auto-ignore) and the raid-leader heads-up:
  the addon never talks to other players.
- Four join notices merged into one option; meeting log and 90-day cleanup always on.
- Options down to 6 checkboxes.

## Done before 0.9.0

- One main window (Group, Chronicle, Options), compact rows, profile window, minimap button
- English, German and French interface
- Group finder stars, tooltips and color marks (also *LFG - How It Should Be*), stars in chat
- Earlier groups (24 h), "left early" hint, vote-kick tag, export/import, example data

## Compared with similar addons (Nov 2026)

Closest: Kehet's Fellowship, SquadRank, McAwesome Reviews, PugCheck, Worth Remembering, GroupNotes,
Dossier Forever. What sets Fellow Travelers apart: a chronicle per meeting, group finder marks (also in
*LFG - How It Should Be*), guild and friends left out automatically, three interface languages, quiet defaults.

## Later (ideas, not promised)

- Classic Era / MoP Classic builds (check menu API and group finder there)

## Deliberately not

- No data sharing between players, no online database, no community ratings
- No messages to other players (whispers, raid warnings, auto-ignore): removed in 0.10
- No libraries (Ace3 etc.) as long as it works without
- No performance grading (DPS meters, role scores): it is about people, not numbers
