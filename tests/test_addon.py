"""Verhalten des Addons: Identität, Chronik, Menü, Tooltip, Gruppenfinder, Gruppe, Fenster."""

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


EDITOR = "local ed for _, fr in ipairs(_frames) do if rawget(fr, 'chips') then ed = fr end end "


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
    addon.run(EDITOR + "ed.note:SetText('Rollt Need') ed.note:GetScript('OnTextChanged')(ed.note, true) "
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


def test_group_finder_leader_tooltip_and_applicant_stars(addon):
    addon.run("ns:Rate(ns:Resolve({ name = 'Lia-MirageRaceway' }), { stars = 2 })")
    addon.run("_lfgResults[7] = { leaderName = 'Lia-MirageRaceway' }")
    tt = addon.run("local tt = _NewTooltip() LFGListUtil_SetSearchEntryTooltip(tt, 7) return tt")
    assert any("Schlecht" in line for line in tt.lines.values())
    assert tt.shown
    member = addon.run("_applicants[3] = { 'Lia-MirageRaceway' } local m = CreateFrame() m.Name:SetText('Lia') "
                       "LFGListApplicationViewer_UpdateApplicantMember(m, 3, 1) return m.Name:GetText()")
    assert member.startswith("Lia ") and "RaidTargetingIcon" in member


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


def test_no_meetings_when_disabled(addon):
    addon.run(f"ns:SetOpt('logMeetings', false) _setGroup({{ {PARTY_A} }})")
    addon.fire("GROUP_ROSTER_UPDATE")
    assert players(addon) == 0


def test_after_dungeon_window_includes_leavers_and_saves(addon):
    addon.run(f"_setGroup({{ {PARTY_A}, {PARTY_B} }}) _instance = {{ true, 'party', 'Die Todesminen' }}")
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.fire("PLAYER_ENTERING_WORLD")
    addon.run(f"_setGroup({{ {PARTY_B} }})")  # Brakk geht vorzeitig
    addon.fire("GROUP_ROSTER_UPDATE")
    addon.fire("LFG_COMPLETION_REWARD")
    addon.run("_runTimers()")
    rows = addon.run("local out = {} for _, f in ipairs(_frames) do if rawget(f, 'more') then out[#out+1] = f end end return out")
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
    rows = addon.run("local n = 0 for _, f in ipairs(_frames) do if rawget(f, 'more') then n = n + 1 end end return n")
    assert rows == 0


def test_editor_save_and_chronik(addon):
    addon.run(f"_units.party1 = {PARTY_A} ns:RateInfo(ns:UnitInfo('party1'), {{ stars = 3 }})")
    addon.run("_now = _now + 7200 ns:OpenEditor(nil, ns:Find('Brakk-Everlook'))")
    # zwei Stunden später: neuer Eintrag statt Überschreiben
    addon.run(EDITOR + "ed.stars.buttons[2]:Click() ed.chips[2]:Click() ed.note:SetText('Ständig weg') "
                       "ed.note:GetScript('OnTextChanged')(ed.note, true) ed:Hide()")
    p = addon.run("return ns:Find('Brakk-Everlook')")
    assert len(p.entries) == 2
    e = p.entries[2]
    assert e.stars == 2 and e.tags.afk and e.note == "Ständig weg"
    # Chronik zeigt den Spieler mit Zeitleiste
    addon.run("ns:OpenChronik(ns:Find('Brakk-Everlook'))")
    text = addon.run("for _, fr in ipairs(_frames) do if rawget(fr, 'timeline') then return fr.timeline:GetText() end end")
    assert "Ständig weg" in text and "Durchschnitt" in text and "Level 22" in text
    assert text.index("Ständig weg") < text.index("Durchschnitt")  # neueste oben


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
