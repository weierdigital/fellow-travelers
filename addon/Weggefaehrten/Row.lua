-- Weggefährten: die Bewertungszeile. Ein Baustein für den Gruppe-Reiter und das Profilfenster, damit beide gleich
-- funktionieren. Gruppe-Reiter: kompakte Zeile (CompactRow), Profil: eigener Aufbau über RowMixin + RowWidgets.
-- Inhalt einer Bewertung:
--   oben:  Name (Klick = Chronik) · Sterne · Stern-Text · Notiz
--   unten: Vorgeschichte · Markierungen (gute nur passend zur Rolle) · was der Botenrabe tun wird
local _, ns = ...
local L = ns.L

local CHIP_W = 52
local ROLE_TAG = { TANK = "tank", HEALER = "heal", DAMAGER = "dd" }
local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }

local function TagKey(t)
  local ids = {}
  for id in pairs(t or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  return table.concat(ids, ",")
end

-- Was war vor dieser Gruppe? Treffen und Bewertungen außerhalb der aktuellen Gruppe/des aktuellen Eintrags.
function ns:HistoryText(p, s, current)
  if not p then return L["|cff888888new|r"] end
  local meets, last = 0, nil
  for _, e in ipairs(p.entries) do
    if e ~= current and not (s and e.gs == s.id) then
      if e.kind == "m" then meets = meets + (e.n or 1) end
      if e.stars then last = e end
    end
  end
  if meets == 0 and not last then return L["|cff888888new|r"] end
  local parts = {}
  if meets > 0 then parts[#parts + 1] = L["%dx met"]:format(meets) end
  if last then parts[#parts + 1] = L["last "] .. ns.Stars(last.stars, 9) end
  return "|cff999999" .. table.concat(parts, " · ") .. "|r"
end

-- Ganz kurz für die kompakte Zeile: „neu“, „3x“, „3x“ + Sterne der letzten Bewertung
function ns:HistoryShort(p, s, current)
  if not p then return L["|cff888888new|r"] end
  local meets, last = 0, nil
  for _, e in ipairs(p.entries) do
    if e ~= current and not (s and e.gs == s.id) then
      if e.kind == "m" then meets = meets + (e.n or 1) end
      if e.stars then last = e end
    end
  end
  if meets == 0 and not last then return L["|cff888888new|r"] end
  return "|cff999999" .. (meets > 0 and (meets .. "x ") or "") .. "|r" .. (last and ns.Stars(last.stars, 9) or "")
end

-- Kurze Vorschau, was der Botenrabe nach dem Speichern tut
function ns:RavenHint(stars, raid)
  if not stars or stars == 0 then return "" end
  local whisper = not raid and ns:Opt("greetWhisper") and (stars == 5 or stars == 1 or ns:Opt("greetMid"))
  local ignore = stars == 1 and ns:Opt("ignoreOneStar")
  if whisper and ignore then return L["|cffff9966whisper + ignore|r"] end
  if ignore then return L["|cffff9966ignore|r"] end
  if whisper then return stars >= 3 and L["|cff66ff99whisper greeting|r"] or L["|cffffcc66polite whisper|r"] end
  return ""
end

-- Welcher Eintrag wird ergänzt? Die Bewertung derselben Gruppe oder von eben (MERGE_SECONDS), sonst ein neuer.
function ns:CurrentRating(p, s)
  local e = p and ns:LastRating(p)
  if e and ((s and e.gs == s.id) or time() - e.t < ns.MERGE_SECONDS) then return e end
end

local RowMethods = {}

-- Spieler aus einem Raid? Dann flüstert der Botenrabe nicht (auch noch unbekannte Spieler über info)
function RowMethods:IsRaid()
  if self.session and self.session.raid then return true end
  local p = self.player or (self.info and { name = ns.FullName(self.info.name, self.info.realm), guid = self.info.guid })
  return ns:IsRaidContact(p)
end

function RowMethods:Refresh()
  local n = self.stars.value or 0
  self.label:SetText(n > 0 and ns.StarLabel(n) or L["|cff666666open|r"])
  self.hint.text:SetText(ns:RavenHint(n, self:IsRaid()))
end

function RowMethods:Changed()
  self:Refresh()
  if self.opts.onChange then self.opts.onChange(self) end
end

-- Passende Markierungen: die gute zur Rolle (ohne Rolle alle drei), Nett, dann die schlechten
-- Lage einstellbar (Profilfenster): chipX/chipY/chipW, chipWrap, hintX/hintY; sonst die Zeile im Gruppenfenster
function RowMethods:LayoutChips(role)
  if self.compact then
    for _, chip in ipairs(self.chips) do chip:Hide() chip:SetOn(self.tags[chip.tagId]) end
    self.hint:Hide()
    self:UpdateMarks()
    return
  end
  local own = ROLE_TAG[role or ""]
  local x, y, w = self.chipX or 188, self.chipY or -26, self.chipW or CHIP_W
  for _, chip in ipairs(self.chips) do
    local id = chip.tagId
    local show = ns.TagFits(id, role, self.tags)
    chip:ClearAllPoints()
    if show then
      if self.chipWrap and x + w > self.width - 16 then x, y = self.chipX or 188, y - 23 end
      chip:SetPoint("TOPLEFT", self, "TOPLEFT", x, y)
      x = x + w + 3
      chip:Show()
    else
      chip:Hide()
    end
    chip:SetOn(self.tags[id])
  end
  self.chipBottom = y
  local hx = self.hintX or (x + 6)
  self.hint:ClearAllPoints()
  self.hint:SetPoint("TOPLEFT", self, "TOPLEFT", hx, self.hintY or (y - 1))
  self.hint:SetWidth(math.max(60, self.width - hx - 12))
end

-- Spieler für die Zeile anlegen, falls er noch unbekannt ist (z. B. um nur die Sprache zu setzen)
function RowMethods:EnsurePlayer()
  if not self.player and self.info then self.player = ns:Resolve(self.info) end
  return self.player
end

function RowMethods:RefreshLang()
  if self.langBtn then
    self.langBtn:SetShown(ns:RavenOn())
    local id = ns.LangChoice(self.player)
    self.langBtn.text:SetText(id == "unknown" and "|cff888888?|r" or ns.LANG_BY_ID[id].short)
  end
  if self.OnLang then self:OnLang(ns.Lang(self.player)) end
end

-- info: aus ns:UnitInfo/Gruppe (oder nil), p: bekannter Spieler (oder nil)
-- ctx = { session = Gruppe (für Vorgeschichte und Eintragswahl), entry = genau diesen Eintrag bearbeiten }
function RowMethods:Load(info, p, ctx)
  ctx = ctx or {}
  p = p or (info and ns:Find(ns.FullName(info.name, info.realm), info.guid))
  local e = ctx.entry or ns:CurrentRating(p, ctx.session)
  self.info, self.player, self.entry, self.session = info, p, ctx.entry, ctx.session
  local full = (info and ns.FullName(info.name, info.realm)) or (p and p.name)
  local class = (info and info.class) or (p and p.class)
  local role = (info and info.role) or (e and e.role)
  local lvl = (info and info.level) or (e and e.lvl) or (p and p.level)
  self.role, self.class = role, class
  self.name:SetText("|c" .. ns.ClassColor(class) .. ns.ShortName(full) .. "|r |cffaaaaaa"
    .. ((lvl and not self.compact) and ("L" .. lvl) or "") .. ((role and ns.ROLE_TEXT[role]) and (" " .. ns.ROLE_TEXT[role]) or "") .. "|r")
  if self.compact then
    self.history:SetText(ns:HistoryShort(p, ctx.session, e))
    if self.roleIcon then
      self.roleIcon:SetShown(ROLE_ATLAS[role or ""] ~= nil)
      if ROLE_ATLAS[role or ""] then self.roleIcon:SetAtlas(ROLE_ATLAS[role]) end
    end
  else
    self.history:SetText(ns:HistoryText(p, ctx.session, e))
  end
  self.prevStars = e and e.stars or 0
  self.prevNote = e and e.note or ""
  self.tags = {}
  for id in pairs(e and e.tags or {}) do self.tags[id] = true end
  self.prevTags = TagKey(self.tags)
  self.stars:Set(self.prevStars)
  self.note:SetText(self.prevNote)
  self.note:ClearFocus()
  if self.prevNote == "" then self.noteHint:Show() else self.noteHint:Hide() end
  self:LayoutChips(role)
  self:RefreshLang()
  self:Refresh()
  return e
end

-- Nur Geändertes speichern. true, wenn etwas gespeichert wurde.
function RowMethods:Save()
  if not (self.info or self.player) then return false end
  local stars = self.stars.value or 0
  local note = self.note:GetText() or ""
  local tagKey = TagKey(self.tags)
  local data = {}
  if stars ~= self.prevStars then data.stars = stars end
  if note ~= self.prevNote then data.note = note end
  if tagKey ~= self.prevTags then
    data.tags = {}
    for id in pairs(self.tags) do data.tags[id] = true end
  end
  if data.stars == nil and data.note == nil and data.tags == nil then return false end
  if stars == 0 and self.prevStars == 0 and note == "" and tagKey == "" and self.prevTags == "" then return false end
  local p = self.player
  if self.entry and p then
    ns:UpdateEntry(p, self.entry, data)
  else
    if data.stars == nil and stars > 0 then data.stars = stars end -- Botenrabe sieht den aktuellen Stand
    if self.info then p = ns:RateInfo(self.info, data) else ns:Rate(p, data) end
  end
  if not p then return false end
  self.player = p
  self.prevStars, self.prevNote, self.prevTags = stars, note, tagKey
  return true
end

-- Methoden der Bewertungszeile an einen Frame hängen (auch fürs Profilfenster mit eigenem Aufbau)
function ns:RowMixin(row, width, opts)
  for k, fn in pairs(RowMethods) do row[k] = fn end
  row.opts = opts or {}
  row.width = width
  row.tags = {}
  return row
end

-- Name: Klick öffnet die Chronik, Hover zeigt, was du über den Spieler weißt
local function NameButton(row, width, font)
  row.nameBtn = CreateFrame("Button", nil, row)
  row.nameBtn:SetSize(width, 18)
  row.name = row.nameBtn:CreateFontString(nil, "OVERLAY", font)
  row.name:SetAllPoints()
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.nameBtn:SetScript("OnClick", function()
    if not row.player then return end
    row:Save()
    if row.opts.onName then row.opts.onName(row) end
    ns:OpenChronik(row.player)
  end)
  row.nameBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(row.name:GetText() or "")
    if row.compact then GameTooltip:AddLine(row.history:GetText() or "", 1, 1, 1) end
    if row.player and ns.AddTooltipLines then ns:AddTooltipLines(GameTooltip, row.player) end
    if row.player then GameTooltip:AddLine(L["Click: open chronicle"], 0.6, 0.6, 0.6) end
    GameTooltip:Show()
  end)
  row.nameBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Sprache fürs Flüstern: Klick öffnet die Auswahl (Unbekannt, Deutsch, English, Français), gilt dauerhaft
local function LangButton(row)
  row.langBtn = CreateFrame("Button", nil, row)
  row.langBtn:SetSize(26, 14)
  row.langBtn.bg = row.langBtn:CreateTexture(nil, "BACKGROUND")
  row.langBtn.bg:SetAllPoints()
  row.langBtn.bg:SetColorTexture(1, 1, 1, 0.08)
  row.langBtn.text = row.langBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.langBtn.text:SetPoint("CENTER")
  row.langBtn:SetScript("OnClick", function(self)
    ns:ChoiceMenu(self, L["Whisper in"], ns:LangChoices(), function() return ns.LangChoice(row.player) end,
      function(id)
        local p = row:EnsurePlayer()
        if not p then return end
        ns:SetLang(p, id)
        row:RefreshLang()
        row:Refresh()
      end)
  end)
  row.langBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if ns.LangChoice(row.player) == "unknown" then
      GameTooltip:SetText(L["Language unknown: whispers in English"])
    else
      GameTooltip:SetText(L["Whisper in %s"]:format(ns.LANG_BY_ID[ns.Lang(row.player)].name))
    end
    GameTooltip:AddLine(L["Click: choose language. Kept for all meetings."], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  row.langBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Kompakte Zeile (Gruppe-Reiter, 5er und Raid): Rolle · Name · Vorgeschichte · Sprache · Sterne · Notiz · Marken.
-- Markierungen über ein kleines Menü am Knopf „Marken“, voll ausgeschrieben im Profilfenster.
ns.COMPACT_H = 24
-- Spalten (x) für Zeile und Kopfzeile im Gruppe-Reiter
ns.COLS = { role = 6, name = 26, hist = 160, lang = 228, stars = 262, note = 352 }

function ns:CompactRow(parent, width, opts)
  local C = ns.COLS
  local row = ns:RowMixin(CreateFrame("Frame", nil, parent), width, opts)
  row.compact = true
  row:SetSize(width, ns.COMPACT_H)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.bg:SetColorTexture(1, 1, 1, 0.05)
  row.roleIcon = row:CreateTexture(nil, "ARTWORK")
  row.roleIcon:SetSize(16, 16)
  row.roleIcon:SetPoint("LEFT", row, "LEFT", C.role, 0)
  NameButton(row, C.hist - C.name - 4, "GameFontHighlight")
  row.nameBtn:SetPoint("LEFT", row, "LEFT", C.name, 0)
  row.history = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  row.history:SetPoint("LEFT", row, "LEFT", C.hist, 0)
  row.history:SetWidth(C.lang - C.hist - 4)
  row.history:SetJustifyH("LEFT")
  LangButton(row)
  row.langBtn:SetSize(26, 16)
  row.langBtn:SetPoint("LEFT", row, "LEFT", C.lang, 0)
  ns:RowWidgets(row, { star = 15, note = width - C.note - 84 })
  row.stars:SetPoint("LEFT", row, "LEFT", C.stars, 0)
  row.label:Hide()
  row.note:SetPoint("LEFT", row, "LEFT", C.note + 6, 0)

  -- Marken: zeigt, was gesetzt ist; Klick öffnet die Auswahl
  row.marks = CreateFrame("Button", nil, row)
  row.marks:SetSize(72, 18)
  row.marks:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  row.marks.bg = row.marks:CreateTexture(nil, "BACKGROUND")
  row.marks.bg:SetAllPoints()
  row.marks.bg:SetColorTexture(1, 1, 1, 0.07)
  row.marks.text = row.marks:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.marks.text:SetPoint("CENTER")
  row.marks:SetScript("OnClick", function(self) row:OpenMarks(self) end)
  row.marks:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["Tags"])
    local any = false
    for _, tag in ipairs(ns.TAGS) do
      if row.tags[tag.id] then
        any = true
        if tag.bad then GameTooltip:AddLine(tag.text, 1, 0.5, 0.5) else GameTooltip:AddLine(tag.text, 0.5, 1, 0.6) end
      end
    end
    if not any then GameTooltip:AddLine(L["none"], 0.6, 0.6, 0.6) end
    GameTooltip:AddLine(L["Click: choose tags"], 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  row.marks:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

-- Welche Markierungen passen? Gute nur zur Rolle (ohne Rolle alle), schlechte und „Nett“ immer, gesetzte immer.
function ns.TagFits(id, role, tags)
  local own = ROLE_TAG[role or ""]
  if tags and tags[id] then return true end
  local tag = ns.TAG_BY_ID[id]
  if tag and tag.auto then return false end -- z. B. „Vote-kicked“ setzt nur das Addon selbst
  return not (id == "tank" or id == "heal" or id == "dd") or not own or id == own
end

function RowMethods:ToggleTag(id)
  self.tags[id] = (not self.tags[id]) or nil
  for _, chip in ipairs(self.chips) do if chip.tagId == id then chip:SetOn(self.tags[id]) end end
  self:UpdateMarks()
  self:Changed()
end

-- Vorzeitig gegangen: in der Vorgeschichte-Spalte zeigen; die Marken bieten „Leaver“ an (nie automatisch)
function RowMethods:SetLeftEarly(on)
  self.leftEarly = on and true or nil
  if on and self.history then self.history:SetText("|cffff9966" .. L["left early"] .. "|r") end
  self:UpdateMarks()
end

function RowMethods:UpdateMarks()
  if not self.marks then return end
  local good, bad, first = 0, 0, nil
  for _, tag in ipairs(ns.TAGS) do
    if self.tags[tag.id] then
      if tag.bad then bad = bad + 1 else good = good + 1 end
      first = first or tag
    end
  end
  local text
  if good + bad == 0 and self.leftEarly then
    text = "|cffff9966" .. L["Leaver?"] .. "|r"
  elseif good + bad == 0 then
    text = "|cff777777" .. L["Tags"] .. "|r"
  elseif good + bad == 1 then
    text = (first.bad and "|cffff7777" or "|cff77ff99") .. first.short .. "|r"
  else
    text = ((good > 0) and ("|cff77ff99" .. L["%d good"]:format(good) .. "|r ") or "")
      .. ((bad > 0) and ("|cffff7777" .. L["%d bad"]:format(bad) .. "|r") or "")
  end
  self.marks.text:SetText(text)
end

-- Menü mit Häkchen je passender Markierung (Blizzards MenuUtil); ohne MenuUtil das Profilfenster
function RowMethods:OpenMarks(owner)
  local row = self
  if not (MenuUtil and MenuUtil.CreateContextMenu) then
    if ns.OpenEditor then ns:OpenEditor(row.info, row.player) end
    return
  end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(L["Tags"])
    for _, tag in ipairs(ns.TAGS) do
      if ns.TagFits(tag.id, row.role, row.tags) then
        root:CreateCheckbox((tag.bad and "|cffff8888" or "|cff88ff99") .. tag.text .. "|r",
          function() return row.tags[tag.id] and true or false end,
          function() row:ToggleTag(tag.id) end)
      end
    end
  end)
end

-- Sterne, Notiz, Markierungen und Botenrabe-Hinweis anlegen (ohne Lage, außer innen).
-- size = { star = Pixel, note = Breite, chip = Breite }
function ns:RowWidgets(row, size)
  row.stars = ns:StarPicker(row, size.star or 18, function() row:Changed() end)
  row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.label:SetPoint("LEFT", row.stars, "RIGHT", 6, 0)
  row.label:SetWidth(120)
  row.label:SetJustifyH("LEFT")

  row.note = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
  row.note:SetSize(size.note or 200, 20)
  row.note:SetAutoFocus(false)
  row.note:SetMaxLetters(ns.NOTE_MAX)
  row.note:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    if row.opts.onEnter then row.opts.onEnter(row) end
  end)
  row.note:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  row.note:SetScript("OnTabPressed", function() if row.opts.onTab then row.opts.onTab(row) end end)
  row.noteHint = row.note:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  row.noteHint:SetPoint("LEFT", row.note, "LEFT", 2, 0)
  row.noteHint:SetText(row.opts.noteHint or L["Note"])
  row.note:SetScript("OnEditFocusGained", function() row.noteHint:Hide() end)
  row.note:SetScript("OnEditFocusLost", function(self) if (self:GetText() or "") == "" then row.noteHint:Show() end end)

  row.chips = {}
  for _, tag in ipairs(ns.TAGS) do
    row.chips[#row.chips + 1] = ns:Chip(row, tag, function(id, on)
      row.tags[id] = on or nil
      row:Changed()
    end, size.chip or CHIP_W)
  end

  -- Hinweis zum Botenraben; Hover zeigt einen Beispieltext
  row.hint = CreateFrame("Button", nil, row)
  row.hint:SetSize(150, 18)
  row.hint.text = row.hint:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.hint.text:SetAllPoints()
  row.hint.text:SetJustifyH("LEFT")
  row.hint:SetScript("OnEnter", function(self)
    local n = row.stars.value or 0
    if n == 0 or (row.hint.text:GetText() or "") == "" or not ns.GreetingText or row:IsRaid() then return end
    local full = (row.info and ns.FullName(row.info.name, row.info.realm)) or (row.player and row.player.name) or "?"
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["For example:"])
    GameTooltip:AddLine(ns:GreetingText({ name = full:match("^[^%-]+"), stars = n, role = row.role, class = row.class,
      tags = row.tags, dungeon = row.session and row.session.instance, ignore = ns:Opt("ignoreOneStar"),
      lang = ns.Lang(row.player) }), 1, 0.5, 1, true)
    GameTooltip:AddLine(L["Sent after saving, in a dungeon only after you leave."], 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  row.hint:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
