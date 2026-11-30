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

-- Markierungs-Knopf (Bewertungszeile). onToggle(id, on); width optional
local CHIP_W, CHIP_H = 68, 20
function ns:Chip(parent, tag, onToggle, width)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width or CHIP_W, CHIP_H)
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

-- Profilfenster für einen Spieler (Rechtsklick-Menü, Chronik) -----------------------------------------
-- Aufgebaut wie das Charakterfenster: Porträt, Name, Klasse; darunter die aktuelle Bewertung (Sterne und
-- Markierungen speichern sofort, die Notiz mit Enter oder beim Schließen), die Sprache fürs Flüstern (bleibt für
-- alle Treffen) und der Verlauf aller früheren Treffen und Bewertungen. Verschiebbar; die Position wird gemerkt.
local editor
local PW, PH = 600, 560
local LOG_W = PW - 64
local LOG_TOP = -282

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
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  end
end

local function Heading(f, text, y)
  local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  h:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
  h:SetText(text)
  local line = f:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 0.82, 0, 0.25)
  line:SetHeight(1)
  line:SetPoint("LEFT", h, "RIGHT", 8, 0)
  line:SetPoint("RIGHT", f, "RIGHT", -18, 0)
  return h
end

local function SmallButton(parent, text, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(64, 14)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("RIGHT")
  b.label:SetText(text)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetAllPoints()
  b.hl:SetColorTexture(1, 1, 1, 0.1)
  b:SetScript("OnClick", onClick)
  return b
end

-- Porträt: das echte Gesicht, wenn die Einheit da ist, sonst das Klassensymbol
local function SetPortrait(f, unit, class)
  local tex = f.portrait
  if not tex then return end
  if unit and not ns.Secret(unit) and UnitExists(unit) and SetPortraitTexture then
    tex:SetTexCoord(0, 1, 0, 1)
    SetPortraitTexture(tex, unit)
  elseif class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class] then
    tex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    tex:SetTexCoord(unpack(CLASS_ICON_TCOORDS[class]))
  else
    tex:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    tex:SetTexCoord(0, 1, 0, 1)
  end
end

-- Verlauf: jede Begegnung und Bewertung, neueste oben, einzeln bearbeit- und löschbar
local function LogRow(f, i)
  local r = f.logRows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, f.logChild)
  r:SetWidth(LOG_W)
  r.sel = r:CreateTexture(nil, "BACKGROUND")
  r.sel:SetAllPoints()
  r.sel:SetColorTexture(1, 0.82, 0, 0.12)
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.text:SetPoint("TOPLEFT", r, "TOPLEFT", 2, -2)
  r.text:SetWidth(LOG_W - 140)
  r.text:SetJustifyH("LEFT")
  r.text:SetSpacing(2)
  r.del = SmallButton(r, "Löschen", function()
    StaticPopup_Show("WEGGEFAEHRTEN_DELETE_ENTRY", ns.Date(r.entry.t), nil, { p = r.player, e = r.entry })
  end)
  r.del:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, -2)
  r.edit = SmallButton(r, "Bearbeiten", function() ns:OpenEditor(nil, r.player, r.entry) end)
  r.edit:SetPoint("TOPRIGHT", r.del, "TOPLEFT", -4, 0)
  f.logRows[i] = r
  return r
end

local function RefreshLog(f)
  local row = f.row
  local p = row.player
  local entries = p and p.entries or {}
  local current = row.entry or (p and ns:CurrentRating(p, row.session))
  f.logEmpty:SetText(#entries == 0 and "|cff999999Ihr trefft euch zum ersten Mal.|r" or "")
  local y, shown = 0, 0
  for i = #entries, 1, -1 do
    local e = entries[i]
    shown = shown + 1
    local r = LogRow(f, shown)
    r.player, r.entry = p, e
    r.text:SetText(ns.EntryText and ns.EntryText(e) or date("%d.%m.%y", e.t))
    r.edit:SetShown(e.kind == "r" and e ~= current)
    r.sel:SetShown(e == current)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", f.logChild, "TOPLEFT", 0, -y)
    local h = (r.text:GetStringHeight() or 12) + 10
    r:SetHeight(h)
    r:Show()
    y = y + h + 2
  end
  for i = shown + 1, #f.logRows do f.logRows[i]:Hide() end
  f.logChild:SetHeight(y + 10)
  f.logCount:SetText(shown > 0 and ("(" .. shown .. ")") or "")
end

local function RefreshFacts(f)
  local p = f.row.player
  local facts = {}
  if p then
    local s = ns:Summary(p)
    if s.ratings > 0 then
      facts[#facts + 1] = (("%d Bewertung%s, Schnitt %.1f"):format(s.ratings, s.ratings == 1 and "" or "en", s.avg)
        :gsub("%.(%d)$", ",%1"))
    end
    if s.meetings > 0 then facts[#facts + 1] = s.meetings .. "x in der Gruppe" end
    if p.old and #p.old > 0 then
      local old = {}
      for i, n in ipairs(p.old) do old[i] = ns.ShortName(n) end
      facts[#facts + 1] = "früher: " .. table.concat(old, ", ")
    end
  end
  f.facts:SetText(#facts > 0 and ("|cffaaaaaa" .. table.concat(facts, " · ") .. "|r") or "|cff888888noch unbekannt|r")
end

local function BuildEditor()
  local f = CreateFrame("Frame", "WeggefaehrtenEditor", UIParent, "PortraitFrameTemplate")
  f.isEditor = true
  f.logRows = {}
  f:SetSize(PW, PH)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() SavePosition(self) end)
  if UISpecialFrames then table.insert(UISpecialFrames, "WeggefaehrtenEditor") end -- Esc schließt
  if f.SetTitle then f:SetTitle("Weggefährten") end
  f.portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or rawget(f, "portrait")
  -- Hintergrund: Grundfläche (falls die Vorlage keine hat) und ein dunkler Innenbereich wie im Charakterfenster
  f.fill = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.fill:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -20)
  f.fill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
  f.fill:SetColorTexture(0.06, 0.06, 0.08, 0.96)
  f.inset = f:CreateTexture(nil, "BACKGROUND", nil, 2)
  f.inset:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -84)
  f.inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 38)
  f.inset:SetColorTexture(0, 0, 0, 0.35)

  -- Inhalt: die Bewertungs-Logik der Zeile (Row.lua) über das ganze Fenster
  local row = ns:RowMixin(CreateFrame("Frame", nil, f), PW, {
    noteHint = "Notiz (Enter speichert und schließt)",
    onChange = function(r) if r:Save() then f.status:SetText("|cff66ff99gespeichert|r") end end,
    onEnter = function() f:Hide() end,
  })
  row:SetAllPoints(f)
  f.row = row

  -- Kopf: Name, Level/Rolle, Kurzfassung der Vorgeschichte
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  row.name:SetPoint("TOPLEFT", f, "TOPLEFT", 70, -32)
  row.name:SetJustifyH("LEFT")
  row.history = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.history:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
  f.facts = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.facts:SetPoint("TOPLEFT", row.history, "BOTTOMLEFT", 0, -3)
  f.facts:SetWidth(PW - 90)
  f.facts:SetJustifyH("LEFT")

  -- Bewertung
  Heading(f, "Bewertung", -96)
  f.status = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.status:SetPoint("TOPRIGHT", f, "TOPRIGHT", -20, -98)
  ns:RowWidgets(row, { star = 24, note = PW - 48, chip = 64 })
  row.stars:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -116)
  row.label:SetWidth(240)
  row.chipX, row.chipY, row.chipW = 20, -148, 64
  row.hintX, row.hintY = 20, -172
  row.hint:SetSize(PW - 40, 16)
  row.note:SetPoint("TOPLEFT", f, "TOPLEFT", 26, -192)

  -- Sprache fürs Flüstern
  Heading(f, "Flüstern auf", -226)
  f.langs = {}
  for i, l in ipairs(ns.LANGS) do
    local b = ns:Chip(row, { id = l.id, short = l.text, text = "Der Botenrabe flüstert auf " .. l.name
      .. ". Bleibt gespeichert, auch beim nächsten Treffen." }, function(id)
        local p = row:EnsurePlayer()
        if not p then return end
        ns:SetLang(p, id)
        row:RefreshLang()
        row:Refresh()
        f.status:SetText("|cff66ff99Sprache gespeichert|r")
      end, 90)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", 20 + (i - 1) * 96, -246)
    f.langs[i] = b
  end
  function row:OnLang(id)
    for i, l in ipairs(ns.LANGS) do f.langs[i]:SetOn(l.id == id) end
  end

  -- Testgruß: jetzt sofort einen Beispieltext in der gewählten Sprache flüstern (mit Rückfrage)
  f.test = ns:Button(row, "Testgruß senden", 130, function() ns:SendTestGreeting(row) end)
  f.test:SetPoint("TOPLEFT", f, "TOPLEFT", 20 + #ns.LANGS * 96 + 10, -245)
  f.test:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Testgruß senden")
    GameTooltip:AddLine("Flüstert jetzt einen Beispieltext in der gewählten Sprache, passend zu den Sternen "
      .. "(ohne Sterne wie bei 5). Du siehst ihn vorher und bestätigst. Zählt nicht als Brief des Botenraben.",
      0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  f.test:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Verlauf
  Heading(f, "Verlauf", LOG_TOP + 8)
  f.logCount = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.logCount:SetPoint("TOPLEFT", f, "TOPLEFT", 84, LOG_TOP + 7)
  f.log = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.log:SetPoint("TOPLEFT", f, "TOPLEFT", 20, LOG_TOP - 12)
  f.log:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -34, 44)
  f.logChild = CreateFrame("Frame", nil, f.log)
  f.logChild:SetSize(LOG_W, 10)
  f.log:SetScrollChild(f.logChild)
  f.logEmpty = f.logChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.logEmpty:SetPoint("TOPLEFT", f.logChild, "TOPLEFT", 2, -2)

  -- Knöpfe
  f.chronik = ns:Button(f, "Chronik", 100, function()
    local p = row.player
    f:Hide()
    ns:OpenChronik(p)
  end)
  f.chronik:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 14)
  f.done = ns:Button(f, "Fertig", 100, function() f:Hide() end)
  f.done:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)

  -- Kurzwege für Tests und andere Module
  f.stars, f.chips, f.note = row.stars, row.chips, row.note

  f:SetScript("OnHide", function()
    row:Save()
    if ns.FlushGreetings then ns:FlushGreetings() end -- Botenrabe: erst beim Schließen, nicht bei jedem Sternklick
  end)
  f:Hide()
  return f
end

ns.SaveEditor = function() if editor then editor.row:Save() end end

-- Nach Änderungen (Chronik, Löschen): Verlauf und Kopf neu zeichnen
function ns:RefreshEditor()
  if not (editor and editor:IsShown()) then return end
  local row = editor.row
  if row.player and not ns.db.players[row.player.id] then editor:Hide() return end
  if row.entry and row.player then
    local still = false
    for _, e in ipairs(row.player.entries) do if e == row.entry then still = true end end
    if not still then row.entry = nil end
  end
  RefreshFacts(editor)
  RefreshLog(editor)
end

-- info: aus ns:UnitInfo (mit Level, optional unit fürs Porträt) oder { name = "Name-Realm" }; p: bekannter Spieler
-- entry: genau diesen Eintrag der Chronik bearbeiten (statt den neuesten zu ergänzen oder neu anzulegen)
function ns:OpenEditor(info, p, entry)
  editor = editor or BuildEditor()
  if editor:IsShown() then editor.row:Save() end
  p = p or (info and ns:Find(ns.FullName(info.name, info.realm), info.guid))
  local sess = p and ns:SessionOf(p)
  local e = editor.row:Load(info, p, { session = sess, entry = entry })
  if entry then
    editor.status:SetText("|cffffd100bearbeitet den Eintrag vom " .. ns.Date(entry.t) .. "|r")
  else
    editor.status:SetText(e and ("ergänzt den Eintrag vom " .. ns.Date(e.t)) or "neue Bewertung, Klick speichert sofort")
  end
  SetPortrait(editor, info and info.unit, (info and info.class) or (p and p.class))
  RefreshFacts(editor)
  RefreshLog(editor)
  Place(editor)
  editor:Show()
end

-- Testgruß aus dem Profilfenster: Text wie beim Botenraben, aber sofort und ohne p.greet zu setzen
function ns:SendTestGreeting(row)
  local p = row:EnsurePlayer()
  local target = (p and p.name) or (row.info and ns.FullName(row.info.name, row.info.realm))
  if not target then return end
  local stars = row.stars.value or 0
  if stars == 0 then stars = 5 end
  local lang = ns.Lang(p)
  local msg = ns:GreetingText({ name = target:match("^[^%-]+"), stars = stars, role = row.role, class = row.class,
    tags = row.tags, dungeon = row.session and row.session.instance, ignore = false, lang = lang })
  StaticPopup_Show("WEGGEFAEHRTEN_TEST_GREET", ns.ShortName(target), msg,
    { target = target, msg = msg, lang = ns.LANG_BY_ID[lang].name })
end

-- Nur eigener Schlüssel, Tabelle nie neu zuweisen (Taint)
StaticPopupDialogs.WEGGEFAEHRTEN_TEST_GREET = {
  text = "Testgruß an %s flüstern?\n\n|cffff80ff%s|r",
  button1 = "Senden",
  button2 = CANCEL or "Abbrechen",
  OnAccept = function(_, d)
    if not d then return end
    if ns:Whisper(d.msg, d.target) then
      ns:Print("Testgruß an " .. ns.ShortName(d.target) .. " gesendet (" .. d.lang .. ").")
    else
      ns:Print("Testgruß an " .. ns.ShortName(d.target) .. " ließ sich nicht senden.")
    end
  end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
