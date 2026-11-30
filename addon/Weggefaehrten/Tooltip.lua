-- Weggefährten: eigene Bewertung im Tooltip von Spielern, Gruppenleitern und Bewerbern im Gruppenfinder.
local _, ns = ...
local L = ns.L

local function Date(t) return date("%d.%m.%y", t) end
ns.Date = Date

-- Zeilen für einen bekannten Spieler. Gibt true zurück, wenn etwas hinzugefügt wurde.
function ns:AddTooltipLines(tt, p, label)
  if not (tt and p) then return false end
  local s = ns:Summary(p)
  if s.ratings == 0 and s.meetings == 0 and not s.tags and not s.note and not p.lang then return false end
  tt:AddLine(" ")
  local head = "|cff66ccff" .. ns.TITLE .. "|r" .. (label and (" |cffaaaaaa" .. label .. "|r") or "")
  if s.stars then
    tt:AddDoubleLine(head, ns.Stars(s.stars, 13) .. "  " .. ns.StarLabel(s.stars))
  else
    tt:AddDoubleLine(head, ns.StarLabel(nil))
  end
  local tags = ns.TagText(s.tags)
  if tags then tt:AddLine(tags, 1, 1, 1, true) end
  if s.note then
    local note = #s.note > 120 and (s.note:sub(1, 117) .. "...") or s.note
    tt:AddLine("\"" .. note .. "\"", 0.9, 0.9, 0.75, true)
  end
  local hist = {}
  if s.ratings > 1 then hist[#hist + 1] = ns:RatingsText(s) end
  if s.meetings > 0 then hist[#hist + 1] = L["%dx in the group"]:format(s.meetings) end
  local last = p.entries[#p.entries]
  if last then hist[#hist + 1] = L["last %s"]:format(Date(last.t)) .. (last.zone and (", " .. last.zone) or "") end
  if p.old and #p.old > 0 then hist[#hist + 1] = L["formerly: "] .. ns.ShortName(p.old[#p.old]) end
  if p.lang then hist[#hist + 1] = L["speaks %s"]:format(ns.LANG_BY_ID[ns.Lang(p)].name) end
  local alts = ns:AltsOf(p)
  if #alts > 0 then
    local names = {}
    for i, o in ipairs(alts) do if i <= 4 then names[#names + 1] = ns.ShortName(o.name) end end
    hist[#hist + 1] = L["same player: %s"]:format(table.concat(names, ", "))
  end
  if #hist > 0 then tt:AddLine(table.concat(hist, " · "), 0.6, 0.6, 0.6, true) end
  return true
end

function ns:AddTooltipForName(tt, fullOrName, label)
  local full = ns.FullName(fullOrName)
  local p = full and ns:Find(full)
  if p and ns:AddTooltipLines(tt, p, label) then
    tt:Show()
    return true
  end
  return false
end

-- Spieler-Tooltips (Maus über Spieler, Porträts, Gruppenfenster)
if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt)
    if not (tt and tt.GetUnit) then return end
    local _, unit = tt:GetUnit()
    local info = ns:UnitInfo(unit)
    if not info then return end
    local p = ns:Find(ns.FullName(info.name, info.realm), info.guid)
    ns:AddTooltipLines(tt, p)
  end)
end

