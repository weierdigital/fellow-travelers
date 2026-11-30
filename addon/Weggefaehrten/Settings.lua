-- Weggefährten: Einstellungen. Im Hauptfenster als Reiter „Optionen“ und im Spielmenü
-- (Esc > Optionen > AddOns > Weggefährten).
local _, ns = ...
local L = ns.L
local RefreshUILang

-- Was in den Einstellungen steht, in Gruppen. key = Option in ns.DEFAULTS
local SECTIONS = {
  { title = "Group", items = {
    { key = "groupCheck", text = "Group check: when a group forms, show who you know" },
    { key = "reunionNotice", text = "Report a reunion when someone with 4-5 stars joins" },
    { key = "reunionWhisper", text = "At 5 stars whisper a short \"together again!\"" },
    { key = "warnJoin", text = "Warn when someone with 1-2 stars joins" },
    { key = "joinSound", text = "Play a sound when someone you rated joins (only you hear it)" },
    { key = "tellLeader", text = "In a raid: offer to whisper the raid leader about players with 1-2 stars" },
    { key = "markKicks", text = "Tag players who were vote-kicked (reason as note)" },
    { key = "afterDungeon", text = "Show the group tab after every dungeon" },
    { key = "logMeetings", text = "Write group meetings into the chronicle" },
  } },
  { title = "Raven (whisper after rating)", items = {
    { key = "greetWhisper", text = "Whisper briefly at 5 and 1 star (in a dungeon only after you leave)" },
    { key = "greetStyle", text = "Style", choice = "GREET_STYLES" },
    { key = "greetMid", text = "Whisper at 2-4 stars too" },
    { key = "ignoreOneStar", text = "At 1 star, put them on your ignore list afterwards" },
  } },
  { title = "Display and data", items = {
    { key = "chatStars", text = "Stars in front of chat messages from rated players" },
    { key = "minimapButton", text = "Show the minimap button",
      set = function(on) ns:SetOpt("minimapButton", on) if ns.UpdateMinimapButton then ns:UpdateMinimapButton() end end },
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
}
ns.SETTINGS = SECTIONS

-- Gewählte Sprache markieren; „Jetzt neu laden“, sobald sie von der laufenden abweicht
RefreshUILang = function(f)
  f.uiLang:Refresh()
  f.reload:SetShown(ns:UILang() ~= ns:ActiveLang())
end

-- Dieselben Häkchen an zwei Orten: im Optionen-Reiter des Hauptfensters und im Spielmenü
-- (Esc > Optionen > AddOns > Weggefährten). Beide lesen beim Zeigen den aktuellen Stand.
local function BuildInto(f, withTitle)
  f.checks = {}
  local y = -8
  if withTitle then
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
    title:SetText(ns.TITLE)
    y = -48
  end
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y)
  sub:SetText(L["Your own stars, tags and notes about other players. Everything stays on your computer."])
  y = y - 24
  for _, sec in ipairs(SECTIONS) do
    local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y)
    head:SetText(L[sec.title])
    y = y - 22
    for _, item in ipairs(sec.items) do
      if item.choice then
        -- Auswahl: Knöpfe nebeneinander, einer ist an
        local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", f, "TOPLEFT", 24, y - 5)
        label:SetText(L[item.text])
        f.choices = f.choices or {}
        local drop = ns:Dropdown(f, 180, {
          title = L[item.text],
          items = function()
            local out = {}
            for _, opt in ipairs(ns[item.choice]) do out[#out + 1] = { id = opt.id, text = L[opt.text] .. "  |cff999999" .. L[opt.tip] .. "|r" } end
            return out
          end,
          get = function() return ns:Opt(item.key) end,
          set = function(id) ns:SetOpt(item.key, id) end,
        })
        -- Auf dem Knopf nur der kurze Name
        function drop:Refresh()
          for _, opt in ipairs(ns[item.choice]) do if opt.id == ns:Opt(item.key) then self:SetText(L[opt.text]) end end
        end
        drop:SetPoint("TOPLEFT", f, "TOPLEFT", 90, y)
        f.choices[#f.choices + 1] = { key = item.key, drop = drop }
        y = y - 28
      else
      local c = ns:Check(f, L[item.text], function(on)
        if item.set then item.set(on) else ns:SetOpt(item.key, on) end
      end)
      c:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y)
      c.item = item
      f.checks[#f.checks + 1] = c
      y = y - 24
      end
    end
    y = y - 8
  end
  -- Sprache der Oberfläche
  local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  head:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y)
  head:SetText(L["Addon language"])
  f.uiLang = ns:Dropdown(f, 180, {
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
  f.uiLang:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y - 18)
  f.reload = ns:Button(f, L["Reload now"], 120, function() if ReloadUI then ReloadUI() end end)
  f.reload:SetPoint("LEFT", f.uiLang, "RIGHT", 8, 0)
  f.reload:Hide()
  y = y - 52

  -- Daten: sichern, einlesen, Beispieldaten
  f.export = ns:Button(f, L["Export"], 110, function() ns:OpenExport() end)
  f.export:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y)
  f.import = ns:Button(f, L["Import"], 110, function() ns:OpenImport() end)
  f.import:SetPoint("LEFT", f.export, "RIGHT", 6, 0)
  f.demo = ns:Button(f, L["Example data"], 130, function() ns:ToggleDemo() end)
  f.demo:SetPoint("LEFT", f.import, "RIGHT", 6, 0)
  y = y - 30

  f.help = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.help:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y - 4)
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
panel:SetScript("OnShow", function(self)
  if not self.built then self.built = true BuildInto(self, true) end
  RefreshChecks(self)
end)

if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
  local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  Settings.RegisterAddOnCategory(category)
  ns.settingsCategory = category
elseif InterfaceOptions_AddCategory then
  InterfaceOptions_AddCategory(panel)
end

function ns:OpenSettings()
  ns:ShowTab("optionen")
end
