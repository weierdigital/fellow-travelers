# Releasing

The ground rules for every update, so releases stay clean and boring.

## Where things live

| What | Where |
|---|---|
| Source | `addon/Weggefaehrten/` (folder name and SavedVariables stay `Weggefaehrten` forever) |
| GitHub | https://github.com/weierdigital/fellow-travelers (branch `main`) |
| CurseForge | project ID **1842910**, game version **WoW Forever 1.60.1** |
| Upload automation | `.github/workflows/release.yml`, runs on tags `v*` |
| Secrets (GitHub > Settings > Secrets and variables > Actions) | secret `CF_API_TOKEN`; variable `CF_PROJECT_ID` = `1842910`. The game version is found by `tools/cf_upload.py` from the TOC (Interface 16001 = 1.60.1, type *WoW Forever*, ID 17053); every push shows it as a notice in the *Tests* run. Never type a game version ID by hand (17314 is Retail 12.1.7). |
| Store page text, logo, images | `docs/curseforge/` (images at most 849 px wide; `social-preview.png` is the GitHub link preview, uploaded under Settings > General) |

## Version numbers

`MAJOR.MINOR.PATCH`, the same in three places: `## Version` in the TOC, the `## x.y.z` heading in `CHANGELOG.md`
and the git tag `vx.y.z`. The release workflow refuses a tag that does not match the TOC.

- **PATCH** (0.8.1 > 0.8.2): bug fixes only.
- **MINOR** (0.8 > 0.9): new features or changed behavior.
- **MAJOR** (0.x > 1.0): when it is ready for everyone; later for breaking changes to saved data.

## Every release, in this order

1. **Work on `main`**, small commits. Tests stay green: `.venv/Scripts/python -m pytest -q tests`.
2. **Check in game** with `/reload` (the addon folder is a junction to this repo). Look at every changed window.
3. **CHANGELOG.md**: a new section at the top, in **English**, written for players (what they notice, not code).
4. **TOC**: raise `## Version`.
5. **Build check**: `.venv/Scripts/python tools/build.py` (also checks that every Lua file is in the TOC).
6. **Commit** ("Fellow Travelers x.y.z: …") and **push** `main`. Wait for the *Tests* workflow to be green.
7. **Tag and push the tag**: `git tag vx.y.z` then `git push origin vx.y.z`.
8. The *Release* workflow tests, builds `dist/Weggefaehrten-x.y.z.zip`, creates a GitHub release with the changelog
   section and uploads the file to CurseForge as **release**.
9. **Verify**: GitHub > Actions (green), GitHub > Releases (zip attached), CurseForge > Files (new file, flavor
   **Forever**, game version 1.60.1, not Retail). Never upload the same version by hand as well.

## If something goes wrong

- Workflow failed before the upload: fix, commit, delete the tag (`git tag -d vx.y.z`,
  `git push origin :refs/tags/vx.y.z`) and tag again.
- Bad file already on CurseForge: do not delete history. Fix it and release the next PATCH version.
- Token expired: create a new one on CurseForge (Account > API Tokens) and replace the `CF_API_TOKEN` secret.

## Rules that always apply

- **Docs on GitHub are in English** (README, CHANGELOG, docs/). `CLAUDE.md` stays German (working notes).
- **Interface texts**: English in code via `L["..."]`, every text also in `L_deDE.lua` and `L_frFR.lua`
  (a test checks this).
- **Keep it simple**: new features are off or quiet by default. Nothing pops up, whispers or plays a sound for a
  new user unless it clearly helps.
- **Privacy**: no data leaves the player's computer. Screenshots use `/wf demo` and never show real player names.
- **Never write SavedVariables while WoW is running.**
