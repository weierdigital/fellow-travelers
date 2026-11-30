-- Weggefährten: Sprache der Oberfläche. Grundsprache Englisch: im Code stehen die englischen Texte, ns.L["..."]
-- liefert die Übersetzung (L_deDE.lua, L_frFR.lua) oder den englischen Text. Gewählt wird in den Optionen
-- (Automatisch = Sprache des Spiels, sonst English/Deutsch/Français); ein Wechsel gilt nach /reload.
-- Die Flüstertexte des Botenraben sind davon getrennt: die richten sich nach der Sprache des Spielers (Gruss.lua).
local _, ns = ...

-- Name: englisch „Fellow Travelers“, im deutschen Spiel „Weggefährten“ (wie ## Title-deDE in der TOC).
-- Beim Laden nach der Spielsprache (fürs Spielmenü), nach dem Laden der Datenbank nach der gewählten Sprache.
ns.TITLE_BY_LANG = { enUS = "Fellow Travelers", deDE = "Weggefährten", frFR = "Fellow Travelers" }
ns.TITLE = ns.TITLE_BY_LANG[GetLocale and GetLocale() or ""] or ns.TITLE_BY_LANG.enUS
ns.LOCALES = {}       -- [Sprache] = { [englischer Text] = Übersetzung }
ns.UI_LANGS = {       -- Auswahl in den Optionen
  { id = "auto", text = "Automatic" },
  { id = "enUS", text = "English" },
  { id = "deDE", text = "Deutsch" },
  { id = "frFR", text = "Français" },
}

local active -- "enUS" | "deDE" | "frFR"; vor dem Laden der Datenbank nil (Englisch)

-- Welche Sprache gilt? Option uiLang, sonst die Sprache des Spiels (nur de/fr, alles andere Englisch)
function ns:UILang()
  local o = ns.db and ns.db.options and ns.db.options.uiLang
  if o == "enUS" or o == "deDE" or o == "frFR" then return o end
  local c = GetLocale and GetLocale()
  if c == "deDE" or c == "frFR" then return c end
  return "enUS"
end

function ns:ActiveLang() return active or "enUS" end

ns.L = setmetatable({}, { __index = function(_, k)
  local t = active and ns.LOCALES[active]
  return (t and t[k]) or k
end })
local L = ns.L

-- Zahl mit einer Nachkommastelle, Komma im Deutschen und Französischen
function ns.Dec(x)
  local s = ("%.1f"):format(x or 0)
  if active == "deDE" or active == "frFR" then s = s:gsub("%.", ",") end
  return s
end

-- Einmal nach dem Laden der Datenbank: Sprache festlegen und die festen Tabellen übersetzen
function ns:ApplyLocale()
  if active then return end
  active = ns:UILang()
  ns.TITLE = ns.TITLE_BY_LANG[active]
  if active == "enUS" then return end
  for _, t in ipairs(ns.TAGS or {}) do t.short, t.text = L[t.short], L[t.text] end
  for i, s in ipairs(ns.STAR_TEXT or {}) do ns.STAR_TEXT[i] = L[s] end
  for k, s in pairs(ns.ROLE_TEXT or {}) do ns.ROLE_TEXT[k] = L[s] end
  for _, l in ipairs(ns.LANGS or {}) do l.name = L[l.name] end
end

-- „1 Bewertung, Schnitt 5,0“ / „3 Bewertungen, Schnitt 4,3“ (s aus ns:Summary)
function ns:RatingsText(s)
  if s.ratings == 1 then return L["1 rating, average %s"]:format(ns.Dec(s.avg)) end
  return L["%d ratings, average %s"]:format(s.ratings, ns.Dec(s.avg))
end

-- Sprache des Botenraben für Spieler ohne eigene Wahl: wie die Oberfläche
function ns:DefaultWhisperLang()
  local a = active or ns:UILang()
  if a == "deDE" then return "de" elseif a == "frFR" then return "fr" end
  return "en"
end
