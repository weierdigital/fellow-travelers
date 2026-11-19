-- Weggefährten: Chronik-Fenster. Links alle Spieler (Suche), rechts die Zeitleiste des gewählten Spielers.
local _, ns = ...

local LIST_ROWS = 16
local win
local onlyRated = true

local function EntryText(e)
  local head = "|cffffd100" .. date("%d.%m.%y %H:%M", e.t) .. "|r  "
  if e.kind == "m" then
    head = head .. "|cffaaaaaain der Gruppe|r"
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
function ns:ChronikPlayers(filter)
  local out = {}
  filter = filter and filter ~= "" and filter:lower() or nil
  for _, p in pairs(ns.db.players) do
    local s = ns:Summary(p)
    local ok = (not onlyRated) or s.ratings > 0 or s.note or s.tags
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
  win.count:SetText(#list == 0 and "keine Einträge"
    or ("%d-%d von %d"):format(win.offset + 1, math.min(#list, win.offset + LIST_ROWS), #list))
end

-- Details -------------------------------------------------------------------------------------------
local function RefreshDetail()
  local p = win.selected
  if p and not ns.db.players[p.id] then p = nil win.selected = nil end
  win.rate:SetEnabled(p ~= nil)
  win.delete:SetEnabled(p ~= nil)
  if not p then
    win.who:SetText("Spieler wählen")
    win.facts:SetText("Links einen Spieler anklicken. Bewerten geht am schnellsten per Rechtsklick auf das Porträt.")
    win.timeline:SetText("")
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
  win.facts:SetText(table.concat(facts, " · "))
  local parts = {}
  for i = #p.entries, 1, -1 do parts[#parts + 1] = EntryText(p.entries[i]) end
  win.timeline:SetText(#parts > 0 and table.concat(parts, "\n\n") or "|cff999999Noch keine Einträge.|r")
  win.scrollChild:SetHeight((win.timeline:GetStringHeight() or 0) + 20)
end

function ns:RefreshChronik()
  if not (win and win:IsShown()) then return end
  RefreshList()
  RefreshDetail()
end

function ns:OnChanged()
  ns:RefreshChronik()
end

-- Aufbau --------------------------------------------------------------------------------------------
local function Build()
  local f = ns:Window("WeggefaehrtenChronik", 720, 500, "Weggefährten: Chronik")

  f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.search:SetSize(170, 20)
  f.search:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -32)
  f.search:SetAutoFocus(false)
  f.search:SetScript("OnTextChanged", function() f.offset = 0 RefreshList() end)
  f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.searchLabel:SetPoint("LEFT", f.search, "RIGHT", 6, 0)
  f.searchLabel:SetText("Suche")

  f.onlyRated = ns:Check(f, "nur bewertete", function(on) onlyRated = on f.offset = 0 RefreshList() end)
  f.onlyRated:SetPoint("TOPLEFT", f.search, "BOTTOMLEFT", -6, -2)
  f.onlyRated:SetChecked(onlyRated)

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
  f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -34, 80)
  f.scrollChild = CreateFrame("Frame", nil, f.scroll)
  f.scrollChild:SetSize(430, 10)
  f.scroll:SetScrollChild(f.scrollChild)
  f.timeline = f.scrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.timeline:SetPoint("TOPLEFT", f.scrollChild, "TOPLEFT", 0, 0)
  f.timeline:SetWidth(430)
  f.timeline:SetJustifyH("LEFT")
  f.timeline:SetSpacing(2)

  f.rate = ns:Button(f, "Neu bewerten", 120, function() if win.selected then ns:OpenEditor(nil, win.selected) end end)
  f.rate:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 250, 46)
  f.delete = ns:Button(f, "Spieler löschen", 120, function()
    if win.selected then StaticPopup_Show("WEGGEFAEHRTEN_DELETE", ns.ShortName(win.selected.name), nil, win.selected) end
  end)
  f.delete:SetPoint("LEFT", f.rate, "RIGHT", 8, 0)
  f.group = ns:Button(f, "Gruppe bewerten", 130, function() ns:OpenGroupRating(true) end)
  f.group:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 46)

  -- Optionen
  f.optWarn = ns:Check(f, "Warnen bei Beitritt (bis 2 Sterne)", function(on) ns:SetOpt("warnJoin", on) end)
  f.optWarn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
  f.optAfter = ns:Check(f, "Nach Dungeon fragen", function(on) ns:SetOpt("afterDungeon", on) end)
  f.optAfter:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 270, 12)
  f.optMeet = ns:Check(f, "Treffen aufzeichnen", function(on) ns:SetOpt("logMeetings", on) end)
  f.optMeet:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 450, 12)

  f:SetScript("OnShow", function()
    f.optWarn:SetChecked(ns:Opt("warnJoin"))
    f.optAfter:SetChecked(ns:Opt("afterDungeon"))
    f.optMeet:SetChecked(ns:Opt("logMeetings"))
    RefreshList()
    RefreshDetail()
  end)
  return f
end

StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopupDialogs.WEGGEFAEHRTEN_DELETE = {
  text = "%s mit der ganzen Chronik löschen?",
  button1 = YES or "Ja",
  button2 = NO or "Nein",
  OnAccept = function(_, p) if p then ns:DeletePlayer(p) end end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- p: Spieler vorwählen; search: Suchtext
function ns:OpenChronik(p, search)
  if not ns.db then return end
  win = win or Build()
  if search then
    win.search:SetText(search)
    onlyRated = false
    win.onlyRated:SetChecked(false)
  end
  if p then
    win.selected = p
    local s = ns:Summary(p)
    if s.ratings == 0 and not s.note and not s.tags and onlyRated then
      onlyRated = false
      win.onlyRated:SetChecked(false)
    end
  end
  win.offset = 0
  if win:IsShown() then ns:RefreshChronik() else win:Show() end
end

function ns:ToggleChronik()
  if win and win:IsShown() then win:Hide() else ns:OpenChronik() end
end
