"""Lädt die echten Addon-Dateien in Lua 5.1 (lupa) mit einer nachgebauten WoW-API.

Das ist nicht WoW: es findet Syntax-, nil- und Logikfehler in allem, was sich ohne Client simulieren lässt.
"""

import re
from pathlib import Path

import pytest
from lupa import lua51

ADDON_DIR = Path(__file__).resolve().parents[1] / "addon" / "Weggefaehrten"

WOW_STUBS = r"""
_now = 1800000000
_printed = {}
_timers = {}
_hooks = {}
_menus = {}
_tooltipCalls = {}
_popups = {}
_secret = {}
_inCombat = false
_group = { inGroup = false, raid = false, members = {} }
_units = {}
_instance = { false, "none", nil }

function time() return _now end
function date(fmt, t) return os.date(fmt, t or _now) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function issecretvalue(v) return _secret[v] == true end
function geterrorhandler() return function(err) error(err, 0) end end
function hooksecurefunc(a, b, c)
  if type(a) == "table" then
    local orig = a[b]
    rawset(a, b, function(...) local r = { orig(...) } c(...) return unpack(r) end)
    return
  end
  local orig = _G[a]
  _G[a] = function(...) local r = { orig(...) } b(...) return unpack(r) end
  _hooks[a] = true
end
function InCombatLockdown() return _inCombat end
function GetNormalizedRealmName() return "Everlook" end
function GetRealmName() return "Everlook" end
_locale = "deDE"
function GetLocale() return _locale end
function GetRealZoneText() return "Sturmwind" end
function IsInInstance() return _instance[1], _instance[2] end
function GetInstanceInfo() return _instance[3] end
function IsInGroup() return _group.inGroup end
function IsInRaid() return _group.raid end
function GetNumGroupMembers() return #_group.members end

-- Einheiten: _units[unit] = { name=, realm=, guid=, class=, level=, role= }
_units.player = { name = "Thalor", guid = "Player-1-0000AAAA", class = "WARRIOR", level = 30 }
function UnitExists(u) return _units[u] ~= nil end
function UnitIsPlayer(u) return _units[u] ~= nil end
function UnitIsUnit(a, b) return _units[a] ~= nil and _units[a] == _units[b] end
function UnitName(u) local x = _units[u] if x then return x.name, x.realm end end
function UnitGUID(u) local x = _units[u] return x and x.guid end
function UnitClass(u) local x = _units[u] if x then return x.class, x.class end end
function UnitLevel(u) local x = _units[u] return x and x.level or 0 end
function UnitGroupRolesAssigned(u) local x = _units[u] return x and x.role or "NONE" end

RAID_CLASS_COLORS = { WARRIOR = { colorStr = "ffc79c6e" }, PRIEST = { colorStr = "ffffffff" } }
UISpecialFrames = {}
StaticPopupDialogs = {}
function StaticPopup_Show(name, a, b, data) table.insert(_popups, { name = name, data = data }) end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(_printed, msg) end }
C_Timer = { After = function(_, fn) table.insert(_timers, fn) end }
SlashCmdList = {}
_whispers = {}
_faction = "Alliance"
function UnitFactionGroup() return _faction end
_race = "Dwarf"
function UnitRace() return "Zwerg", _race end
_ignored = {}
C_FriendList = { AddIgnore = function(n) _ignored[n] = true return true end, IsIgnored = function(n) return _ignored[n] == true end }
function SendChatMessage(msg, kind, lang, target) table.insert(_whispers, { msg = msg, kind = kind, target = target }) end
SOUNDKIT = { RAID_WARNING = 8959 }
function PlaySound() end

-- Universelle Frame-Attrappe: unbekannte Felder sind aufrufbare Attrappen, Create* liefert neue Frames.
_frames = {}
local StubMeta
local function NewStub()
  local o = { _shown = true }
  table.insert(_frames, o)
  return setmetatable(o, StubMeta)
end
local methods = {
  SetScript = function(self, what, fn) rawset(self, "_" .. what, fn) end,
  GetScript = function(self, what) return rawget(self, "_" .. what) end,
  HookScript = function(self, what, fn) rawset(self, "_" .. what, fn) end,
  RegisterEvent = function(self, ev) rawset(self, "_ev_" .. ev, true) table.insert(_registered, ev) end,
  SetText = function(self, v)
    rawset(self, "_text", v)
    local cb = rawget(self, "_OnTextChanged")
    if cb then cb(self, false) end
  end,
  GetText = function(self) return rawget(self, "_text") or "" end,
  SetChecked = function(self, v) rawset(self, "_checked", v and true or false) end,
  GetChecked = function(self) return rawget(self, "_checked") or false end,
  Show = function(self) rawset(self, "_shown", true) local cb = rawget(self, "_OnShow") if cb then cb(self) end end,
  Hide = function(self)
    local was = rawget(self, "_shown")
    rawset(self, "_shown", false)
    local cb = rawget(self, "_OnHide")
    if was and cb then cb(self) end
  end,
  IsShown = function(self) return rawget(self, "_shown") end,
  SetShown = function(self, v) rawset(self, "_shown", v and true or false) end,
  GetStringHeight = function() return 100 end,
  IsVisible = function(self) return rawget(self, "_shown") end,
  GetParent = function(self) return rawget(self, "_parent") end,
  GetChildren = function(self) return unpack(rawget(self, "_children") or {}) end,
  GetRegions = function(self) return unpack(rawget(self, "_regions") or {}) end,
  Click = function(self) local cb = rawget(self, "_OnClick") if cb then cb(self, "LeftButton") end end,
}
StubMeta = {
  __index = function(t, k)
    if methods[k] then return methods[k] end
    if type(k) == "string" and k:match("^Create") then return function() return NewStub() end end
    -- wie in WoW: eigene Felder (klein geschrieben) sind nil, bis man sie setzt;
    -- Methoden und Template-Kinder (groß geschrieben) gibt es immer
    if type(k) ~= "string" then return nil end
    local isMethod = false
    for _, pre in ipairs({ "Set", "Get", "Is", "Enable", "Disable", "Register", "Unregister", "Clear", "Start",
                           "Stop", "Hook", "Add", "Play", "Raise", "Lower", "Num", "Has", "Can" }) do
      if k:sub(1, #pre) == pre then isMethod = true break end
    end
    if not isMethod then return nil end
    local child = NewStub()
    rawset(t, k, child)
    return child
  end,
  __call = function() return nil end,
}
_registered = {}
function CreateFrame() return NewStub() end
UIParent = NewStub()
RaidWarningFrame = NewStub()
Minimap = NewStub()

-- Tooltip-Attrappe, die Zeilen sammelt
function _NewTooltip(unit)
  local tt = { lines = {}, unit = unit }
  function tt:AddLine(t) table.insert(self.lines, t) end
  function tt:AddDoubleLine(a, b) table.insert(self.lines, a .. " | " .. b) end
  function tt:SetText(t) self.lines = { t } end
  function tt:ClearLines() self.lines = {} end
  function tt:NumLines() return #self.lines end
  function tt:SetOwner(o) self.owner = o self.lines = {} end
  function tt:GetOwner() return self.owner end
  function tt:Show() self.shown = true end
  function tt:Hide() self.shown = false end
  function tt:ClearAllPoints() end
  function tt:SetPoint() end
  function tt:GetUnit() return nil, self.unit end
  return tt
end
GameTooltip = _NewTooltip()

Enum = { TooltipDataType = { Unit = 2 } }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) table.insert(_tooltipCalls, fn) end }

-- Menü-Attrappe: zeichnet die Einträge auf
Menu = { ModifyMenu = function(tag, fn) _menus[tag] = fn end }
function _NewMenu()
  local m = { items = {} }
  local function add(kind, text, a, b)
    local item = { kind = kind, text = text, a = a, b = b, items = {} }
    table.insert(m.items, item)
    item.CreateButton = function(_, t, cb) local s = { kind = "button", text = t, a = cb, items = {} } table.insert(item.items, s) return s end
    item.CreateRadio = function(_, t, isSel, set, data) table.insert(item.items, { kind = "radio", text = t, a = isSel, b = set, data = data }) end
    item.CreateCheckbox = function(_, t, isSel, set, data) table.insert(item.items, { kind = "check", text = t, a = isSel, b = set, data = data }) end
    item.CreateDivider = function() end
    item.CreateTitle = function(_, t) table.insert(item.items, { kind = "title", text = t }) end
    return item
  end
  function m:CreateDivider() end
  function m:CreateTitle(t) return add("title", t) end
  function m:CreateButton(t, cb) return add("button", t, cb) end
  function m:CreateCheckbox(t, isSel, set, data) return add("check", t, isSel, set) end
  function m:CreateRadio(t, isSel, set, data) return add("radio", t, isSel, set) end
  return m
end

-- Chat-Filter
_chatFilters = {}
function ChatFrame_AddMessageEventFilter(event, fn) _chatFilters[event] = fn end

-- Gruppenfinder-Attrappen
_lfgResults = {}
_applicants = {}
C_LFGList = {
  GetSearchResultInfo = function(id) return _lfgResults[id] end,
  GetApplicantMemberInfo = function(appID, idx) local a = _applicants[appID] return a and a[idx] end,
}

-- Classic-Gruppenfinder wie bei WoW: Forever: LFGBrowseFrame > ScrollBox > Einträge (resultID am Frame
-- oder in den Listendaten). Aufbau nur auf Abruf, damit andere Tests ohne Gruppenfinder laufen.
function _BuildBrowse(entries)
  local root = CreateFrame()
  LFGBrowseFrame = root
  local box = CreateFrame()
  box._parent = root
  root._children = { box }
  box.GetDataProvider = function() return {} end
  local frames = {}
  for i, e in ipairs(entries) do
    local f = CreateFrame()
    f._parent = box
    local fs = CreateFrame()
    fs.GetObjectType = function() return "FontString" end
    fs:SetText(e.text)
    if e.viaData then
      f.GetElementData = function() return { resultID = e.id } end
      f._regions = { fs }
    else
      f.resultID = e.id
      f.Name = fs
    end
    frames[i] = f
  end
  box.ForEachFrame = function(_, fn) for _, f in ipairs(frames) do fn(f) end end
  return frames
end

-- Ereignisse an alle registrierten Handler
function _fire(ev, ...)
  for _, f in ipairs(_frames) do
    if rawget(f, "_ev_" .. ev) then rawget(f, "_OnEvent")(f, ev, ...) end
  end
end
function _runTimers()
  local t = _timers
  _timers = {}
  for _, fn in ipairs(t) do fn() end
end
function _setGroup(units, raid)
  _group.inGroup = #units > 0
  _group.raid = raid or false
  _group.members = units
  for i = 1, 40 do _units["party" .. i] = nil _units["raid" .. i] = nil end
  for i, u in ipairs(units) do _units[(raid and "raid" or "party") .. i] = u end
end
"""


class Addon:
    def __init__(self, saved=None):
        self.lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute(WOW_STUBS)
        self.g = self.lua.globals()
        if saved:
            self.lua.execute(saved)
        self.ns = self.lua.table()
        # Jede Datei läuft in einer Umgebung, die Schreibzugriffe auf globale Variablen mitschreibt
        # (_globalWrites). So fällt auf, wenn das Addon Blizzards Globals überschreibt (Taint).
        loader = self.lua.eval(
            "function(src, name, ns) "
            "  _globalWrites = _globalWrites or {} "
            "  local env = setmetatable({}, { __index = _G, __newindex = function(_, k, v) "
            "    _globalWrites[k] = true rawset(_G, k, v) end }) "
            "  local f = assert(loadstring(src, name)) setfenv(f, env) return f('Weggefaehrten', ns) end"
        )
        for name in toc_files():
            loader((ADDON_DIR / name).read_text(encoding="utf-8"), "@" + name, self.ns)
        self.fire("ADDON_LOADED", "Weggefaehrten")
        self.fire("PLAYER_LOGIN")
        # Mindestzeit zusammen nur im eigenen Test (test_short_stays_are_not_offered)
        self.run("ns.MIN_TOGETHER = 0")

    def fire(self, event, *args):
        self.g._fire(event, *args)

    def run(self, code):
        """Lua-Code mit `ns` im Zugriff ausführen und das Ergebnis liefern."""
        return self.lua.eval("function(ns) " + code + " end")(self.ns)

    def printed(self):
        return list(self.g._printed.values())


def toc_files():
    toc = (ADDON_DIR / "Weggefaehrten.toc").read_text(encoding="utf-8")
    return [line.strip() for line in toc.splitlines() if line.strip() and not line.startswith("#")]


@pytest.fixture
def addon():
    return Addon()


def lua_sources():
    return {p.name: p.read_text(encoding="utf-8") for p in ADDON_DIR.glob("*.lua")}


FORBIDDEN = re.compile("[→≈★☆…]")  # Pfeil, ungefähr, Sterne, Auslassung: WoW-Schrift zeigt Kästchen
