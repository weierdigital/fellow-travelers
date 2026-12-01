-- Weggefährten: Einstellungen. Im Hauptfenster als Reiter „Optionen“ und im Spielmenü
-- (Esc > Optionen > AddOns > Weggefährten).
local _, ns = ...
local L = ns.L
local RefreshUILang

-- Was in den Einstellungen steht, in Gruppen. key = Option in ns.DEFAULTS
local SECTIONS = {
  { title = "Basics", items = {
    { key = "groupCheck", text = "Group check: when a group forms, show who you know" },
    { key = "warnJoin", text = "Warn when someone with 1-2 stars joins" },
    { key = "joinSound", text = "Play a sound when someone you rated joins (only you hear it)" },
    { key = "afterDungeon", text = "Show the group tab after every dungeon" },
    { key = "chatStars", text = "Stars in front of chat messages from rated players" },
    { key = "minimapButton", text = "Show the minimap button",
      set = function(on) ns:SetOpt("minimapButton", on) if ns.UpdateMinimapButton then ns:UpdateMinimapButton() end end },
  } },
  { title = "More", items = {
    { key = "reunionNotice", text = "Report a reunion when someone with 4-5 stars joins" },
    { key = "rateCircle", text = "Also rate guild members and friends in the group tab" },
    { key = "markKicks", text = "Tag players who were vote-kicked (reason as note)" },
    { key = "tellLeader", text = "In a raid: offer to whisper the raid leader about players with 1-2 stars" },
    { key = "logMeetings", text = "Write group meetings into the chronicle" },
    { key = "pruneDays", text = "Remove unrated players after 90 days without contact",
      get = function() return (ns:Opt("pruneDays") or 0) > 0 end,
      set = function(on)
        ns:SetOpt("pruneDays", on and 90 or 0)
        if on then
          local n = ns:Prune()
          if n > 0 then ns:Print(L["%d unrated players removed."]:format(n)) end
        end
      end },
  } },
  { title = "Raven (whisper after rating)", column = 2, items = {
    { key = "greetWhisper", text = "Whisper briefly at 5 and 1 star (in a dungeon only after you leave)" },
    { key = "greetStyle", text = "Style", choice = "GREET_STYLES" },
    { key = "greetMid", text = "Whisper at 2-4 stars too" },
    { key = "ignoreOneStar", text = "At 1 star, put them on your ignore list afterwards" },
    { key = "reunionWhisper", text = "At 5 stars whisper a short \"together again!\"" },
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

  -- Zwei Spalten: links „Gruppe“, rechts Botenrabe, Anzeige, Sprache, Daten. Lange Texte brechen um.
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
    if item.choice then
      local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      label:SetPoint("TOPLEFT", f, "TOPLEFT", x + 8, y - 5)
      label:SetText(L[item.text])
      f.choices = f.choices or {}
      local drop = ns:Dropdown(f, 170, {
        title = L[item.text],
        items = function()
          local out = {}
          for _, opt in ipairs(ns[item.choice]) do out[#out + 1] = { id = opt.id, text = L[opt.text] .. "  |cff999999" .. L[opt.tip] .. "|r" } end
          return out
        end,
        get = function() return ns:Opt(item.key) end,
        set = function(id) ns:SetOpt(item.key, id) end,
      })
      function drop:Refresh() -- auf dem Knopf nur der kurze Name
        for _, opt in ipairs(ns[item.choice]) do if opt.id == ns:Opt(item.key) then self:SetText(L[opt.text]) end end
      end
      drop:SetPoint("TOPLEFT", f, "TOPLEFT", x + 70, y)
      f.choices[#f.choices + 1] = { key = item.key, drop = drop }
      return y - 28
    end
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

  -- links Basics und More, rechts der Botenrabe (column = 2), darunter Sprache und Daten
  local left, y = top, top
  for _, sec in ipairs(SECTIONS) do
    if sec.column == 2 then y = Section(sec, cols[2], y) else left = Section(sec, cols[1], left) end
  end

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
  for _, group in ipairs(f.choices or {}) do group.drop:Refresh() end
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
