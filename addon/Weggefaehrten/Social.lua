-- Weggefährten: Bewertung dort zeigen, wo man Spieler zuerst trifft: im Chat und bei Gruppeneinladungen.
-- Dazu der Selbsttest (/wf test), der zeigt, welche Anbindungen im Forever-Client greifen.
local _, ns = ...
local L = ns.L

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
-- Bewertete Einlader immer melden (auch gute); bei schlechten zusätzlich ein Ton (nur für dich).
function ns:AnnounceInvite(name, what)
  local full = ns.FullName(name)
  local p = full and ns:Find(full)
  local s = p and ns:Summary(p)
  if not (s and (s.stars or s.tags or s.note)) then return false end
  local tags = ns.TagText(s.tags)
  ns:Print(L["%s from %s: %s%s%s"]:format(what, ns.ColoredName(p),
    s.stars and (ns.Stars(s.stars, 12) .. " " .. ns.StarLabel(s.stars)) or ns.StarLabel(nil),
    tags and (" (" .. tags .. ")") or "", s.note and (" |cffccccaa\"" .. s.note .. "\"|r") or ""))
  if s.stars and s.stars <= (ns:Opt("warnBelow") or 2) then
    ns:JoinSound(false)
  end
  return true
end

ns:On("PARTY_INVITE_REQUEST", function(name)
  if ns.db and name then ns:AnnounceInvite(name, L["Group invite"]) end
end)

ns:On("LFG_LIST_APPLICATION_STATUS_UPDATED", function(resultID, newStatus)
  if not (ns.db and newStatus == "invited" and C_LFGList and C_LFGList.GetSearchResultInfo) then return end
  local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
  local leader = ok and info and ns.Clean(info.leaderName)
  if leader then ns:AnnounceInvite(leader, L["Invite (group finder)"]) end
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
    ns:Print("|cffff4040WoW blocked an action:|r " .. tostring(func) .. ". Please report it.")
  end
end
ns:On("ADDON_ACTION_BLOCKED", Blocked("blocked"))
ns:On("ADDON_ACTION_FORBIDDEN", Blocked("forbidden"))

-- Selbsttest ----------------------------------------------------------------------------------------
function ns:SelfTest()
  local function Line(ok, text, hint)
    ns:Print((ok and "|cff33ff99OK|r      " or "|cffff4040missing|r ") .. text .. ((not ok and hint) and (" |cff999999(" .. hint .. ")|r") or ""))
  end
  local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ns.ADDON, "Version")
  ns:Print("Self test" .. (version and (" " .. version) or ""))
  Line(ns.db ~= nil, "Database")
  Line(Menu ~= nil and Menu.ModifyMenu ~= nil, "Right-click menu")
  Line(TooltipDataProcessor ~= nil, "Player tooltip")
  local kind = (_G.LFGBrowseFrame and "Classic") or (_G.LFGListFrame and "Retail") or nil
  local openHint = "open the group finder, then repeat /wf test"
  if ns.FinderPoll then ns.FinderPoll() end
  Line(kind ~= nil, "Group finder found" .. (kind and (" (" .. kind .. ")") or ""), openHint)
  Line(next(ns.finder.tooltips) ~= nil, "Group finder: tooltip hooked", openHint)
  Line(ns.finder.scrollBox, "Group finder: list found", openHint)
  Line(ns.finder.entries > 0, "Group finder: entries recognized", "search once, then /wf test; else /wf diag")
  Line(ns.chatHooked, "Stars in chat")
  Line(C_LFGList ~= nil and C_LFGList.GetSearchResultInfo ~= nil, "Invites from the group finder")
  Line(ns.lfgHooked, "LFG - How It Should Be", "addon not installed")
  local players, rated, entries = 0, 0, 0
  for _, p in pairs(ns.db and ns.db.players or {}) do
    players = players + 1
    if ns:IsRated(p) then rated = rated + 1 end
    entries = entries + #p.entries
  end
  ns:Print(("%d players, %d rated, %d entries."):format(players, rated, entries))
  local blocked = ns.db and ns.db.blocked
  if blocked and #blocked > 0 then
    local last = blocked[#blocked]
    ns:Print(("|cffff4040%d blocked action(s)|r, last %s: %s"):format(#blocked, date("%d.%m. %H:%M", last.t), last.func))
  end
end
