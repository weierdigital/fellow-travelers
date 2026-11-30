-- Weggefährten: Anbindung an den Gruppenfinder, unabhängig von Blizzards Funktionsnamen.
-- WoW: Forever nutzt den Classic-Gruppenfinder (LFGParentFrame/LFGBrowseFrame), Retail den LFGListFrame.
-- Statt einzelne Funktionen zu haken, wird gesucht: ein Eintrag ist ein Frame im Gruppenfinder mit resultID
-- (am Frame oder in seinen Listendaten); den Namen liefert C_LFGList.GetSearchResultInfo(resultID).leaderName.
local _, ns = ...

local ROOTS = { "LFGBrowseFrame", "LFGListFrame", "LFGParentFrame", "PVEFrame" }
local TOOLTIPS = { "GameTooltip", "LFGBrowseSearchEntryTooltip" }
local POLL = 0.4

ns.finder = { tooltips = {}, entries = 0 }

function ns.LeaderOf(resultID)
  if not (C_LFGList and C_LFGList.GetSearchResultInfo) or type(resultID) ~= "number" then return nil end
  local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
  return ok and type(info) == "table" and ns.Clean(info.leaderName) or nil
end

local function Roots()
  local out = {}
  for _, name in ipairs(ROOTS) do
    local f = _G[name]
    if type(f) == "table" and f.IsVisible then out[#out + 1] = f end
  end
  return out
end

local function Inside(frame, root)
  for _ = 1, 12 do
    if not frame then return false end
    if frame == root then return true end
    frame = frame.GetParent and frame:GetParent() or nil
  end
  return false
end

local function InFinder(frame)
  for _, root in ipairs(Roots()) do
    if root:IsVisible() and Inside(frame, root) then return true end
  end
  return false
end

-- resultID eines Eintrags: am Frame oder in den Listendaten, bis zu vier Ebenen nach oben
function ns.ResultIDOf(frame)
  for _ = 1, 4 do
    if type(frame) ~= "table" then return nil end
    local id = rawget(frame, "resultID")
    if type(id) == "number" then return id, frame end
    if frame.GetElementData then
      local ok, data = pcall(frame.GetElementData, frame)
      if ok and type(data) == "table" and type(data.resultID) == "number" then return data.resultID, frame end
      if ok and type(data) == "number" then return data, frame end
    end
    frame = frame.GetParent and frame:GetParent() or nil
  end
end

-- Tooltip --------------------------------------------------------------------------------------------
local busy = false
local function OnTooltipShow(tt)
  if busy or not (tt and tt.GetOwner) then return end
  local owner = tt:GetOwner()
  if not owner or not InFinder(owner) then return end
  if ns.diagUntil and time() <= ns.diagUntil then ns:DiagTooltip(tt, owner) end
  local id = ns.ResultIDOf(owner)
  local leader = id and ns.LeaderOf(id)
  if not leader then return end
  -- derselbe Tooltip ohne Neuaufbau: nicht doppelt anhängen
  local lines = tt.NumLines and tt:NumLines() or 0
  if tt.wfId == id and tt.wfLines == lines then return end
  busy = true
  local ok = pcall(function()
    if ns:AddTooltipLines(tt, ns:Find(ns.FullName(leader)), "Leiter " .. ns.ShortName(ns.FullName(leader))) then
      tt:Show()
    end
  end)
  busy = false
  tt.wfId, tt.wfLines = id, tt.NumLines and tt:NumLines() or 0
  if not ok and ns.debug then ns:Print("Tooltip im Gruppenfinder: Fehler") end
end

local function HookTooltips()
  for _, name in ipairs(TOOLTIPS) do
    local tt = _G[name]
    if type(tt) == "table" and tt.Show and not ns.finder.tooltips[name] then
      hooksecurefunc(tt, "Show", OnTooltipShow)
      ns.finder.tooltips[name] = true
    end
  end
end

-- Liste: Sterne hinter den Namen ----------------------------------------------------------------------
local function NameFontString(frame, short)
  local fs = rawget(frame, "Name")
  if type(fs) == "table" and fs.GetText then return fs end
  if not frame.GetRegions then return nil end
  for _, r in ipairs({ frame:GetRegions() }) do
    if r.GetObjectType and r:GetObjectType() == "FontString" then
      local text = r:GetText()
      if type(text) == "string" and not ns.Secret(text) and text:find(short, 1, true) then return r end
    end
  end
end

function ns.DecorateEntry(frame, id)
  local leader = ns.LeaderOf(id)
  if not leader then return false end
  local full, short = ns.FullName(leader)
  local p = full and ns:Find(full)
  local s = p and ns:Summary(p)
  if not (s and s.stars) then return true end
  local fs = NameFontString(frame, short)
  local text = fs and fs:GetText()
  if type(text) ~= "string" or ns.Secret(text) or text:find("RaidTargetingIcon", 1, true) then return true end
  fs:SetText(text .. "  " .. ns.StarBadge(s.stars))
  return true
end

-- Listen-Frames im Gruppenfinder suchen: ScrollBox (ForEachFrame) oder Frames mit resultID
local function FindScrollBox(frame, depth)
  if depth > 4 or type(frame) ~= "table" then return nil end
  if frame.ForEachFrame and frame.GetDataProvider then return frame end
  if not frame.GetChildren then return nil end
  for _, child in ipairs({ frame:GetChildren() }) do
    local found = FindScrollBox(child, depth + 1)
    if found then return found end
  end
end

local function ForEachEntry(fn)
  local n = 0
  for _, root in ipairs(Roots()) do
    if root:IsVisible() then
      local box = FindScrollBox(root, 0)
      ns.finder.scrollBox = ns.finder.scrollBox or (box ~= nil)
      if box then
        pcall(box.ForEachFrame, box, function(frame)
          local id = ns.ResultIDOf(frame)
          if id and fn(frame, id) then n = n + 1 end
        end)
      end
    end
  end
  return n
end
ns.ForEachFinderEntry = ForEachEntry

local poll = CreateFrame("Frame")
local elapsed = 0
poll:SetScript("OnUpdate", function(_, dt)
  elapsed = elapsed + (dt or 0)
  if elapsed < POLL then return end
  elapsed = 0
  local visible = false
  for _, root in ipairs(Roots()) do visible = visible or root:IsVisible() end
  if not visible then return end
  HookTooltips()
  local n = ForEachEntry(ns.DecorateEntry)
  if n > 0 then ns.finder.entries = n end
end)
ns.FinderPoll = function() elapsed = POLL poll:GetScript("OnUpdate")(poll, 0) end

HookTooltips()
ns:On("ADDON_LOADED", HookTooltips)
ns:On("PLAYER_LOGIN", HookTooltips)

-- Diagnose -------------------------------------------------------------------------------------------
-- /wf diag schreibt den Aufbau des Gruppenfinders in die SavedVariables (nach /reload lesbar).
local function Keys(frame)
  local out = {}
  for k, v in pairs(frame) do
    if type(k) == "string" and #out < 60 then
      local t = type(v)
      if t == "number" or t == "boolean" then out[#out + 1] = k .. "=" .. tostring(v)
      elseif t == "string" and not ns.Secret(v) then out[#out + 1] = k .. "=\"" .. v:sub(1, 40) .. "\""
      elseif t == "table" and v.GetObjectType then out[#out + 1] = k .. "[" .. tostring(v:GetObjectType()) .. "]"
      else out[#out + 1] = k .. ":" .. t end
    end
  end
  table.sort(out)
  return out
end

local function Describe(frame)
  if type(frame) ~= "table" then return tostring(frame) end
  local d = { name = frame.GetDebugName and frame:GetDebugName() or "?", keys = Keys(frame), texts = {} }
  if frame.GetRegions then
    for _, r in ipairs({ frame:GetRegions() }) do
      if r.GetObjectType and r:GetObjectType() == "FontString" then
        local t = r:GetText()
        if type(t) == "string" and not ns.Secret(t) and t ~= "" then d.texts[#d.texts + 1] = t end
      end
    end
  end
  if frame.GetElementData then
    local ok, data = pcall(frame.GetElementData, frame)
    if ok then d.elementData = type(data) == "table" and Keys(data) or tostring(data) end
  end
  return d
end

function ns:DiagTooltip(tt, owner)
  local diag = ns.db.diag
  if not diag or #diag.tooltips >= 6 then return end
  local chain, f = {}, owner
  for i = 1, 4 do
    if not f then break end
    chain[i] = Describe(f)
    f = f.GetParent and f:GetParent() or nil
  end
  local first = tt.GetName and _G[(tt:GetName() or "") .. "TextLeft1"]
  table.insert(diag.tooltips, { tooltip = tt.GetName and tt:GetName(), line1 = first and first:GetText(), owner = chain })
end

function ns:Diagnose()
  local diag = { time = date("%Y-%m-%d %H:%M"), globals = {}, roots = {}, tooltips = {}, entries = {} }
  for k, v in pairs(_G) do
    if type(k) == "string" and (k:find("^LFG") or k:find("GroupFinder")) and #diag.globals < 200 then
      diag.globals[#diag.globals + 1] = k .. ":" .. type(v)
    end
  end
  table.sort(diag.globals)
  for _, root in ipairs(Roots()) do
    local box = FindScrollBox(root, 0)
    diag.roots[#diag.roots + 1] = { root = Describe(root), visible = root:IsVisible(), scrollBox = box and Describe(box) or false }
    if box then
      pcall(box.ForEachFrame, box, function(frame)
        if #diag.entries < 4 then diag.entries[#diag.entries + 1] = Describe(frame) end
      end)
    end
  end
  if C_LFGList then
    diag.api = {}
    for k in pairs(C_LFGList) do diag.api[#diag.api + 1] = k end
    table.sort(diag.api)
  end
  ns.db.diag = diag
  ns.diagUntil = time() + 180
  HookTooltips()
  ns:Print("Diagnose läuft 3 Minuten: Gruppenfinder offen lassen, nach einer Gruppe suchen und mit der Maus über "
    .. "2-3 Einträge fahren (Gruppen und Spieler). Danach /reload, dann kann Claude es lesen.")
end
