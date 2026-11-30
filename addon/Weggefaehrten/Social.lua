-- Weggefährten: Bewertung dort zeigen, wo man Spieler zuerst trifft: im Chat und bei Gruppeneinladungen.
-- Dazu der Selbsttest (/wf test), der zeigt, welche Anbindungen im Forever-Client greifen.
local _, ns = ...

-- Kurzform für den Chat: ein Stern-Symbol und die Zahl in der Farbe der Bewertung
local BADGE = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t"
function ns.StarBadge(n)
  return BADGE .. "|cff" .. ns.STAR_COLOR[n] .. n .. "|r"
end

-- Chat ----------------------------------------------------------------------------------------------
local CHAT_EVENTS = {
  "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER",
  "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
  "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD",
}

function ns.ChatFilter(_, _, msg, author, ...)
  if not ns:Opt("chatStars") or type(msg) ~= "string" or ns.Secret(msg) or ns.Secret(author) then return false end
  local full = ns.FullName(author)
  local p = full and ns:Find(full)
  local s = p and ns:Summary(p)
  if not (s and s.stars) then return false end
  return false, ns.StarBadge(s.stars) .. " " .. msg, author, ...
end

local addFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
if addFilter then
  for _, event in ipairs(CHAT_EVENTS) do addFilter(event, ns.ChatFilter) end
  ns.chatHooked = true
end

-- Einladungen ---------------------------------------------------------------------------------------
-- Bewertete Einlader immer melden (auch gute); bei schlechten zusätzlich Raidwarnung und Ton.
function ns:AnnounceInvite(name, what)
  local full = ns.FullName(name)
  local p = full and ns:Find(full)
  local s = p and ns:Summary(p)
  if not (s and (s.stars or s.tags or s.note)) then return false end
  local tags = ns.TagText(s.tags)
  ns:Print(("%s von %s: %s%s%s"):format(what, ns.ColoredName(p),
    s.stars and (ns.Stars(s.stars, 12) .. " " .. ns.StarLabel(s.stars)) or ns.StarLabel(nil),
    tags and (" (" .. tags .. ")") or "", s.note and (" |cffccccaa\"" .. s.note .. "\"|r") or ""))
  if s.stars and s.stars <= (ns:Opt("warnBelow") or 2) then
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
      RaidNotice_AddMessage(RaidWarningFrame, "Weggefährten: " .. what .. " von " .. ns.ShortName(p.name)
        .. " (" .. ns.STAR_TEXT[s.stars] .. ")", ChatTypeInfo.RAID_WARNING)
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
  end
  return true
end

ns:On("PARTY_INVITE_REQUEST", function(name)
  if ns.db and name then ns:AnnounceInvite(name, "Gruppeneinladung") end
end)

ns:On("LFG_LIST_APPLICATION_STATUS_UPDATED", function(resultID, newStatus)
  if not (ns.db and newStatus == "invited" and C_LFGList and C_LFGList.GetSearchResultInfo) then return end
  local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
  local leader = ok and info and ns.Clean(info.leaderName)
  if leader then ns:AnnounceInvite(leader, "Einladung (Gruppenfinder)") end
end)

-- Geblockte Aktionen --------------------------------------------------------------------------------
-- Meldet WoW „Weggefaehrten wurde geblockt“, steht hier, welche Blizzard-Funktion betroffen war.
local function Blocked(kind)
  return function(addon, func)
    if addon ~= ns.ADDON or not ns.db then return end
    ns.db.blocked = ns.db.blocked or {}
    local list = ns.db.blocked
    table.insert(list, { t = time(), kind = kind, func = tostring(func) })
    while #list > 10 do table.remove(list, 1) end
    ns:Print("|cffff4040WoW hat eine Aktion blockiert:|r " .. tostring(func) .. ". Bitte Claude Bescheid geben.")
  end
end
ns:On("ADDON_ACTION_BLOCKED", Blocked("blocked"))
ns:On("ADDON_ACTION_FORBIDDEN", Blocked("forbidden"))

-- Selbsttest ----------------------------------------------------------------------------------------
function ns:SelfTest()
  local function Line(ok, text, hint)
    ns:Print((ok and "|cff33ff99OK|r    " or "|cffff4040fehlt|r ") .. text .. ((not ok and hint) and (" |cff999999(" .. hint .. ")|r") or ""))
  end
  local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ns.ADDON, "Version")
  ns:Print("Selbsttest" .. (version and (" " .. version) or ""))
  Line(ns.db ~= nil, "Datenbank")
  Line(Menu ~= nil and Menu.ModifyMenu ~= nil, "Rechtsklick-Menü")
  Line(TooltipDataProcessor ~= nil, "Spieler-Tooltip")
  local kind = (_G.LFGBrowseFrame and "Classic") or (_G.LFGListFrame and "Retail") or nil
  local openHint = "Gruppenfinder öffnen, dann /wf test wiederholen"
  if ns.FinderPoll then ns.FinderPoll() end
  Line(kind ~= nil, "Gruppenfinder gefunden" .. (kind and (" (" .. kind .. ")") or ""), openHint)
  Line(next(ns.finder.tooltips) ~= nil, "Gruppenfinder: Tooltip angebunden", openHint)
  Line(ns.finder.scrollBox, "Gruppenfinder: Liste gefunden", openHint)
  Line(ns.finder.entries > 0, "Gruppenfinder: Einträge erkannt", "einmal suchen, dann /wf test; sonst /wf diag")
  Line(ns.chatHooked, "Sterne im Chat")
  Line(C_LFGList ~= nil and C_LFGList.GetSearchResultInfo ~= nil, "Einladungen aus dem Gruppenfinder")
  local players, rated, entries = 0, 0, 0
  for _, p in pairs(ns.db and ns.db.players or {}) do
    players = players + 1
    if ns:IsRated(p) then rated = rated + 1 end
    entries = entries + #p.entries
  end
  ns:Print(("%d Spieler, davon %d bewertet, %d Einträge."):format(players, rated, entries))
  local blocked = ns.db and ns.db.blocked
  if blocked and #blocked > 0 then
    local last = blocked[#blocked]
    ns:Print(("|cffff4040%d geblockte Aktion(en)|r, zuletzt %s: %s"):format(#blocked, date("%d.%m. %H:%M", last.t), last.func))
  end
end
