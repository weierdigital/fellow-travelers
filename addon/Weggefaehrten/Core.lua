-- Weggefährten: Kern. Datenbank, Identität der Spieler (GUID und Name-Realm), Einträge der Chronik.
--
-- Datenmodell (WeggefaehrtenDB, account-weit):
--   players[id] = { id, name = "Name-Realm", guid, class, level, old = { frühere Namen }, last = Zeit,
--                   entries = { { t, kind = "r" (Bewertung) | "m" (getroffen), stars, tags = {id=true},
--                                 note, lvl, role, zone, me, myLvl } } }
-- Die Indizes byGuid/byName werden beim Laden aus players gebaut und nie gespeichert.
local ADDON, ns = ...

ns.ADDON = ADDON
ns.MERGE_SECONDS = 30 * 60      -- erneute Bewertung innerhalb dieser Zeit ändert den Eintrag statt einen neuen anzulegen
ns.NOTE_MAX = 500

ns.TAGS = {
  { id = "ninja",   short = "Ninja",   text = "Ninja-Looter",        bad = true },
  { id = "afk",     short = "AFK",     text = "AFK / passiv",        bad = true },
  { id = "toxisch", short = "Toxisch", text = "Toxisch",             bad = true },
  { id = "leaver",  short = "Leaver",  text = "Verlässt die Gruppe", bad = true },
  { id = "tank",    short = "Tank",    text = "Guter Tank" },
  { id = "heal",    short = "Heiler",  text = "Guter Heiler" },
  { id = "dd",      short = "Schaden", text = "Guter Schaden" },
  { id = "nett",    short = "Nett",    text = "Freundlich / hilfsbereit" },
}
ns.TAG_BY_ID = {}
for _, tag in ipairs(ns.TAGS) do ns.TAG_BY_ID[tag.id] = tag end

ns.STAR_TEXT = { "Nie wieder", "Schlecht", "Durchschnitt", "Gut", "Sehr gut, gerne wieder" }
ns.STAR_COLOR = { "ff4040", "ff9933", "ffff66", "99ff66", "33ff99" }
ns.ROLE_TEXT = { TANK = "Tank", HEALER = "Heiler", DAMAGER = "Schaden" }

ns.DEFAULTS = {
  warnJoin = true,      -- Chat-Warnung, wenn ein schlecht bewerteter Spieler in die Gruppe kommt
  warnBelow = 2,        -- bis zu wie vielen Sternen gewarnt wird
  afterDungeon = true,  -- nach dem Dungeon das Bewertungsfenster zeigen
  logMeetings = true,   -- Treffen in der Gruppe automatisch in die Chronik schreiben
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
  DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffWeggefährten|r: " .. tostring(msg))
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
  if not n or n < 1 then return "|cff999999noch nicht bewertet|r" end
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
  return {
    name = name, realm = Clean(realm), guid = Clean(UnitGUID(unit)), class = Clean(class),
    level = (type(lvl) == "number" and lvl > 0) and lvl or nil,
    role = (role and role ~= "NONE") and role or nil,
  }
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
  if not (e.stars or e.tags or e.note) then -- alles zurückgenommen: kein leerer Eintrag in der Chronik
    for i = #p.entries, 1, -1 do
      if p.entries[i] == e then table.remove(p.entries, i) break end
    end
  end
  p.last = now
  if ns.OnChanged then ns:OnChanged(p) end
  return e
end

function ns:AddMeeting(p, info, zone)
  local ctx = ns:Context()
  local e = { t = time(), kind = "m", lvl = info.level, role = info.role, zone = zone or ctx.zone,
              me = ctx.me, myLvl = ctx.myLvl, gs = ns.session and ns.session.id }
  table.insert(p.entries, e)
  p.last = e.t
  if ns.OnChanged then ns:OnChanged(p) end
  return e
end

-- Zusammenfassung für Tooltip und Liste
function ns:Summary(p)
  local s = { ratings = 0, meetings = 0, sum = 0 }
  for _, e in ipairs(p.entries) do
    if e.kind == "m" then
      s.meetings = s.meetings + 1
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
    ns:Print("Dieser Spieler lässt sich gerade nicht lesen (im Kampf?). Bitte später noch einmal.")
    return nil
  end
  data.level = data.level or info.level
  data.role = data.role or info.role
  ns:Rate(p, data)
  return p
end

-- Slash-Befehle -------------------------------------------------------------------------------------
SLASH_WEGGEFAEHRTEN1 = "/wf"
SLASH_WEGGEFAEHRTEN2 = "/weggefaehrten"
SlashCmdList.WEGGEFAEHRTEN = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd = msg:lower()
  if cmd == "gruppe" then
    ns:OpenGroupRating(true)
  elseif cmd == "hilfe" or cmd == "help" then
    ns:Print("/wf  Chronik öffnen · /wf <Name>  Spieler suchen · /wf gruppe  aktuelle Gruppe bewerten")
    ns:Print("Rechtsklick auf ein Spielerporträt > Weggefährten: Sterne, Markierungen, Notiz.")
  else
    ns:OpenChronik(nil, msg ~= "" and msg or nil)
  end
end

function Weggefaehrten_OnCompartmentClick()
  ns:ToggleChronik()
end
