-- Weggefährten: VORÜBERGEHEND – Screenshot-Rundgang für die Projektseite (/wf shots). Beim nächsten Patch mit der
-- Zeile in der TOC und dem Befehl in Core.lua wieder entfernen (siehe docs/TODO-CURSEFORGE.md).
-- Schaltet die Beispieldaten an und zeigt nacheinander jedes Fenster mit Beispielinhalt. Oben eine kleine Leiste
-- mit Zurück / Weiter / Fertig. Nichts wird gespeichert, niemand bekommt ein Flüstern.
local _, ns = ...

local bar, step
local DEMO_NAME = { "Brakka", "Liandra", "Vexmora", "Torvik", "Grimzag" }

local function Demo(name)
  return ns:Find((ns.FullName(name)))
end

local function HideAll()
  if ns.CloseMain then ns:CloseMain() end
  local ed = rawget(_G, "WeggefaehrtenEditor")
  if ed then ed:Hide() end
  GameTooltip:Hide()
end

-- Gruppe-Reiter mit ausgefüllten Zeilen (nur Anzeige)
local function FillGroup()
  local s = ns.session
  for _, m in pairs(s and s.members or {}) do
    if m.name == "Torvik" then m.early = true end
  end
  ns:ShowTab("gruppe")
  local values = {
    Brakka = { stars = 5, note = "Calm pulls, explains the bosses", tags = { tank = true, nett = true } },
    Liandra = { stars = 5, tags = { heal = true } },
    Vexmora = { stars = 4 },
    Grimzag = { stars = 1, tags = { ninja = true }, note = "Needs on everything" },
  }
  for _, f in ipairs({ ns:Main():GetChildren() }) do
    for _, row in ipairs(rawget(f, "rows") or {}) do
      local v = row.info and values[row.info.name]
      if v then
        row.stars:Set(v.stars)
        row.tags = v.tags or {}
        if v.note then row.note:SetText(v.note) row.noteHint:Hide() end
        row:UpdateMarks()
        row:Refresh()
      end
    end
  end
end

local SCENES = {
  { "Group tab: rate everyone after a dungeon", FillGroup },
  { "Chronicle: every meeting and rating", function() ns:OpenChronik(Demo("Brakka")) end },
  { "Profile: right-click > Rate", function() ns:OpenEditor(nil, Demo("Liandra")) end },
  { "Tooltip with stars", function()
      local p = Demo("Brakka")
      GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
      GameTooltip:ClearAllPoints()
      GameTooltip:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
      GameTooltip:SetText(ns.ColoredName(p))
      GameTooltip:AddLine("Level 80 Human Warrior", 1, 1, 1)
      ns:AddTooltipLines(GameTooltip, p)
      GameTooltip:Show()
    end },
  { "Chat: group check, reunion and warning", function()
      ns:GroupCheck(ns.session, true)
      ns:Print(ns.L["|cff66ff99Reunion:|r %s is in your group %s %s%s"]:format(ns.ColoredName(Demo("Brakka")),
        ns.Stars(5, 12), ns.StarLabel(5), ""))
      ns:Print(ns.L["|cffff4040Warning:|r %s is in your group: %s %s%s"]:format(ns.ColoredName(Demo("Grimzag")),
        ns.Stars(1, 12), ns.StarLabel(1), " (" .. (ns.TagText({ ninja = true }) or "") .. ")"))
    end },
  { "Options", function() ns:ShowTab("optionen") end },
}

local function Show(i)
  step = math.max(1, math.min(#SCENES, i))
  HideAll()
  bar.text:SetText(("Screenshot %d/%d: %s"):format(step, #SCENES, SCENES[step][1]))
  SCENES[step][2]()
end

local function Build()
  local f = CreateFrame("Frame", "WeggefaehrtenShotsBar", UIParent, "BackdropTemplate")
  f:SetSize(560, 34)
  f:SetPoint("TOP", UIParent, "TOP", 0, -6)
  f:SetFrameStrata("TOOLTIP")
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(0, 0, 0, 0.8)
    f:SetBackdropBorderColor(1, 0.82, 0, 0.6)
  end
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.text:SetPoint("LEFT", f, "LEFT", 10, 0)
  f.close = ns:Button(f, "Done", 60, function() ns:ToggleShots() end)
  f.close:SetPoint("RIGHT", f, "RIGHT", -6, 0)
  f.next = ns:Button(f, "Next", 60, function() Show(step + 1) end)
  f.next:SetPoint("RIGHT", f.close, "LEFT", -4, 0)
  f.back = ns:Button(f, "Back", 60, function() Show(step - 1) end)
  f.back:SetPoint("RIGHT", f.next, "LEFT", -4, 0)
  return f
end

function ns:ToggleShots()
  if bar and bar:IsShown() then
    bar:Hide()
    HideAll()
    if ns.demo then ns:ToggleDemo() end
    return
  end
  if not ns.demo then ns:ToggleDemo() end
  bar = bar or Build()
  bar:Show()
  Show(1)
end
