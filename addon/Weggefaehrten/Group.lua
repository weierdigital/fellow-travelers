-- Weggefährten: Gruppe beobachten. Treffen in die Chronik schreiben, beim Beitritt schlecht bewerteter Spieler
-- warnen und nach dem Dungeon alle Mitspieler (auch die, die schon gegangen sind) zum Bewerten anbieten.
local _, ns = ...


local function GroupUnits()
  local units = {}
  if IsInRaid() then
    for i = 1, (GetNumGroupMembers() or 0) do units[#units + 1] = "raid" .. i end
  else
    for i = 1, 4 do units[#units + 1] = "party" .. i end
  end
  return units
end

local function DungeonName()
  local inInstance, kind = IsInInstance()
  if not inInstance or (kind ~= "party" and kind ~= "scenario") then return nil end
  return ns.Clean((GetInstanceInfo()))
end

function ns:Warn(p, info)
  local s = ns:Summary(p)
  if not (s.stars and s.stars <= (ns:Opt("warnBelow") or 2)) then return end
  local tags = ns.TagText(s.tags)
  local msg = ("|cffff4040Achtung:|r %s ist in deiner Gruppe: %s %s%s"):format(
    ns.ColoredName(p), ns.Stars(s.stars, 12), ns.StarLabel(s.stars), tags and (" (" .. tags .. ")") or "")
  ns:Print(msg)
  if s.note then ns:Print("|cffccccaa\"" .. s.note .. "\"|r") end
  if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
    RaidNotice_AddMessage(RaidWarningFrame, "Weggefährten: " .. ns.ShortName(p.name) .. " ist " .. ns.STAR_TEXT[s.stars],
      ChatTypeInfo.RAID_WARNING)
  end
  if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
end

function ns:ScanGroup()
  if not ns.db then return end
  if not IsInGroup() then
    if ns.session then
      ns.lastSession = ns.session
      ns.session = nil
    end
    if ns.restoredSession then
      ns.lastSession = ns.restoredSession
      ns.restoredSession = nil
    end
    return
  end
  if InCombatLockdown and InCombatLockdown() then ns.scanAfterCombat = true return end
  local s = ns.session
  if not s then
    s = ns:TakeRestoredSession()
    if not s then
      s = { id = time(), members = {}, order = {}, meet = {}, fresh = true }
      if ns.ScheduleGroupCheck then ns:ScheduleGroupCheck(s) end
    end
    ns.session = s
  end
  local dungeon = DungeonName()
  if dungeon then s.instance = dungeon end
  if IsInRaid() then s.raid = true end -- im Raid flüstert der Addon nie von selbst
  local logMeetings = ns:Opt("logMeetings") and not IsInRaid()
  for _, unit in ipairs(GroupUnits()) do
    local info = ns:UnitInfo(unit)
    local full = info and ns.FullName(info.name, info.realm)
    local key = info and (info.guid or full)
    if key and not s.members[key] then
      s.members[key] = info
      s.order[#s.order + 1] = key
      local p = ns:Find(full, info.guid)
      if p and ns:Opt("warnJoin") then ns:Warn(p, info) end
      if p and ns.OnMemberJoined then ns:OnMemberJoined(p, s) end
      if logMeetings then
        p = ns:Resolve(info)
        if p and not s.meet[p.id] then s.meet[p.id] = ns:AddMeeting(p, info, s.instance) end
      end
    elseif key then
      local known = s.members[key]
      known.level = info.level or known.level
      known.role = info.role or known.role
    end
  end
  -- Gruppe vor dem Teleport gebildet: Treffen tragen danach den Dungeon statt der Stadt
  if s.instance then
    for pid, e in pairs(s.meet) do
      local p = ns.db.players[pid]
      if p then s.meet[pid] = ns:SetMeetingDungeon(p, e, s.instance) end
    end
  end
end

-- Gruppe über /reload und Neu-Login retten --------------------------------------------------------
-- Ohne das gilt die Gruppe nach einem /reload als neu: im Dungeon abgegebene Bewertungen (älter als
-- MERGE_SECONDS) erscheinen dann nicht mehr im Fenster, und es fragt erneut.
local KEEP_SECONDS = 3 * 3600

local function Snapshot(s)
  if not s then return nil end
  return { id = s.id, instance = s.instance, prompted = s.prompted, members = s.members, order = s.order, raid = s.raid }
end

local function Revive(s)
  if type(s) ~= "table" or type(s.members) ~= "table" or type(s.order) ~= "table" then return nil end
  if time() - (s.id or 0) > KEEP_SECONDS then return nil end
  s.meet = {} -- Treffen-Einträge sind Verweise in die Chronik und werden nicht gespeichert
  return s
end

ns:On("PLAYER_LOGOUT", function()
  if ns.db then ns.db.group = { cur = Snapshot(ns.session), last = Snapshot(ns.lastSession) } end
end)

ns:On("ADDON_LOADED", function(name)
  if name ~= ns.ADDON or not ns.db then return end
  local g = ns.db.group
  ns.db.group = nil
  if type(g) ~= "table" then return end
  ns.restoredSession = Revive(g.cur)
  ns.lastSession = ns.lastSession or Revive(g.last)
end)

-- Beim ersten Scan nach dem Laden: dieselbe Gruppe (mindestens ein Mitspieler wieder da) weiterführen
function ns:TakeRestoredSession()
  local s = ns.restoredSession
  ns.restoredSession = nil
  if not s then return nil end
  for _, unit in ipairs(GroupUnits()) do
    local info = ns:UnitInfo(unit)
    local full = info and ns.FullName(info.name, info.realm)
    local key = info and (info.guid or full)
    if key and s.members[key] then return s end
  end
  ns.lastSession = ns.lastSession or s
  return nil
end

-- Nach dem Dungeon fragen ---------------------------------------------------------------------------
local SessionRating

-- Wie viele Mitspieler der Gruppe sind schon bewertet?
local function RatedCount(s)
  local n = 0
  for _, key in ipairs(s.order) do
    local info = s.members[key]
    local p = info and ns:Find(ns.FullName(info.name, info.realm), info.guid)
    if SessionRating(p, s) then n = n + 1 end
  end
  return n
end
ns.RatedCount = RatedCount

local function PromptAfterDungeon()
  if not ns:Opt("afterDungeon") then return end
  local s = ns.session or ns.lastSession
  if not s or s.prompted or #s.order == 0 then return end
  if InCombatLockdown and InCombatLockdown() then ns.promptAfterCombat = true return end
  s.prompted = true
  if RatedCount(s) >= #s.order then return end -- alle schon im Dungeon bewertet
  ns:OpenGroupRating(false)
end
ns.PromptAfterDungeon = PromptAfterDungeon

ns:On("GROUP_ROSTER_UPDATE", function() ns:ScanGroup() end)
ns:On("PLAYER_ENTERING_WORLD", function()
  ns:ScanGroup()
  local inDungeon = DungeonName() ~= nil
  if ns.wasInDungeon and not inDungeon then C_Timer.After(2, PromptAfterDungeon) end
  ns.wasInDungeon = inDungeon
end)
ns:On("LFG_COMPLETION_REWARD", function() C_Timer.After(4, PromptAfterDungeon) end)
ns:On("PLAYER_REGEN_ENABLED", function()
  if ns.scanAfterCombat then ns.scanAfterCombat = nil ns:ScanGroup() end
  if ns.promptAfterCombat then ns.promptAfterCombat = nil PromptAfterDungeon() end
end)

-- Gruppe-Reiter ---------------------------------------------------------------------------------------
-- Im Hauptfenster (Main.lua): je Mitspieler eine kompakte Zeile (Row.lua), 5er und Raid gleich, sortiert nach
-- Tank, Heiler, Schaden. Feste Fenstergröße, mehr Zeilen scrollen. Gespeichert wird mit „Speichern“ (und beim
-- Schließen, damit keine Notiz verloren geht).
local win -- das Panel des Reiters

local MAX_ROWS = 40
local ROLE_RANK = { TANK = 1, HEALER = 2, DAMAGER = 3 }

function SessionRating(p, s)
  return ns:CurrentRating(p, s)
end

function ns:FocusNextNote(row)
  local rows, at = win.rows, nil
  for i, r in ipairs(rows) do if r == row then at = i end end
  for k = 1, #rows do
    local r = rows[((at or 0) + k - 1) % #rows + 1]
    if r:IsShown() and r.info then r.note:SetFocus() return end
  end
end

local function Header(p, text, x)
  local h = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  h:SetPoint("TOPLEFT", p, "TOPLEFT", 6 + x, -6)
  h:SetText(text)
  return h
end

local function BuildGroupTab(p)
  win = p
  local C = ns.COLS
  local rowW = p.width - 34
  Header(p, "Spieler", C.name)
  Header(p, "vorher", C.hist)
  Header(p, "Spr.", C.lang)
  Header(p, "Sterne", C.stars)
  Header(p, "Notiz", C.note + 6)
  local marksHead = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  marksHead:SetPoint("TOPRIGHT", p, "TOPRIGHT", -54, -6)
  marksHead:SetText("Marken")

  p.scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
  p.scroll:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -22)
  p.scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -26, 40)
  p.list = CreateFrame("Frame", nil, p.scroll)
  p.list:SetSize(rowW, 10)
  p.scroll:SetScrollChild(p.list)
  p.rows = {}
  for i = 1, MAX_ROWS do
    local row = ns:CompactRow(p.list, rowW, {
      noteHint = "Notiz (Tab: nächste)",
      onTab = function(r) ns:FocusNextNote(r) end,
    })
    row.groupRow = true
    row:SetPoint("TOPLEFT", p.list, "TOPLEFT", 0, -(i - 1) * (ns.COMPACT_H + 2))
    row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0.07)
    row:Hide()
    p.rows[i] = row
  end
  p.empty = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  p.empty:SetPoint("CENTER", p, "CENTER", 0, 20)
  p.empty:SetText("Keine Gruppe.\nNach dem nächsten Dungeon stehen deine Mitspieler hier.")

  local function Refresh() for _, r in ipairs(p.rows) do if r.info then r:Refresh() end end end
  p.greet = ns:Check(p, "Botenrabe: kurz anflüstern (5 und 1 Stern)", function(on) ns:SetOpt("greetWhisper", on) Refresh() end)
  p.greet:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 4, 8)
  p.raidNote = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.raidNote:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 8, 14)
  p.raidNote:SetText("Raid: der Botenrabe flüstert hier nie von selbst.")
  p.auto = ns:Check(p, "Nach jedem Dungeon fragen", function(on) ns:SetOpt("afterDungeon", on) end)
  p.auto:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 300, 8)
  p.save = ns:Button(p, "Speichern", 110, function() ns:SaveGroupRating() end)
  p.save:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -4, 8)
end

-- Inhalt des Reiters für die aktuelle (oder letzte) Gruppe
local function FillGroupTab(p)
  local s = ns.session or ns.lastSession
  p.sessionRef = s
  p.greet:SetChecked(ns:Opt("greetWhisper"))
  p.auto:SetChecked(ns:Opt("afterDungeon"))
  local keys = {}
  if s then for _, key in ipairs(s.order) do if s.members[key] then keys[#keys + 1] = key end end end
  table.sort(keys, function(x, y)
    local rx, ry = ROLE_RANK[s.members[x].role or ""] or 4, ROLE_RANK[s.members[y].role or ""] or 4
    if rx ~= ry then return rx < ry end
    return (s.members[x].name or "") < (s.members[y].name or "")
  end)
  local shown = 0
  for i, row in ipairs(p.rows) do
    local info = keys[i] and s.members[keys[i]]
    if info then
      shown = shown + 1
      row:Load(info, nil, { session = s })
      row:Show()
    else
      row.info, row.player = nil, nil
      row:Hide()
    end
  end
  p.list:SetHeight(shown * (ns.COMPACT_H + 2) + 4)
  p.empty:SetShown(shown == 0)
  local raid = s and s.raid and true or false
  p.greet:SetShown(shown > 0 and not raid)
  p.raidNote:SetShown(raid)
  p.save:SetShown(shown > 0)
  if s and shown > 0 then
    local rated = RatedCount(s)
    ns:SetSubtitle((s.instance and (s.instance .. " · ") or "") .. (raid and "Raid · " or "")
      .. shown .. " Spieler · " .. rated .. " bewertet")
  end
end

ns:AddTab("gruppe", "Gruppe", BuildGroupTab, FillGroupTab)

-- manual = true: per /wf gruppe, Rechtsklick auf dich oder Knopf (auch ohne Dungeon)
function ns:OpenGroupRating(manual)
  if manual then ns:ScanGroup() end
  local s = ns.session or ns.lastSession
  if not s or #s.order == 0 then
    ns:Print("Keine Gruppe zum Bewerten gefunden.")
    return
  end
  ns:ShowTab("gruppe")
end

function ns:SaveGroupRow(row)
  if not row.info then return false end
  return row:Save()
end

-- Alle Zeilen speichern (ohne Fenster zu schließen); Anzahl gespeicherter Bewertungen
function ns:SaveGroupRows()
  if not win then return 0 end
  local n = 0
  for _, row in ipairs(win.rows) do
    if ns:SaveGroupRow(row) then n = n + 1 end
  end
  return n
end

function ns:SaveGroupRating()
  local n = ns:SaveGroupRows()
  if n > 0 then ns:Print(("%d Bewertung%s gespeichert."):format(n, n == 1 and "" or "en")) end
  ns:CloseMain()
  ns:FlushGreetings() -- Botenrabe: draußen sofort, in der Instanz nach dem Verlassen
end
