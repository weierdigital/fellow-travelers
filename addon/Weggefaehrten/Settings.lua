-- Weggefährten: Einstellungen. Im Hauptfenster als Reiter „Optionen“ und im Spielmenü
-- (Esc > Optionen > AddOns > Weggefährten).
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

-- Dieselben Häkchen an zwei Orten: im Optionen-Reiter des Hauptfensters und im Spielmenü
-- (Esc > Optionen > AddOns > Weggefährten). Beide lesen beim Zeigen den aktuellen Stand.
local function BuildInto(f, withTitle)
  f.checks = {}
  local y = -8
  if withTitle then
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
    title:SetText("Weggefährten")
    y = -48
  end
  local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y)
  sub:SetText("Deine eigenen Sterne, Markierungen und Notizen zu Mitspielern. Alles bleibt auf deinem Rechner.")
  y = y - 24
  for _, sec in ipairs(SECTIONS) do
    local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y)
    head:SetText(sec.title)
    y = y - 22
    for _, item in ipairs(sec.items) do
      local c = ns:Check(f, item.text, function(on)
        if item.set then item.set(on) else ns:SetOpt(item.key, on) end
      end)
      c:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y)
      c.item = item
      f.checks[#f.checks + 1] = c
      y = y - 24
    end
    y = y - 8
  end
  f.help = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.help:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y - 4)
  f.help:SetText("/wf  Fenster · /wf gruppe  Gruppe bewerten · /wf check  Gruppen-Check · /wf <Name>  suchen")
end

local function RefreshChecks(f)
  for _, c in ipairs(f.checks or {}) do
    local item = c.item
    local on
    if item.get then on = item.get() else on = ns:Opt(item.key) end
    c:SetChecked(on and true or false)
  end
end

ns:AddTab("optionen", "Optionen", function(f) BuildInto(f, false) end, RefreshChecks)

-- Spielmenü
local panel = CreateFrame("Frame", "WeggefaehrtenSettings")
panel.name = "Weggefährten"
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
