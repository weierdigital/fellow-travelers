-- Weggefährten: Chronik-Reiter im Hauptfenster. Links alle Spieler (Suche, Filter), rechts die Zeitleiste des
-- gewählten Spielers.
local _, ns = ...
local L = ns.L

local LIST_ROWS = 16
local win

-- Filter der Liste: Reiter über der Liste
local MODES = {
  { id = "rated",  text = "Rated",     tip = "Everyone you rated, tagged or wrote a note about" },
  { id = "fav",    text = "Favorites", tip = "4 and 5 stars: gladly again" },
  { id = "avoid",  text = "Avoided",   tip = "1 and 2 stars or a bad tag" },
  { id = "recent", text = "Recent",    tip = "Everyone you met, unrated too. Newest first" },
}
local mode = "rated"

-- Sortierung der Liste (Knopf neben der Suche schaltet weiter)
local SORTS = {
  { id = "recent",   text = "Recent" },
  { id = "stars",    text = "Stars" },
  { id = "name",     text = "Name" },
  { id = "meetings", text = "Meetings" },
}
local sortBy = "recent"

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
    head = head .. "|cffaaaaaa" .. L["in the group"] .. ((e.n or 1) > 1 and (" (" .. e.n .. "x)") or "") .. "|r"
  elseif e.stars then
    head = head .. ns.Stars(e.stars, 12) .. " " .. ns.StarLabel(e.stars)
  else
    head = head .. "|cffaaaaaa" .. L["Note"] .. "|r"
  end
  local facts = {}
  if e.lvl then facts[#facts + 1] = L["Level %d"]:format(e.lvl) end
  if e.role and ns.ROLE_TEXT[e.role] then facts[#facts + 1] = ns.ROLE_TEXT[e.role] end
  if e.zone then facts[#facts + 1] = e.zone end
  if e.me then facts[#facts + 1] = L["you: "] .. e.me .. (e.myLvl and (" L" .. e.myLvl) or "") end
  local lines = { head, "    |cff999999" .. table.concat(facts, " · ") .. "|r" }
  local tags = ns.TagText(e.tags)
  if tags then lines[#lines + 1] = "    " .. tags end
  if e.note then lines[#lines + 1] = "    |cffe6e6bf\"" .. e.note .. "\"|r" end
  return table.concat(lines, "\n")
end
ns.EntryText = EntryText

-- Liste ---------------------------------------------------------------------------------------------
-- Suchtext: Name, frühere Namen, Klasse, Notiz und Markierungen
local function SearchText(p, s)
  local parts = { p.name, p.class or "" }
  local cls = p.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[p.class]
  if cls then parts[#parts + 1] = cls end
  for _, old in ipairs(p.old or {}) do parts[#parts + 1] = old end
  for _, e in ipairs(p.entries) do
    if e.note then parts[#parts + 1] = e.note end
    if e.zone then parts[#parts + 1] = e.zone end
  end
  for id in pairs(s.tags or {}) do
    local tag = ns.TAG_BY_ID[id]
    if tag then parts[#parts + 1] = tag.text .. " " .. tag.short end
  end
  return table.concat(parts, " "):lower()
end

local SORTERS = {
  recent = function(a, b) return (a.p.last or 0) > (b.p.last or 0) end,
  stars = function(a, b)
    local x, y = a.s.stars or 0, b.s.stars or 0
    if x ~= y then return x > y end
    return (a.p.last or 0) > (b.p.last or 0)
  end,
  name = function(a, b) return a.p.name:lower() < b.p.name:lower() end,
  meetings = function(a, b)
    local x, y = a.s.meetings + a.s.ratings, b.s.meetings + b.s.ratings
    if x ~= y then return x > y end
    return (a.p.last or 0) > (b.p.last or 0)
  end,
}

function ns:ChronikPlayers(filter, m, sort)
  local out = {}
  filter = filter and filter ~= "" and filter:lower() or nil
  for _, p in pairs(ns.db.players) do
    local s = ns:Summary(p)
    local ok = Matches(s, m or mode)
    if ok and filter then ok = SearchText(p, s):find(filter, 1, true) ~= nil end
    if ok then out[#out + 1] = { p = p, s = s } end
  end
  table.sort(out, SORTERS[sort or sortBy] or SORTERS.recent)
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
  for _, s in ipairs(SORTS) do
    if s.id == sortBy then win.sort:SetText(L["Sort: %s"]:format(L[s.text])) end
  end
  win.count:SetText(#list == 0 and L["no entries"]
    or L["%d-%d of %d"]:format(win.offset + 1, math.min(#list, win.offset + LIST_ROWS), #list))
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
  r.del = TextButton(r, L["Delete"], function()
    StaticPopup_Show("WEGGEFAEHRTEN_DELETE_ENTRY", L["Delete the entry from %s?"]:format(ns.Date(r.entry.t)), nil,
      { p = r.player, e = r.entry })
  end)
  r.del:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
  r.edit = TextButton(r, L["Edit"], function() ns:OpenEditor(nil, r.player, r.entry) end)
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
    win.who:SetText(L["Select a player"])
    win.facts:SetText(L["Click a player on the left. Rating is fastest with a right-click on the portrait."])
    win.timeline:SetText("")
    for _, r in ipairs(win.entryRows) do r:Hide() end
    return
  end
  local s = ns:Summary(p)
  win.who:SetText(ns.ColoredName(p) .. (s.stars and ("  " .. ns.Stars(s.stars, 14) .. "  " .. ns.StarLabel(s.stars)) or ""))
  local facts = {}
  if p.level then facts[#facts + 1] = L["last level %d"]:format(p.level) end
  if s.ratings > 0 then facts[#facts + 1] = ns:RatingsText(s) end
  if s.meetings > 0 then facts[#facts + 1] = L["%dx in the group"]:format(s.meetings) end
  if p.old and #p.old > 0 then
    local old = {}
    for i, n in ipairs(p.old) do old[i] = ns.ShortName(n) end
    facts[#facts + 1] = L["formerly: "] .. table.concat(old, ", ")
  end
  if p.lang then facts[#facts + 1] = L["speaks %s"]:format(ns.LANG_BY_ID[ns.Lang(p)].name) end
  win.facts:SetText(table.concat(facts, " · "))
  win.timeline:SetText(#p.entries == 0 and ("|cff999999" .. L["No entries yet."] .. "|r") or "")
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
  if not (win and win:IsShown() and ns:CurrentTab() == "chronik") then return end
  RefreshList()
  RefreshDetail()
end

function ns:OnChanged()
  ns:RefreshChronik()
  if ns.RefreshEditor then ns:RefreshEditor() end
end

-- Aufbau --------------------------------------------------------------------------------------------
local function Build(f)
  win = f
  f.entryRows = {}

  f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.search:SetSize(170, 20)
  f.search:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -4)
  f.search:SetAutoFocus(false)
  f.search:SetScript("OnTextChanged", function() f.offset = 0 RefreshList() end)
  f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.searchLabel:SetPoint("LEFT", f.search, "RIGHT", 6, 0)
  f.searchLabel:SetText(L["Search"])
  f.search:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Search"])
    GameTooltip:AddLine(L["Name, class, note, tag or dungeon"], 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  f.search:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Sortierung: Klick schaltet weiter
  f.sort = ns:Button(f, "", 140, function()
    for i, s in ipairs(SORTS) do
      if s.id == sortBy then sortBy = SORTS[i % #SORTS + 1].id break end
    end
    f.offset = 0
    ns:RefreshChronik()
  end)
  f.sort:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 8)

  f.tabs = {}
  for i, m in ipairs(MODES) do
    local tab = CreateFrame("Button", nil, f)
    tab.mode = m.id
    tab:SetSize(54, 18)
    tab:SetPoint("TOPLEFT", f, "TOPLEFT", 4 + (i - 1) * 56, -30)
    tab.bg = tab:CreateTexture(nil, "BACKGROUND")
    tab.bg:SetAllPoints()
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tab.text:SetPoint("CENTER")
    tab.text:SetText(L[m.text])
    function tab:SetSelected(on)
      self.bg:SetColorTexture(on and 0.2 or 1, on and 0.5 or 1, on and 0.8 or 1, on and 0.6 or 0.06)
    end
    tab:SetScript("OnClick", function() mode = m.id f.offset = 0 RefreshList() end)
    tab:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(L[m.text])
      GameTooltip:AddLine(L[m.tip], 0.8, 0.8, 0.8, true)
      GameTooltip:AddLine(L["%d players"]:format(#ns:ChronikPlayers(f.search:GetText(), m.id)), 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.tabs[i] = tab
  end

  f.rows = {}
  for i = 1, LIST_ROWS do
    local row = CreateFrame("Button", nil, f)
    row:SetSize(220, 20)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -54 - (i - 1) * 21)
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
  f.count:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -54 - LIST_ROWS * 21 - 4)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, delta)
    local maxOffset = math.max(0, #(f.list or {}) - LIST_ROWS)
    f.offset = math.max(0, math.min(maxOffset, (f.offset or 0) - delta * 3))
    RefreshList()
  end)

  -- rechte Seite
  f.who = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.who:SetPoint("TOPLEFT", f, "TOPLEFT", 244, -6)
  f.who:SetWidth(440)
  f.who:SetJustifyH("LEFT")
  f.who:SetWordWrap(false)
  f.facts = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.facts:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 0, -6)
  f.facts:SetWidth(440)
  f.facts:SetJustifyH("LEFT")

  f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 244, -54)
  f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -28, 40)
  f.scrollChild = CreateFrame("Frame", nil, f.scroll)
  f.scrollChild:SetSize(430, 10)
  f.scroll:SetScrollChild(f.scrollChild)
  f.timeline = f.scrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.timeline:SetPoint("TOPLEFT", f.scrollChild, "TOPLEFT", 0, 0)
  f.timeline:SetWidth(430)
  f.timeline:SetJustifyH("LEFT")
  f.timeline:SetSpacing(2)

  f.rate = ns:Button(f, L["Profile / Rate"], 130, function() if win.selected then ns:OpenEditor(nil, win.selected) end end)
  f.rate:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 244, 8)
  f.delete = TextButton(f, L["Delete player"], function()
    if win.selected then StaticPopup_Show("WEGGEFAEHRTEN_DELETE",
      L["Delete %s and the whole chronicle?"]:format(ns.ShortName(win.selected.name)), nil, win.selected) end
  end)
  f.delete:SetSize(140, 14)
  f.delete:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 12)
  f.delete.label:SetTextColor(0.8, 0.45, 0.45)
  return f
end

ns:AddTab("chronik", "Chronicle", Build, function()
  RefreshList()
  RefreshDetail()
  ns:SetSubtitle(L["%d players in the chronicle"]:format(#ns:ChronikPlayers("", "recent")))
end)

-- Nur eigene Schlüssel eintragen. Die Tabelle selbst nie neu zuweisen (auch nicht „= StaticPopupDialogs or {}“):
-- das verseucht (Taint) Blizzards Popups, z. B. die Gruppeneinladung, und WoW blockt dann das Addon.
StaticPopupDialogs.WEGGEFAEHRTEN_DELETE = {
  text = "%s",
  button1 = YES or "Ja",
  button2 = NO or "Nein",
  OnAccept = function(_, p) if p then ns:DeletePlayer(p) end end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs.WEGGEFAEHRTEN_DELETE_ENTRY = {
  text = "%s",
  button1 = YES or "Ja",
  button2 = NO or "Nein",
  OnAccept = function(_, d) if d and d.p and d.e then ns:DeleteEntry(d.p, d.e) end end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- p: Spieler vorwählen; search: Suchtext
function ns:OpenChronik(p, search)
  if not ns.db then return end
  ns:ShowTab("chronik")
  if search then
    win.search:SetText(search)
    mode = "recent"
  end
  if p then
    win.selected = p
    if not Matches(ns:Summary(p), mode) then mode = "recent" end
  end
  win.offset = 0
  ns:RefreshChronik()
end

