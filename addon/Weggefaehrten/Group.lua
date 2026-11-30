-- Weggefährten: Gruppe beobachten. Treffen in die Chronik schreiben, beim Beitritt schlecht bewerteter Spieler
-- warnen und nach dem Dungeon alle Mitspieler (auch die, die schon gegangen sind) zum Bewerten anbieten.
local _, ns = ...

local MAX_ROWS = 10      -- große Zeilen (Gruppe)
local MAX_COMPACT = 40   -- kompakte Zeilen (Raid), zwei Spalten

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

-- Gruppenfenster ------------------------------------------------------------------------------------
-- Alles in einem Fenster: je Mitspieler eine Bewertungszeile (Row.lua). Gespeichert wird mit „Speichern“.
-- Die Höhe passt sich der Gruppengröße an. Mehr als 5 Leute (Raid): kompakte Zeilen in zwei Spalten,
-- sortiert nach Tank, Heiler, Schaden.
local win

local W = 780
local ROW_GAP = 4
local TOP, BOTTOM = 46, 78
local COL_GAP = 8
local ROLE_RANK = { TANK = 1, HEALER = 2, DAMAGER = 3 }

function SessionRating(p, s)
  return ns:CurrentRating(p, s)
end

function ns:FocusNextNote(row)
  local rows, at = win.active or win.rows, nil
  for i, r in ipairs(rows) do if r == row then at = i end end
  for k = 1, #rows do
    local r = rows[((at or 0) + k - 1) % #rows + 1]
    if r:IsShown() and r.info then r.note:SetFocus() return end
  end
end

local function BuildGroupWindow()
  local f = ns:Window("WeggefaehrtenGroup", W, TOP + BOTTOM + ns.ROW_H, "Weggefährten: Gruppe bewerten")
  f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.hint:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -28)
  f.rows = {}
  for i = 1, MAX_ROWS do
    local row = ns:RatingRow(f, W - 28, {
      noteHint = "Notiz (Tab: nächste Zeile)",
      onTab = function(r) ns:FocusNextNote(r) end,
    })
    row.groupRow = true
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -TOP - (i - 1) * (ns.ROW_H + ROW_GAP))
    row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0.065)
    f.rows[i] = row
  end
  f.compact = {}
  local cw = math.floor((W - 28 - COL_GAP) / 2)
  for i = 1, MAX_COMPACT do
    local row = ns:CompactRow(f, cw, { noteHint = "Notiz", onTab = function(r) ns:FocusNextNote(r) end })
    row.groupRow = true
    row:Hide()
    f.compact[i] = row
  end
  f.save = ns:Button(f, "Speichern", 110, function() ns:SaveGroupRating() end)
  f.save:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
  f.later = ns:Button(f, "Nicht jetzt", 100, function() f:Hide() end)
  f.later:SetPoint("RIGHT", f.save, "LEFT", -8, 0)
  local function Refresh() for _, r in ipairs(f.active or f.rows) do if r.info then r:Refresh() end end end
  f.greet = ns:Check(f, "Bei 5 und 1 Stern kurz anflüstern", function(on) ns:SetOpt("greetWhisper", on) Refresh() end)
  f.greet:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 40)
  f.low = ns:Check(f, "auch bei 2-4 Sternen", function(on) ns:SetOpt("greetMid", on) Refresh() end)
  f.low:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 250, 40)
  f.auto = ns:Check(f, "Nach jedem Dungeon fragen", function(on) ns:SetOpt("afterDungeon", on) end)
  f.auto:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 14)
  f.ignore = ns:Check(f, "1 Stern: ignorieren", function(on) ns:SetOpt("ignoreOneStar", on) Refresh() end)
  f.ignore:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 250, 14)
  f.raidNote = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.raidNote:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 45)
  f.raidNote:SetText("Raid: der Botenrabe flüstert hier nie von selbst.")
  return f
end

-- manual = true: per /wf gruppe oder Knopf (auch ohne Dungeon)
function ns:OpenGroupRating(manual)
  if manual then ns:ScanGroup() end
  local s = ns.session or ns.lastSession
  if not s or #s.order == 0 then
    ns:Print("Keine Gruppe zum Bewerten gefunden.")
    return
  end
  win = win or BuildGroupWindow()
  win.sessionRef = s
  local rated = RatedCount(s)
  win.hint:SetText((s.instance and (s.instance .. " · ") or "")
    .. (#s.order > 5 and "Sterne anklicken, Notiz optional. Markierungen: Rechtsklick > Bewerten. "
        or "Sterne und Markierungen anklicken, Notiz optional. Name anklicken: Chronik. ")
    .. (rated > 0 and (rated .. " von " .. #s.order .. " schon bewertet.") or ""))
  win.auto:SetChecked(ns:Opt("afterDungeon"))
  win.greet:SetChecked(ns:Opt("greetWhisper"))
  win.low:SetChecked(ns:Opt("greetMid"))
  win.ignore:SetChecked(ns:Opt("ignoreOneStar"))
  -- Raid: keine Flüster-Optionen anbieten, stattdessen Hinweis
  win.greet:SetShown(not s.raid)
  win.low:SetShown(not s.raid)
  win.raidNote:SetShown(s.raid and true or false)
  local keys = {}
  for _, key in ipairs(s.order) do if s.members[key] then keys[#keys + 1] = key end end
  local compact = #keys > 5
  if compact then
    -- Raid: Tanks, Heiler, Schaden, dann nach Name
    local function Rank(k) return ROLE_RANK[s.members[k].role or ""] or 4 end
    table.sort(keys, function(x, y)
      local rx, ry = Rank(x), Rank(y)
      if rx ~= ry then return rx < ry end
      return (s.members[x].name or "") < (s.members[y].name or "")
    end)
  end
  win.active = compact and win.compact or win.rows
  for _, row in ipairs(compact and win.rows or win.compact) do row.info, row.player = nil, nil row:Hide() end
  local shown = 0
  local perCol = math.max(1, math.ceil(math.min(#keys, MAX_COMPACT) / 2))
  for i, row in ipairs(win.active) do
    local info = keys[i] and s.members[keys[i]]
    if info then
      shown = shown + 1
      if compact then
        local col, line = math.floor((i - 1) / perCol), (i - 1) % perCol
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", win, "TOPLEFT", 14 + col * (row.width + COL_GAP), -TOP - line * (ns.COMPACT_H + 2))
        row.bg:SetColorTexture(1, 1, 1, line % 2 == 0 and 0.065 or 0.035)
      end
      row:Load(info, nil, { session = s })
      row:Show()
    else
      row.info, row.player = nil, nil
      row:Hide()
    end
  end
  if compact then
    win.title:SetText("Weggefährten: Raid bewerten (" .. shown .. ")")
    win:SetHeight(TOP + BOTTOM + perCol * (ns.COMPACT_H + 2))
  else
    win.title:SetText("Weggefährten: Gruppe bewerten")
    win:SetHeight(TOP + BOTTOM + math.max(shown, 1) * (ns.ROW_H + ROW_GAP))
  end
  win:Show()
end

function ns:SaveGroupRow(row)
  if not row.info then return false end
  return row:Save()
end

function ns:SaveGroupRating()
  local n = 0
  for _, row in ipairs(win.active or win.rows) do
    if ns:SaveGroupRow(row) then n = n + 1 end
  end
  if n > 0 then ns:Print(("%d Bewertung%s gespeichert."):format(n, n == 1 and "" or "en")) end
  win:Hide()
  ns:FlushGreetings() -- Botenrabe: draußen sofort, in der Instanz nach dem Verlassen
end
