-- Weggefährten: Bewertungsfenster für einen Spieler (Sterne, Markierungen, Notiz) und gemeinsame Bausteine.
local _, ns = ...

local STAR_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"

-- Fünf Stern-Knöpfe. onPick(n) wird beim Klick gerufen; :Set(n) zeigt n Sterne.
function ns:StarPicker(parent, size, onPick)
  local box = CreateFrame("Frame", nil, parent)
  box:SetSize(size * 5 + 8, size)
  box.buttons = {}
  function box:Set(n)
    self.value = n or 0
    for i, b in ipairs(self.buttons) do
      local on = i <= self.value
      b.tex:SetVertexColor(on and 1 or 0.25, on and 1 or 0.25, on and 1 or 0.25)
      b.tex:SetDesaturated(not on)
    end
  end
  for i = 1, 5 do
    local b = CreateFrame("Button", nil, box)
    b:SetSize(size, size)
    b:SetPoint("LEFT", box, "LEFT", (i - 1) * (size + 2), 0)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexture(STAR_TEX)
    b:SetScript("OnClick", function()
      local n = (box.value == i) and 0 or i -- derselbe Stern noch einmal: Bewertung zurücknehmen
      box:Set(n)
      if onPick then onPick(n) end
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(ns.Stars(i, 12) .. "  " .. ns.StarLabel(i))
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    box.buttons[i] = b
  end
  box:Set(0)
  return box
end

function ns:Window(name, width, height, title)
  local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(width, height)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.title:SetPoint("TOP", f, "TOP", 0, -5)
  f.title:SetText(title)
  if name and UISpecialFrames then table.insert(UISpecialFrames, name) end -- schließt mit Esc
  f:Hide()
  return f
end

function ns:Button(parent, text, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width or 100, 22)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

function ns:Check(parent, text, onClick)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(22, 22)
  c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
  c.label:SetText(text)
  c:SetScript("OnClick", function(self) if onClick then onClick(self:GetChecked() and true or false) end end)
  return c
end

-- Kleines Bewertungsfenster -------------------------------------------------------------------------
-- Kompakt und ohne Rahmen-Chrom. Sterne und Markierungen speichern sofort, die Notiz mit Enter oder beim Schließen.
-- Verschiebbar; die Position wird gemerkt.
local editor
local cur = { tags = {} }

local CHIP_W, CHIP_H, PAD = 68, 20, 12

local function Chip(parent, tag, onToggle)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(CHIP_W, CHIP_H)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("CENTER")
  b.text:SetText(tag.short)
  b.tagId = tag.id
  function b:SetOn(on)
    self.on = on and true or false
    if self.on then
      if tag.bad then self.bg:SetColorTexture(0.75, 0.15, 0.15, 0.85) else self.bg:SetColorTexture(0.15, 0.6, 0.3, 0.85) end
      self.text:SetTextColor(1, 1, 1)
    else
      self.bg:SetColorTexture(1, 1, 1, 0.07)
      if tag.bad then self.text:SetTextColor(1, 0.55, 0.55) else self.text:SetTextColor(0.55, 1, 0.65) end
    end
  end
  b:SetScript("OnClick", function(self)
    self:SetOn(not self.on)
    onToggle(tag.id, self.on)
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(tag.text)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetOn(false)
  return b
end

local function Save()
  if not cur.dirty then return end
  local tags = {}
  for id in pairs(cur.tags) do tags[id] = true end
  local data = { stars = cur.stars or 0, tags = tags, note = editor.note:GetText() or "" }
  local p
  if cur.info then
    p = ns:RateInfo(cur.info, data)
  elseif cur.player then
    p = cur.player
    ns:Rate(p, data)
  end
  cur.dirty = false
  if p then
    cur.player = p
    editor.status:SetText("|cff66ff99gespeichert|r")
    editor.chronik:Show()
  end
end
ns.SaveEditor = function() Save() end

local function Changed()
  cur.dirty = true
  Save()
end

local function SavePosition(f)
  local point, _, relPoint, x, y = f:GetPoint()
  if point and ns.db then ns.db.options.editorPos = { point, relPoint, x, y } end
end

local function Place(f)
  f:ClearAllPoints()
  local pos = ns.db and ns.db.options.editorPos
  if pos then
    f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
  end
end

local function BuildEditor()
  local width = PAD * 2 + CHIP_W * 4 + 4 * 3
  local f = CreateFrame("Frame", "WeggefaehrtenEditor", UIParent, "BackdropTemplate")
  f:SetSize(width, 156)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() SavePosition(self) end)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
      insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.04, 0.04, 0.07, 0.94)
    f:SetBackdropBorderColor(0.4, 0.4, 0.45, 1)
  end
  if UISpecialFrames then table.insert(UISpecialFrames, "WeggefaehrtenEditor") end -- Esc schließt

  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.close:SetSize(22, 22)
  f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)

  f.who = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.who:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -10)
  f.who:SetPoint("RIGHT", f, "RIGHT", -26, 0)
  f.who:SetJustifyH("LEFT")

  f.stars = ns:StarPicker(f, 22, function(n)
    cur.stars = n
    f.label:SetText(ns.StarLabel(n))
    Changed()
  end)
  f.stars:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -30)
  f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.label:SetPoint("LEFT", f.stars, "RIGHT", 6, 0)

  f.chips = {}
  for i, tag in ipairs(ns.TAGS) do
    local chip = Chip(f, tag, function(id, on)
      cur.tags[id] = on or nil
      Changed()
    end)
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    chip:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + col * (CHIP_W + 4), -60 - row * (CHIP_H + 4))
    f.chips[i] = chip
  end

  f.note = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.note:SetSize(width - PAD * 2 - 6, 20)
  f.note:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 5, -110)
  f.note:SetAutoFocus(false)
  f.note:SetMaxLetters(ns.NOTE_MAX)
  f.note:SetScript("OnTextChanged", function(_, userInput) if userInput then cur.dirty = true end end)
  f.note:SetScript("OnEnterPressed", function(self) self:ClearFocus() Save() f:Hide() end)
  f.note:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.noteHint = f.note:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.noteHint:SetPoint("LEFT", f.note, "LEFT", 2, 0)
  f.noteHint:SetText("Notiz (Enter speichert)")
  f.note:SetScript("OnEditFocusGained", function() f.noteHint:Hide() end)
  f.note:SetScript("OnEditFocusLost", function(self) if (self:GetText() or "") == "" then f.noteHint:Show() end end)

  f.status = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 10)
  f.chronik = CreateFrame("Button", nil, f)
  f.chronik:SetSize(60, 16)
  f.chronik:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 8)
  f.chronik.text = f.chronik:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.chronik.text:SetPoint("RIGHT")
  f.chronik.text:SetText("Chronik")
  f.chronik:SetScript("OnClick", function()
    Save()
    f:Hide()
    if cur.player then ns:OpenChronik(cur.player) end
  end)

  f:SetScript("OnHide", function() Save() end)
  f:Hide()
  return f
end

-- info: aus ns:UnitInfo (mit Level) oder { name = "Name-Realm" }; p: bekannter Spieler (optional)
function ns:OpenEditor(info, p)
  editor = editor or BuildEditor()
  if editor:IsShown() then Save() end
  p = p or (info and ns:Find(ns.FullName(info.name, info.realm), info.guid))
  cur = { info = info, player = p, tags = {}, dirty = false }

  local name = p and ns.ColoredName(p)
    or (info and ("|c" .. ns.ClassColor(info.class) .. ns.ShortName(ns.FullName(info.name, info.realm)) .. "|r")) or "?"
  local lvl = (info and info.level) or (p and p.level)
  editor.who:SetText(name .. (lvl and (" |cffaaaaaaLevel " .. lvl .. "|r") or ""))

  -- Eine Bewertung von eben (gleiche Gruppe oder vor kurzem) wird ergänzt, sonst entsteht ein neuer Eintrag.
  local last = p and ns:LastRating(p)
  local sess = p and ns:SessionOf(p)
  local session = sess and sess.id
  if last and not (time() - last.t < ns.MERGE_SECONDS or (session and last.gs == session)) then last = nil end
  cur.stars = last and last.stars or 0
  if last and last.tags then for id in pairs(last.tags) do cur.tags[id] = true end end

  editor.stars:Set(cur.stars)
  editor.label:SetText(ns.StarLabel(cur.stars))
  for _, chip in ipairs(editor.chips) do chip:SetOn(cur.tags[chip.tagId]) end
  editor.note:SetText(last and last.note or "")
  editor.note:ClearFocus()
  if last and last.note then editor.noteHint:Hide() else editor.noteHint:Show() end
  editor.status:SetText(last and ("ergänzt den Eintrag vom " .. ns.Date(last.t)) or "Klick speichert sofort")
  if p then editor.chronik:Show() else editor.chronik:Hide() end
  cur.dirty = false
  Place(editor)
  editor:Show()
end
