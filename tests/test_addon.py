"""Verhalten des Addons: Identität, Chronik, Menü, Tooltip, Gruppenfinder, Gruppe, Fenster."""
import re

from conftest import FORBIDDEN, Addon, lua_sources

PARTY_A = "{ name = 'Brakk', guid = 'Player-1-000000B1', class = 'WARRIOR', level = 22, role = 'TANK' }"
PARTY_B = "{ name = 'Lia', realm = 'Mirage Raceway', guid = 'Player-2-000000C2', class = 'PRIEST', level = 23, role = 'HEALER' }"


def players(a):
    return a.run("local n = 0 for _ in pairs(ns.db.players) do n = n + 1 end return n")


def test_loads_and_creates_db(addon):
    assert addon.run("return ns.db ~= nil and ns.db.version == 1")
    assert addon.g.SlashCmdList.WEGGEFAEHRTEN is not None
    assert addon.g._menus.MENU_UNIT_PARTY is not None


def test_no_glyphs_the_wow_font_cannot_show():
    for name, src in lua_sources().items():
        code = "\n".join(line for line in src.splitlines() if not line.lstrip().startswith("--"))
        assert not FORBIDDEN.search(code), name


OWN_GLOBALS = {"WeggefaehrtenDB", "SLASH_WEGGEFAEHRTEN1", "SLASH_WEGGEFAEHRTEN2", "Weggefaehrten_OnCompartmentClick",
               "Weggefaehrten_OnCompartmentEnter", "Weggefaehrten_OnCompartmentLeave", "WeggefaehrtenAPI"}


def test_never_overwrites_blizzard_globals(addon):
    """Globale Variablen von Blizzard neu zuweisen verseucht deren Code (Taint) und WoW blockt das Addon,
    z. B. bei der Gruppeneinladung. Erlaubt sind nur eigene Namen."""
    # alles einmal durchlaufen, damit auch Schreibzugriffe zur Laufzeit auffallen
    addon.run(f"_units.party1 = {PARTY_A}")
    addon.run("ns:RateInfo(ns:UnitInfo('party1'), { stars = 1 }) ns:OpenChronik(ns:Find('Brakk-Everlook')) "
              "ns:OpenEditor(ns:UnitInfo('party1')) ns:SelfTest()")
    addon.g.SlashCmdList.WEGGEFAEHRTEN("diag")
    addon.fire("PARTY_INVITE_REQUEST", "Brakk")
    written = set(addon.run("local o = {} for k in pairs(_globalWrites) do o[#o+1] = k end return o").values())
    assert written <= OWN_GLOBALS, written - OWN_GLOBALS


def test_blocked_actions_are_recorded(addon):
    addon.fire("ADDON_ACTION_BLOCKED", "Weggefaehrten", "AcceptGroup()")
    addon.fire("ADDON_ACTION_BLOCKED", "AnderesAddon", "CastSpell()")
    blocked = addon.run("return ns.db.blocked")
    assert len(blocked) == 1 and blocked[1].func == "AcceptGroup()"
    addon.g.SlashCmdList.WEGGEFAEHRTEN("test")
    assert any("blocked action" in m and "AcceptGroup" in m for m in addon.printed())


def test_full_name_normalizes_realm(addon):
    assert addon.run("return (ns.FullName('Lia', 'Mirage Raceway'))") == "Lia-MirageRaceway"
    assert addon.run("return (ns.FullName('Lia-Mirage Raceway'))") == "Lia-MirageRaceway"
    assert addon.run("return (ns.FullName('Brakk'))") == "Brakk-Everlook"
    assert addon.run("return ns.ShortName('Brakk-Everlook')") == "Brakk"


def test_rating_from_unit_stores_level_role_and_context(addon):
    addon.run(f"_units.party1 = {PARTY_A}")
    addon.run("ns:RateInfo(ns:UnitInfo('party1'), { stars = 2 })")
    e = addon.run("local p = ns:Find('Brakk-Everlook') return p.entries[1]")
    assert (e.kind, e.stars, e.lvl, e.role, e.me, e.myLvl, e.zone) == ("r", 2, 22, "TANK", "Thalor", 30, "Sturmwind")
    assert addon.run("return ns:Find(nil, 'Player-1-000000B1').name") == "Brakk-Everlook"


def test_second_rating_soon_changes_entry_later_adds_new(addon):
    addon.run(f"_units.party1 = {PARTY_A}")
    addon.run("ns:RateInfo(ns:UnitInfo('party1'), { stars = 3 })")
    addon.run("_now = _now + 60 ns:RateInfo(ns:UnitInfo('party1'), { stars = 1, toggleTag = 'ninja' })")
    assert addon.run("return #ns:Find('Brakk-Everlook').entries") == 1
    assert addon.run("local e = ns:Find('Brakk-Everlook').entries[1] return e.stars == 1 and e.tags.ninja")
    addon.run("_now = _now + 7200 _units.party1.level = 30 ns:RateInfo(ns:UnitInfo('party1'), { stars = 4 })")
    assert addon.run("return #ns:Find('Brakk-Everlook').entries") == 2
    s = addon.run("return ns:Summary(ns:Find('Brakk-Everlook'))")
    assert (s.stars, s.ratings, s.avg) == (4, 2, 2.5)
    assert addon.run("return ns:Find('Brakk-Everlook').entries[2].lvl") == 30


def test_rename_keeps_history(addon):
    addon.run(f"_units.party1 = {PARTY_A}")
    addon.run("ns:RateInfo(ns:UnitInfo('party1'), { stars = 1 })")
    addon.run("_units.party1.name = 'Neuname' ns:Resolve(ns:UnitInfo('party1'))")
    p = addon.run("return ns:Find('Neuname-Everlook')")
    assert p is not None and p.old[1] == "Brakk-Everlook" and len(p.entries) == 1
    assert addon.run("return ns:Find('Brakk-Everlook')") is None
    assert players(addon) == 1


def test_name_seen_in_finder_merges_when_grouped(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Brakk' }), { stars = 1 })")  # nur Name bekannt (Gruppenfinder, Chat)
    addon.run(f"_units.party1 = {PARTY_A} ns:Resolve(ns:UnitInfo('party1'))")
    assert players(addon) == 1
    assert addon.run("return ns:Find('Brakk-Everlook').guid") == "Player-1-000000B1"


def test_reused_name_with_other_guid_is_a_new_player(addon):
    addon.run(f"_units.party1 = {PARTY_A} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 1 }})")
    addon.run("_units.party1.guid = 'Player-1-000000FF' _now = _now + 9999 ns:RateInfo(ns:UnitInfo('party1'), { stars = 5 })")
    assert players(addon) == 2
    assert addon.run("return ns:Summary(ns:Find('Brakk-Everlook', 'Player-1-000000FF')).stars") == 5
    assert addon.run("return ns:Summary(ns:Find(nil, 'Player-1-000000B1')).stars") == 1


def test_index_survives_reload():
    a = Addon()
    a.run(f"_units.party1 = {PARTY_B} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 5, note = '  super Heilerin ' }})")
    dump = a.run(
        "local function ser(v) if type(v) == 'table' then local o = {} for k, x in pairs(v) do "
        "o[#o+1] = '[' .. (type(k) == 'string' and string.format('%q', k) or k) .. ']=' .. ser(x) end "
        "return '{' .. table.concat(o, ',') .. '}' elseif type(v) == 'string' then return string.format('%q', v) "
        "else return tostring(v) end end return 'WeggefaehrtenDB = ' .. ser(WeggefaehrtenDB)"
    )
    b = Addon(saved=dump)
    p = b.run("return ns:Find('Lia-MirageRaceway')")
    assert p is not None and p.entries[1].note == "super Heilerin"
    assert b.run("return ns:Find(nil, 'Player-2-000000C2') ~= nil")


def test_secret_values_are_ignored(addon):
    addon.run(f"_units.party1 = {PARTY_A} _secret['Brakk'] = true")
    assert addon.run("return ns:UnitInfo('party1')") is None
    addon.run("ns:RateInfo({ name = 'Brakk' }, { stars = 2 })")
    assert players(addon) == 0
    assert any("nicht lesen" in m for m in addon.printed())


GP = "local gp for _, f in ipairs(_frames) do if rawget(f, 'auto') and rawget(f, 'pick') then gp = f end end "
EDITOR = "local ed for _, fr in ipairs(_frames) do if rawget(fr, 'isEditor') then ed = fr end end "


def open_from_menu(addon, context):
    menu = addon.run(f"local m = _NewMenu() _menus.MENU_UNIT_PLAYER(nil, m, {context}) return m")
    buttons = [i for i in menu["items"].values() if i.kind == "button"]
    assert len(buttons) == 1 and buttons[0].text.startswith("Bewerten")
    assert len(buttons[0]["items"]) == 0  # kein aufklappendes Untermenü
    buttons[0].a()
    return buttons[0]


def test_menu_is_one_button_and_window_saves_on_click(addon):
    addon.run(f"_units.target = {PARTY_A}")
    open_from_menu(addon, "{ unit = 'target' }")
    assert addon.run(EDITOR + "return ed:IsShown()")
    addon.run(EDITOR + "ed.stars.buttons[1]:Click() ed.chips[1]:Click()")  # 1 Stern, Ninja
    e = addon.run("return ns:Find('Brakk-Everlook').entries[1]")
    assert e.stars == 1 and e.tags.ninja and e.lvl == 22
    assert addon.run("return #ns:Find('Brakk-Everlook').entries") == 1  # sofort gespeichert, ein Eintrag
    # Notiz tippen und Enter: speichert und schließt
    addon.run(EDITOR + "ed.note:SetText('Rollt Need') "
                       "ed.note:GetScript('OnEnterPressed')(ed.note)")
    assert addon.run("return ns:LastRating(ns:Find('Brakk-Everlook')).note") == "Rollt Need"
    assert not addon.run(EDITOR + "return ed:IsShown()")
    # erneut öffnen: Stand ist vorbelegt, Stern zurücknehmen und Markierung weg lässt Notiz stehen
    menu_btn = open_from_menu(addon, "{ unit = 'target' }")
    assert "RaidTargetingIcon" in menu_btn.text
    assert addon.run(EDITOR + "return ed.stars.value == 1 and ed.chips[1].on and ed.note:GetText() == 'Rollt Need'")
    addon.run(EDITOR + "ed.stars.buttons[1]:Click() ed.chips[1]:Click() ed:Hide()")
    e = addon.run("return ns:LastRating(ns:Find('Brakk-Everlook'))")
    assert e.stars is None and e.tags is None and e.note == "Rollt Need"


def test_clearing_everything_leaves_no_empty_entry(addon):
    addon.run(f"_units.target = {PARTY_A}")
    open_from_menu(addon, "{ unit = 'target' }")
    addon.run(EDITOR + "ed.stars.buttons[3]:Click() ed.stars.buttons[3]:Click() ed:Hide()")
    assert addon.run("return #ns:Find('Brakk-Everlook').entries") == 0


def test_editor_remembers_position(addon):
    addon.run(f"_units.target = {PARTY_A}")
    open_from_menu(addon, "{ unit = 'target' }")
    addon.run(EDITOR + "ed.GetPoint = function() return 'TOPLEFT', UIParent, 'TOPLEFT', 40, -60 end "
                       "ed:GetScript('OnDragStop')(ed)")
    assert list(addon.run("return ns.db.options.editorPos").values()) == ["TOPLEFT", "TOPLEFT", 40, -60]


def test_menu_skips_self_and_works_with_chat_names(addon):
    menu = addon.run("local m = _NewMenu() _menus.MENU_UNIT_PLAYER(nil, m, { unit = 'player' }) return m")
    assert len(menu["items"]) == 0
    menu = addon.run("local m = _NewMenu() _menus.MENU_UNIT_FRIEND(nil, m, { name = 'Lia', server = 'Mirage Raceway' }) return m")
    [i for i in menu["items"].values() if i.kind == "button"][0].a()
    addon.run(EDITOR + "ed.stars.buttons[5]:Click()")
    assert addon.run("return ns:Summary(ns:Find('Lia-MirageRaceway')).stars") == 5


def test_unit_tooltip_shows_rating(addon):
    addon.run(f"_units.mouseover = {PARTY_A} ns:RateInfo(ns:UnitInfo('mouseover'), {{ stars = 1, toggleTag = 'ninja', note = 'Rollt Need auf alles' }})")
    tt = addon.run("local tt = _NewTooltip('mouseover') for _, fn in ipairs(_tooltipCalls) do fn(tt) end return tt")
    text = "\n".join(tt.lines.values())
    assert "Nie wieder" in text and "Ninja-Looter" in text and "Rollt Need" in text
    tt = addon.run("_units.mouseover2 = { name = 'Fremd', guid = 'Player-1-1' } local tt = _NewTooltip('mouseover2') "
                   "for _, fn in ipairs(_tooltipCalls) do fn(tt) end return tt")
    assert len(tt.lines) == 0


def build_browse(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Lia-MirageRaceway' }), { stars = 2 })")
    addon.run("_lfgResults[7] = { leaderName = 'Lia-MirageRaceway' } _lfgResults[8] = { leaderName = 'Fremd' } "
              "_lfgResults[9] = { leaderName = 'Lia-MirageRaceway' } "
              "_browse = _BuildBrowse({ { id = 7, text = 'Lia Mirage Raceway' }, { id = 8, text = 'Fremd' }, "
              "{ id = 9, text = 'Lia Mirage Raceway', viaData = true } })")


def test_classic_finder_list_gets_stars_once(addon):
    build_browse(addon)
    addon.run("ns.FinderPoll() ns.FinderPoll()")
    texts = [addon.run(f"return (_browse[{i}].Name or _browse[{i}]._regions[1]):GetText()") for i in (1, 2, 3)]
    assert texts[0].startswith("Lia Mirage Raceway  ") and texts[0].count("RaidTargetingIcon") == 1
    assert texts[1] == "Fremd"
    assert texts[2].count("RaidTargetingIcon") == 1  # resultID aus den Listendaten, Name über die Regionen
    assert addon.run("return ns.finder.entries") == 3


def test_classic_finder_tooltip(addon):
    build_browse(addon)
    # Maus über einem Kind des Eintrags (z. B. Rollen-Symbol): resultID wird über die Eltern gefunden
    addon.run("local c = CreateFrame() c._parent = _browse[1] GameTooltip:SetOwner(c) GameTooltip:AddLine('Lia') "
              "GameTooltip:Show()")
    lines = list(addon.run("return GameTooltip.lines").values())
    assert any("Schlecht" in line for line in lines) and any("Leiter Lia" in line for line in lines)
    n = len(lines)
    addon.run("GameTooltip:Show()")  # erneutes Show ohne Neuaufbau: nicht doppelt
    assert addon.run("return #GameTooltip.lines") == n
    # außerhalb des Gruppenfinders (z. B. Questliste mit Zahlen als Daten): nichts anhängen
    addon.run("local q = CreateFrame() q.resultID = 7 GameTooltip:SetOwner(q) GameTooltip:AddLine('Quest') GameTooltip:Show()")
    assert addon.run("return #GameTooltip.lines") == 1
    # Gruppenfinder geschlossen: nichts
    addon.run("LFGBrowseFrame:Hide() GameTooltip:SetOwner(_browse[1]) GameTooltip:AddLine('x') GameTooltip:Show()")
    assert addon.run("return #GameTooltip.lines") == 1


def test_diagnose_writes_structure(addon):
    build_browse(addon)
    addon.g.SlashCmdList.WEGGEFAEHRTEN("diag")
    diag = addon.run("return ns.db.diag")
    assert len(diag.entries) == 3 and "resultID=7" in list(diag.entries[1]["keys"].values())
    assert any(g.startswith("LFGBrowseFrame") for g in diag.globals.values())
    addon.run("GameTooltip:SetOwner(_browse[2]) GameTooltip:AddLine('Fremd') GameTooltip:Show()")
    assert len(addon.run("return ns.db.diag.tooltips")) == 1


def test_join_warning_and_meetings(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Brakk' }), { stars = 1, toggleTag = 'afk' })")
    addon.run(f"_now = _now + 9999 _setGroup({{ {PARTY_A}, {PARTY_B} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    warnings = [m for m in addon.printed() if "Achtung" in m]
    assert len(warnings) == 1 and "Brakk" in warnings[0] and "AFK" in warnings[0]
    addon.fire("GROUP_ROSTER_UPDATE")  # nicht doppelt warnen oder zählen
    assert len([m for m in addon.printed() if "Achtung" in m]) == 1
    assert addon.run("return ns:Summary(ns:Find('Lia-MirageRaceway')).meetings") == 1
    # Teleport in den Dungeon: Treffen bekommen den Dungeonnamen
    addon.run("_instance = { true, 'party', 'Die Todesminen' }")
    addon.fire("PLAYER_ENTERING_WORLD")
    assert addon.run("local p = ns:Find('Lia-MirageRaceway') return p.entries[#p.entries].zone") == "Die Todesminen"


def test_after_dungeon_window_includes_leavers_and_saves(addon):
    addon.run("ns:SetOpt('afterDungeon', true)")  # ab Werk aus
    addon.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }}) _instance = {{ true, 'party', 'Die Todesminen' }}")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.fire("PLAYER_ENTERING_WORLD")
    addon.run(f"_setGroup({{ {PARTY_B} }})")  # Brakk geht vorzeitig
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.fire("LFG_COMPLETION_REWARD")
    addon.run("_runTimers()")
    rows = addon.run("local out = {} for _, f in ipairs(_frames) do if rawget(f, 'groupRow') then out[#out+1] = f end end return out")
    shown = [r for r in rows.values() if r._shown and r.info]
    assert len(shown) == 2
    brakk = [r for r in shown if r.info.name == "Brakk"][0]
    lia = [r for r in shown if r.info.name == "Lia"][0]
    brakk.stars.buttons[1].Click(brakk.stars.buttons[1])
    lia.stars.buttons[5].Click(lia.stars.buttons[5])
    lia.note.SetText(lia.note, "Top Heilerin")
    addon.run("ns:SaveGroupRating()")
    assert addon.run("return ns:Summary(ns:Find('Brakk-Everlook')).stars") == 1
    assert addon.run("return ns:LastRating(ns:Find('Brakk-Everlook')).zone") == "Die Todesminen"
    assert addon.run("return ns:LastRating(ns:Find('Lia-MirageRaceway')).note") == "Top Heilerin"
    # zweites Mal nicht automatisch fragen
    n = len(addon.printed())
    addon.fire("LFG_COMPLETION_REWARD")
    addon.run("_runTimers()")
    assert len(addon.printed()) == n


def test_after_dungeon_respects_option(addon):
    addon.run(f"ns:SetOpt('afterDungeon', false) _setGroup({{ {PARTY_A} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.fire("LFG_COMPLETION_REWARD")
    addon.run("_runTimers()")
    rows = addon.run("local n = 0 for _, f in ipairs(_frames) do if rawget(f, 'groupRow') then n = n + 1 end end return n")
    assert rows == 0


def test_editor_save_and_chronik(addon):
    addon.run(f"_units.party1 = {PARTY_A} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 3 }})")
    addon.run("_now = _now + 7200 ns:OpenEditor(nil, ns:Find('Brakk-Everlook'))")
    # zwei Stunden später: neuer Eintrag statt Überschreiben
    addon.run(EDITOR + "ed.stars.buttons[2]:Click() ed.chips[2]:Click() ed.note:SetText('Ständig weg') "
                       "ed:Hide()")
    p = addon.run("return ns:Find('Brakk-Everlook')")
    assert len(p.entries) == 2
    e = p.entries[2]
    assert e.stars == 2 and e.tags.afk and e.note == "Ständig weg"
    # Chronik zeigt den Spieler mit Zeitleiste
    addon.run("ns:OpenChronik(ns:Find('Brakk-Everlook'))")
    text = "\n".join(timeline(addon))
    assert "Ständig weg" in text and "Durchschnitt" in text and "Level 22" in text
    assert text.index("Ständig weg") < text.index("Durchschnitt")  # neueste oben


CHRONIK = "local ch for _, fr in ipairs(_frames) do if rawget(fr, 'entryRows') then ch = fr end end "


def timeline(addon):
    rows = addon.run(CHRONIK + "local out = {} for _, r in ipairs(ch.entryRows) do "
                               "if r:IsShown() then out[#out+1] = r.text:GetText() end end return out")
    return list(rows.values())


def test_edit_and_delete_single_entries(addon):
    addon.run(f"_units.party1 = {PARTY_A} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 5 }})")  # Fehlklick
    addon.run("_now = _now + 7200 ns:RateInfo(ns:UnitInfo('party1'), { stars = 4 })")
    addon.run("ns:OpenChronik(ns:Find('Brakk-Everlook'))")
    assert len(timeline(addon)) == 2
    # älteren Eintrag (unten) bearbeiten: wird zu 1 Stern, Datum bleibt
    addon.run(CHRONIK + "ch.entryRows[2].edit:Click()")
    assert "bearbeitet den Eintrag" in addon.run(EDITOR + "return ed.status:GetText()")
    addon.run(EDITOR + "ed.stars.buttons[1]:Click() ed:Hide()")
    p = addon.run("return ns:Find('Brakk-Everlook')")
    assert (p.entries[1].stars, p.entries[1].t, p.entries[2].stars, len(p.entries)) == (1, 1800000000, 4, 2)
    # neuesten Eintrag löschen (mit Rückfrage)
    addon.run(CHRONIK + "ch.entryRows[1].del:Click()")
    assert addon.g._popups[1].name == "WEGGEFAEHRTEN_DELETE_ENTRY"
    addon.run("StaticPopupDialogs.WEGGEFAEHRTEN_DELETE_ENTRY.OnAccept(nil, _popups[1].data)")
    assert addon.run("return #ns:Find('Brakk-Everlook').entries") == 1
    assert len(timeline(addon)) == 1
    assert addon.run("return ns:Summary(ns:Find('Brakk-Everlook')).stars") == 1


def test_meetings_bundle_per_day_and_dungeon(addon):
    def run_dungeon(name):
        addon.run(f"_instance = {{ false, 'none', nil }} _setGroup({{ {PARTY_A} }})")
        addon.fire("GROUP_ROSTER_UPDATE")
        addon.run(f"_instance = {{ true, 'party', '{name}' }}")
        addon.fire("PLAYER_ENTERING_WORLD")
        addon.run("_setGroup({})")
        addon.fire("GROUP_ROSTER_UPDATE")

    run_dungeon("Die Todesminen")
    addon.run("_now = _now + 3600")
    run_dungeon("Die Todesminen")
    entries = list(addon.run("return ns:Find('Brakk-Everlook').entries").values())
    assert len(entries) == 1 and entries[0].n == 2 and entries[0].zone == "Die Todesminen"
    run_dungeon("Der Blutkessel")
    addon.run("_now = _now + 86400")
    run_dungeon("Die Todesminen")
    assert addon.run("return #ns:Find('Brakk-Everlook').entries") == 3
    assert addon.run("return ns:Summary(ns:Find('Brakk-Everlook')).meetings") == 4


def test_prune_removes_only_old_unrated():
    a = Addon()
    a.run("ns:AddMeeting(ns:Resolve({ name = 'Alt' }), {}) "
          "ns:Rate(ns:Resolve({ name = 'Bewertet' }), { stars = 1 }) "
          "ns:Rate(ns:Resolve({ name = 'NurNotiz' }), { note = 'kennt den Weg' })")
    a.run("_now = _now + 91 * 86400 ns:AddMeeting(ns:Resolve({ name = 'Neu' }), {})")
    assert a.run("return ns:Prune()") == 1
    names = sorted(p.name for p in a.run("return ns.db.players").values())
    assert names == ["Bewertet-Everlook", "Neu-Everlook", "NurNotiz-Everlook"]
    assert a.run("return ns:Prune(0)") == 0


def test_prune_runs_on_load():
    a = Addon(saved="WeggefaehrtenDB = { players = { [1] = { id = 1, name = 'Alt-Everlook', last = 1, "
                    "entries = { { t = 1, kind = 'm' } } } }, nextId = 2 }")
    assert a.run("return ns:Find('Alt-Everlook')") is None


def test_chat_shows_badge_for_rated_players(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Brakk' }), { stars = 1 })")
    out = addon.run("return _chatFilters.CHAT_MSG_CHANNEL(nil, 'CHAT_MSG_CHANNEL', 'LFM Todesminen', 'Brakk-Everlook', 'x', 'y')")
    assert out[0] is False and "RaidTargetingIcon" in out[1] and out[1].endswith("LFM Todesminen")
    assert out[2] == "Brakk-Everlook" and out[3] == "x" and out[4] == "y"
    assert addon.run("return _chatFilters.CHAT_MSG_SAY(nil, 'CHAT_MSG_SAY', 'hallo', 'Fremd-Everlook')") is False
    addon.run("_secret['geheim'] = true")
    assert addon.run("return _chatFilters.CHAT_MSG_SAY(nil, 'CHAT_MSG_SAY', 'geheim', 'Brakk-Everlook')") is False
    addon.run("ns:SetOpt('chatStars', false)")
    assert addon.run("return _chatFilters.CHAT_MSG_SAY(nil, 'CHAT_MSG_SAY', 'hallo', 'Brakk-Everlook')") is False


def test_invites_show_rating(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Brakk' }), { stars = 1, toggleTag = 'ninja' }) "
              "ns:Rate(ns:Resolve({ name = 'Lia-MirageRaceway' }), { stars = 5 })")
    addon.fire("PARTY_INVITE_REQUEST", "Brakk")
    addon.run("_lfgResults[9] = { leaderName = 'Lia-MirageRaceway' }")
    addon.fire("LFG_LIST_APPLICATION_STATUS_UPDATED", 9, "invited", "applied")
    addon.fire("PARTY_INVITE_REQUEST", "Unbekannt")
    msgs = [m for m in addon.printed() if "inladung" in m]
    assert len(msgs) == 2
    assert "Gruppeneinladung" in msgs[0] and "Brakk" in msgs[0] and "Ninja-Looter" in msgs[0]
    assert "Gruppenfinder" in msgs[1] and "Sehr gut" in msgs[1]


def test_selftest_reports_hooks(addon):
    addon.g.SlashCmdList.WEGGEFAEHRTEN("test")
    text = "\n".join(addon.printed())
    assert "OK|r      Right-click menu" in text
    assert "missing|r Group finder found" in text  # noch nicht geöffnet
    assert "OK|r      Stars in chat" in text
    assert "0 players" in text


def test_selftest_with_classic_finder(addon):
    build_browse(addon)
    addon.g.SlashCmdList.WEGGEFAEHRTEN("test")
    text = "\n".join(addon.printed())
    for ok in ("Group finder found (Classic)", "Group finder: tooltip hooked",
               "Group finder: list found", "Group finder: entries recognized"):
        assert "OK|r      " + ok in text, ok


def test_chronik_search_and_slash(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Brakk' }), { stars = 1 }) ns:Resolve({ name = 'Unbewertet' })")
    assert [x.p.name for x in addon.run("return ns:ChronikPlayers('')").values()] == ["Brakk-Everlook"]
    addon.g.SlashCmdList.WEGGEFAEHRTEN("unbe")
    names = [x.p.name for x in addon.run("return ns:ChronikPlayers('unbe')").values()]
    assert names == ["Unbewertet-Everlook"]
    addon.g.SlashCmdList.WEGGEFAEHRTEN("gruppe")
    assert any("Keine Gruppe" in m for m in addon.printed())


def test_delete_player(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Brakk' }), { stars = 1 }) ns:OpenChronik(ns:Find('Brakk-Everlook'))")
    addon.run("for _, fr in ipairs(_frames) do if rawget(fr, 'delete') then fr.delete:Click() end end")
    popup = addon.g._popups[1]
    addon.run("return StaticPopupDialogs.WEGGEFAEHRTEN_DELETE.OnAccept(nil, _popups[1].data)")
    assert popup.name == "WEGGEFAEHRTEN_DELETE"
    assert players(addon) == 0 and addon.run("return ns:Find('Brakk-Everlook')") is None


def rate_group(addon, stars_by_name):
    rows = addon.run("local out = {} for _, f in ipairs(_frames) do if rawget(f, 'groupRow') then out[#out+1] = f end end return out")
    for r in rows.values():
        if r._shown and r.info and r.info.name in stars_by_name:
            b = r.stars.buttons[stars_by_name[r.info.name]]
            b.Click(b)
    addon.run("ns:SaveGroupRating()")


def whispers(addon):
    return [dict(w) for w in addon.run("return _whispers").values()]


def dungeon_group(addon):
    addon.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }}) _instance = {{ true, 'party', 'Die Todesminen' }}")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.fire("PLAYER_ENTERING_WORLD")
    addon.run("ns:OpenGroupRating(true)")


def leave_instance(addon):
    addon.run("_instance = { false, 'none', nil }")
    addon.fire("PLAYER_ENTERING_WORLD")
    addon.run("_runTimers() _runTimers()")


def test_raven_only_five_and_one_by_default(addon):
    dungeon_group(addon)
    rate_group(addon, {"Brakk": 3, "Lia": 4})
    leave_instance(addon)
    assert whispers(addon) == []


def test_raven_off_sends_nothing(addon):
    addon.run("ns:SetOpt('greetWhisper', false) ns:SetOpt('ignoreOneStar', false)")
    dungeon_group(addon)
    rate_group(addon, {"Brakk": 1, "Lia": 5})
    leave_instance(addon)
    assert whispers(addon) == [] and addon.run("return next(_ignored)") is None


DUMP = (
    "local function ser(v) if type(v) == 'table' then local o = {} for k, x in pairs(v) do "
    "o[#o+1] = '[' .. (type(k) == 'string' and string.format('%q', k) or k) .. ']=' .. ser(x) end "
    "return '{' .. table.concat(o, ',') .. '}' elseif type(v) == 'string' then return string.format('%q', v) "
    "else return tostring(v) end end return 'WeggefaehrtenDB = ' .. ser(WeggefaehrtenDB)"
)


def reload_in_dungeon(a, minutes=40):
    """/reload mitten im Dungeon: alles im Speicher ist weg, nur WeggefaehrtenDB bleibt."""
    a.fire("PLAYER_LOGOUT")
    b = Addon(saved=a.run(DUMP))
    b.run(f"_now = {a.run('return _now') + minutes * 60}")
    b.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }}) _instance = {{ true, 'party', 'Die Todesminen' }}")
    b.fire("PLAYER_ENTERING_WORLD")
    b.fire("GROUP_ROSTER_UPDATE")
    return b


def group_rows(addon):
    rows = addon.run("local out = {} for _, f in ipairs(_frames) do if rawget(f, 'groupRow') then out[#out+1] = f end end return out")
    return [r for r in rows.values() if r._shown and r.info]


def test_ratings_in_dungeon_survive_reload_no_second_prompt():
    a = Addon()
    a.run("ns:SetOpt('afterDungeon', true)")
    a.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }}) _instance = {{ true, 'party', 'Die Todesminen' }}")
    a.fire("GROUP_ROSTER_UPDATE")
    a.fire("PLAYER_ENTERING_WORLD")
    a.run("ns:RateInfo(ns:UnitInfo('party1'), { stars = 4 }) ns:RateInfo(ns:UnitInfo('party2'), { stars = 5 })")
    b = reload_in_dungeon(a)
    b.fire("LFG_COMPLETION_REWARD")
    b.run("_runTimers()")
    assert group_rows(b) == []  # alle schon bewertet: kein Fenster
    leave_instance(b)
    assert whispers(b) == []  # der Addon flüstert nie
    # nachträglich geöffnet: Sterne vorbelegt, keine doppelte Bewertung
    b.run("ns:OpenGroupRating(true)")
    stars = {r.info.name: r.stars.value for r in group_rows(b)}
    assert stars == {"Brakk": 4, "Lia": 5}


def test_partly_rated_group_prompts_with_prefilled_stars():
    a = Addon()
    a.run("ns:SetOpt('afterDungeon', true)")
    a.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }}) _instance = {{ true, 'party', 'Die Todesminen' }}")
    a.fire("GROUP_ROSTER_UPDATE")
    a.fire("PLAYER_ENTERING_WORLD")
    a.run("ns:RateInfo(ns:UnitInfo('party2'), { stars = 5 })")
    b = reload_in_dungeon(a)
    b.fire("LFG_COMPLETION_REWARD")
    b.run("_runTimers()")
    stars = {r.info.name: r.stars.value for r in group_rows(b)}
    assert stars == {"Brakk": 0, "Lia": 5}
    entries = b.run("return #ns:Find('Lia-MirageRaceway').entries")
    b.run("ns:SaveGroupRating()")
    assert b.run("return #ns:Find('Lia-MirageRaceway').entries") == entries  # nichts doppelt


def marks_menu(addon, row):
    """Marken-Knopf klicken, Texte der angebotenen Markierungen (ohne Farbcodes) liefern."""
    addon.run("MenuUtil = { CreateContextMenu = function(owner, gen) local m = _NewMenu() gen(owner, m) _lastMenu = m end }")
    row.marks.Click(row.marks)
    items = [i for i in addon.run("return _lastMenu")["items"].values() if i.kind == "check"]
    return [re.sub(r"\|c\w{8}|\|r", "", i.text) for i in items]


def toggle_mark(addon, row, text):
    marks_menu(addon, row)
    for i in addon.run("return _lastMenu")["items"].values():
        if i.kind == "check" and text in i.text:
            i.b()
            return
    raise AssertionError(text)


def test_group_window_all_in_one(addon):
    # Lia kennen wir schon aus einem früheren Run
    addon.run(f"_units.party1 = {PARTY_B} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 4 }}) _now = _now + 86400")
    dungeon_group(addon)
    rows = {r.info.name: r for r in group_rows(addon)}
    assert set(rows) == {"Brakk", "Lia"}
    assert "neu" in rows["Brakk"].history.GetText(rows["Brakk"].history)
    assert "RaidTargetingIcon" in rows["Lia"].history.GetText(rows["Lia"].history)  # Sterne vom letzten Mal
    # Marken-Menü: nur die passende gute Markierung zur Rolle (Brakk Tank, Lia Heilerin)
    offered = lambda name: {t for t in marks_menu(addon, rows[name])}
    assert "Guter Tank" in offered("Brakk") and "Guter Heiler" not in offered("Brakk")
    assert "Guter Heiler" in offered("Lia") and "Guter Tank" not in offered("Lia")
    assert {"Ninja-Looter", "AFK / passiv", "Toxisch", "Verlässt die Gruppe", "Freundlich / hilfsbereit"} <= offered("Brakk")
    # Sterne, Markierung und Notiz direkt in der Zeile, kein Zusatzfenster
    b = rows["Brakk"]
    b.stars.buttons[5].Click(b.stars.buttons[5])
    toggle_mark(addon, b, "Guter Tank")
    assert "Tank" in b.marks.text.GetText(b.marks.text)
    lia = rows["Lia"]
    toggle_mark(addon, lia, "AFK / passiv")  # nur Markierung, keine Sterne
    lia.note.SetText(lia.note, "war kurz weg")
    addon.run("ns:SaveGroupRating()")
    e = addon.run("return ns:LastRating(ns:Find('Brakk-Everlook'))")
    assert e.stars == 5 and e.tags.tank is True
    e = addon.run("return ns:LastRating(ns:Find('Lia-MirageRaceway'))")
    assert e.tags.afk is True and e.note == "war kurz weg"
    assert addon.run("return ns:LastRating(ns:Find('Lia-MirageRaceway')).stars") is None
    # wieder öffnen: alles vorbelegt, Markierung abwählen wird gespeichert
    addon.run("ns:OpenGroupRating(true)")
    rows = {r.info.name: r for r in group_rows(addon)}
    assert rows["Brakk"].tags.tank is True and rows["Brakk"].stars.value == 5
    toggle_mark(addon, rows["Brakk"], "Guter Tank")
    addon.run("ns:SaveGroupRating()")
    assert addon.run("return ns:LastRating(ns:Find('Brakk-Everlook')).tags") is None


def test_group_window_keeps_players_who_left(addon):
    dungeon_group(addon)
    addon.run(f"_setGroup({{ {PARTY_A} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run("ns:OpenGroupRating(true)")
    assert {r.info.name for r in group_rows(addon)} == {"Brakk", "Lia"}


def test_chronik_filters(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Gut' }), { stars = 5 }) ns:Rate(ns:Resolve({ name = 'Mies' }), { stars = 1 })"
              " ns:Rate(ns:Resolve({ name = 'Mitte' }), { stars = 3, tags = { ninja = true } }) ns:Resolve({ name = 'Neu' })")
    names = lambda m: sorted(x.p.name.split("-")[0] for x in addon.run(f"return ns:ChronikPlayers('', '{m}')").values())
    assert names("rated") == ["Gut", "Mies", "Mitte"]
    assert names("fav") == ["Gut"]
    assert names("avoid") == ["Mies", "Mitte"]  # Ninja zählt als gemieden
    assert names("recent") == ["Gut", "Mies", "Mitte", "Neu"]
    # unbewerteten Spieler öffnen: springt auf „Zuletzt“, damit er in der Liste steht
    addon.run("ns:OpenChronik(ns:Find('Neu-Everlook'))")
    assert "Neu" in [x.p.name.split("-")[0] for x in addon.run("return ns:ChronikPlayers('')").values()]


def test_group_check_and_reunion(addon):
    addon.run(f"_units.party1 = {PARTY_B} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 5, note = 'Top' }})")
    addon.run(f"_units.party1 = {PARTY_A} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 2 }}) _now = _now + 86400")
    # neue Gruppe mit beiden: ein Gruppen-Check
    addon.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run("_runTimers()")
    checks = [m for m in addon.printed() if "Gruppen-Check" in m]
    assert len(checks) == 1 and "2 von 2" in checks[0] and "Lia" in checks[0] and "Brakk" in checks[0]
    assert "Schnitt 3,5" in checks[0]
    assert not any("Wiedersehen" in m for m in addon.printed())  # Startaufstellung: steht schon im Check
    # Lia geht und kommt später wieder: grüne Meldung
    addon.run(f"_setGroup({{ {PARTY_A} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run(f"_now = _now + 600 ns.session.members['Player-2-000000C2'] = nil "
              f"for i, k in ipairs(ns.session.order) do if k == 'Player-2-000000C2' then table.remove(ns.session.order, i) end end "
              f"_setGroup({{ {PARTY_A}, {PARTY_B} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    assert any("Wiedersehen" in m and "Lia" in m and "Top" in m for m in addon.printed())
    assert whispers(addon) == []
    addon.g.SlashCmdList.WEGGEFAEHRTEN("check")
    assert len([m for m in addon.printed() if "Gruppen-Check" in m]) == 2


def test_join_notice_off_is_silent(addon):
    addon.run(f"_units.party1 = {PARTY_B} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 5 }}) "
              f"_units.party2 = {PARTY_A} ns:RateInfo(ns:UnitInfo('party2'), {{ stars = 1 }}) _now = _now + 86400")
    addon.run("ns:SetOpt('joinNotice', false) _sounds = {} PlaySound = function(id) table.insert(_sounds, id) end")
    addon.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run("_runTimers()")
    assert not any(k in m for m in addon.printed() for k in ("Gruppen-Check", "Wiedersehen", "Warnung"))
    assert addon.run("return #_sounds") == 0


def test_settings_window_toggles_options(addon):
    addon.g.SlashCmdList.WEGGEFAEHRTEN("optionen")
    checks = addon.run("local out = {} for _, f in ipairs(_frames) do if rawget(f, 'item') then out[#out+1] = f end end return out")
    by_key = {c.item.key: c for c in checks.values()}
    assert set(by_key) == {"joinNotice", "afterDungeon", "chatStars", "minimapButton", "rateCircle", "markKicks"}
    assert by_key["joinNotice"].GetChecked(by_key["joinNotice"])
    c = by_key["joinNotice"]
    c.SetChecked(c, False)
    c.GetScript(c, "OnClick")(c)
    assert addon.run("return ns:Opt('joinNotice')") is False


# Sprache und Profilfenster ---------------------------------------------------------------------------

def pick(addon, owner_code, text):
    """Auswahl (ns:ChoiceMenu) über MenuUtil öffnen und den Punkt mit diesem Text wählen; liefert die Texte."""
    addon.run("MenuUtil = { CreateContextMenu = function(owner, gen) local m = _NewMenu() gen(owner, m) _lastMenu = m end }")
    addon.run(owner_code)
    items = [i for i in addon.run("return _lastMenu")["items"].values() if i.kind == "radio"]
    texts = [i.text for i in items]
    chosen = [i.text for i in items if i.a()]  # vor der Wahl
    for i in items:
        if text and text in i.text:
            i.b()
    return texts, chosen


FR_WORDS = ("Salut", "Coucou", "merci", "Merci", "GG", "Yo")


def test_profile_window_shows_log_of_earlier_meetings(addon):
    addon.run(f"_units.target = {PARTY_A} ns:RateInfo(ns:UnitInfo('target'), {{ stars = 4, note = 'Erstes Mal' }})")
    addon.run("_now = _now + 86400 ns:RateInfo(ns:UnitInfo('target'), { stars = 5, note = 'Zweites Mal' })")
    addon.run("_now = _now + 86400")
    open_from_menu(addon, "{ unit = 'target' }")
    # neues Treffen: leere Bewertung, darunter beide alten Einträge, neueste oben
    assert addon.run(EDITOR + "return ed.stars.value") == 0
    log = addon.run(EDITOR + "local o = {} for _, r in ipairs(ed.logRows) do if r:IsShown() then o[#o+1] = r.text:GetText() end end return o")
    log = list(log.values())
    assert len(log) == 2 and "Zweites Mal" in log[0] and "Erstes Mal" in log[1]
    assert "2 Bewertungen" in addon.run(EDITOR + "return ed.facts:GetText()")
    # neue Bewertung: dritter Eintrag, Verlauf wächst sofort mit
    addon.run(EDITOR + "ed.stars.buttons[3]:Click()")
    assert addon.run("return #ns:Find('Brakk-Everlook').entries") == 3
    assert addon.run(EDITOR + "local n = 0 for _, r in ipairs(ed.logRows) do if r:IsShown() then n = n + 1 end end return n") == 3
    # alten Eintrag aus dem Verlauf bearbeiten
    addon.run(EDITOR + "ed.logRows[3].edit:Click()")
    assert "bearbeitet den Eintrag" in addon.run(EDITOR + "return ed.status:GetText()")
    assert addon.run(EDITOR + "return ed.note:GetText()") == "Erstes Mal"


RUN_CLAIMS = ("tod", "gestorben", "sorgen", "smooth", "am leben", "durchgetragen", "weggeblockt", "noch nie", "seit tagen",
              "lief", "death", "died", "alive", "carried", "worried", "held everything", "in days", "went fine",
              "mort", "en vie", "portés", "stress", "tout seul", "encaissé", "depuis des jours", "bien passé", "wipe")


def self_menu(addon):
    menu = addon.run("local m = _NewMenu() _menus.MENU_UNIT_SELF(nil, m, { unit = 'player' }) return m")
    return [i for i in menu["items"].values() if i.kind == "button"]


def test_self_menu_opens_group_rating(addon):
    assert self_menu(addon) == []  # allein: kein Eintrag
    addon.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    buttons = self_menu(addon)
    assert len(buttons) == 1 and buttons[0].text == "Gruppe bewerten"
    buttons[0].a()
    rows = group_rows(addon)
    assert {r.info.name for r in rows} == {"Brakk", "Lia"}
    assert all(r.compact for r in rows)  # eine Zeile je Spieler, auch in der 5er-Gruppe


def test_raid_window_sorted_by_role(addon):
    roles = ["DAMAGER"] * 8 + ["HEALER"] * 3 + ["TANK"] * 2
    units = ", ".join(f"{{ name = 'Mit{i:02d}', guid = 'Player-1-R{i:02d}', class = 'WARRIOR', level = 80, role = '{r}' }}"
                      for i, r in enumerate(roles))
    addon.run(f"_setGroup({{ {units} }}, true)")
    addon.fire("GROUP_ROSTER_UPDATE")
    buttons = self_menu(addon)
    assert buttons[0].text == "Raid bewerten (13)"
    buttons[0].a()
    rows = group_rows(addon)
    assert len(rows) == 13 and all(r.compact for r in rows)
    main = addon.run("local m for _, f in ipairs(_frames) do if rawget(f, 'isMain') then m = f end end return m")
    assert "Raid" in main.sub.GetText(main.sub) and "13 Spieler" in main.sub.GetText(main.sub)
    # Reihenfolge: Tanks, Heiler, Schaden
    order = addon.run(GP + "local out = {} for i, r in ipairs(gp.rows) do if r.info then out[i] = r.info.role end end return out")
    assert list(order.values()) == ["TANK"] * 2 + ["HEALER"] * 3 + ["DAMAGER"] * 8
    assert not any(c._shown for r in rows for c in r.chips.values())  # Markierungen über das Marken-Menü
    # Sterne direkt in der Zeile, Speichern klappt
    r = [x for x in rows if x.info.name == "Mit11"][0]
    r.stars.buttons[4].Click(r.stars.buttons[4])
    addon.run("ns:SaveGroupRating()")
    assert addon.run("return ns:LastRating(ns:Find('Mit11-Everlook')).stars") == 4


def test_raid_never_whispers(addon):
    units = ", ".join(f"{{ name = 'Mit{i:02d}', guid = 'Player-1-R{i:02d}', class = 'WARRIOR', level = 80, role = 'DAMAGER' }}"
                      for i in range(8))
    # Mit00 kennen wir mit 5 Sternen: im Raid kein Wiedersehens-Flüstern
    addon.run("ns:Rate(ns:Resolve({ name = 'Mit00', guid = 'Player-1-R00' }), { stars = 5 }) _runTimers() _whispers = {}")
    addon.run("_now = _now + 99999")
    addon.run(f"_setGroup({{ {units} }}, true)")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run("_runTimers()")
    assert addon.run("return #_whispers") == 0
    self_menu(addon)[0].a()
    rows = {r.info.name: r for r in group_rows(addon)}
    for name, n in (("Mit01", 5), ("Mit02", 1)):
        r = rows[name]
        r.stars.buttons[n].Click(r.stars.buttons[n])
    addon.run("ns:SaveGroupRating() _runTimers() _runTimers()")
    assert addon.run("return #_whispers") == 0
    assert addon.run("return ns:LastRating(ns:Find('Mit01-Everlook')).stars") == 5


def test_defaults_whisper_nobody(addon):
    # der Addon flüstert nie und setzt niemanden auf die Ignorierliste
    dungeon_group(addon)
    rate_group(addon, {"Brakk": 1, "Lia": 5})
    leave_instance(addon)
    assert whispers(addon) == [] and addon.run("return _ignored['Brakk-Everlook']") is None


def test_main_window_tabs(addon):
    main = lambda: addon.run("local m for _, f in ipairs(_frames) do if rawget(f, 'isMain') then m = f end end return m")
    addon.run("SlashCmdList.WEGGEFAEHRTEN('')")  # /wf: Chronik-Reiter
    assert main().current == "chronik"
    addon.run("ns:OpenSettings()")
    assert main().current == "optionen"
    checks = addon.run("local gp for _, f in ipairs(_frames) do if rawget(f, 'checks') and #rawget(f, 'checks') > 0 then gp = f end end return gp")
    auto = [c for c in checks.checks.values() if c.item.key == "afterDungeon"][0]
    assert auto.GetChecked(auto) is False
    auto.SetChecked(auto, True)
    auto.Click(auto)
    assert addon.run("return ns:Opt('afterDungeon')") is True
    # Rechtsklick auf den Minikartenknopf schaltet Optionen um, Linksklick ohne Gruppe zeigt die Chronik
    addon.run("Weggefaehrten_OnCompartmentClick(nil, 'LeftButton')")
    assert main().current == "chronik" and main()._shown


def test_lfg_how_it_should_be_tooltip(addon):
    addon.run("LFGEnhanced = { PopulateListingTooltip = function(tt, e) tt:SetText('Player location') return true end }")
    addon.fire("ADDON_LOADED", "LFG - How It Should Be")
    addon.run("ns:Rate(ns:Resolve({ name = 'Lia-MirageRaceway' }), { stars = 5, note = 'Top Heilerin' })")
    addon.run("ns:Rate(ns:Resolve({ name = 'Brakk' }), { stars = 1, tags = { ninja = true } })")
    tt = addon.run("local tt = _NewTooltip() local ok = LFGEnhanced.PopulateListingTooltip(tt, { isGroup = true, "
                   "leader = { name = 'Lia-MirageRaceway' }, members = { { name = 'Lia-MirageRaceway', isLeader = true }, "
                   "{ name = 'Brakk' }, { name = 'Fremd' } } }) tt.ok = ok return tt")
    text = "\n".join(tt.lines.values())
    assert tt.ok is True and text.startswith("Player location")  # Rückgabe des Addons bleibt
    assert "Weggefährten" in text and "Lia" in text and "Leiter" in text and "Top Heilerin" in text
    assert "Brakk" in text and "Ninja" in text and "Fremd" not in text
    # niemand bekannt: nichts dazu
    tt = addon.run("local tt = _NewTooltip() LFGEnhanced.PopulateListingTooltip(tt, { isGroup = false, name = 'Fremd' }) return tt")
    assert list(tt.lines.values()) == ["Player location"]


def test_every_ui_text_has_german_and_french():
    import re as _re
    keys = set()
    for name, src in lua_sources().items():
        keys |= set(_re.findall(r'L\["((?:[^"\\]|\\.)*)"\]', src))
    for code in ("deDE", "frFR"):
        a = Addon()
        table = a.run(f"return ns.LOCALES.{code}")
        have = set(table.keys())
        # Texte, die in allen Sprachen gleich sind, brauchen keinen Eintrag
        same = {"Ninja", "AFK", "Leaver", "Tank", "Level %d", "Leaver?"} if code == "deDE" else {"Ninja", "AFK", "Leaver", "Tank", "Options", "Note"}
        missing = {k.replace('\\"', '"').replace("\\n", "\n") for k in keys} - have - same - {"..."}
        assert not missing, (code, sorted(missing)[:10])


def test_ui_language_follows_client_and_option():
    b = Addon(saved="_locale = 'enUS'")
    b.run(f"_setGroup({{ {PARTY_A} }})")
    b.fire("GROUP_ROSTER_UPDATE")
    menu = b.run("local m = _NewMenu() _menus.MENU_UNIT_SELF(nil, m, { unit = 'player' }) return m")
    assert [i.text for i in menu["items"].values() if i.kind == "button"] == ["Rate group"]
    assert b.run("return ns.TAG_BY_ID.tank.text") == "Good tank"
    assert b.run("return ns.TITLE") == "Fellow Travelers"
    c = Addon(saved="_locale = 'frFR'")
    assert c.run("return ns.TAG_BY_ID.tank.text") == "Bon tank" and c.run("return ns.StarLabel(5)").find("Très bien") > 0
    # Option schlägt die Spielsprache (gilt nach /reload)
    d = Addon(saved="_locale = 'frFR' WeggefaehrtenDB = { players = {}, options = { uiLang = 'deDE' } }")
    assert d.run("return ns.TAG_BY_ID.tank.text") == "Guter Tank" and d.run("return ns.TITLE") == "Weggefährten"


def test_minimap_button_outside_and_toggle(addon):
    btn = lambda: addon.run("local b for _, f in ipairs(_frames) do if rawget(f, 'isMinimapButton') then b = f end end return b")
    assert btn() is not None and btn()._shown  # ab Werk da
    b = btn()
    addon.run("local b for _, f in ipairs(_frames) do if rawget(f, 'isMinimapButton') then b = f end end "
              "b:GetScript('OnClick')(b, 'RightButton')")
    assert addon.run("local m for _, f in ipairs(_frames) do if rawget(f, 'isMain') then m = f end end return m.current") == "optionen"
    addon.run("ns:SetOpt('minimapButton', false) ns:UpdateMinimapButton()")
    assert not btn()._shown


def raid_of(addon, n, leader=0, extra=""):
    units = ", ".join(f"{{ name = 'Mit{i:02d}', guid = 'Player-1-R{i:02d}', class = 'WARRIOR', level = 80, role = 'DAMAGER' }}"
                      for i in range(n))
    addon.run(f"_setGroup({{ {units} }}, true) "
              f"function UnitIsGroupLeader(u) return _units[u] ~= nil and _units[u].name == 'Mit{leader:02d}' end {extra}")
    addon.fire("GROUP_ROSTER_UPDATE")


def test_no_leader_popup_in_party_or_when_leading(addon):
    addon.run(f"ns:Rate(ns:Resolve({{ name = 'Brakk', guid = 'Player-1-000000B1' }}), {{ stars = 1 }}) _now = _now + 99999 "
              f"function UnitIsGroupLeader() return false end _setGroup({{ {PARTY_A} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    assert any("Achtung" in m for m in addon.printed())  # 5er-Gruppe: Warnung nur für dich, sofort
    assert not [p for p in addon.g._popups.values() if p.name == "WEGGEFAEHRTEN_TELL_LEADER"]


def test_vote_kick_marks_player(addon):
    raid_of(addon, 5)
    addon.run("function GetLFGBootProposal() return true, false, false, 'Mit02', 5, 3, 10, 50, 'AFK seit Boss 1' end")
    addon.fire("LFG_BOOT_PROPOSAL_UPDATE")
    addon.fire("GROUP_ROSTER_UPDATE")  # noch da: nichts
    assert addon.run("return ns:Find('Mit02-Everlook')") is None or addon.run("return ns:LastRating(ns:Find('Mit02-Everlook'))") is None
    units = ", ".join(f"{{ name = 'Mit{i:02d}', guid = 'Player-1-R{i:02d}', class = 'WARRIOR', level = 80 }}" for i in (0, 1, 3, 4))
    addon.run(f"_setGroup({{ {units} }}, true)")
    addon.fire("GROUP_ROSTER_UPDATE")
    e = addon.run("return ns:LastRating(ns:Find('Mit02-Everlook'))")
    assert e.tags.kicked is True and e.note == "AFK seit Boss 1" and e.stars is None
    assert any("rausgewählt" in m for m in addon.printed())


def test_chronik_search_in_notes_and_sorting(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Anna' }), { stars = 2, note = 'zieht ohne Absprache' }) _now = _now + 10 "
              "ns:Rate(ns:Resolve({ name = 'Bert', class = 'PRIEST' }), { stars = 5, tags = { heal = true } }) _now = _now + 10 "
              "ns:Rate(ns:Resolve({ name = 'Cleo' }), { stars = 4 })")
    names = lambda f, s: [x.p.name.split("-")[0] for x in addon.run(f"return ns:ChronikPlayers('{f}', 'rated', '{s}')").values()]
    assert names("absprache", "recent") == ["Anna"]
    assert names("guter heiler", "recent") == ["Bert"]
    assert names("priest", "recent") == ["Bert"]
    assert names("", "recent") == ["Cleo", "Bert", "Anna"]
    assert names("", "stars") == ["Bert", "Cleo", "Anna"]
    assert names("", "name") == ["Anna", "Bert", "Cleo"]


def test_export_import_roundtrip():
    a = Addon()
    a.run("local p = ns:Resolve({ name = 'Lia-MirageRaceway', guid = 'Player-2-C2', class = 'PRIEST' }) "
          "ns:Rate(p, { stars = 5, tags = { heal = true }, note = 'Top~Heilerin | 100%' }) p.lang = 'fr' "
          "ns:AddMeeting(p, { level = 30 }, 'Die Todesminen')")
    text = a.run("return ns:ExportText()")
    assert text.startswith("FT1\nP~") and "|" not in text
    b = Addon()
    b.run("_now = _now + 50 ns:Rate(ns:Resolve({ name = 'Lia-MirageRaceway', guid = 'Player-2-C2' }), { stars = 3 })")
    players_new, entries_new = b.lua.eval("function(ns, t) return ns:ImportText(t) end")(b.ns, text)
    assert players_new == 0 and entries_new == 2
    p = b.run("return ns:Find('Lia-MirageRaceway')")
    assert p.lang == "fr" and p["class"] == "PRIEST"
    notes = [e.note for e in p.entries.values() if e.note]
    assert notes == ["Top~Heilerin | 100%"]
    again = b.lua.eval("function(ns, t) return ns:ImportText(t) end")(b.ns, text)
    assert again[1] == 0  # nichts doppelt
    bad = b.lua.eval("function(ns) return ns:ImportText('return os.exit()') end")(b.ns)
    assert bad[0] is None


def test_demo_data_is_never_saved_and_never_whispers(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Echt' }), { stars = 4 }) _runTimers() _whispers = {}")
    addon.g.SlashCmdList.WEGGEFAEHRTEN("demo")
    assert players(addon) == 6 and addon.run("return ns:Find('Echt-Everlook')") is None
    assert len(group_rows(addon)) == 5
    addon.run("local r for _, f in ipairs(_frames) do if rawget(f, 'groupRow') and f.info then r = f end end "
              "r.stars.buttons[5]:Click() ns:SaveGroupRating() _runTimers()")
    assert whispers(addon) == []
    addon.fire("PLAYER_LOGOUT")  # Ausloggen mitten im Demo: echte Daten zurück vor dem Speichern
    assert players(addon) == 1 and addon.run("return ns:Find('Echt-Everlook') ~= nil") and addon.run("return ns.demo") is None


def test_rate_by_command_and_welcome():
    a = Addon()
    assert any("Willkommen" in m for m in a.printed())
    a.g.SlashCmdList.WEGGEFAEHRTEN("rate Lia-MirageRaceway 4 nette Heilerin")
    e = a.run("return ns:LastRating(ns:Find('Lia-MirageRaceway'))")
    assert e.stars == 4 and e.note == "nette Heilerin"
    a.g.SlashCmdList.WEGGEFAEHRTEN("rate Lia 9")
    assert any("So geht's" in m for m in a.printed())


def test_short_stays_are_not_offered(addon):
    addon.run(f"ns.MIN_TOGETHER = 300 _setGroup({{ {PARTY_A}, {PARTY_B} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run(f"_now = _now + 60 _setGroup({{ {PARTY_B} }})")  # Brakk nach 1 Minute weg
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run("_now = _now + 600 ns:OpenGroupRating(true)")
    assert {r.info.name for r in group_rows(addon)} == {"Lia"}
    # gemeinsamer Boss zählt auch bei kurzer Zeit
    addon.run("_setGroup({})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run(f"_now = _now + 10 ns.lastSession = nil _setGroup({{ {PARTY_A} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.fire("ENCOUNTER_END", 1, "Boss", 1, 5, 1)
    addon.run("ns:OpenGroupRating(false)")
    assert {r.info.name for r in group_rows(addon)} == {"Brakk"}


def test_left_early_offers_leaver(addon):
    dungeon_group(addon)
    addon.run(f"_setGroup({{ {PARTY_B} }})")  # Brakk geht mitten im Dungeon
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run("ns:OpenGroupRating(false)")
    rows = {r.info.name: r for r in group_rows(addon)}
    b = rows["Brakk"]
    assert "früh weg" in b.history.GetText(b.history) and "Leaver?" in b.marks.text.GetText(b.marks.text)
    assert "Leaver?" not in rows["Lia"].marks.text.GetText(rows["Lia"].marks.text)
    assert addon.run("return ns:Find('Brakk-Everlook') == nil or ns:LastRating(ns:Find('Brakk-Everlook')) == nil")
    toggle_mark(addon, b, "Verlässt die Gruppe")
    addon.run("ns:SaveGroupRating()")
    assert addon.run("return ns:LastRating(ns:Find('Brakk-Everlook')).tags.leaver") is True
    # nach dem Dungeon gegangen: nicht „früh weg“
    a2 = Addon()
    dungeon_group(a2)
    a2.run("_instance = { false, 'none', nil }")
    a2.fire("PLAYER_ENTERING_WORLD")
    a2.run(f"_setGroup({{ {PARTY_B} }})")
    a2.fire("GROUP_ROSTER_UPDATE")
    a2.run("ns:OpenGroupRating(false)")
    b2 = [r for r in group_rows(a2) if r.info.name == "Brakk"][0]
    assert "früh weg" not in b2.history.GetText(b2.history)


def test_earlier_groups_stay_for_a_day(addon):
    dungeon_group(addon)
    addon.run("_setGroup({}) _instance = { false, 'none', nil }")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run(f"_now = _now + 3600 _setGroup({{ {PARTY_A} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.run("_setGroup({})")
    addon.fire("GROUP_ROSTER_UPDATE")
    assert addon.run("return #ns.recent") == 2
    b = reload_in_dungeon(addon, minutes=60)
    assert b.run("return #ns.recent") == 2
    b.run("ns:OpenGroupRating(false)")
    gp = "local gp for _, f in ipairs(_frames) do if rawget(f, 'auto') and rawget(f, 'pick') then gp = f end end "
    texts, chosen = pick(b, gp + "gp.pick:Click()", "Todesminen")
    assert len(texts) == 3 and sum("Todesminen" in t for t in texts) == 2  # aktuelle + 2 frühere
    assert {r.info.name for r in group_rows(b)} == {"Brakk", "Lia"}
    c = reload_in_dungeon(b, minutes=25 * 60)
    assert c.run("return #ns:RecentGroups()") == 0


def test_finder_marks_and_api(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Lia-MirageRaceway' }), { stars = 5 }) "
              "ns:Rate(ns:Resolve({ name = 'Brakk' }), { stars = 1 })")
    assert addon.run("return ns:Verdict({ 'Lia-MirageRaceway' })") == "fav"
    assert addon.run("return ns:Verdict({ 'Lia-MirageRaceway', 'Brakk-Everlook' })") == "avoid"
    assert addon.run("return ns:Verdict({ 'Fremd-Everlook' })") is None
    stars, label, note, verdict = addon.run("return WeggefaehrtenAPI.GetRating('Lia-MirageRaceway')")
    assert stars == 5 and verdict == "fav"
    assert addon.run("return WeggefaehrtenAPI.GetRating('Fremd')") is None
    addon.run("LFGEnhanced = { PopulateListingTooltip = function() return true end }")
    addon.fire("ADDON_LOADED", "LFG - How It Should Be")
    addon.run("_root = CreateFrame() _r1 = CreateFrame() _r1.entry = { isGroup = true, leader = { name = 'Lia-MirageRaceway' } } "
              "_r1.name = CreateFrame() _r2 = CreateFrame() _r2.entry = { isGroup = false, name = 'Brakk' } _r2.name = CreateFrame() "
              "_r3 = CreateFrame() _r3.entry = { isGroup = false, name = 'Fremd' } _r3.name = CreateFrame() "
              "_root._children = { _r1, _r2, _r3 } ns.ScanLFGRows(_root)")
    assert addon.run("return _r1.wfMark ~= nil and _r1.wfMark:IsShown() and _r2.wfMark ~= nil") is True
    assert addon.run("return _r3.wfMark") is None


def test_short_name_without_realm():
    a = Addon()
    assert a.run("return ns.ShortName('Brakka-')") == "Brakka"
    assert a.run("return ns.ShortName('Brakk-Everlook')") == "Brakk"
    assert a.run("return ns.ShortName('Lia-MirageRaceway')") == "Lia-MirageRaceway"


def test_find_by_full_name_ignores_extra_returns(addon):
    # ns.FullName liefert drei Werte; ein Spieler mit GUID muss trotzdem über den Namen gefunden werden
    addon.run("ns:Resolve({ name = 'Lia', realm = 'MirageRaceway', guid = 'Player-2-C2' })")
    assert addon.run("return ns:Find((ns.FullName('Lia-MirageRaceway'))) ~= nil") is True
    assert addon.run("return ns:Find(ns.FullName('Lia-MirageRaceway'))") is None  # so wäre es falsch


def test_demo_group_with_empty_realm():
    # Forever liefert für den eigenen Realm einen leeren Namen: die Beispielgruppe muss trotzdem Namen tragen
    a = Addon(saved="function GetNormalizedRealmName() return nil end function GetRealmName() return '' end")
    a.g.SlashCmdList.WEGGEFAEHRTEN("demo")
    assert {r.info.name for r in group_rows(a)} == {"Brakka", "Liandra", "Vexmora", "Torvik", "Grimzag"}


CIRCLE_STUBS = ("function UnitIsInMyGuild(u) return _units[u] ~= nil and _units[u].guild == true end "
                "C_FriendList.IsFriend = function(g) return g == 'Player-2-000000C2' end "
                "C_BattleNet = { GetAccountInfoByGUID = function(g) "
                "  if g == 'Player-1-ALT1' or g == 'Player-1-ALT2' then return { battleTag = 'Kumpel#1234' } end end } ")
GUILDIE = "{ name = 'Gildi', guid = 'Player-1-G1', class = 'WARRIOR', level = 50, role = 'DAMAGER', guild = true }"


def test_guild_and_friends_are_left_out(addon):
    addon.run(CIRCLE_STUBS + "_sounds = {} function PlaySound(id) table.insert(_sounds, id) end "
              "ns:Rate(ns:Resolve({ name = 'Gildi', guid = 'Player-1-G1' }), { stars = 1 }) _runTimers() _whispers = {}")
    addon.run(f"_now = _now + 99999 _setGroup({{ {PARTY_A}, {PARTY_B}, {GUILDIE} }}) _instance = {{ true, 'party', 'Die Todesminen' }}")
    addon.fire("GROUP_ROSTER_UPDATE")
    # Gildi (Gilde, 1 Stern): keine Warnung, kein Ton; Lia (Freundin): kein Treffen in der Chronik
    assert not any("Gildi" in m and "Achtung" in m for m in addon.printed())
    assert addon.run("return #_sounds") == 0
    assert addon.run("return ns:Find('Lia-MirageRaceway')") is None
    addon.run("ns:OpenGroupRating(false)")
    assert {r.info.name for r in group_rows(addon)} == {"Brakk"}  # nur wer nicht zum Kreis gehört
    # mit Option wieder dabei
    addon.run("ns:SetOpt('rateCircle', true) ns:OpenGroupRating(false)")
    rows = {r.info.name: r for r in group_rows(addon)}
    assert set(rows) == {"Brakk", "Lia", "Gildi"}
    # Botenrabe schreibt Freunden nicht
    r = rows["Lia"]
    r.stars.buttons[5].Click(r.stars.buttons[5])
    leave_instance(addon)
    addon.run("ns:SaveGroupRating() _runTimers() _runTimers()")
    assert [w for w in whispers(addon) if w["target"] == "Lia-MirageRaceway"] == []


def test_alts_of_battlenet_friends(addon):
    addon.run(CIRCLE_STUBS + "_units.target = { name = 'Haupt', guid = 'Player-1-ALT1', class = 'MAGE', level = 50 } "
              "ns:Rate(ns:Resolve(ns:UnitInfo('target')), { stars = 5 }) "
              "_units.target = { name = 'Twink', guid = 'Player-1-ALT2', class = 'ROGUE', level = 20 } "
              "ns:Resolve(ns:UnitInfo('target')) "
              "ns:Resolve({ name = 'Fremd', guid = 'Player-1-X' })")
    alts = addon.run("local o = {} for _, p in ipairs(ns:AltsOf(ns:Find('Twink-Everlook'))) do o[#o+1] = p.name end return o")
    assert list(alts.values()) == ["Haupt-Everlook"]
    assert addon.run("return #ns:AltsOf(ns:Find('Fremd-Everlook'))") == 0
    tt = addon.run("local tt = _NewTooltip() ns:AddTooltipLines(tt, ns:Find('Haupt-Everlook')) return tt")
    assert any("gleicher Spieler: Twink" in l for l in tt.lines.values())


def test_quiet_defaults_and_tips():
    a = Addon()
    assert sum("Willkommen" in m for m in a.printed()) == 1
    # nach dem Dungeon: kein Fenster, nur ein Tipp, höchstens dreimal
    for i in range(4):
        a.run(f"_now = _now + 99999 ns.session = nil ns.lastSession = nil _setGroup({{ {PARTY_A} }}) "
              "_instance = { true, 'party', 'Die Todesminen' }")
        a.fire("GROUP_ROSTER_UPDATE")
        a.fire("PLAYER_ENTERING_WORLD")
        a.fire("LFG_COMPLETION_REWARD")
        a.run("_runTimers() _setGroup({})")
        a.fire("GROUP_ROSTER_UPDATE")
    assert len(group_rows(a)) == 0  # kein Fenster
    assert sum("Gruppe bewerten" in m and "Tipp" in m for m in a.printed()) == 3
    # erste Bewertung: ein Tipp, nur einmal
    a.run("ns:Rate(ns:Resolve({ name = 'Lia-MirageRaceway' }), { stars = 4 }) ns:Rate(ns:Resolve({ name = 'Mia' }), { stars = 3 })")
    assert sum("Tooltip" in m and "Tipp" in m for m in a.printed()) == 1
    assert a.run("return ns:Opt('afterDungeon')") is False


def test_wipe_does_not_open_the_window(addon):
    # Wipe: tot/Geist auf dem Friedhof draußen ist kein Ende des Dungeons
    addon.run("ns:SetOpt('afterDungeon', true) _dead = false function UnitIsDeadOrGhost() return _dead end")
    addon.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }}) _instance = {{ true, 'party', 'Maraudon' }}")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.fire("PLAYER_ENTERING_WORLD")
    addon.run("_dead = true _instance = { false, 'none', nil }")  # Geist auf dem Friedhof
    addon.fire("PLAYER_ENTERING_WORLD")
    addon.run("_runTimers()")
    assert group_rows(addon) == []
    # Leichenlauf zurück, weiter spielen, abgeschlossen: jetzt kommt das Fenster
    addon.run("_dead = false _instance = { true, 'party', 'Maraudon' }")
    addon.fire("PLAYER_ENTERING_WORLD")
    addon.fire("LFG_COMPLETION_REWARD")
    addon.run("_runTimers()")
    assert {r.info.name for r in group_rows(addon)} == {"Brakk", "Lia"}


def test_wipe_then_leaving_alive_or_leaving_group_asks():
    # nach dem Wipe lebend rausgehen zählt als Ende
    a = Addon()
    a.run("ns:SetOpt('afterDungeon', true) _dead = false function UnitIsDeadOrGhost() return _dead end")
    a.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }}) _instance = {{ true, 'party', 'Maraudon' }}")
    a.fire("GROUP_ROSTER_UPDATE")
    a.fire("PLAYER_ENTERING_WORLD")
    a.run("_dead = true _instance = { false, 'none', nil }")
    a.fire("PLAYER_ENTERING_WORLD")
    a.run("_dead = false")
    a.fire("PLAYER_ENTERING_WORLD")  # wiederbelebt draußen, Ladebildschirm z. B. per Ruhestein
    a.run("_runTimers()")
    assert {r.info.name for r in group_rows(a)} == {"Brakk", "Lia"}
    # Gruppe verlassen, während noch Geist: fragt auch
    b = Addon()
    b.run("ns:SetOpt('afterDungeon', true) _dead = false function UnitIsDeadOrGhost() return _dead end")
    b.run(f"_setGroup({{ {PARTY_A} }}) _instance = {{ true, 'party', 'Maraudon' }}")
    b.fire("GROUP_ROSTER_UPDATE")
    b.fire("PLAYER_ENTERING_WORLD")
    b.run("_dead = true _instance = { false, 'none', nil }")
    b.fire("PLAYER_ENTERING_WORLD")
    b.run("_runTimers() _setGroup({})")
    assert group_rows(b) == []
    b.fire("GROUP_ROSTER_UPDATE")
    b.run("_runTimers()")
    assert {r.info.name for r in group_rows(b)} == {"Brakk"}


def test_vote_kicked_is_never_offered_by_hand(addon):
    dungeon_group(addon)
    rows = {r.info.name: r for r in group_rows(addon)}
    assert "Vote-kicked" not in " ".join(marks_menu(addon, rows["Brakk"])) and "Rausgewählt" not in " ".join(marks_menu(addon, rows["Brakk"]))
    rows["Brakk"].tags["kicked"] = True
    assert any("Rausgewählt" in t for t in marks_menu(addon, rows["Brakk"]))  # gesetzt: abwählbar


def test_addon_never_sends_messages():
    # Fellow Travelers redet mit niemandem: kein Flüstern, keine Ignorierliste, keine Addon-Nachrichten
    for name, src in lua_sources().items():
        for call in ("SendChatMessage", "C_ChatInfo.SendAddonMessage", "AddIgnore", "C_FriendList.AddIgnore"):
            assert call not in src, (name, call)
