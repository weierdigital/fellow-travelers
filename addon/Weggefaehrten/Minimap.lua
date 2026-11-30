-- Weggefährten: eigener Knopf am Rand der Minikarte (außen auf dem Rand, nicht innen), ohne Bibliothek.
-- Symbol: Gruppe aus Silhouetten. Linksklick öffnet das Hauptfenster, Rechtsklick die Optionen, Ziehen verschiebt
-- ihn um die Minikarte (Winkel in options.minimapAngle). Ausblenden in den Optionen (minimapButton).
local _, ns = ...
local L = ns.L

local GROUP_ATLAS = "socialqueuing-icon-group"
local GROUP_ICON = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend"
local OUTSIDE = 10 -- Abstand über den Rand hinaus

local btn

local function Place(b)
  local angle = math.rad(ns:Opt("minimapAngle") or 205)
  local r = (Minimap:GetWidth() or 140) / 2 + OUTSIDE
  b:ClearAllPoints()
  b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function SetIcon(tex)
  local hasAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(GROUP_ATLAS)
  if hasAtlas then
    tex:SetAtlas(GROUP_ATLAS)
  else
    tex:SetTexture(GROUP_ICON)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
end

local function Build()
  local b = CreateFrame("Button", "WeggefaehrtenMinimapButton", Minimap)
  b.isMinimapButton = true
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetSize(20, 20)
  b.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  b.bg:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(18, 18)
  b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -6)
  SetIcon(b.icon)
  b.border = b:CreateTexture(nil, "OVERLAY")
  b.border:SetSize(53, 53)
  b.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b.border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)

  b:SetScript("OnClick", function(_, button) Weggefaehrten_OnCompartmentClick(nil, button) end)
  b:SetScript("OnEnter", function(self)
    Weggefaehrten_OnCompartmentEnter(nil, self)
    GameTooltip:AddLine(L["Drag: move around the minimap"], 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() Weggefaehrten_OnCompartmentLeave() end)
  -- Ziehen: Winkel zum Mittelpunkt der Minikarte folgt der Maus
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function(me)
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      if not (mx and px and scale) then return end
      ns:SetOpt("minimapAngle", math.deg(math.atan2(py / scale - my, px / scale - mx)))
      Place(me)
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  Place(b)
  return b
end

function ns:UpdateMinimapButton()
  if not (Minimap and ns.db) then return end
  if ns:Opt("minimapButton") then
    btn = btn or Build()
    Place(btn)
    btn:Show()
  elseif btn then
    btn:Hide()
  end
end

ns:On("PLAYER_LOGIN", function() ns:UpdateMinimapButton() end)
