-- Weggefährten: Chronik-Fenster. Links alle Spieler (Suche), rechts die Zeitleiste des gewählten Spielers.
local _, ns = ...

local LIST_ROWS = 18
local win

-- Filter der Liste: Reiter über der Liste
local MODES = {
  { id = "rated",  text = "Bewertet",  tip = "Alle, die du bewertet, markiert oder mit Notiz versehen hast" },
  { id = "fav",    text = "Lieblinge", tip = "4 und 5 Sterne: mit denen gerne wieder" },
  { id = "avoid",  text = "Gemieden",  tip = "1 und 2 Sterne oder schlechte Markierung" },
  { id = "recent", text = "Zuletzt",   tip = "Alle, die du getroffen hast, auch unbewertete. Neueste oben" },
}
local mode = "rated"

local function HasBadTag(tags)
  for id in pairs(tags or {}) do
    local tag = ns.TAG_BY_ID[id]
    if tag and tag.bad then return true end
  end
  return false
end

local function Matches(s, m)
  if m == "fav" then return s.stars ~= nil and s.stars >= 4 end
  if m == "avoid" then return (s.stars ~= nil and s.stars <= 2) or HasBadTag(s.tags) end
  if m == "recent" then return true end
  return s.ratings > 0 or s.note ~= nil or s.tags ~= nil
end

local function EntryText(e)
  local head = "|cffffd100" .. date("%d.%m.%y %H:%M", e.t) .. "|r  "
  if e.kind == "m" then
    head = head .. "|cffaaaaaain der Gruppe" .. ((e.n or 1) > 1 and (" (" .. e.n .. "x)") or "") .. "|r"
  elseif e.stars then
    head = head .. ns.Stars(e.stars, 12) .. " " .. ns.StarLabel(e.stars)
  else
    head = head .. "|cffaaaaaaNotiz|r"
  end
  local facts = {}
  if e.lvl then facts[#facts + 1] = "Level " .. e.lvl end
  if e.role and ns.ROLE_TEXT[e.role] then facts[#facts + 1] = ns.ROLE_TEXT[e.role] end
  if e.zone then facts[#facts + 1] = e.zone end
  if e.me then facts[#facts + 1] = "du: " .. e.me .. (e.myLvl and (" L" .. e.myLvl) or "") end
  local lines = { head, "    |cff999999" .. table.concat(facts, " · ") .. "|r" }
  local tags = ns.TagText(e.tags)
  if tags then lines[#lines + 1] = "    " .. tags end
  if e.note then lines[#lines + 1] = "    |cffe6e6bf\"" .. e.note .. "\"|r" end
  return table.concat(lines, "\n")
end
ns.EntryText = EntryText

-- Liste ---------------------------------------------------------------------------------------------
function ns:ChronikPlayers(filter, m)
  local out = {}
  filter = filter and filter ~= "" and filter:lower() or nil
  for _, p in pairs(ns.db.players) do
    local s = ns:Summary(p)
    local ok = Matches(s, m or mode)
    if ok and filter then
      ok = p.name:lower():find(filter, 1, true) ~= nil
      for _, old in ipairs(p.old or {}) do ok = ok or old:lower():find(filter, 1, true) ~= nil end
    end
    if ok then out[#out + 1] = { p = p, s = s } end
  end
  table.sort(out, function(a, b) return (a.p.last or 0) > (b.p.last or 0) end)
  return out
end

local function RefreshList()
  local list = ns:ChronikPlayers(win.search:GetText())
  win.list = list
  local maxOffset = math.max(0, #list - LIST_ROWS)
  win.offset = math.min(win.offset or 0, maxOffset)
  for i, row in ipairs(win.rows) do
    local item = list[i + win.offset]
    row.item = item
    if item then
      row.text:SetText(ns.ColoredName(item.p))
      row.stars:SetText(item.s.stars and ns.Stars(item.s.stars, 10) or "|cff777777-|r")
      row.sel:SetShown(win.selected == item.p)
      row:Show()
    else
      row:Hide()
    end
  end
  for _, tab in ipairs(win.tabs) do tab:SetSelected(tab.mode == mode) end
  win.count:SetText(#list == 0 and "keine Einträge"
    or ("%d-%d von %d"):format(win.offset + 1, math.min(#list, win.offset + LIST_ROWS), #list))
end

-- Details -------------------------------------------------------------------------------------------
local function TextButton(parent, text, onClick)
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

-- Eine Zeile der Zeitleiste mit „Bearbeiten“ und „Löschen“
local function EntryRow(i)
  local r = win.entryRows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, win.scrollChild)
  r:SetWidth(430)
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.text:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
  r.text:SetWidth(340)
  r.text:SetJustifyH("LEFT")
  r.text:SetSpacing(2)
  r.del = TextButton(r, "Löschen", function()
    StaticPopup_Show("WEGGEFAEHRTEN_DELETE_ENTRY", ns.Date(r.entry.t), nil, { p = r.player, e = r.entry })
  end)
  r.del:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
  r.edit = TextButton(r, "Bearbeiten", function() ns:OpenEditor(nil, r.player, r.entry) end)
  r.edit:SetPoint("TOPRIGHT", r.del, "TOPLEFT", -4, 0)
  win.entryRows[i] = r
  return r
end

local function RefreshDetail()
  local p = win.selected
  if p and not ns.db.players[p.id] then p = nil win.selected = nil end
  win.rate:SetEnabled(p ~= nil)
  win.delete:SetEnabled(p ~= nil)
  if not p then
    win.who:SetText("Spieler wählen")
    win.facts:SetText("Links einen Spieler anklicken. Bewerten geht am schnellsten per Rechtsklick auf das Porträt.")
    win.timeline:SetText("")
    for _, r in ipairs(win.entryRows) do r:Hide() end
    return
  end
  local s = ns:Summary(p)
  win.who:SetText(ns.ColoredName(p) .. (s.stars and ("  " .. ns.Stars(s.stars, 14) .. "  " .. ns.StarLabel(s.stars)) or ""))
  local facts = {}
  if p.level then facts[#facts + 1] = "zuletzt Level " .. p.level end
  if s.ratings > 0 then facts[#facts + 1] = ("%d Bewertung%s, Schnitt %.1f"):format(s.ratings, s.ratings == 1 and "" or "en", s.avg):gsub("%.(%d)$", ",%1") end
  if s.meetings > 0 then facts[#facts + 1] = s.meetings .. "x in der Gruppe" end
  if p.old and #p.old > 0 then
    local old = {}
    for i, n in ipairs(p.old) do old[i] = ns.ShortName(n) end
    facts[#facts + 1] = "früher: " .. table.concat(old, ", ")
  end
  if p.lang then facts[#facts + 1] = "spricht " .. ns.LANG_BY_ID[ns.Lang(p)].name end
  win.facts:SetText(table.concat(facts, " · "))
  win.timeline:SetText(#p.entries == 0 and "|cff999999Noch keine Einträge.|r" or "")
  local y, shown = 0, 0
  for i = #p.entries, 1, -1 do -- neueste oben
    local e = p.entries[i]
    shown = shown + 1
    local r = EntryRow(shown)
    r.player, r.entry = p, e
    r.text:SetText(EntryText(e))
    r.edit:SetShown(e.kind == "r")
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", win.scrollChild, "TOPLEFT", 0, -y)
    local h = (r.text:GetStringHeight() or 12) + 12
    r:SetHeight(h)
    r:Show()
    y = y + h
  end
  for i = shown + 1, #win.entryRows do win.entryRows[i]:Hide() end
  win.scrollChild:SetHeight(y + 20)
end

function ns:RefreshChronik()
  if not (win and win:IsShown()) then return end
  RefreshList()
  RefreshDetail()
end

function ns:OnChanged()
  ns:RefreshChronik()
  if ns.RefreshEditor then ns:RefreshEditor() end
end

-- Aufbau --------------------------------------------------------------------------------------------
local function Build()
  local f = ns:Window("WeggefaehrtenChronik", 720, 540, "Weggefährten: Chronik")
  f.entryRows = {}

  f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.search:SetSize(170, 20)
  f.search:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -32)
  f.search:SetAutoFocus(false)
  f.search:SetScript("OnTextChanged", function() f.offset = 0 RefreshList() end)
  f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.searchLabel:SetPoint("LEFT", f.search, "RIGHT", 6, 0)
  f.searchLabel:SetText("Suche")

  f.tabs = {}
  for i, m in ipairs(MODES) do
    local tab = CreateFrame("Button", nil, f)
    tab.mode = m.id
    tab:SetSize(54, 18)
    tab:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (i - 1) * 56, -58)
    tab.bg = tab:CreateTexture(nil, "BACKGROUND")
    tab.bg:SetAllPoints()
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tab.text:SetPoint("CENTER")
    tab.text:SetText(m.text)
    function tab:SetSelected(on)
      self.bg:SetColorTexture(on and 0.2 or 1, on and 0.5 or 1, on and 0.8 or 1, on and 0.6 or 0.06)
    end
    tab:SetScript("OnClick", function() mode = m.id f.offset = 0 RefreshList() end)
    tab:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(m.text)
      GameTooltip:AddLine(m.tip, 0.8, 0.8, 0.8, true)
      GameTooltip:AddLine(#ns:ChronikPlayers(f.search:GetText(), m.id) .. " Spieler", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.tabs[i] = tab
  end

  f.rows = {}
  for i = 1, LIST_ROWS do
    local row = CreateFrame("Button", nil, f)
    row:SetSize(220, 20)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -82 - (i - 1) * 21)
    row.sel = row:CreateTexture(nil, "BACKGROUND")
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(0.2, 0.5, 0.8, 0.35)
    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, 1, 1, 0.08)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.stars = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.stars:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row:SetScript("OnClick", function(self)
      if self.item then win.selected = self.item.p RefreshList() RefreshDetail() end
    end)
    f.rows[i] = row
  end
  f.count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.count:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -82 - LIST_ROWS * 21 - 4)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, delta)
    local maxOffset = math.max(0, #(f.list or {}) - LIST_ROWS)
    f.offset = math.max(0, math.min(maxOffset, (f.offset or 0) - delta * 3))
    RefreshList()
  end)

  -- rechte Seite
  f.who = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.who:SetPoint("TOPLEFT", f, "TOPLEFT", 250, -34)
  f.facts = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.facts:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 0, -6)
  f.facts:SetWidth(450)
  f.facts:SetJustifyH("LEFT")

  f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 250, -80)
  f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -34, 46)
  f.scrollChild = CreateFrame("Frame", nil, f.scroll)
  f.scrollChild:SetSize(430, 10)
  f.scroll:SetScrollChild(f.scrollChild)
  f.timeline = f.scrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.timeline:SetPoint("TOPLEFT", f.scrollChild, "TOPLEFT", 0, 0)
  f.timeline:SetWidth(430)
  f.timeline:SetJustifyH("LEFT")
  f.timeline:SetSpacing(2)

  f.rate = ns:Button(f, "Profil / Bewerten", 130, function() if win.selected then ns:OpenEditor(nil, win.selected) end end)
  f.rate:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 250, 14)
  f.delete = ns:Button(f, "Spieler löschen", 120, function()
    if win.selected then StaticPopup_Show("WEGGEFAEHRTEN_DELETE", ns.ShortName(win.selected.name), nil, win.selected) end
  end)
  f.delete:SetPoint("LEFT", f.rate, "RIGHT", 8, 0)
  f.group = ns:Button(f, "Gruppe bewerten", 130, function() ns:OpenGroupRating(true) end)
  f.group:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
  -- Optionen stehen im Spielmenü (Esc > Optionen > AddOns > Weggefährten), hier nur der Weg dorthin
  f.settings = ns:Button(f, "Einstellungen", 110, function() ns:OpenSettings() end)
  f.settings:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 14)

  f:SetScript("OnShow", function()
    RefreshList()
    RefreshDetail()
  end)
  return f
end

-- Nur eigene Schlüssel eintragen. Die Tabelle selbst nie neu zuweisen (auch nicht „= StaticPopupDialogs or {}“):
-- das verseucht (Taint) Blizzards Popups, z. B. die Gruppeneinladung, und WoW blockt dann das Addon.
StaticPopupDialogs.WEGGEFAEHRTEN_DELETE = {
  text = "%s mit der ganzen Chronik löschen?",
  button1 = YES or "Ja",
  button2 = NO or "Nein",
  OnAccept = function(_, p) if p then ns:DeletePlayer(p) end end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs.WEGGEFAEHRTEN_DELETE_ENTRY = {
  text = "Eintrag vom %s löschen?",
  button1 = YES or "Ja",
  button2 = NO or "Nein",
  OnAccept = function(_, d) if d and d.p and d.e then ns:DeleteEntry(d.p, d.e) end end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- p: Spieler vorwählen; search: Suchtext
function ns:OpenChronik(p, search)
  if not ns.db then return end
  win = win or Build()
  if search then
    win.search:SetText(search)
    mode = "recent"
  end
  if p then
    win.selected = p
    if not Matches(ns:Summary(p), mode) then mode = "recent" end
  end
  win.offset = 0
  if win:IsShown() then ns:RefreshChronik() else win:Show() end
end

function ns:ToggleChronik()
  if win and win:IsShown() then win:Hide() else ns:OpenChronik() end
end
