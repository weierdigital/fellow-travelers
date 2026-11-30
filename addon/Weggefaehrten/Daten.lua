-- Weggefährten: Daten sichern und zeigen.
--   Export/Import als Text (zum Sichern oder Umziehen): eine Zeile je Spieler (P) und je Eintrag (E), Felder mit „~“
--   getrennt, Sonderzeichen als %XX. Import liest nur dieses Format (kein Lua, nichts wird ausgeführt) und ergänzt:
--   bekannte Spieler über GUID oder Name, Einträge ohne Doppelte (gleiche Zeit und Art).
--   Beispieldaten (/wf demo): tauscht die Chronik und die Gruppe nur im Speicher gegen erfundene Spieler (für
--   Screenshots). Nichts davon wird gespeichert, der Botenrabe schweigt; beim Ausloggen kommt alles zurück.
local _, ns = ...
local L = ns.L

local HEADER = "FT1"

local function Enc(v)
  if v == nil then return "" end
  return (tostring(v):gsub("[%%~\n\r|]", function(c) return ("%%%02X"):format(c:byte()) end))
end

local function Dec(v)
  if v == nil or v == "" then return nil end
  return (v:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function TagList(tags)
  local ids = {}
  for id in pairs(tags or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  return table.concat(ids, ",")
end

function ns:ExportText()
  local lines = { HEADER }
  local ids = {}
  for id in pairs(ns.db.players) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local p = ns.db.players[id]
    lines[#lines + 1] = table.concat({ "P", Enc(p.name), Enc(p.guid), Enc(p.class), Enc(p.level), Enc(p.lang),
      Enc(table.concat(p.old or {}, ",")), Enc(p.last) }, "~")
    for _, e in ipairs(p.entries) do
      lines[#lines + 1] = table.concat({ "E", Enc(e.t), Enc(e.kind), Enc(e.stars), Enc(TagList(e.tags)), Enc(e.lvl),
        Enc(e.role), Enc(e.zone), Enc(e.me), Enc(e.myLvl), Enc(e.n), Enc(e.note) }, "~")
    end
  end
  return table.concat(lines, "\n")
end

local function Split(line)
  local out = {}
  for field in (line .. "~"):gmatch("([^~]*)~") do out[#out + 1] = field end
  return out
end

-- Text einlesen und ergänzen. Liefert neue Spieler, neue Einträge (oder nil, Fehlertext)
function ns:ImportText(text)
  if type(text) ~= "string" or not text:find("^%s*" .. HEADER) then return nil, L["This is not an export from this addon."] end
  local newPlayers, newEntries = 0, 0
  local p, seen
  for line in text:gmatch("[^\n]+") do
    line = line:gsub("\r", "")
    local f = Split(line)
    if f[1] == "P" and Dec(f[2]) then
      local name, guid = Dec(f[2]), Dec(f[3])
      p = (guid and ns.byGuid[guid]) or ns.byName[name]
      if not p then
        p = { id = ns.db.nextId, name = name, guid = guid, entries = {} }
        ns.db.nextId = ns.db.nextId + 1
        ns.db.players[p.id] = p
        newPlayers = newPlayers + 1
      end
      p.guid = p.guid or guid
      p.class = p.class or Dec(f[4])
      p.level = p.level or tonumber(Dec(f[5]) or "")
      p.lang = p.lang or Dec(f[6])
      p.last = math.max(p.last or 0, tonumber(Dec(f[8]) or "") or 0)
      local old = Dec(f[7])
      if old then
        p.old = p.old or {}
        for n in old:gmatch("[^,]+") do
          local have = false
          for _, o in ipairs(p.old) do if o == n then have = true end end
          if not have and n ~= p.name then table.insert(p.old, n) end
        end
      end
      seen = {}
      for _, e in ipairs(p.entries) do seen[(e.t or 0) .. (e.kind or "")] = true end
      ns.byName[p.name] = ns.byName[p.name] or p
      if p.guid then ns.byGuid[p.guid] = p end
    elseif f[1] == "E" and p then
      local t, kind = tonumber(Dec(f[2]) or ""), Dec(f[3])
      if t and (kind == "r" or kind == "m") and not seen[t .. kind] then
        local e = { t = t, kind = kind, stars = tonumber(Dec(f[4]) or ""), lvl = tonumber(Dec(f[6]) or ""),
                    role = Dec(f[7]), zone = Dec(f[8]), me = Dec(f[9]), myLvl = tonumber(Dec(f[10]) or ""),
                    n = tonumber(Dec(f[11]) or ""), note = Dec(f[12]) }
        local tags = Dec(f[5])
        if tags then
          e.tags = {}
          for id in tags:gmatch("[^,]+") do if ns.TAG_BY_ID[id] then e.tags[id] = true end end
          if not next(e.tags) then e.tags = nil end
        end
        if e.stars and (e.stars < 1 or e.stars > 5) then e.stars = nil end
        table.insert(p.entries, e)
        seen[t .. kind] = true
        newEntries = newEntries + 1
      end
    end
  end
  for _, pl in pairs(ns.db.players) do table.sort(pl.entries, function(a, b) return (a.t or 0) < (b.t or 0) end) end
  ns:RebuildIndex()
  if ns.OnChanged then ns:OnChanged() end
  return newPlayers, newEntries
end

-- Fenster mit großem Textfeld (Export: markiert zum Kopieren, Import: zum Einfügen)
local box
local function TextWindow()
  if box then return box end
  local f = CreateFrame("Frame", "WeggefaehrtenTextWindow", UIParent, "PortraitFrameTemplate")
  f:SetSize(520, 420)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  if UISpecialFrames then table.insert(UISpecialFrames, "WeggefaehrtenTextWindow") end
  f.fill = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.fill:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -20)
  f.fill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
  f.fill:SetColorTexture(0.06, 0.06, 0.08, 0.96)
  f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.hint:SetPoint("TOPLEFT", f, "TOPLEFT", 66, -32)
  f.hint:SetWidth(430)
  f.hint:SetJustifyH("LEFT")
  f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -70)
  f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -32, 44)
  f.edit = CreateFrame("EditBox", nil, f.scroll)
  f.edit:SetMultiLine(true)
  f.edit:SetAutoFocus(false)
  f.edit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
  f.edit:SetWidth(460)
  f.edit:SetMaxLetters(0)
  f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
  f.scroll:SetScrollChild(f.edit)
  f.action = ns:Button(f, "", 120, function() if f.onAction then f.onAction(f.edit:GetText()) end end)
  f.action:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
  f.close = ns:Button(f, L["Done"], 100, function() f:Hide() end)
  f.close:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
  f:Hide()
  box = f
  return f
end

function ns:OpenExport()
  if not ns.db then return end
  local f = TextWindow()
  if f.SetTitle then f:SetTitle(ns.TITLE .. ": " .. L["Export"]) end
  f.hint:SetText(L["Copy the text with Ctrl+A and Ctrl+C and keep it somewhere safe. Import adds it back later."])
  f.edit:SetText(ns:ExportText())
  f.action:Hide()
  f.onAction = nil
  f:Show()
  f.edit:SetFocus()
  f.edit:HighlightText()
end

function ns:OpenImport()
  if not ns.db then return end
  local f = TextWindow()
  if f.SetTitle then f:SetTitle(ns.TITLE .. ": " .. L["Import"]) end
  f.hint:SetText(L["Paste an export with Ctrl+V. Known players are completed, nothing is deleted."])
  f.edit:SetText("")
  f.action:SetText(L["Import"])
  f.action:Show()
  f.onAction = function(text)
    local players, entries = ns:ImportText(text)
    if not players then ns:Print(entries) return end
    ns:Print(L["Import done: %d new players, %d new entries."]:format(players, entries))
    f:Hide()
  end
  f:Show()
  f.edit:SetFocus()
end

-- Beispieldaten (Forever: Level bis 60, Dungeons passend zu Level 48-52) ------------------------------
local DEMO = {
  { name = "Brakka", class = "WARRIOR", role = "TANK", level = 52, stars = 5, tags = { tank = true, nett = true },
    note = "Calm pulls, explains the bosses", meets = 4 },
  { name = "Liandra", class = "PRIEST", role = "HEALER", level = 51, stars = 5, tags = { heal = true }, meets = 2, lang = "fr" },
  { name = "Vexmora", class = "MAGE", role = "DAMAGER", level = 50, stars = 4, tags = { dd = true }, meets = 1, lang = "en" },
  { name = "Torvik", class = "HUNTER", role = "DAMAGER", level = 49, stars = 3, meets = 1 },
  { name = "Grimzag", class = "ROGUE", role = "DAMAGER", level = 48, stars = 1, tags = { ninja = true },
    note = "Needs on everything" },
  { name = "Selunea", class = "DRUID", role = "HEALER", level = 52, meets = 3 },
}

local function DemoPlayers()
  local players, now, realm = {}, time(), ns.MyRealm()
  for i, d in ipairs(DEMO) do
    local p = { id = 100000 + i, name = d.name .. "-" .. realm, guid = "Player-0-DEMO" .. i, class = d.class,
                level = d.level, lang = d.lang, last = now - i * 3600, entries = {} }
    for k = d.meets or 0, 1, -1 do -- älteste zuerst, wie in einer echten Chronik
      table.insert(p.entries, { t = now - (k * 6 + i) * 86400, kind = "m", lvl = d.level - 1, role = d.role,
        zone = "Zul'Farrak" })
    end
    if d.stars or d.tags then
      table.insert(p.entries, { t = now - i * 3600, kind = "r", stars = d.stars, tags = d.tags, note = d.note,
        lvl = d.level, role = d.role, zone = "Maraudon" })
    end
    players[p.id] = p
  end
  return players
end

local function DemoSession(players)
  local s = { id = time(), members = {}, order = {}, meet = {}, instance = "Maraudon" }
  for i = 1, 5 do
    local p, d = players[100000 + i], DEMO[i]
    -- Realm kann leer sein (Forever liefert für den eigenen Realm keinen Namen): Name immer direkt setzen
    local realm = ns.MyRealm()
    s.members[p.guid] = { name = d.name, realm = realm ~= "" and realm or nil, guid = p.guid, class = p.class,
                          level = p.level, role = d.role }
    s.order[#s.order + 1] = p.guid
  end
  return s
end

local function Restore()
  if not ns.demo then return end
  ns.db.players, ns.session, ns.lastSession = ns.demo.players, ns.demo.session, ns.demo.lastSession
  ns.demo = nil
  ns:RebuildIndex()
end

function ns:ToggleDemo()
  if not ns.db then return end
  if ns.demo then
    Restore()
    if ns.CloseMain then ns:CloseMain() end
    ns:Print(L["Example data off. Your own chronicle is back."])
    return
  end
  ns.demo = { players = ns.db.players, session = ns.session, lastSession = ns.lastSession }
  ns.db.players = DemoPlayers()
  ns.session = DemoSession(ns.db.players)
  ns.lastSession = nil
  ns:RebuildIndex()
  ns:Print(L["Example data on (for screenshots, nothing is saved). /wf demo again turns it off."])
  if ns.ShowTab then ns:ShowTab("gruppe") end
end

-- Vor allen anderen PLAYER_LOGOUT-Handlern (Datei steht vor Group.lua/Gruss.lua in der TOC): echte Daten zurück
ns:On("PLAYER_LOGOUT", Restore)
