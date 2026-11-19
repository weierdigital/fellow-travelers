-- Weggefährten: eigene Bewertung im Tooltip von Spielern, Gruppenleitern und Bewerbern im Gruppenfinder.
local _, ns = ...

local function Date(t) return date("%d.%m.%y", t) end
ns.Date = Date

-- Zeilen für einen bekannten Spieler. Gibt true zurück, wenn etwas hinzugefügt wurde.
function ns:AddTooltipLines(tt, p, label)
  if not (tt and p) then return false end
  local s = ns:Summary(p)
  if s.ratings == 0 and s.meetings == 0 and not s.tags and not s.note then return false end
  tt:AddLine(" ")
  local head = "|cff66ccffWeggefährten|r" .. (label and (" |cffaaaaaa" .. label .. "|r") or "")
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
  if s.ratings > 1 then hist[#hist + 1] = ("%d Bewertungen, Schnitt %.1f"):format(s.ratings, s.avg):gsub("%.", ",") end
  if s.meetings > 0 then hist[#hist + 1] = ("%dx in der Gruppe"):format(s.meetings) end
  local last = p.entries[#p.entries]
  if last then hist[#hist + 1] = "zuletzt " .. Date(last.t) .. (last.zone and (", " .. last.zone) or "") end
  if p.old and #p.old > 0 then hist[#hist + 1] = "früher: " .. ns.ShortName(p.old[#p.old]) end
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

-- Gruppenfinder -------------------------------------------------------------------------------------
local function LeaderOf(resultID)
  if not (C_LFGList and C_LFGList.GetSearchResultInfo) then return nil end
  local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
  return ok and info and ns.Clean(info.leaderName) or nil
end

local function ApplicantName(applicantID, memberIdx)
  if not (C_LFGList and C_LFGList.GetApplicantMemberInfo) then return nil end
  local ok, name = pcall(C_LFGList.GetApplicantMemberInfo, applicantID, memberIdx)
  return ok and ns.Clean(name) or nil
end

-- Sterne hinter einen Namen in den Listen setzen (nur wenn bewertet)
local function Decorate(fontString, fullOrName)
  if not (fontString and fontString.GetText and fullOrName) then return end
  local full = ns.FullName(fullOrName)
  local p = full and ns:Find(full)
  local s = p and ns:Summary(p)
  if not (s and s.stars) then return end
  local text = fontString:GetText()
  if not text or ns.Secret(text) or text:find("UI%-RaidTargetingIcon_1") then return end
  fontString:SetText(text .. " " .. ns.Stars(s.stars, 10))
end

local LFG_HOOKS = {
  LFGListUtil_SetSearchEntryTooltip = function(tt, resultID)
    local leader = LeaderOf(resultID)
    if leader then ns:AddTooltipForName(tt, leader, "Leiter " .. ns.ShortName(ns.FullName(leader))) end
  end,
  LFGListSearchEntry_Update = function(entry)
    local leader = entry and LeaderOf(entry.resultID)
    if leader then Decorate(entry.Name, leader) end
  end,
  LFGListApplicantMember_OnEnter = function(member)
    local parent = member:GetParent()
    local name = parent and ApplicantName(parent.applicantID, member.memberIdx)
    if name then ns:AddTooltipForName(GameTooltip, name) end
  end,
  LFGListApplicationViewer_UpdateApplicantMember = function(member, applicantID, memberIdx)
    local name = ApplicantName(applicantID, memberIdx)
    if name then Decorate(member.Name, name) end
  end,
}
ns.lfgHooked = {}

local function HookLFG()
  for fname, fn in pairs(LFG_HOOKS) do
    if not ns.lfgHooked[fname] and type(_G[fname]) == "function" then
      hooksecurefunc(fname, function(...)
        local ok, err = pcall(fn, ...)
        if not ok and ns.debug then ns:Print(err) end
      end)
      ns.lfgHooked[fname] = true
    end
  end
end

-- Der Gruppenfinder lädt je nach Client erst bei Bedarf
HookLFG()
ns:On("ADDON_LOADED", function(name)
  if name == "Blizzard_GroupFinder" or name == "Blizzard_LookingForGroupUI" or name == "Blizzard_LFGList" then HookLFG() end
end)
ns:On("PLAYER_LOGIN", HookLFG)
