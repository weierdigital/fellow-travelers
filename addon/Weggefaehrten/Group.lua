-- Weggefährten: Gruppe beobachten. Treffen in die Chronik schreiben, beim Beitritt schlecht bewerteter Spieler
-- warnen und nach dem Dungeon alle Mitspieler (auch die, die schon gegangen sind) zum Bewerten anbieten.
local _, ns = ...
local L = ns.L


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
  local msg = L["|cffff4040Warning:|r %s is in your group: %s %s%s"]:format(
    ns.ColoredName(p), ns.Stars(s.stars, 12), ns.StarLabel(s.stars), tags and (" (" .. tags .. ")") or "")
  ns:Print(msg)
  if s.note then ns:Print("|cffccccaa\"" .. s.note .. "\"|r") end
  ns:JoinSound(false)
  ns:OfferTellLeader(p, s)
end

-- Ton beim Beitritt (nur für dich): gut = Glocke, schlecht = Warnton; höchstens alle 3 s (Raid-Aufbau)
local lastSound = 0
function ns:JoinSound(good)
  if not ns:Opt("joinSound") or not PlaySound or not SOUNDKIT then return end
  if GetTime and GetTime() - lastSound < 3 then return end
  lastSound = GetTime and GetTime() or 0
  local id = good and (SOUNDKIT.IG_PLAYER_INVITE or SOUNDKIT.READY_CHECK) or SOUNDKIT.RAID_WARNING
  if id then PlaySound(id) end
end

-- Raid: Hinweis an den Raidleiter, nur nach Rückfrage (Fenster mit dem Text), je Spieler einmal pro Raid.
-- Text in der Sprache des Raidleiters, wenn du sie kennst, sonst in deiner.
local LEADER_TEXT = {
  de = "Hinweis von mir: %s hat bei mir %d von 5 Sternen%s, zuletzt %s.",
  en = "Heads-up: %s has %d of 5 stars in my list%s, last time %s.",
  fr = "Pour info : %s a %d étoiles sur 5 dans ma liste%s, la dernière fois %s.",
}

local function RaidLeader()
  for i = 1, (GetNumGroupMembers() or 0) do
    local unit = "raid" .. i
    if UnitExists(unit) and UnitIsGroupLeader and UnitIsGroupLeader(unit) then
      local name, realm = UnitName(unit)
      return ns.FullName(ns.Clean(name), ns.Clean(realm))
    end
  end
end

function ns:LeaderText(p, s, lang)
  local tags = {}
  for _, tag in ipairs(ns.TAGS) do if s.tags and s.tags[tag.id] and tag.bad then tags[#tags + 1] = tag.text end end
  local last = ns:LastRating(p)
  local when = last and (date("%d.%m.", last.t) .. (last.zone and (" " .. last.zone) or "")) or "?"
  return (LEADER_TEXT[lang] or LEADER_TEXT.en):format(ns.ShortName(p.name), s.stars,
    #tags > 0 and (" (" .. table.concat(tags, ", ") .. ")") or "", when)
end

function ns:OfferTellLeader(p, s)
  if not (ns:Opt("tellLeader") and IsInRaid() and s and s.stars) then return end
  if UnitIsGroupLeader and UnitIsGroupLeader("player") then return end
  local leader = RaidLeader()
  if not leader then return end
  local sess = ns.session
  if sess then
    sess.told = sess.told or {}
    if sess.told[p.id] then return end
    sess.told[p.id] = true
  end
  local lp = ns:Find(leader)
  local msg = ns:LeaderText(p, s, lp and lp.lang or ns:DefaultWhisperLang())
  StaticPopup_Show("WEGGEFAEHRTEN_TELL_LEADER",
    L["Tell the raid leader %s?"]:format(ns.ShortName(leader)) .. "\n\n|cffffd100" .. msg .. "|r", nil,
    { target = leader, msg = msg })
end

StaticPopupDialogs.WEGGEFAEHRTEN_TELL_LEADER = {
  text = "%s",
  button1 = L["Send"],
  button2 = NO or "No",
  OnAccept = function(_, d) if d and ns.Whisper then ns:Whisper(d.msg, d.target) end end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- Vote-Kick: Ziel und Grund merken; verschwindet das Ziel danach aus der Gruppe, bekommt es „Vote-kicked“
-- (Grund als Notiz, wenn noch keine da ist). Du selbst wirst nie markiert.
function ns:NoteKickVote()
  if not GetLFGBootProposal then return end
  local ok, _, _, _, target, _, _, _, _, reason = pcall(GetLFGBootProposal)
  target = ok and ns.Clean(target)
  if type(target) ~= "string" or target == "" then return end
  ns.pendingKick = { name = target, reason = ns.Clean(reason), t = time() }
end

function ns:CheckKick()
  local k = ns.pendingKick
  if not k then return end
  if time() - k.t > 120 then ns.pendingKick = nil return end
  local full = ns.FullName(k.name)
  if not full or full == ns.FullName(ns.Clean(UnitName("player"))) then ns.pendingKick = nil return end
  for _, unit in ipairs(GroupUnits()) do
    local info = UnitExists(unit) and ns:UnitInfo(unit)
    if info and ns.FullName(info.name, info.realm) == full then return end -- noch da
  end
  ns.pendingKick = nil
  if ns:Opt("markKicks") then ns:MarkKicked(full, k.reason) end
end

function ns:MarkKicked(full, reason)
  local s = ns.session or ns.lastSession
  local info
  for _, m in pairs(s and s.members or {}) do
    if ns.FullName(m.name, m.realm) == full then info = m end
  end
  local p = ns:Resolve(info or { name = full })
  if not p then return end
  local e = ns:CurrentRating(p, s)
  local tags = {}
  for id in pairs(e and e.tags or {}) do tags[id] = true end
  tags.kicked = true
  local data = { tags = tags, role = info and info.role }
  if reason and reason ~= "" and not (e and e.note) then data.note = reason end
  ns:Rate(p, data)
  ns:Print(L["%s was vote-kicked and is now marked."]:format(ns.ColoredName(p)))
end

ns:On("LFG_BOOT_PROPOSAL_UPDATE", function() ns:NoteKickVote() end)

function ns:ScanGroup()
  if not ns.db then return end
  if not IsInGroup() then
    if ns.session then
      -- Gruppe nach einem Dungeon verlassen: jetzt ist Zeit zum Bewerten
      if ns.session.instance and not ns.session.prompted then C_Timer.After(2, function() ns.PromptAfterDungeon() end) end
      ns.wasInDungeon = nil
      ns.session.done = true
      ns.lastSession = ns.session
      ns:Remember(ns.session)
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
  local present = {}
  for _, unit in ipairs(GroupUnits()) do
    local info = ns:UnitInfo(unit)
    local full = info and ns.FullName(info.name, info.realm)
    local key = info and (info.guid or full)
    if key then present[key] = true end
    if key and not s.members[key] then
      info.joined = time()
      s.members[key] = info
      s.order[#s.order + 1] = key
      local p = ns:Find(full, info.guid)
      if info.bnet and p then p.bnet = info.bnet end
      -- Gilde und Freunde: kein Ton, keine Warnung, kein Wiedersehen, kein Treffen in der Chronik
      if p and not info.circle and ns:Opt("warnJoin") then ns:Warn(p, info) end
      if p and not info.circle and ns.OnMemberJoined then ns:OnMemberJoined(p, s) end
      if logMeetings and not info.circle then
        p = ns:Resolve(info)
        if p and not s.meet[p.id] then s.meet[p.id] = ns:AddMeeting(p, info, s.instance) end
      end
    elseif key then
      local known = s.members[key]
      known.level = info.level or known.level
      known.role = info.role or known.role
      known.circle = info.circle or known.circle
      known.left, known.early = nil, nil -- wieder da
    end
  end
  -- Wer fehlt, ist gegangen. „Früh weg“ nur im Dungeon, bevor er geschafft oder verlassen wurde.
  for key, m in pairs(s.members) do
    if not present[key] and not m.left then
      m.left = time()
      m.early = (s.instance and not s.done and DungeonName() ~= nil) and true or nil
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
local RECENT_SECONDS = 24 * 3600 -- so lange bleiben Gruppen zum Nachbewerten
local RECENT_MAX = 6

local function Snapshot(s)
  if not s then return nil end
  return { id = s.id, instance = s.instance, prompted = s.prompted, members = s.members, order = s.order, raid = s.raid,
           done = s.done }
end

local function Revive(s, maxAge)
  if type(s) ~= "table" or type(s.members) ~= "table" or type(s.order) ~= "table" then return nil end
  if time() - (s.id or 0) > (maxAge or KEEP_SECONDS) then return nil end
  s.meet = {} -- Treffen-Einträge sind Verweise in die Chronik und werden nicht gespeichert
  return s
end

-- Letzte Gruppen (neueste zuerst), damit „Nicht jetzt“ nichts verliert
ns.recent = {}
function ns:Remember(s)
  if not s or #s.order == 0 then return end
  for i = #ns.recent, 1, -1 do
    local r = ns.recent[i]
    if r == s or r.id == s.id or time() - (r.id or 0) > RECENT_SECONDS then table.remove(ns.recent, i) end
  end
  table.insert(ns.recent, 1, s)
  while #ns.recent > RECENT_MAX do table.remove(ns.recent) end
end

-- Letzte Gruppen ohne die zu alten
function ns:RecentGroups()
  for i = #ns.recent, 1, -1 do
    if time() - (ns.recent[i].id or 0) > RECENT_SECONDS then table.remove(ns.recent, i) end
  end
  return ns.recent
end

ns:On("PLAYER_LOGOUT", function()
  if not ns.db or ns.demo then return end
  local recent = {}
  for _, s in ipairs(ns:RecentGroups()) do recent[#recent + 1] = Snapshot(s) end
  ns.db.group = { cur = Snapshot(ns.session), last = Snapshot(ns.lastSession), recent = recent }
end)

ns:On("ADDON_LOADED", function(name)
  if name ~= ns.ADDON or not ns.db then return end
  local g = ns.db.group
  ns.db.group = nil
  if type(g) ~= "table" then return end
  ns.restoredSession = Revive(g.cur)
  ns.lastSession = ns.lastSession or Revive(g.last)
  for i = #(type(g.recent) == "table" and g.recent or {}), 1, -1 do
    local s = Revive(g.recent[i], RECENT_SECONDS)
    if s then ns:Remember(s) end
  end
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

-- Bewertet wird nur, wer lange genug dabei war: MIN_TOGETHER Sekunden oder ein gemeinsam besiegter Boss.
-- Schon bewertete bleiben immer sichtbar (zum Ändern).
ns.MIN_TOGETHER = 5 * 60
function ns:Eligible(m, s)
  if m.circle and not ns:Opt("rateCircle") then -- Gilde und Freunde nur, wenn gewünscht (oder schon bewertet)
    local p = ns:Find(ns.FullName(m.name, m.realm), m.guid)
    return SessionRating(p, s) ~= nil
  end
  if not m.joined or m.boss then return true end
  if ((m.left or time()) - m.joined) >= ns.MIN_TOGETHER then return true end
  local p = ns:Find(ns.FullName(m.name, m.realm), m.guid)
  return SessionRating(p, s) ~= nil
end

-- Bewertbare Mitspieler und wie viele davon schon bewertet sind
local function RatedCount(s)
  local n, total = 0, 0
  for _, key in ipairs(s.order) do
    local info = s.members[key]
    if info and ns:Eligible(info, s) then
      total = total + 1
      local p = ns:Find(ns.FullName(info.name, info.realm), info.guid)
      if SessionRating(p, s) then n = n + 1 end
    end
  end
  return n, total
end

-- Gemeinsamer Boss: alle, die gerade dabei sind, zählen als bewertbar
ns:On("ENCOUNTER_END", function(_, _, _, _, success)
  local s = ns.session
  if not s or success ~= 1 then return end
  for _, m in pairs(s.members) do if not m.left then m.boss = true end end
end)

local function PromptAfterDungeon()
  local s = ns.session or ns.lastSession
  if not s or s.prompted or #s.order == 0 then return end
  if not ns:Opt("afterDungeon") then
    -- ab Werk kein Fenster: die ersten drei Male ein kurzer Tipp im Chat
    local rated, total = RatedCount(s)
    if total > 0 and rated < total then
      s.prompted = true
      ns:Hint("afterDungeon", L["Rate your group: right-click your own portrait > Rate group, or type /wf group."], 3)
    end
    return
  end
  if InCombatLockdown and InCombatLockdown() then ns.promptAfterCombat = true return end
  s.prompted = true
  local rated, total = RatedCount(s)
  if total == 0 or rated >= total then return end -- niemand lange genug dabei oder alle schon bewertet
  ns:OpenGroupRating(false)
end
ns.PromptAfterDungeon = PromptAfterDungeon -- auch aus ScanGroup (Gruppe verlassen)

ns:On("GROUP_ROSTER_UPDATE", function() ns:ScanGroup() ns:CheckKick() end)
-- Ende eines Dungeons: abgeschlossen (LFG_COMPLETION_REWARD), lebend verlassen oder Gruppe verlassen.
-- Nach einem Wipe landet man tot bzw. als Geist auf dem Friedhof draußen: das ist kein Ende (Leichenlauf),
-- also kein Fenster und der Dungeon läuft weiter.
local function DeadOrGhost()
  local ok, dead = pcall(function() return UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") end)
  return ok and ns.Clean(dead) and true or false
end

ns:On("PLAYER_ENTERING_WORLD", function()
  ns:ScanGroup()
  local inDungeon = DungeonName() ~= nil
  if ns.wasInDungeon and not inDungeon then
    if DeadOrGhost() then return end -- Wipe: weiter als „im Dungeon“ merken, nichts fragen
    local s = ns.session or ns.lastSession
    if s then s.done = true end -- Dungeon verlassen: wer jetzt geht, ist nicht „früh weg“
    C_Timer.After(2, PromptAfterDungeon)
  end
  ns.wasInDungeon = inDungeon
end)
ns:On("LFG_COMPLETION_REWARD", function()
  local s = ns.session
  if s then s.done = true end
  C_Timer.After(4, PromptAfterDungeon)
end)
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

-- Gruppen zur Auswahl: aktuelle, dann die letzten 24 Stunden
local function Choices()
  local out, seen = {}, {}
  for _, s in ipairs({ ns.session or false, ns.lastSession or false }) do
    if s and not seen[s.id] then seen[s.id] = true out[#out + 1] = s end
  end
  for _, s in ipairs(ns:RecentGroups()) do
    if not seen[s.id] and #s.order > 0 then seen[s.id] = true out[#out + 1] = s end
  end
  return out
end

local function GroupLabel(s)
  local rated, total = RatedCount(s)
  return (s.instance or L["Group"]) .. " · " .. date("%H:%M", s.id) .. "  |cff999999"
    .. L["%d of %d rated"]:format(rated, total) .. "|r"
end

local function BuildGroupTab(p)
  win = p
  local C = ns.COLS
  local rowW = p.width - 34
  p.pick = ns:Dropdown(p, 300, {
    title = L["Earlier groups (24 h)"],
    items = function()
      local out = {}
      for _, s in ipairs(Choices()) do out[#out + 1] = { id = s.id, text = GroupLabel(s) } end
      return out
    end,
    get = function() return p.sessionRef and p.sessionRef.id end,
    set = function(id)
      for _, s in ipairs(Choices()) do if s.id == id then ns:SaveGroupRows() p.chosen = s end end
      ns:ShowTab("gruppe")
    end,
  })
  p.pick:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, 26)
  Header(p, L["Player"], C.name)
  Header(p, L["History"], C.hist)
  p.langHead = Header(p, L["Lang"], C.lang)
  Header(p, L["Stars"], C.stars)
  Header(p, L["Note"], C.note + 6)
  local marksHead = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  marksHead:SetPoint("TOPRIGHT", p, "TOPRIGHT", -54, -6)
  marksHead:SetText(L["Tags"])

  p.scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
  p.scroll:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -22)
  p.scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -26, 40)
  p.list = CreateFrame("Frame", nil, p.scroll)
  p.list:SetSize(rowW, 10)
  p.scroll:SetScrollChild(p.list)
  p.rows = {}
  for i = 1, MAX_ROWS do
    local row = ns:CompactRow(p.list, rowW, {
      noteHint = L["Note (Tab: next)"],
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
  p.empty:SetText(L["No group.\nAfter your next dungeon your group mates show up here."])

  local function Refresh() for _, r in ipairs(p.rows) do if r.info then r:Refresh() end end end
  p.greet = ns:Check(p, L["Raven: short whisper (5 and 1 star)"], function(on) ns:SetOpt("greetWhisper", on) Refresh() end)
  p.greet:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 4, 8)
  p.raidNote = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.raidNote:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 8, 14)
  p.raidNote:SetText(L["Raid: the raven never whispers on its own here."])
  p.auto = ns:Check(p, L["Ask after every dungeon"], function(on) ns:SetOpt("afterDungeon", on) end)
  p.auto:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 300, 8)
  p.save = ns:Button(p, L["Save"], 110, function() ns:SaveGroupRating() end)
  p.save:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -4, 8)
end

-- Inhalt des Reiters für die aktuelle (oder letzte) Gruppe
local function FillGroupTab(p)
  local s = p.chosen or ns.session or ns.lastSession
  p.sessionRef = s
  p.pick:SetShown(#Choices() > 1)
  p.pick:Refresh()
  p.greet:SetChecked(ns:Opt("greetWhisper"))
  p.langHead:SetShown(ns:RavenOn())
  p.auto:SetChecked(ns:Opt("afterDungeon"))
  local keys = {}
  if s then
    for _, key in ipairs(s.order) do
      if s.members[key] and ns:Eligible(s.members[key], s) then keys[#keys + 1] = key end
    end
  end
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
      row:SetLeftEarly(info.early)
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
      .. L["%d players · %d rated"]:format(shown, rated))
  end
end

ns:AddTab("gruppe", "Group", BuildGroupTab, FillGroupTab)

-- manual = true: per /wf gruppe, Rechtsklick auf dich oder Knopf (auch ohne Dungeon)
function ns:OpenGroupRating(manual)
  if manual then ns:ScanGroup() end
  if win then win.chosen = nil end
  local s = ns.session or ns.lastSession
  if not s or #s.order == 0 then
    ns:Print(L["No group to rate found."])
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
  if n > 0 then ns:Print(n == 1 and L["1 rating saved."] or L["%d ratings saved."]:format(n)) end
  ns:CloseMain()
  ns:FlushGreetings() -- Botenrabe: draußen sofort, in der Instanz nach dem Verlassen
end
