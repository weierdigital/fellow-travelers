-- Weggefährten: das Hauptfenster. Ein Rahmen wie das Charakterfenster (Porträt, Titel), unten Reiter:
-- Gruppe · Chronik · Optionen. Jedes Modul meldet seinen Reiter mit ns:AddTab an und baut seinen Inhalt in das
-- übergebene Panel. Feste Größe, verschiebbar, Position wird gemerkt, Esc schließt.
local _, ns = ...
local L = ns.L

local W, H = 720, 520
local main
local tabs = {}      -- { id, label, build(panel), show(panel) } in Reihenfolge
local byId = {}

-- id: "gruppe"/"chronik"/"optionen"; build(panel) einmal beim ersten Öffnen, show(panel) bei jedem Wechsel
function ns:AddTab(id, label, build, show)
  local t = { id = id, label = label, build = build, show = show }
  tabs[#tabs + 1] = t
  byId[id] = t
end

local function SavePosition(f)
  local point, _, relPoint, x, y = f:GetPoint()
  if point and ns.db then ns.db.options.mainPos = { point, relPoint, x, y } end
end

local function Place(f)
  f:ClearAllPoints()
  local pos = ns.db and ns.db.options.mainPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 30) end
end

local function Build()
  local f = CreateFrame("Frame", "WeggefaehrtenMain", UIParent, "PortraitFrameTemplate")
  f.isMain = true
  f:SetSize(W, H)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() SavePosition(self) end)
  if UISpecialFrames then table.insert(UISpecialFrames, "WeggefaehrtenMain") end
  if f.SetTitle then f:SetTitle(ns.TITLE) end
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight") -- Ersatz, falls die Vorlage keinen Titel hat
  if f.SetTitle then f.title:Hide() else f.title:SetPoint("TOP", f, "TOP", 0, -5) f.title:SetText(ns.TITLE) end
  local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or rawget(f, "portrait")
  if portrait then portrait:SetTexture("Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend") end
  f.fill = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.fill:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -20)
  f.fill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
  f.fill:SetColorTexture(0.06, 0.06, 0.08, 0.96)
  -- Unterzeile neben dem Porträt (z. B. Dungeon und Fortschritt)
  f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", 66, -34)
  f.sub:SetJustifyH("LEFT")

  f.panels, f.tabButtons = {}, {}
  for i, t in ipairs(tabs) do
    local p = CreateFrame("Frame", nil, f)
    p:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -60)
    p:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
    p.width, p.height = W - 20, H - 70
    p:Hide()
    f.panels[t.id] = p
    local b = CreateFrame("Button", "WeggefaehrtenMainTab" .. i, f, "PanelTabButtonTemplate")
    b:SetID(i)
    b:SetText(L[t.label])
    if i == 1 then b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2) else b:SetPoint("LEFT", f.tabButtons[i - 1], "RIGHT", 4, 0) end
    b:SetScript("OnClick", function() ns:ShowTab(t.id) end)
    if PanelTemplates_TabResize then PanelTemplates_TabResize(b, 0) end
    b.tabId = t.id
    f.tabButtons[i] = b
  end
  f.numTabs = #tabs
  if PanelTemplates_SetNumTabs then PanelTemplates_SetNumTabs(f, #tabs) end
  f:SetScript("OnHide", function()
    if ns.SaveGroupRows then ns:SaveGroupRows() end -- Gruppe: Notizen nicht verlieren
  end)
  f:Hide()
  return f
end

function ns:Main()
  main = main or Build()
  return main
end

function ns:CurrentTab() return main and main.current end

function ns:SetSubtitle(text)
  if main then main.sub:SetText(text or "") end
end

-- Reiter zeigen (öffnet das Fenster)
function ns:ShowTab(id)
  local f = ns:Main()
  local t = byId[id] or tabs[1]
  local panel = f.panels[t.id]
  if not panel.built then
    panel.built = true
    t.build(panel)
  end
  for tid, p in pairs(f.panels) do if tid ~= t.id then p:Hide() end end
  f.current = t.id
  f.sub:SetText("")
  for i, b in ipairs(f.tabButtons) do
    b.selected = (b.tabId == t.id)
    if b.selected and PanelTemplates_SetTab then PanelTemplates_SetTab(f, i) end
  end
  if not f:IsShown() then Place(f) f:Show() end
  panel:Show()
  if t.show then t.show(panel) end
  return panel
end

function ns:CloseMain()
  if main then main:Hide() end
end

function ns:ToggleMain(id)
  if main and main:IsShown() and (not id or main.current == id) then main:Hide() else ns:ShowTab(id or "chronik") end
end
