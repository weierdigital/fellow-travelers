-- Weggefährten: Kern. Datenbank, Identität der Spieler (GUID und Name-Realm), Einträge der Chronik.
--
-- Datenmodell (WeggefaehrtenDB, account-weit):
--   players[id] = { id, name = "Name-Realm", guid, class, level, old = { frühere Namen }, last = Zeit,
--                   lang = "en" | "fr" (Sprache fürs Flüstern, nil = Deutsch),
--                   entries = { { t, kind = "r" (Bewertung) | "m" (getroffen), stars, tags = {id=true},
--                                 note, lvl, role, zone, me, myLvl } } }
-- Die Indizes byGuid/byName werden beim Laden aus players gebaut und nie gespeichert.
local ADDON, ns = ...
local L = ns.L

ns.ADDON = ADDON
ns.MERGE_SECONDS = 30 * 60      -- erneute Bewertung innerhalb dieser Zeit ändert den Eintrag statt einen neuen anzulegen
ns.NOTE_MAX = 500

ns.TAGS = {
  { id = "ninja",   short = "Ninja",  text = "Ninja looter",       bad = true },
  { id = "afk",     short = "AFK",    text = "AFK / passive",      bad = true },
  { id = "toxisch", short = "Toxic",  text = "Toxic",              bad = true },
  { id = "leaver",  short = "Leaver", text = "Leaves the group",   bad = true },
  { id = "tank",    short = "Tank",   text = "Good tank" },
  { id = "heal",    short = "Healer", text = "Good healer" },
  { id = "dd",      short = "Damage", text = "Good damage" },
  { id = "nett",    short = "Nice",   text = "Friendly / helpful" },
  { id = "kicked",  short = "Kicked", text = "Vote-kicked",        bad = true, auto = true }, -- nur von selbst (Group.lua)
}
ns.TAG_BY_ID = {}
for _, tag in ipairs(ns.TAGS) do ns.TAG_BY_ID[tag.id] = tag end

-- Texte auf Englisch; ns:ApplyLocale (Locales.lua) übersetzt sie nach dem Laden
ns.STAR_TEXT = { "Never again", "Bad", "Average", "Good", "Very good, gladly again" }
ns.STAR_COLOR = { "ff4040", "ff9933", "ffff66", "99ff66", "33ff99" }
ns.ROLE_TEXT = { TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage" }

-- Sprache, in der der Botenrabe flüstert (p.lang, gilt für alle Begegnungen; nil = unbekannt, dann Englisch)
ns.LANGS = {
  { id = "de", short = "DE", text = "Deutsch",     name = "German" },
  { id = "en", short = "EN", text = "English",     name = "English" },
  { id = "fr", short = "FR", text = "Français",    name = "French" },
}
ns.LANG_BY_ID = {}
for _, l in ipairs(ns.LANGS) do ns.LANG_BY_ID[l.id] = l end

function ns.Lang(p)
  local id = p and p.lang
  return ns.LANG_BY_ID[id or ""] and id or "en"
end

-- Auswahl für Dropdowns: „Unbekannt (Englisch)“ zuerst, dann die Sprachen
function ns:LangChoices()
  local out = { { id = "unknown", text = L["Unknown (English)"] } }
  for _, l in ipairs(ns.LANGS) do out[#out + 1] = { id = l.id, text = l.text } end
  return out
end

function ns.LangChoice(p)
  return (p and ns.LANG_BY_ID[p.lang or ""]) and p.lang or "unknown"
end

function ns:SetLang(p, id)
  if not p then return end
  if id == "unknown" or id == nil then
    p.lang = nil
  elseif ns.LANG_BY_ID[id] then
    p.lang = id
  else
    return
  end
  if ns.OnChanged then ns:OnChanged(p) end
end

ns.DEFAULTS = {
  warnJoin = true,
  joinSound = true,     -- Ton, wenn jemand Bewertetes dazukommt (gut: Glocke, schlecht: Warnton)
  tellLeader = false,   -- Raid: bei 1-2 Sternen fragen, ob der Raidleiter einen Hinweis bekommt (ab Werk aus)
  rateCircle = false,   -- Gilde und Freunde auch im Gruppe-Reiter bewerten (ab Werk aus: kein Bewertungs-Spam)
  markKicks = true,     -- per Abstimmung Rausgewählte bekommen die Markierung „Vote-kicked“      -- Chat-Warnung, wenn ein schlecht bewerteter Spieler in die Gruppe kommt
  warnBelow = 2,        -- bis zu wie vielen Sternen gewarnt wird
  afterDungeon = false, -- nach dem Dungeon das Bewertungsfenster zeigen (ab Werk aus: nur ein Tipp im Chat)
  logMeetings = true,   -- Treffen in der Gruppe automatisch in die Chronik schreiben
  chatStars = true,
  minimapButton = true, -- eigener Knopf am Rand der Minikarte (Minimap.lua)
  greetWhisper = false, -- Botenrabe: nach der Bewertung kurz flüstern (Gruss.lua); ab Werk aus
  greetStyle = "relaxed", -- Botenrabe: relaxed (entspannt), rp (Rollenspiel), pro (ehrgeizig), GrussStile.lua
  greetMid = false,     -- auch bei 2-4 Sternen flüstern (sonst nur 5 und 1)
  ignoreOneStar = false, -- 1 Stern: nach dem Brief auf die Ignorierliste setzen; ab Werk aus
  groupCheck = true,    -- beim Bilden einer Gruppe eine Zeile: wen kennst du hier? (Wiedersehen.lua)
  reunionNotice = true, -- grüne Meldung, wenn jemand mit 4-5 Sternen dazukommt
  reunionWhisper = false, -- bei 5 Sternen kurz „wieder zusammen!“ flüstern; ab Werk aus
  pruneDays = 90,       -- unbewertete Spieler ohne Kontakt nach so vielen Tagen entfernen (0 = nie)
}

ns.byGuid, ns.byName = {}, {}

-- WoW 12.x: im Kampf können Namen, GUIDs und Zahlen geheim sein; solche Werte nie vergleichen oder speichern
function ns.Secret(v)
  return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Clean(v)
  if v == nil or ns.Secret(v) then return nil end
  return v
end
ns.Clean = Clean

function ns:Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff66ccff" .. ns.TITLE .. "|r: " .. tostring(msg))
end

-- Events --------------------------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}
function ns:On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    eventFrame:RegisterEvent(event)
  end
  table.insert(handlers[event], fn)
end
eventFrame:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event] or {}) do
    local ok, err = pcall(fn, ...)
    if not ok and geterrorhandler then geterrorhandler()(err) end
  end
end)

-- Optionen ------------------------------------------------------------------------------------------
function ns:Opt(key)
  local o = ns.db and ns.db.options
  if o and o[key] ~= nil then return o[key] end
  return ns.DEFAULTS[key]
end

-- Flüstert der Addon überhaupt? Nur dann zeigen Gruppenzeile und Profil die Sprache des Spielers.
function ns:RavenOn()
  return (ns:Opt("greetWhisper") or ns:Opt("reunionWhisper")) and true or false
end

function ns:SetOpt(key, value)
  ns.db.options[key] = value
end

-- Namen ---------------------------------------------------------------------------------------------
function ns.MyRealm()
  local r = Clean(GetNormalizedRealmName and GetNormalizedRealmName())
  if not r or r == "" then r = (Clean(GetRealmName and GetRealmName()) or ""):gsub("[%s%-]", "") end
  return r
end

-- "Name", "Realm" | "Name-Realm" | "Name" -> "Name-Realm", Name, Realm (nil, wenn nicht lesbar)
function ns.FullName(name, realm)
  name, realm = Clean(name), Clean(realm)
  if type(name) ~= "string" or name == "" then return nil end
  if not realm or realm == "" then
    local n, r = name:match("^([^%-]+)%-(.+)$")
    if n then name, realm = n, r end
  end
  if type(realm) ~= "string" or realm == "" then realm = ns.MyRealm() end
  realm = realm:gsub("[%s%-]", "")
  return name .. "-" .. realm, name, realm
end

-- Anzeige: ohne Realm, wenn es der eigene ist
function ns.ShortName(full)
  if not full then return "?" end
  local bare = full:match("^([^%-]+)%-$")
  if bare then return bare end
  local n, r = full:match("^([^%-]+)%-(.+)$")
  if n and r == ns.MyRealm() then return n end
  return full
end

function ns.ClassColor(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c and c.colorStr then return c.colorStr end
  return "ffffffff"
end

function ns.ColoredName(p)
  return "|c" .. ns.ClassColor(p.class) .. ns.ShortName(p.name) .. "|r"
end

-- Sterne als Textsymbole: Raid-Markierung „Stern“ (die WoW-Schrift kennt kein Sternzeichen)
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:%d:%d:0:0:64:64:0:64:0:64:%s|t"
function ns.Stars(n, size)
  size = size or 12
  local out = {}
  for i = 1, 5 do out[i] = STAR:format(size, size, i <= (n or 0) and "255:255:255" or "60:60:60") end
  return table.concat(out)
end

function ns.StarLabel(n)
  if not n or n < 1 then return "|cff999999" .. L["not rated yet"] .. "|r" end
  return "|cff" .. ns.STAR_COLOR[n] .. ns.STAR_TEXT[n] .. "|r"
end

-- Datenbank -----------------------------------------------------------------------------------------
local function LastContact(p)
  local e = p.entries[#p.entries]
  return p.last or (e and e.t) or 0
end

function ns:RebuildIndex()
  wipe(ns.byGuid)
  wipe(ns.byName)
  for _, p in pairs(ns.db.players) do
    if p.guid then ns.byGuid[p.guid] = p end
    local other = ns.byName[p.name]
    if not other or LastContact(p) > LastContact(other) then ns.byName[p.name] = p end
  end
end

function ns:InitDB()
  WeggefaehrtenDB = WeggefaehrtenDB or {}
  local db = WeggefaehrtenDB
  db.version = db.version or 1
  db.players = db.players or {}
  db.nextId = db.nextId or 1
  db.options = db.options or {}
  ns.db = db
  ns:RebuildIndex()
end

ns:On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  ns:InitDB()
  ns:ApplyLocale()
  ns:Prune()
end)

-- Erster Start: eine Zeile, wie es geht
ns:On("PLAYER_LOGIN", function()
  if not ns.db or ns.db.welcomed then return end
  ns.db.welcomed = true
  ns:Print(L["Welcome! /wf opens the window. Right-click a player > Rate, right-click yourself > Rate group."])
end)

-- Spieler finden, ohne etwas anzulegen
function ns:Find(full, guid)
  guid = Clean(guid)
  if guid and ns.byGuid[guid] then return ns.byGuid[guid] end
  local p = full and ns.byName[full]
  if p and guid and p.guid and p.guid ~= guid then return nil end -- der Name gehört inzwischen jemand anderem
  return p
end

local function Merge(into, from)
  for _, e in ipairs(from.entries) do table.insert(into.entries, e) end
  table.sort(into.entries, function(a, b) return a.t < b.t end)
  into.class = into.class or from.class
  into.last = math.max(into.last or 0, from.last or 0)
  ns.db.players[from.id] = nil
end

-- Spieler finden oder anlegen. info = { name, realm, guid, class, level }
-- Gleiche GUID mit neuem Namen ist eine Umbenennung: der alte Name wandert nach p.old.
function ns:Resolve(info)
  if not ns.db then return nil end
  local full = ns.FullName(info.name, info.realm)
  local guid = Clean(info.guid)
  if guid == "" then guid = nil end
  local p = guid and ns.byGuid[guid]
  if p then
    if full and p.name ~= full then
      if ns.byName[p.name] == p then ns.byName[p.name] = nil end
      p.old = p.old or {}
      table.insert(p.old, p.name)
      p.name = full
      local other = ns.byName[full]
      if other and other ~= p and not other.guid then Merge(p, other) end
      ns.byName[full] = p
    end
  else
    if not full then return nil end
    p = ns.byName[full]
    if p and guid and p.guid and p.guid ~= guid then p = nil end -- neuer Charakter unter altem Namen
    if not p then
      p = { id = ns.db.nextId, name = full, entries = {} }
      ns.db.nextId = ns.db.nextId + 1
      ns.db.players[p.id] = p
    end
    ns.byName[full] = p
    if guid and not p.guid then
      p.guid = guid
      ns.byGuid[guid] = p
    end
  end
  p.class = Clean(info.class) or p.class
  if info.bnet then p.bnet = info.bnet end
  local lvl = Clean(info.level)
  if type(lvl) == "number" and lvl > 0 then p.level = lvl end
  return p
end

function ns:UnitInfo(unit)
  if not unit or ns.Secret(unit) then return nil end
  if not (UnitExists(unit) and UnitIsPlayer(unit)) then return nil end
  if UnitIsUnit(unit, "player") then return nil end
  local name, realm = UnitName(unit)
  if not Clean(name) or name == UNKNOWNOBJECT then return nil end
  local _, class = UnitClass(unit)
  local lvl = Clean(UnitLevel(unit))
  local role = UnitGroupRolesAssigned and Clean(UnitGroupRolesAssigned(unit))
  local guid = Clean(UnitGUID(unit))
  local circle, bnet = ns:CircleOf(unit, guid)
  return {
    name = name, realm = Clean(realm), guid = guid, class = Clean(class),
    level = (type(lvl) == "number" and lvl > 0) and lvl or nil,
    role = (role and role ~= "NONE") and role or nil,
    circle = circle, bnet = bnet,
  }
end

-- Dein Kreis: Gilde, WoW-Freunde, Battle.net-Freunde. Liefert "guild" | "friend" | nil und, nur bei
-- Battle.net-Freunden, das BattleTag (daran erkennt das Addon ihre Twinks).
function ns:CircleOf(unit, guid)
  local circle, bnet
  local ok, inGuild = pcall(function() return UnitIsInMyGuild and UnitIsInMyGuild(unit) end)
  if ok and Clean(inGuild) then circle = "guild" end
  if guid and C_FriendList and C_FriendList.IsFriend then
    local ok2, friend = pcall(C_FriendList.IsFriend, guid)
    if ok2 and Clean(friend) then circle = "friend" end
  end
  if guid and C_BattleNet and C_BattleNet.GetAccountInfoByGUID then
    local ok3, acc = pcall(C_BattleNet.GetAccountInfoByGUID, guid)
    if ok3 and type(acc) == "table" then
      circle = "friend"
      local tag = Clean(acc.battleTag)
      if type(tag) == "string" and tag ~= "" then bnet = tag end
    end
  end
  return circle, bnet
end

-- Twinks: andere Charaktere mit demselben BattleTag (nur Battle.net-Freunde)
function ns:AltsOf(p)
  if not (p and p.bnet) then return {} end
  local out = {}
  for _, o in pairs(ns.db.players) do
    if o ~= p and o.bnet == p.bnet then out[#out + 1] = o end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- Einmalige Tipps (db.hints[id] = Anzahl). max: wie oft höchstens (Standard 1)
function ns:Hint(id, text, max)
  if not ns.db or ns.demo then return end
  ns.db.hints = ns.db.hints or {}
  local n = ns.db.hints[id] or 0
  if n >= (max or 1) then return end
  ns.db.hints[id] = n + 1
  ns:Print("|cffffd100" .. L["Tip:"] .. "|r " .. text)
end

function ns:Context()
  local zone
  local inInstance = IsInInstance and IsInInstance()
  if inInstance and GetInstanceInfo then zone = Clean((GetInstanceInfo())) end
  zone = zone or Clean(GetRealZoneText and GetRealZoneText())
  local lvl = Clean(UnitLevel("player"))
  return { me = Clean(UnitName("player")), myLvl = type(lvl) == "number" and lvl or nil, zone = zone }
end

-- Chronik -------------------------------------------------------------------------------------------
-- Die laufende oder letzte Gruppe, falls p darin war (für Dungeonname und Zusammenfassen der Bewertungen)
function ns:SessionOf(p)
  for _, s in ipairs({ ns.session or false, ns.lastSession or false }) do
    if s then
      for _, info in pairs(s.members) do
        if (p.guid and info.guid == p.guid) or ns.FullName(info.name, info.realm) == p.name then return s end
      end
    end
  end
end

-- Kennst du p aus einem Raid? Dann flüstert der Addon nie von selbst (kein Gruß, kein Wiedersehen).
function ns:IsRaidContact(p)
  local s = p and ns:SessionOf(p)
  return (s and s.raid) and true or false
end

function ns:LastRating(p)
  for i = #p.entries, 1, -1 do
    if p.entries[i].kind == "r" then return p.entries[i] end
  end
end

-- Bewertung speichern. data = { stars, tags (Menge, ersetzt), toggleTag (id), note, level, role, new }
-- Innerhalb von MERGE_SECONDS (oder in derselben Gruppe) wird die letzte Bewertung geändert.
function ns:Rate(p, data)
  local now = time()
  local e = not data.new and ns:LastRating(p)
  local sess = ns:SessionOf(p)
  local session = sess and sess.id
  if e and not (now - e.t < ns.MERGE_SECONDS or (session and e.gs == session)) then e = nil end
  if not e then
    e = { t = now, kind = "r", gs = session }
    local ctx = ns:Context()
    e.me, e.myLvl, e.zone = ctx.me, ctx.myLvl, ctx.zone
    if sess and sess.instance then e.zone = sess.instance end
    table.insert(p.entries, e)
  end
  ns:ApplyRating(p, e, data)
  p.last = now
  if ns.OnChanged then ns:OnChanged(p) end
  if data.stars and data.stars > 0 and ns.QueueGreeting then ns:QueueGreeting(p, e) end
  if data.stars and data.stars > 0 then
    ns:Hint("firstRating", L["Your ratings now show in tooltips, in chat and in the group finder. /wf opens the chronicle."])
  end
  return e
end

-- Werte in einen Bewertungseintrag schreiben; ein ganz leerer Eintrag fliegt aus der Chronik
function ns:ApplyRating(p, e, data)
  if data.stars ~= nil then e.stars = (data.stars > 0) and data.stars or nil end
  if data.tags ~= nil then
    e.tags = next(data.tags) and data.tags or nil
  end
  if data.toggleTag then
    e.tags = e.tags or {}
    e.tags[data.toggleTag] = not e.tags[data.toggleTag] or nil
    if not next(e.tags) then e.tags = nil end
  end
  if data.note ~= nil then
    local note = data.note:gsub("^%s+", ""):gsub("%s+$", "")
    e.note = note ~= "" and note:sub(1, ns.NOTE_MAX) or nil
  end
  e.lvl = data.level or e.lvl or p.level
  e.role = data.role or e.role
  if not (e.stars or e.tags or e.note) then
    for i = #p.entries, 1, -1 do
      if p.entries[i] == e then table.remove(p.entries, i) break end
    end
    return false
  end
  return true
end

-- Einen bestimmten (auch älteren) Eintrag ändern, z. B. nach einem Fehlklick. Datum und Kontext bleiben.
function ns:UpdateEntry(p, e, data)
  e.kind = "r"
  ns:ApplyRating(p, e, data)
  if ns.OnChanged then ns:OnChanged(p) end
  return e
end

-- Treffen: am selben Tag im selben Dungeon zählt nur ein Eintrag hoch (Feld n), statt viele anzulegen.
-- dungeon = Name, wenn das Treffen in einem Dungeon ist (nur dann wird zusammengefasst).
local function SameDay(a, b) return date("%Y%m%d", a) == date("%Y%m%d", b) end

local function MergeMeeting(p, e)
  local prev
  for i = #p.entries, 1, -1 do
    local x = p.entries[i]
    if x ~= e and x.kind == "m" then prev = x break end
  end
  if not (prev and e.zone and prev.zone == e.zone and SameDay(prev.t, e.t)) then return e end
  prev.n = (prev.n or 1) + (e.n or 1)
  prev.t = math.max(prev.t, e.t)
  prev.lvl = e.lvl or prev.lvl
  prev.myLvl = e.myLvl or prev.myLvl
  prev.gs = e.gs or prev.gs
  for i = #p.entries, 1, -1 do
    if p.entries[i] == e then table.remove(p.entries, i) break end
  end
  return prev
end

function ns:AddMeeting(p, info, dungeon)
  local ctx = ns:Context()
  local now = time()
  local e = { t = now, kind = "m", lvl = info.level, role = info.role, zone = dungeon or ctx.zone,
              me = ctx.me, myLvl = ctx.myLvl, gs = ns.session and ns.session.id }
  table.insert(p.entries, e)
  if dungeon then e = MergeMeeting(p, e) end
  p.last = now
  if ns.OnChanged then ns:OnChanged(p) end
  return e
end

-- Gruppe in der Stadt gebildet, dann in den Dungeon: Ort nachtragen und ggf. mit dem Treffen von heute bündeln
function ns:SetMeetingDungeon(p, e, dungeon)
  if e.zone == dungeon then return e end
  e.zone = dungeon
  return MergeMeeting(p, e)
end

-- Hat der Spieler etwas, das du selbst eingetragen hast (Sterne, Markierung, Notiz)?
function ns:IsRated(p)
  for _, e in ipairs(p.entries) do
    if e.kind == "r" then return true end
  end
  return false
end

-- Unbewertete Spieler ohne Kontakt seit `days` Tagen entfernen. Bewertete und solche mit Sprache bleiben immer.
function ns:Prune(days)
  days = days or ns:Opt("pruneDays")
  if not days or days <= 0 then return 0 end
  local limit = time() - days * 86400
  local n = 0
  for id, p in pairs(ns.db.players) do
    if not ns:IsRated(p) and not p.lang and (p.last or 0) < limit then
      ns.db.players[id] = nil
      n = n + 1
    end
  end
  if n > 0 then ns:RebuildIndex() end
  return n
end

-- Zusammenfassung für Tooltip und Liste
function ns:Summary(p)
  local s = { ratings = 0, meetings = 0, sum = 0 }
  for _, e in ipairs(p.entries) do
    if e.kind == "m" then
      s.meetings = s.meetings + (e.n or 1)
    elseif e.stars then
      s.ratings = s.ratings + 1
      s.sum = s.sum + e.stars
      s.stars, s.when = e.stars, e.t
    end
    if e.kind == "r" then
      if e.tags then s.tags = e.tags end
      if e.note then s.note = e.note end
    end
  end
  if s.ratings > 0 then s.avg = s.sum / s.ratings end
  return s
end

function ns.TagText(tags)
  if not tags then return nil end
  local out = {}
  for _, tag in ipairs(ns.TAGS) do
    if tags[tag.id] then out[#out + 1] = (tag.bad and "|cffff6060" or "|cff60ff90") .. tag.text .. "|r" end
  end
  return #out > 0 and table.concat(out, ", ") or nil
end

function ns:DeletePlayer(p)
  ns.db.players[p.id] = nil
  ns:RebuildIndex()
  if ns.OnChanged then ns:OnChanged(nil) end
end

function ns:DeleteEntry(p, entry)
  for i, e in ipairs(p.entries) do
    if e == entry then table.remove(p.entries, i) break end
  end
  if ns.OnChanged then ns:OnChanged(p) end
end

-- Bewerten aus einer Unit- oder Namensangabe (Menü, Gruppenfenster)
function ns:RateInfo(info, data)
  local p = ns:Resolve(info)
  if not p then
    ns:Print(L["Can't read this player right now (in combat?). Try again later."])
    return nil
  end
  data.level = data.level or info.level
  data.role = data.role or info.role
  ns:Rate(p, data)
  return p
end

-- Schnittstelle für andere Addons (Gruppenfinder, Bulletin Boards …), nur lesen:
--   local stars, label, note, verdict = WeggefaehrtenAPI.GetRating("Name-Realm")
--   verdict: "avoid" (1-2 Sterne oder schlechte Markierung), "fav" (4-5), "known" oder nil
WeggefaehrtenAPI = {
  version = 1,
  GetRating = function(name)
    local full = type(name) == "string" and ns.FullName(name)
    local p = full and ns.db and ns:Find(full)
    if not p then return nil end
    local s = ns:Summary(p)
    return s.stars, s.stars and ns.STAR_TEXT[s.stars] or nil, s.note, ns.Verdict and ns:Verdict({ full }) or nil
  end,
}

-- Slash-Befehle -------------------------------------------------------------------------------------
SLASH_WEGGEFAEHRTEN1 = "/wf"
SLASH_WEGGEFAEHRTEN2 = "/weggefaehrten"
SlashCmdList.WEGGEFAEHRTEN = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd = msg:lower()
  if cmd == "gruppe" or cmd == "group" then
    ns:OpenGroupRating(true)
  elseif cmd:match("^gru") or cmd:match("^greet") then
    ns:PreviewGreetings(cmd:match("^%S+%s+(.+)$"))
  elseif cmd:match("^rate ") or cmd:match("^bewerten ") then
    -- /wf rate <Name> <1-5> [Notiz]
    local name, stars, note = msg:match("^%S+%s+(%S+)%s+(%d)%s*(.*)$")
    stars = tonumber(stars)
    if not (name and stars and stars >= 1 and stars <= 5) then
      ns:Print(L["Usage: /wf rate <name> <1-5> [note]"])
    elseif ns:RateInfo({ name = name }, { stars = stars, note = note ~= "" and note or nil }) then
      ns:Print(L["%s rated: %s"]:format(name, ns.Stars(stars, 12)))
    end
  elseif cmd == "export" then
    ns:OpenExport()
  elseif cmd == "import" then
    ns:OpenImport()
  elseif cmd == "demo" then
    ns:ToggleDemo()
  elseif cmd == "check" then
    ns:GroupCheck(nil, true)
  elseif cmd == "optionen" or cmd == "einstellungen" or cmd == "config" or cmd == "options" then
    ns:OpenSettings()
  elseif cmd == "test" then
    ns:SelfTest()
  elseif cmd == "diag" then
    ns:Diagnose()
  elseif cmd == "debug" then
    ns.debug = not ns.debug
    ns:Print("Debug messages " .. (ns.debug and "on" or "off") .. ".")
  elseif cmd == "hilfe" or cmd == "help" then
    ns:Print(L["/wf  open window · /wf <name>  find player · /wf group  rate current group · /wf check  who do you know here? · /wf options · /wf greet  preview whispers"])
    ns:Print(L["Right-click a player portrait > Rate: stars, tags, note."])
    ns:Print(L["/wf rate <name> <1-5> [note] · /wf export · /wf import · /wf demo"])
  else
    ns:OpenChronik(nil, msg ~= "" and msg or nil)
  end
end

-- Addon-Knopf (Addon-Fach und Minikartenknopf): Linksklick Hauptfenster (in der Gruppe: Gruppe), Rechtsklick Optionen
function Weggefaehrten_OnCompartmentClick(_, button)
  if button == "RightButton" then ns:ToggleMain("optionen") return end
  ns:ScanGroup()
  ns:ToggleMain((ns.session and #ns.session.order > 0) and "gruppe" or "chronik")
end

function Weggefaehrten_OnCompartmentEnter(_, frame)
  if not GameTooltip then return end
  GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
  GameTooltip:SetText(ns.TITLE)
  GameTooltip:AddLine(L["Left-click: open"], 1, 1, 1)
  GameTooltip:AddLine(L["Right-click: options"], 1, 1, 1)
  if ns.session then GameTooltip:AddLine(L["/wf group: rate current group"], 0.7, 0.7, 0.7) end
  GameTooltip:Show()
end

function Weggefaehrten_OnCompartmentLeave()
  if GameTooltip then GameTooltip:Hide() end
end
