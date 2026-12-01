-- Weggefährten: Bewertungsfenster für einen Spieler (Sterne, Markierungen, Notiz) und gemeinsame Bausteine.
local _, ns = ...
local L = ns.L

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

-- Auswahlmenü mit Punkten (Blizzards MenuUtil); ohne MenuUtil schaltet ein Klick weiter.
-- items = { { id, text }, ... }, get() liefert die gewählte id, set(id) übernimmt
function ns:ChoiceMenu(owner, title, items, get, set)
  if MenuUtil and MenuUtil.CreateContextMenu then
    MenuUtil.CreateContextMenu(owner, function(_, root)
      if title then root:CreateTitle(title) end
      for _, it in ipairs(items) do
        root:CreateRadio(it.text, function() return get() == it.id end, function() set(it.id) end)
      end
    end)
    return
  end
  local cur = get()
  for i, it in ipairs(items) do
    if it.id == cur then set(items[i % #items + 1].id) return end
  end
  if items[1] then set(items[1].id) end
end

-- Knopf, der die gewählte Möglichkeit zeigt und beim Klick die Auswahl öffnet.
-- o = { title, items = function() return {...} end, get, set, tip }
function ns:Dropdown(parent, width, o)
  local b = ns:Button(parent, "", width)
  b.arrow = b:CreateTexture(nil, "OVERLAY")
  b.arrow:SetSize(12, 12)
  b.arrow:SetPoint("RIGHT", b, "RIGHT", -6, -1)
  b.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
  function b:Refresh()
    local cur = o.get()
    for _, it in ipairs(o.items()) do if it.id == cur then self:SetText(it.text) end end
  end
  b:SetScript("OnClick", function(self)
    ns:ChoiceMenu(self, o.title, o.items(), o.get, function(id) o.set(id) self:Refresh() end)
  end)
  if o.tip then
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(o.title or "")
      GameTooltip:AddLine(o.tip, 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  b.choice = o
  return b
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
local PW, PH = 400, 580
local LOG_W = PW - 64
local LOG_TOP = -330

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
  h.line = line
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
  r.text:SetWidth(LOG_W - 70)
  r.text:SetJustifyH("LEFT")
  r.text:SetSpacing(2)
  r.del = SmallButton(r, L["Delete"], function()
    StaticPopup_Show("WEGGEFAEHRTEN_DELETE_ENTRY", L["Delete the entry from %s?"]:format(ns.Date(r.entry.t)), nil,
      { p = r.player, e = r.entry })
  end)
  r.del:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, -2)
  r.edit = SmallButton(r, L["Edit"], function() ns:OpenEditor(nil, r.player, r.entry) end)
  r.edit:SetPoint("TOPRIGHT", r.del, "BOTTOMRIGHT", 0, -2)
  f.logRows[i] = r
  return r
end

local function RefreshLog(f)
  local row = f.row
  local p = row.player
  local entries = p and p.entries or {}
  local current = row.entry or (p and ns:CurrentRating(p, row.session))
  f.logEmpty:SetText(#entries == 0 and L["|cff999999You meet for the first time.|r"] or "")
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
      facts[#facts + 1] = ns:RatingsText(s)
    end
    if s.meetings > 0 then facts[#facts + 1] = L["%dx in the group"]:format(s.meetings) end
    if p.old and #p.old > 0 then
      local old = {}
      for i, n in ipairs(p.old) do old[i] = ns.ShortName(n) end
      facts[#facts + 1] = L["formerly: "] .. table.concat(old, ", ")
    end
    local alts = ns:AltsOf(p)
    if #alts > 0 then
      local names = {}
      for i, o in ipairs(alts) do if i <= 4 then names[#names + 1] = ns.ShortName(o.name) end end
      facts[#facts + 1] = L["same player: %s"]:format(table.concat(names, ", "))
    end
  end
  f.facts:SetText(#facts > 0 and ("|cffaaaaaa" .. table.concat(facts, " · ") .. "|r") or L["|cff888888unknown so far|r"])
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
  if f.SetTitle then f:SetTitle(ns.TITLE) end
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
    noteHint = L["Note (Enter saves and closes)"],
    onChange = function(r) if r:Save() then f.status:SetText(L["|cff66ff99saved|r"]) end end,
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
  f.facts:SetWordWrap(true)
  f.facts:SetJustifyH("LEFT")

  -- Bewertung
  local rateHead = Heading(f, L["Rating"], -96)
  f.status = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.status:SetPoint("RIGHT", f, "RIGHT", -18, 0)
  f.status:SetPoint("TOP", rateHead, "TOP", 0, -1)
  rateHead.line:SetPoint("RIGHT", f.status, "LEFT", -8, 0)
  ns:RowWidgets(row, { star = 24, note = PW - 52, chip = 64 })
  row.stars:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -116)
  row.label:SetWidth(200)
  row.chipX, row.chipY, row.chipW, row.chipWrap = 20, -148, 64, true
  row.hintX, row.hintY = 20, -196
  row.hint:SetSize(PW - 40, 16)
  row.note:SetPoint("TOPLEFT", f, "TOPLEFT", 26, -216)

  -- Sprache fürs Flüstern
  f.langHead = Heading(f, L["Whisper in"], -250)
  f.langDrop = ns:Dropdown(row, 200, {
    title = L["Whisper in"],
    tip = L["Kept for all meetings. Unknown players get English."],
    items = function() return ns:LangChoices() end,
    get = function() return ns.LangChoice(row.player) end,
    set = function(id)
      local p = row:EnsurePlayer()
      if not p then return end
      ns:SetLang(p, id)
      row:RefreshLang()
      row:Refresh()
      f.status:SetText(L["|cff66ff99language saved|r"])
    end,
  })
  f.langDrop:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -270)
  function row:OnLang() f.langDrop:Refresh() end

  -- Verlauf
  local logHead = Heading(f, L["History"], LOG_TOP + 8)
  f.logHead = logHead
  f.logCount = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.logCount:SetPoint("LEFT", logHead, "RIGHT", 6, 0)
  logHead.line:SetPoint("LEFT", f.logCount, "RIGHT", 8, 0)
  f.log = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.log:SetPoint("TOPLEFT", f, "TOPLEFT", 20, LOG_TOP - 12)
  f.log:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -34, 44)
  f.logChild = CreateFrame("Frame", nil, f.log)
  f.logChild:SetSize(LOG_W, 10)
  f.log:SetScrollChild(f.logChild)
  f.logEmpty = f.logChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.logEmpty:SetPoint("TOPLEFT", f.logChild, "TOPLEFT", 2, -2)

  -- Knöpfe
  f.chronik = ns:Button(f, L["Chronicle"], 100, function()
    local p = row.player
    f:Hide()
    ns:OpenChronik(p)
  end)
  f.chronik:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 14)
  f.done = ns:Button(f, L["Done"], 100, function() f:Hide() end)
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
    editor.status:SetText(L["|cffffd100editing the entry from %s|r"]:format(ns.Date(entry.t)))
  else
    editor.status:SetText(e and L["adds to the entry from %s"]:format(ns.Date(e.t)) or L["new rating, a click saves at once"])
  end
  SetPortrait(editor, info and info.unit, (info and info.class) or (p and p.class))
  -- Sprache nur, wenn der Botenrabe flüstert; sonst rückt der Verlauf nach oben
  local raven = ns:RavenOn()
  editor.langHead:SetShown(raven)
  editor.langHead.line:SetShown(raven)
  editor.langDrop:SetShown(raven)
  local top = raven and LOG_TOP or (LOG_TOP + 74)
  editor.logHead:ClearAllPoints()
  editor.logHead:SetPoint("TOPLEFT", editor, "TOPLEFT", 18, top + 8)
  editor.log:ClearAllPoints()
  editor.log:SetPoint("TOPLEFT", editor, "TOPLEFT", 20, top - 12)
  editor.log:SetPoint("BOTTOMRIGHT", editor, "BOTTOMRIGHT", -34, 44)
  RefreshFacts(editor)
  RefreshLog(editor)
  Place(editor)
  editor:Show()
end
