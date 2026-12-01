-- Weggefährten: Wiedersehen und Gruppen-Check. Das freundliche Gegenstück zur Warnung bei schlecht Bewerteten.
--   Gruppen-Check: kurz nach dem Bilden einer Gruppe eine Zeile „wen kennst du hier?“.
--   Wiedersehen: kommt später ein Spieler mit 4-5 Sternen dazu, eine grüne Meldung und ein Ton.
--   Beides hängt an der Option joinNotice, nur du siehst und hörst es.
local _, ns = ...
local L = ns.L

local INITIAL_SECONDS = 5        -- wer so kurz nach dem Bilden dabei ist, gehört zur Startaufstellung
local CHECK_DELAY = 3            -- Gruppen-Check, wenn die Aufstellung komplett ist

-- Aus ns:ScanGroup für jeden neuen, schon bekannten Mitspieler
function ns:OnMemberJoined(p, s)
  local sum = ns:Summary(p)
  if not (sum.stars and sum.stars >= 4) then return end
  local initial = s.fresh and time() - s.id < INITIAL_SECONDS
  if not ns:Opt("joinNotice") then return end
  ns:JoinSound(true)
  if not initial then
    ns:Print(L["|cff66ff99Reunion:|r %s is in your group %s %s%s"]:format(ns.ColoredName(p),
      ns.Stars(sum.stars, 12), ns.StarLabel(sum.stars), sum.note and (" |cffccccaa\"" .. sum.note .. "\"|r") or ""))
  end
end

-- Eine Zeile: wen kennst du in dieser Gruppe?
function ns:GroupCheck(s, manual)
  s = s or ns.session
  if not s or #s.order == 0 then
    if manual then ns:Print(L["You are not in a group."]) end
    return nil
  end
  local known, sum, fav, avoid = 0, 0, {}, {}
  for _, key in ipairs(s.order) do
    local info = s.members[key]
    local p = info and not info.circle and ns:Find(ns.FullName(info.name, info.realm), info.guid)
    local st = p and ns:Summary(p).stars
    if st then
      known = known + 1
      sum = sum + st
      if st >= 4 then fav[#fav + 1] = ns.ColoredName(p) end
      if st <= 2 then avoid[#avoid + 1] = ns.ColoredName(p) end
    end
  end
  if known == 0 then
    if manual then ns:Print(L["Group check: you don't know anyone here yet."]) end
    return ""
  end
  local parts = { L["you know %d of %d"]:format(known, #s.order),
                  L["average %s"]:format(ns.Dec(sum / known)) .. " " .. ns.Stars(1, 10) }
  if #fav > 0 then parts[#parts + 1] = L["|cff66ff99Favorites:|r "] .. table.concat(fav, ", ") end
  if #avoid > 0 then parts[#parts + 1] = L["|cffff6060avoided:|r "] .. table.concat(avoid, ", ") end
  local line = L["Group check: "] .. table.concat(parts, " · ")
  ns:Print(line)
  return line
end

-- Aus ns:ScanGroup, wenn eine Gruppe neu gebildet wurde
function ns:ScheduleGroupCheck(s)
  if not ns:Opt("joinNotice") then return end
  C_Timer.After(CHECK_DELAY, function()
    if ns.session == s and not s.checked then
      s.checked = true
      ns:GroupCheck(s)
    end
  end)
end
