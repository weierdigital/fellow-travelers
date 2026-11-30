-- Weggefährten: Einstellungen im Spielmenü (Esc > Optionen > AddOns > Weggefährten). Ohne Settings-API (ältere
-- Clients) öffnet /wf optionen dieselbe Seite als eigenes Fenster.
local _, ns = ...

-- Was in den Einstellungen steht, in Gruppen. key = Option in ns.DEFAULTS
local SECTIONS = {
  { title = "Gruppe", items = {
    { key = "groupCheck", text = "Gruppen-Check: beim Bilden einer Gruppe zeigen, wen du kennst" },
    { key = "reunionNotice", text = "Wiedersehen melden, wenn jemand mit 4-5 Sternen dazukommt" },
    { key = "reunionWhisper", text = "Bei 5 Sternen kurz „wieder zusammen!“ flüstern" },
    { key = "warnJoin", text = "Warnen, wenn jemand mit 1-2 Sternen dazukommt" },
    { key = "afterDungeon", text = "Nach jedem Dungeon das Fenster „Gruppe bewerten“ zeigen" },
    { key = "logMeetings", text = "Treffen in der Gruppe in die Chronik schreiben" },
  } },
  { title = "Botenrabe (Flüstern nach der Bewertung)", items = {
    { key = "greetWhisper", text = "Bei 5 und 1 Stern kurz anflüstern (im Dungeon erst nach dem Verlassen)" },
    { key = "greetMid", text = "Auch bei 2-4 Sternen anflüstern" },
    { key = "ignoreOneStar", text = "Bei 1 Stern danach auf die Ignorierliste setzen" },
  } },
  { title = "Anzeige und Daten", items = {
    { key = "chatStars", text = "Sterne vor Chatnachrichten bewerteter Spieler" },
    { key = "pruneDays", text = "Unbewertete nach 90 Tagen ohne Kontakt entfernen",
      get = function() return (ns:Opt("pruneDays") or 0) > 0 end,
      set = function(on)
        ns:SetOpt("pruneDays", on and 90 or 0)
        if on then
          local n = ns:Prune()
          if n > 0 then ns:Print(n .. " unbewertete Spieler entfernt.") end
        end
      end },
  } },
}
ns.SETTINGS = SECTIONS

local panel = CreateFrame("Frame", "WeggefaehrtenSettings")
panel.name = "Weggefährten"
panel.checks = {}

local function Build()
  if panel.built then return end
  panel.built = true
  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
  title:SetText("Weggefährten")
  local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  sub:SetText("Deine eigenen Sterne, Markierungen und Notizen zu Mitspielern. Alles bleibt auf deinem Rechner.")
  local y = -64
  for _, sec in ipairs(SECTIONS) do
    local head = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y)
    head:SetText(sec.title)
    y = y - 22
    for _, item in ipairs(sec.items) do
      local c = ns:Check(panel, item.text, function(on)
        if item.set then item.set(on) else ns:SetOpt(item.key, on) end
      end)
      c:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, y)
      c.item = item
      panel.checks[#panel.checks + 1] = c
      y = y - 26
    end
    y = y - 10
  end
  panel.chronik = ns:Button(panel, "Chronik öffnen", 130, function() ns:OpenChronik() end)
  panel.chronik:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y - 4)
  panel.help = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  panel.help:SetPoint("LEFT", panel.chronik, "RIGHT", 12, 0)
  panel.help:SetText("/wf  Chronik · /wf gruppe  Gruppe bewerten · /wf check  Gruppen-Check · /wf gruss  Beispiele")
end

local function Refresh()
  Build()
  for _, c in ipairs(panel.checks) do
    local item = c.item
    local on
    if item.get then on = item.get() else on = ns:Opt(item.key) end
    c:SetChecked(on and true or false)
  end
end
panel:SetScript("OnShow", Refresh)

if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
  local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  Settings.RegisterAddOnCategory(category)
  ns.settingsCategory = category
elseif InterfaceOptions_AddCategory then
  InterfaceOptions_AddCategory(panel)
  ns.settingsLegacy = true
end

-- Eigenes Fenster, falls das Spielmenü nicht geht (alter Client, im Kampf gesperrt)
local standalone
local function ShowStandalone()
  if not standalone then
    standalone = ns:Window("WeggefaehrtenSettingsWindow", 560, 470, "Weggefährten: Einstellungen")
    panel:SetParent(standalone)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", standalone, "TOPLEFT", 4, -20)
    panel:SetPoint("BOTTOMRIGHT", standalone, "BOTTOMRIGHT", -4, 4)
  end
  standalone:Show()
  panel:Show()
  Refresh()
end

function ns:OpenSettings()
  if InCombatLockdown and InCombatLockdown() then
    ShowStandalone()
    return
  end
  if ns.settingsCategory and Settings.OpenToCategory then
    local ok = pcall(Settings.OpenToCategory, ns.settingsCategory:GetID())
    if ok then return end
  elseif ns.settingsLegacy and InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(panel)
    return
  end
  ShowStandalone()
end
