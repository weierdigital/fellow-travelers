-- Weggefährten: Gruppe beobachten. Treffen in die Chronik schreiben, beim Beitritt schlecht bewerteter Spieler
-- warnen und nach dem Dungeon alle Mitspieler (auch die, die schon gegangen sind) zum Bewerten anbieten.
local _, ns = ...

local MAX_ROWS = 10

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
    return
  end
  if InCombatLockdown and InCombatLockdown() then ns.scanAfterCombat = true return end
  local s = ns.session
  if not s then
    s = { id = time(), members = {}, order = {}, meet = {} }
    ns.session = s
  end
  local dungeon = DungeonName()
  if dungeon then s.instance = dungeon end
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
    for _, e in pairs(s.meet) do e.zone = s.instance end
  end
end

-- Nach dem Dungeon fragen ---------------------------------------------------------------------------
local function PromptAfterDungeon()
  if not ns:Opt("afterDungeon") then return end
  local s = ns.session or ns.lastSession
  if not s or s.prompted or #s.order == 0 then return end
  if InCombatLockdown and InCombatLockdown() then ns.promptAfterCombat = true return end
  s.prompted = true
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
local win

local function BuildRow(parent, i)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(560, 26)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -40 - (i - 1) * 28)
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.name:SetPoint("LEFT", row, "LEFT", 4, 0)
  row.name:SetWidth(150)
  row.name:SetJustifyH("LEFT")
  row.stars = ns:StarPicker(row, 18)
  row.stars:SetPoint("LEFT", row, "LEFT", 160, 0)
  row.note = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
  row.note:SetSize(230, 20)
  row.note:SetPoint("LEFT", row, "LEFT", 270, 0)
  row.note:SetAutoFocus(false)
  row.note:SetMaxLetters(ns.NOTE_MAX)
  row.more = ns:Button(row, "Mehr", 50, function()
    ns:SaveGroupRow(row)
    ns:OpenEditor(row.info)
  end)
  row.more:SetPoint("LEFT", row.note, "RIGHT", 6, 0)
  return row
end

local function BuildGroupWindow()
  local f = ns:Window("WeggefaehrtenGroup", 600, 120 + MAX_ROWS * 28, "Weggefährten: Gruppe bewerten")
  f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.hint:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -28)
  f.rows = {}
  for i = 1, MAX_ROWS do f.rows[i] = BuildRow(f, i) end
  f.save = ns:Button(f, "Speichern", 110, function() ns:SaveGroupRating() end)
  f.save:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
  f.later = ns:Button(f, "Nicht jetzt", 100, function() f:Hide() end)
  f.later:SetPoint("RIGHT", f.save, "LEFT", -8, 0)
  f.auto = ns:Check(f, "Nach jedem Dungeon fragen", function(on) ns:SetOpt("afterDungeon", on) end)
  f.auto:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 14)
  return f
end

local function SessionRating(p, s)
  local e = p and ns:LastRating(p)
  if e and (e.gs == s.id or time() - e.t < ns.MERGE_SECONDS) then return e end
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
  win.hint:SetText((s.instance and (s.instance .. " · ") or "") .. "Sterne anklicken, Notiz optional. Leere Zeilen werden nicht gespeichert.")
  win.auto:SetChecked(ns:Opt("afterDungeon"))
  for i, row in ipairs(win.rows) do
    local key = s.order[i]
    local info = key and s.members[key]
    row.info = info
    if info then
      local p = ns:Find(ns.FullName(info.name, info.realm), info.guid)
      local e = SessionRating(p, s)
      local role = info.role and ns.ROLE_TEXT[info.role]
      row.name:SetText("|c" .. ns.ClassColor(info.class) .. ns.ShortName(ns.FullName(info.name, info.realm)) .. "|r"
        .. " |cffaaaaaa" .. (info.level and ("L" .. info.level) or "") .. (role and (" " .. role) or "") .. "|r")
      row.stars:Set(e and e.stars or 0)
      row.prevStars = e and e.stars or 0
      row.prevNote = e and e.note or ""
      row.note:SetText(row.prevNote)
      row:Show()
    else
      row:Hide()
    end
  end
  win:Show()
end

function ns:SaveGroupRow(row)
  if not row.info then return false end
  local stars = row.stars.value or 0
  local note = row.note:GetText() or ""
  local data = {}
  if stars ~= row.prevStars then data.stars = stars end
  if note ~= row.prevNote then data.note = note end
  if data.stars == nil and data.note == nil then return false end
  if (data.stars or 0) == 0 and row.prevStars == 0 and note == "" then return false end
  ns:RateInfo(row.info, data)
  row.prevStars, row.prevNote = stars, note
  return true
end

function ns:SaveGroupRating()
  local n = 0
  for _, row in ipairs(win.rows) do
    if ns:SaveGroupRow(row) then n = n + 1 end
  end
  if n > 0 then ns:Print(("%d Bewertung%s gespeichert."):format(n, n == 1 and "" or "en")) end
  win:Hide()
end
