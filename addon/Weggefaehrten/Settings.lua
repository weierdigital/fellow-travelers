-- Weggefährten: Einstellungen. Im Hauptfenster als Reiter „Optionen“ und im Spielmenü
-- (Esc > Optionen > AddOns > Weggefährten).
local _, ns = ...
local L = ns.L
local RefreshUILang

-- Was in den Einstellungen steht, in Gruppen. key = Option in ns.DEFAULTS
local SECTIONS = {
  { title = "Basics", items = {
    { key = "joinNotice", text = "Tell me who I know when a group forms or someone joins (chat line and a sound, only for you)" },
    { key = "afterDungeon", text = "Show the group tab after every dungeon" },
    { key = "chatStars", text = "Stars in front of chat messages from rated players" },
    { key = "minimapButton", text = "Show the minimap button",
      set = function(on) ns:SetOpt("minimapButton", on) if ns.UpdateMinimapButton then ns:UpdateMinimapButton() end end },
  } },
  { title = "More", items = {
    { key = "rateCircle", text = "Also rate guild members and friends in the group tab" },
    { key = "markKicks", text = "Tag players who were vote-kicked (reason as note)" },
  } },
}

-- Gewählte Sprache markieren; „Jetzt neu laden“, sobald sie von der laufenden abweicht
RefreshUILang = function(f)
  f.uiLang:Refresh()
  f.reload:SetShown(ns:UILang() ~= ns:ActiveLang())
end

-- Dieselben Häkchen an zwei Orten: im Optionen-Reiter des Hauptfensters und im Spielmenü
-- (Esc > Optionen > AddOns > Weggefährten). Beide lesen beim Zeigen den aktuellen Stand.
local function BuildInto(f, withTitle)
  f.checks = {}
  local top = -8
  if withTitle then
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
    title:SetText(ns.TITLE)
    top = -48
  end
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", f, "TOPLEFT", 16, top)
  sub:SetText(L["Your own stars, tags and notes about other players. Everything stays on your computer."])
  top = top - 24

  -- Zwei Spalten: links die Häkchen, rechts Sprache und Daten. Lange Texte brechen um.
  local W = f.width or 680
  local colW = math.floor(W / 2) - 20
  local cols = { 16, math.floor(W / 2) + 4 }

  local function Head(text, x, y)
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    h:SetText(text)
    return y - 22
  end

  local function Item(item, x, y)
    local c = ns:Check(f, L[item.text], function(on)
      if item.set then item.set(on) else ns:SetOpt(item.key, on) end
    end)
    c:SetPoint("TOPLEFT", f, "TOPLEFT", x + 4, y)
    c.label:SetWidth(colW - 30)
    c.label:SetJustifyH("LEFT")
    c.label:SetWordWrap(true)
    c.item = item
    f.checks[#f.checks + 1] = c
    local h = c.label:GetStringHeight() or 12
    return y - math.max(24, math.min(h, 40) + 10)
  end

  local function Section(sec, x, y)
    y = Head(L[sec.title], x, y)
    for _, item in ipairs(sec.items) do y = Item(item, x, y) end
    return y - 8
  end

  -- links Basics und More, rechts Sprache und Daten
  local left, y = top, top
  for _, sec in ipairs(SECTIONS) do left = Section(sec, cols[1], left) end

  -- Sprache der Oberfläche
  y = Head(L["Addon language"], cols[2], y)
  f.uiLang = ns:Dropdown(f, 170, {
    title = L["Addon language"],
    tip = L["Applies after /reload."],
    items = function()
      local out = {}
      for _, l in ipairs(ns.UI_LANGS) do out[#out + 1] = { id = l.id, text = l.id == "auto" and L["Automatic"] or l.text } end
      return out
    end,
    get = function() return ns:Opt("uiLang") or "auto" end,
    set = function(id)
      ns:SetOpt("uiLang", id ~= "auto" and id or nil)
      f.reload:SetShown(ns:UILang() ~= ns:ActiveLang())
    end,
  })
  f.uiLang:SetPoint("TOPLEFT", f, "TOPLEFT", cols[2] + 4, y)
  f.reload = ns:Button(f, L["Reload now"], 120, function() if ReloadUI then ReloadUI() end end)
  f.reload:SetPoint("LEFT", f.uiLang, "RIGHT", 8, 0)
  f.reload:Hide()
  y = y - 36

  -- Daten: sichern, einlesen, Beispieldaten
  y = Head(L["Data"], cols[2], y)
  local bw = math.floor((colW - 8) / 3)
  f.export = ns:Button(f, L["Export"], bw, function() ns:OpenExport() end)
  f.export:SetPoint("TOPLEFT", f, "TOPLEFT", cols[2] + 4, y)
  f.import = ns:Button(f, L["Import"], bw, function() ns:OpenImport() end)
  f.import:SetPoint("LEFT", f.export, "RIGHT", 4, 0)
  f.demo = ns:Button(f, L["Example data"], bw, function() ns:ToggleDemo() end)
  f.demo:SetPoint("LEFT", f.import, "RIGHT", 4, 0)

  f.help = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.help:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 8)
  f.help:SetText(L["/wf  window · /wf group  rate group · /wf check  group check · /wf <name>  search"])
end

local function RefreshChecks(f)
  if f.uiLang then RefreshUILang(f) end
  for _, c in ipairs(f.checks or {}) do
    local item = c.item
    local on
    if item.get then on = item.get() else on = ns:Opt(item.key) end
    c:SetChecked(on and true or false)
  end
end

ns:AddTab("optionen", "Options", function(f) BuildInto(f, false) end, RefreshChecks)

-- Spielmenü
local panel = CreateFrame("Frame", "WeggefaehrtenSettings")
panel.name = ns.TITLE
panel.width = 640
panel:SetScript("OnShow", function(self)
  if not self.built then self.built = true BuildInto(self, true) end
  RefreshChecks(self)
end)

if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
  local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
  InterfaceOptions_AddCategory(panel)
end

function ns:OpenSettings()
  ns:ShowTab("optionen")
end
