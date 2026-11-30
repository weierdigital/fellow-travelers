-- Weggefährten: Wiedersehen und Gruppen-Check. Das freundliche Gegenstück zur Warnung bei schlecht Bewerteten.
--   Gruppen-Check: kurz nach dem Bilden einer Gruppe eine Zeile „wen kennst du hier?“ (Option groupCheck).
--   Wiedersehen: kommt später ein Spieler mit 4-5 Sternen dazu, eine grüne Meldung (Option reunionNotice).
--   Bei 5 Sternen flüstert der Botenrabe kurz „wieder zusammen!“ in der Sprache des Spielers (Option reunionWhisper),
--   höchstens alle 6 Stunden je Spieler (p.reunion), nie im Kampf oder während eines Bosskampfs.
local _, ns = ...
local L = ns.L

local INITIAL_SECONDS = 5        -- wer so kurz nach dem Bilden dabei ist, gehört zur Startaufstellung
local CHECK_DELAY = 3            -- Gruppen-Check, wenn die Aufstellung komplett ist
local REUNION_PAUSE = 6 * 3600   -- so lange kein zweites Wiedersehens-Flüstern an denselben Spieler

-- Texte je Sprache stehen in Gruss.lua (REUNION)

local function Busy()
  if InCombatLockdown and InCombatLockdown() then return true end
  return IsEncounterInProgress and IsEncounterInProgress() and true or false
end

-- Aus ns:ScanGroup für jeden neuen, schon bekannten Mitspieler
function ns:OnMemberJoined(p, s)
  local sum = ns:Summary(p)
  if not (sum.stars and sum.stars >= 4) then return end
  local initial = s.fresh and time() - s.id < INITIAL_SECONDS
  ns:JoinSound(true)
  if ns:Opt("reunionNotice") and not (initial and ns:Opt("groupCheck")) then
    ns:Print(L["|cff66ff99Reunion:|r %s is in your group %s %s%s"]:format(ns.ColoredName(p),
      ns.Stars(sum.stars, 12), ns.StarLabel(sum.stars), sum.note and (" |cffccccaa\"" .. sum.note .. "\"|r") or ""))
  end
  if sum.stars == 5 and ns:Opt("reunionWhisper") and not Busy() and not ns.demo and not s.raid and not IsInRaid()
    and time() - (p.reunion or 0) >= REUNION_PAUSE and ns.Whisper then
    local name = p.name:match("^[^%-]+")
    if ns:Whisper(ns:ReunionText(name, ns.Lang(p)), p.name) then p.reunion = time() end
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
  if not ns:Opt("groupCheck") then return end
  C_Timer.After(CHECK_DELAY, function()
    if ns.session == s and not s.checked then
      s.checked = true
      ns:GroupCheck(s)
    end
  end)
end
