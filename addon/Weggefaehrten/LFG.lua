-- Weggefährten: Anbindung an das Fremd-Addon „LFG - How It Should Be“ (globale Tabelle LFGEnhanced).
-- Es ersetzt die Gruppenliste des Gruppenfinders und füllt den Tooltip einer Liste über
-- LFGEnhanced.PopulateListingTooltip(tooltip, entry). Wir hängen uns dahinter (hooksecurefunc, ändert nichts am
-- Ablauf) und ergänzen deine Bewertung für Anführer und Mitglieder, die du kennst. Fehlt das Addon, passiert nichts.
-- entry: { isGroup, name, leader = { name, class }, members = { { name, class, role, isLeader }, ... } }
local _, ns = ...
local L = ns.L

local MAX_LINES = 6

local function Text(v)
  v = ns.Clean(v)
  return type(v) == "string" and v ~= "" and v or nil
end

-- Alle Namen der Liste, Anführer zuerst, ohne Doppelte
local function Names(entry)
  local out, seen = {}, {}
  local function add(name, class, leader)
    local full = Text(name) and ns.FullName(Text(name))
    if full and not seen[full] then
      seen[full] = true
      out[#out + 1] = { full = full, class = ns.Clean(class), leader = leader }
    end
  end
  local leader = type(entry.leader) == "table" and entry.leader or nil
  add(leader and leader.name or entry.name, leader and leader.class or entry.class, true)
  if type(entry.members) == "table" then
    for _, m in ipairs(entry.members) do
      if type(m) == "table" then add(m.name, m.class, ns.Clean(m.isLeader) == true) end
    end
  end
  return out
end

ns.LFGNames = Names

-- Zeilen für den Tooltip; true, wenn etwas hinzukam
function ns:AddLFGLines(tooltip, entry)
  if not (tooltip and tooltip.AddLine and type(entry) == "table") then return false end
  local lines = {}
  for _, n in ipairs(Names(entry)) do
    local p = ns:Find(n.full)
    if p then
      local s = ns:Summary(p)
      if s.stars or s.tags or s.note or s.meetings > 0 then lines[#lines + 1] = { p = p, s = s, leader = n.leader } end
    end
  end
  if #lines == 0 then return false end
  tooltip:AddLine(" ")
  tooltip:AddLine("|cff66ccff" .. ns.TITLE .. "|r")
  for i, l in ipairs(lines) do
    if i > MAX_LINES then
      tooltip:AddLine(L["|cff999999+%d more|r"]:format(#lines - MAX_LINES))
      break
    end
    local right = l.s.stars and (ns.Stars(l.s.stars, 12) .. " " .. ns.StarLabel(l.s.stars)) or L["|cff999999%dx met|r"]:format(l.s.meetings)
    tooltip:AddDoubleLine(ns.ColoredName(l.p) .. (l.leader and L[" |cffaaaaaa(leader)|r"] or ""), right)
    local tags = ns.TagText(l.s.tags)
    if tags then tooltip:AddLine("   " .. tags, 1, 1, 1, true) end
    if l.s.note then
      local note = #l.s.note > 80 and (l.s.note:sub(1, 77) .. "...") or l.s.note
      tooltip:AddLine("   \"" .. note .. "\"", 0.9, 0.9, 0.75, true)
    end
  end
  return true
end

local function Hook()
  local lfg = rawget(_G, "LFGEnhanced")
  if ns.lfgHooked or type(lfg) ~= "table" or type(lfg.PopulateListingTooltip) ~= "function" then return end
  ns.lfgHooked = true
  hooksecurefunc(lfg, "PopulateListingTooltip", function(tooltip, entry)
    local ok, err = pcall(ns.AddLFGLines, ns, tooltip, entry)
    if not ok and ns.debug then ns:Print("LFG hook: " .. tostring(err)) end
  end)
end

ns:On("ADDON_LOADED", Hook)
ns:On("PLAYER_LOGIN", Hook)

-- Farbmarke an seinen Zeilen (Gruppen, Spieler auf Gruppensuche, Flüsternachrichten an dich): Zeilen sind Frames
-- mit entry (Tabelle) und name (Schrift). Gesucht wird unter LFGParentFrame, nur solange es sichtbar ist.
local function ScanRows(frame, depth)
  if depth > 12 or not frame.IsVisible or not frame:IsVisible() then return end
  local entry = rawget(frame, "entry")
  if type(entry) == "table" and type(rawget(frame, "name")) == "table" then
    local fulls = {}
    for _, n in ipairs(Names(entry)) do fulls[#fulls + 1] = n.full end
    ns:MarkFrame(frame, ns:Verdict(fulls))
  end
  if frame.GetChildren then
    for _, child in ipairs({ frame:GetChildren() }) do ScanRows(child, depth + 1) end
  end
end
ns.ScanLFGRows = function(root) ScanRows(root, 0) end

local poll, elapsed = CreateFrame("Frame"), 0
poll:SetScript("OnUpdate", function(_, dt)
  elapsed = elapsed + (dt or 0)
  if elapsed < 0.5 then return end
  elapsed = 0
  local root = ns.lfgHooked and rawget(_G, "LFGParentFrame")
  if root and root.IsVisible and root:IsVisible() then pcall(ScanRows, root, 0) end
end)
