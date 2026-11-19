-- Weggefährten: Rechtsklick-Menü auf Spielern (Porträt, Gruppe, Raid, Chatname): Sterne mit einem Klick.
local _, ns = ...

local MENUS = {
  "MENU_UNIT_PLAYER", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
  "MENU_UNIT_RAID", "MENU_UNIT_FRIEND", "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS",
}

-- Wer ist gemeint? Mit Unit (Porträt, Gruppe) inklusive GUID und Level, sonst nur Name (Chat)
function ns:MenuInfo(context)
  if type(context) ~= "table" then return nil end
  local unit = ns.Clean(context.unit)
  if unit and UnitExists(unit) then
    if not UnitIsPlayer(unit) or UnitIsUnit(unit, "player") then return nil end
    return ns:UnitInfo(unit)
  end
  local name = ns.Clean(context.name)
  if type(name) ~= "string" or name == "" then return nil end
  local myName = ns.Clean(UnitName("player"))
  if ns.FullName(name, context.server) == ns.FullName(myName) then return nil end
  return { name = name, realm = ns.Clean(context.server) }
end

-- Nur ein Eintrag im Menü; alles Weitere passiert im kleinen Bewertungsfenster (kein aufklappendes Untermenü)
function ns:BuildMenu(root, context)
  local info = ns:MenuInfo(context)
  if not info then return end
  local p = ns:Find(ns.FullName(info.name, info.realm), info.guid)
  local s = p and ns:Summary(p)
  root:CreateDivider()
  root:CreateButton("Bewerten" .. ((s and s.stars) and ("  " .. ns.Stars(s.stars, 10)) or ""),
    function() ns:OpenEditor(info) end)
end

if Menu and Menu.ModifyMenu then
  for _, tag in ipairs(MENUS) do
    Menu.ModifyMenu(tag, function(_, root, context)
      local ok, err = pcall(ns.BuildMenu, ns, root, context)
      if not ok and ns.debug then ns:Print(err) end
    end)
  end
end
