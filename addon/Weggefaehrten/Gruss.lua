-- Weggefährten: der Botenrabe. Nach einer Bewertung bekommt der Spieler ein kurzes Flüstern: standardmäßig nur bei
-- 5 Sternen (Lob samt Hinweis auf die Sterne) und 1 Stern (höflich, leicht trocken). 2-4 Sterne nur mit Option
-- greetMid; Texte gibt es für alle Stufen (3-5 positiv, 1-2 höflich). Inhalt nach Sternen, Rolle, Markierungen und
-- Dungeon des anderen, bei 4-5 manchmal ein Gruß in deiner eigenen Klasse. Sprache je Spieler (p.lang): Deutsch,
-- Englisch oder Französisch.
--
-- Ablauf: eine Bewertung legt einen Brief in den Rabenschlag (ns.outbox, je Spieler der neueste Stand). Losgeschickt
-- wird, wenn das Bewertungsfenster schließt bzw. „Speichern“ geklickt wird, spätestens nach DEBOUNCE Sekunden.
-- In einer Instanz wartet der Rabe, bis du sie verlassen hast; im Kampf bis zum Kampfende.
-- Jeder Spieler bekommt pro Gruppe (sonst pro MERGE_SECONDS) höchstens einen Brief (p.greet, gespeichert).
-- 1 Stern kann den Spieler danach auf die Ignorierliste setzen (Option ignoreOneStar).
local _, ns = ...
local L = ns.L

local MAX_LEN = 255  -- Grenze einer Chatnachricht (Bytes; Umlaute zählen doppelt)
local DEBOUNCE = 20  -- Sekunden ohne weitere Änderung, dann fliegt der Rabe auch bei offenem Fenster

ns.outbox = {}

-- Zufall ohne schnelle Wiederholung: jede Liste wird wie ein Kartenstapel gemischt und abgearbeitet
local decks = setmetatable({}, { __mode = "k" })
local function Pick(list)
  local deck = decks[list]
  if not deck or #deck == 0 then
    deck = {}
    for i = 1, #list do deck[i] = i end
    for i = #deck, 2, -1 do
      local j = math.random(i)
      deck[i], deck[j] = deck[j], deck[i]
    end
    decks[list] = deck
  end
  return list[table.remove(deck)]
end

-- Texte je Sprache (p.lang: de, en, fr) -------------------------------------------------------------
-- Stil: kurz, locker, wie man im Chat schreibt. Kein Pathos, keine Gedankenstriche, Anrede „du“/„you“/„tu“,
-- keine geschlechtsbezogenen Wörter für den anderen oder dich selbst, keine Zeichen außerhalb der WoW-Schrift.
-- 3-5 Sterne: positiv (3 = solide, freundlich). 1-2 Sterne: höflich mit leichtem Augenzwinkern, nie über die Person,
-- keine Wertung von Können oder Charakter, nichts, was sich als Belästigung melden ließe. Sterne werden bei 1-3
-- nicht erwähnt. Dungeonnamen nur auf Deutsch (der Client liefert deutsche Namen).
-- Nur über den Menschen und sein Spiel reden, nie über den Verlauf des Runs: keine Behauptungen wie „kein Tod“,
-- „alles weggeblockt“, „lief smooth“, „so entspannt“. Das Addon weiß nicht, ob gewiped wurde; nach einem Wipe
-- klänge das ironisch.
local T = {}

T.de = {
  OPENER = {
    [5] = { "Hey %s!", "GG %s!", "Yo %s!", "%s, danke!", "Moin %s!", "Hi %s!" },
    [4] = { "Hey %s!", "GG %s!", "Moin %s!", "Hi %s!", "%s, danke!" },
    [3] = { "Hey %s!", "GG %s!", "Moin %s!", "Hi %s!" },
    [2] = { "Hey %s,", "Hi %s,", "Moin %s,", "%s," },
  },
  -- Das Herzstück: nach Sternen und Rolle des anderen
  CORE = {
    [5] = {
      TANK = { "Starkes Tanking, echt.", "Mit dir als Tank hat's richtig Spaß gemacht.", "Du hast gut die Übersicht behalten.",
               "Sauber getankt, Respekt.", "Klasse Tank, ehrlich." },
      HEALER = { "Starke Heals, echt.", "Du hast dich richtig reingehängt.", "Klasse geheilt, Respekt.",
                 "Hast echt alles gegeben.", "Mit dir als Heiler hat's Spaß gemacht." },
      DAMAGER = { "Dein Schaden war richtig stark.", "Top DPS, Respekt.", "Du hast ordentlich ausgeteilt.",
                  "Starker Schaden, echt.", "Was ein Schaden, Respekt." },
      NONE = { "Hat mega Spaß gemacht mit dir.", "Richtig gutes Zusammenspiel.", "Hat Laune gemacht mit dir." },
    },
    [4] = {
      TANK = { "Gutes Tanking, hat Spaß gemacht.", "Sauber getankt, danke!", "Hast gut vorne gestanden." },
      HEALER = { "Gute Heals, danke dir!", "Gut geheilt, danke!", "Hast gut auf uns aufgepasst." },
      DAMAGER = { "Guter Schaden, danke!", "Hast gut was weggehauen.", "Gut ausgeteilt, danke!" },
      NONE = { "Hat Spaß gemacht mit dir!", "Gutes Zusammenspiel, danke!", "Gute Gruppe, danke dir." },
    },
    [3] = {
      TANK = { "Danke fürs Tanken!", "Danke, dass du vorne warst!" },
      HEALER = { "Danke für die Heals!", "Danke fürs Heilen!" },
      DAMAGER = { "Danke für die Hilfe!", "Danke fürs Mitgehen!" },
      NONE = { "Danke für den Run!", "Danke fürs Mitspielen!", "Solider Run, danke!", "Hat gepasst, danke für die Gruppe." },
    },
    [2] = {
      TANK = { "danke fürs Tanken, war ein bisschen chaotisch heute.", "die Mobs hatten heute echt ihren Spaß, hm?" },
      HEALER = { "danke fürs Heilen, war nicht ganz unser Tag.", "war heute ein bisschen knapp, oder?" },
      DAMAGER = { "war ein zäher Run heute.", "die Bosse haben heute echt lange durchgehalten." },
      NONE = { "danke für den Run, war nicht ganz unser Tag.", "lief heute nicht so rund, aber wir sind durch.",
               "wir haben's geschafft. Irgendwie." },
    },
  },
  -- Mit Dungeon (Akkusativ, siehe Through), ersetzt manchmal die Rollenzeile
  CORE_DUNGEON = {
    [5] = { "Danke für den Run durch %s, hat Spaß gemacht.", "Mit dir durch %s hat richtig Laune gemacht." },
    [4] = { "Danke für den Run durch %s!", "Mit dir durch %s hat Spaß gemacht." },
    [3] = { "Danke für den Run durch %s!" },
    [2] = { "der Run durch %s war heute zäh, hm?" },
  },
  -- Markierungen ersetzen die Rollenzeile
  TAG_CORE = {
    nett = { "Danke, dass du so entspannt warst.", "Angenehme Gruppe dank dir." },
    afk = { "hoffe, die Pause war gut!", "hoffe, es war nichts Schlimmes zuhause." },
    ninja = { "Glückwunsch zur Beute!", "viel Spaß mit dem Loot!" },
    leaver = { "schade, dass du so früh weg musstest.", "hoffe, es war was Wichtiges!" },
    toxisch = { "war bisschen viel Stress heute, oder? Nimm's locker.", "heute war viel los, hm? Atme mal durch." },
  },
  -- Hinweis auf die Bewertung, nur bei 4-5
  RATED = {
    [5] = { "Hab dir 5 Sterne gegeben.", "5 Sterne von mir!", "Kriegst 5 Sterne in meiner Liste.", "Volle 5 Sterne!" },
    [4] = { "Hab dir 4 Sterne gegeben.", "4 Sterne von mir!", "Kriegst 4 Sterne in meiner Liste." },
  },
  CLOSER = {
    [5] = { "Gerne wieder!", "Lass gern mal wieder zusammen gehen.", "Meld dich, wenn du wieder gehst!", "Bis zum nächsten Mal!" },
    [4] = { "Gerne wieder!", "Bis zum nächsten Mal!", "Viel Spaß noch!" },
    [3] = { "Viel Spaß noch!", "Bis dann!", "Mach's gut!", "Schönen Tag noch!" },
    [2] = { "Alles Gute weiterhin!", "Viel Glück beim nächsten Run.", "Mach's gut!" },
  },
  -- Ein Augenzwinkern in deiner eigenen Klasse, nur bei 4-5
  CLASS_CLOSER = {
    WARRIOR = { "Für die nächste Schlacht bin ich dabei!" }, PALADIN = { "Das Licht mit dir!" },
    HUNTER = { "Mein Pet sagt auch danke." }, ROGUE = { "Ich verschwinde dann mal in den Schatten." },
    PRIEST = { "Ich bete für deinen Loot." }, SHAMAN = { "Die Elemente grüßen!" },
    MAGE = { "Portal geht nächstes Mal aufs Haus." }, WARLOCK = { "Grüße vom Wichtel!" },
    DRUID = { "Bleib grün!" }, DEATHKNIGHT = { "Selbst mein kaltes Herz sagt danke." },
    MONK = { "Tee geht auf mich!" }, DEMONHUNTER = { "Hab dich auch blind gesehen." }, EVOKER = { "Flieg vorsichtig!" },
  },
  -- 1 Stern mit Ignorieren: ersetzt den Abschied
  IGNORE_LINE = { "Ich glaub, wir passen nicht so zusammen. Mach's gut!", "Unsere Wege trennen sich hier. Alles Gute!",
                  "Wir sehen uns eher nicht wieder. Viel Glück!" },
  -- Wiedersehen.lua: bei 5 Sternen, wenn ihr wieder zusammen in einer Gruppe seid
  REUNION = {
    "Hey %s, schon wieder zusammen! Freu mich.", "%s! Wieder in einer Gruppe, nice.", "Oh, %s! Das wird ein guter Run.",
    "Hey %s, wir kennen uns doch! Auf ein Neues.", "Moin %s! Letztes Mal hat's Spaß gemacht mit dir, auf geht's.",
    "Yo %s, das Team von letztem Mal ist zurück!",
  },
}

T.en = {
  OPENER = {
    [5] = { "Hey %s!", "GG %s!", "Yo %s!", "%s, thanks!", "Hi %s!" },
    [4] = { "Hey %s!", "GG %s!", "Hi %s!", "%s, thanks!" },
    [3] = { "Hey %s!", "GG %s!", "Hi %s!" },
    [2] = { "Hey %s,", "Hi %s,", "%s," },
  },
  CORE = {
    [5] = {
      TANK = { "Great tanking, really.", "Had a blast with you tanking.", "You kept a good overview.",
               "Solid tanking, respect.", "Awesome tank, honestly." },
      HEALER = { "Great heals, really.", "You really gave it your all.", "Awesome healing, respect.",
                 "You worked hard on those heals.", "Had a blast with you healing." },
      DAMAGER = { "Your damage was really strong.", "Top DPS, respect.", "You hit really hard.",
                  "Strong damage, really.", "What damage, respect." },
      NONE = { "Had a blast with you.", "Really good teamwork.", "Was fun playing with you." },
    },
    [4] = {
      TANK = { "Good tanking, that was fun.", "Clean tanking, thanks!", "You did well up front." },
      HEALER = { "Good heals, thank you!", "Nice healing, thanks!", "You looked out for us well." },
      DAMAGER = { "Good damage, thanks!", "You hit hard.", "Nice damage, thanks!" },
      NONE = { "That was fun with you!", "Good teamwork, thanks!", "Nice group, thank you." },
    },
    [3] = {
      TANK = { "Thanks for tanking!", "Thanks for leading the way!" },
      HEALER = { "Thanks for the heals!", "Thanks for healing!" },
      DAMAGER = { "Thanks for the help!", "Thanks for joining!" },
      NONE = { "Thanks for the run!", "Thanks for playing!", "Solid run, thanks!", "Worked out, thanks for the group." },
    },
    [2] = {
      TANK = { "thanks for tanking, bit chaotic today.", "the mobs had their fun today, huh?" },
      HEALER = { "thanks for healing, not quite our day.", "that was a bit close today, right?" },
      DAMAGER = { "slow run today.", "the bosses really hung in there today." },
      NONE = { "thanks for the run, not quite our day.", "didn't go that smooth, but we made it.", "we made it. Somehow." },
    },
  },
  TAG_CORE = {
    nett = { "Thanks for being so chill.", "Nice group thanks to you." },
    afk = { "hope the break was good!", "hope everything's fine at home." },
    ninja = { "congrats on the loot!", "enjoy the loot!" },
    leaver = { "too bad you had to leave early.", "hope it was something important!" },
    toxisch = { "bit much stress today, huh? Take it easy.", "lots going on today, huh? Deep breath." },
  },
  RATED = {
    [5] = { "Gave you 5 stars.", "5 stars from me!", "You get 5 stars in my list.", "Full 5 stars!" },
    [4] = { "Gave you 4 stars.", "4 stars from me!", "You get 4 stars in my list." },
  },
  CLOSER = {
    [5] = { "Happy to group again!", "Let's run together again sometime.", "Hit me up when you go again!", "See you next time!" },
    [4] = { "Happy to group again!", "See you next time!", "Have fun!" },
    [3] = { "Have fun!", "See you!", "Take care!", "Have a nice day!" },
    [2] = { "All the best!", "Good luck next run.", "Take care!" },
  },
  CLASS_CLOSER = {
    WARRIOR = { "Count me in for the next battle!" }, PALADIN = { "The Light be with you!" },
    HUNTER = { "My pet says thanks too." }, ROGUE = { "I'll vanish into the shadows now." },
    PRIEST = { "Praying for your loot." }, SHAMAN = { "The elements say hi!" },
    MAGE = { "Next portal's on me." }, WARLOCK = { "Greetings from my imp!" },
    DRUID = { "Stay green!" }, DEATHKNIGHT = { "Even my cold heart says thanks." },
    MONK = { "Tea's on me!" }, DEMONHUNTER = { "Saw you even blindfolded." }, EVOKER = { "Fly safe!" },
  },
  IGNORE_LINE = { "I don't think we're a good match. Take care!", "Our paths split here. All the best!",
                  "Probably won't see each other again. Good luck!" },
  REUNION = {
    "Hey %s, together again! Nice.", "%s! Same group again, cool.", "Oh, %s! This'll be a good run.",
    "Hey %s, we've met before! Here we go again.", "Hi %s! Last time was fun with you, let's go.",
    "Yo %s, the team from last time is back!",
  },
}

T.fr = {
  OPENER = {
    [5] = { "Salut %s !", "GG %s !", "Yo %s !", "%s, merci !", "Coucou %s !" },
    [4] = { "Salut %s !", "GG %s !", "Coucou %s !", "%s, merci !" },
    [3] = { "Salut %s !", "GG %s !", "Coucou %s !" },
    [2] = { "Salut %s,", "Coucou %s,", "%s," },
  },
  CORE = {
    [5] = {
      TANK = { "Super tanking, vraiment.", "Trop sympa avec toi en tank.", "Tu as bien gardé la vue d'ensemble.",
               "Tanking solide, respect.", "Super tank, franchement." },
      HEALER = { "Super soins, vraiment.", "Tu as tout donné.", "Soins au top, respect.",
                 "Tu as bien bossé sur les soins.", "Trop sympa avec toi au heal." },
      DAMAGER = { "Tes dégâts étaient énormes.", "Top DPS, respect.", "Tu as tapé super fort.",
                  "Gros dégâts, vraiment.", "Quels dégâts, respect." },
      NONE = { "Trop sympa de jouer avec toi.", "Super travail d'équipe.", "C'était cool de jouer avec toi." },
    },
    [4] = {
      TANK = { "Bon tanking, c'était sympa.", "Bien tanké, merci !", "Tu as bien tenu devant." },
      HEALER = { "Bons soins, merci !", "Bien soigné, merci !", "Tu as bien veillé sur nous." },
      DAMAGER = { "Bons dégâts, merci !", "Tu as bien tapé.", "Joli DPS, merci !" },
      NONE = { "C'était sympa avec toi !", "Bon travail d'équipe, merci !", "Bon groupe, merci à toi." },
    },
    [3] = {
      TANK = { "Merci d'avoir tanké !", "Merci d'avoir ouvert la voie !" },
      HEALER = { "Merci pour les soins !", "Merci d'avoir soigné !" },
      DAMAGER = { "Merci pour l'aide !", "Merci pour le coup de main !" },
      NONE = { "Merci pour le run !", "Merci d'avoir joué avec nous !", "Run solide, merci !", "C'était bien, merci pour le groupe." },
    },
    [2] = {
      TANK = { "merci d'avoir tanké, un peu chaotique aujourd'hui.", "les mobs se sont bien amusés aujourd'hui, hein ?" },
      HEALER = { "merci pour les soins, pas notre jour.", "c'était un peu juste aujourd'hui, non ?" },
      DAMAGER = { "run un peu long aujourd'hui.", "les boss ont bien tenu le coup aujourd'hui." },
      NONE = { "merci pour le run, pas notre jour.", "pas tout à fait fluide, mais c'est fait.", "c'est fait. D'une façon ou d'une autre." },
    },
  },
  TAG_CORE = {
    nett = { "Merci d'avoir été si cool.", "Groupe agréable grâce à toi." },
    afk = { "j'espère que la pause était bien !", "j'espère que tout va bien chez toi." },
    ninja = { "bravo pour le butin !", "profite bien du loot !" },
    leaver = { "dommage que tu aies dû partir si tôt.", "j'espère que c'était important !" },
    toxisch = { "un peu de stress aujourd'hui, non ? Relax.", "journée chargée, hein ? Respire un coup." },
  },
  RATED = {
    [5] = { "Je t'ai mis 5 étoiles.", "5 étoiles de ma part !", "Tu as 5 étoiles dans ma liste.", "5 étoiles pour toi !" },
    [4] = { "Je t'ai mis 4 étoiles.", "4 étoiles de ma part !", "Tu as 4 étoiles dans ma liste." },
  },
  CLOSER = {
    [5] = { "Avec plaisir la prochaine fois !", "On refait ça quand tu veux.", "Fais-moi signe pour le prochain run !", "À la prochaine !" },
    [4] = { "Avec plaisir la prochaine fois !", "À la prochaine !", "Amuse-toi bien !" },
    [3] = { "Amuse-toi bien !", "À plus !", "Bonne continuation !", "Bonne journée !" },
    [2] = { "Bonne continuation !", "Bonne chance pour le prochain run.", "Prends soin de toi !" },
  },
  CLASS_CLOSER = {
    WARRIOR = { "Compte sur moi pour la prochaine bataille !" }, PALADIN = { "Que la Lumière soit avec toi !" },
    HUNTER = { "Mon familier dit merci aussi." }, ROGUE = { "Je disparais dans l'ombre." },
    PRIEST = { "Je prie pour ton butin." }, SHAMAN = { "Les éléments te saluent !" },
    MAGE = { "Le prochain portail est pour moi." }, WARLOCK = { "Salut de la part de mon diablotin !" },
    DRUID = { "Reste nature !" }, DEATHKNIGHT = { "Même mon coeur glacé dit merci." },
    MONK = { "Le thé est pour moi !" }, DEMONHUNTER = { "Je t'ai vu même les yeux bandés." }, EVOKER = { "Vole prudemment !" },
  },
  IGNORE_LINE = { "Je crois que ça ne colle pas entre nous. Bonne continuation !", "Nos chemins se séparent ici. Bonne chance !",
                  "On ne se reverra sans doute pas. Bonne chance !" },
  REUNION = {
    "Salut %s, encore ensemble ! Trop bien.", "%s ! Dans le même groupe, cool.", "Oh, %s ! Ça va être un bon run.",
    "Salut %s, on se connaît ! C'est reparti.", "Coucou %s ! La dernière fois c'était top avec toi, on y va.",
    "Yo %s, l'équipe de la dernière fois est de retour !",
  },
}

for _, t in pairs(T) do
  t.OPENER[1] = t.OPENER[2]
  t.CORE[1] = t.CORE[2]
  t.CLOSER[1] = t.CLOSER[2]
  if t.CORE_DUNGEON then t.CORE_DUNGEON[1] = t.CORE_DUNGEON[2] end
end
ns.GREET_TEXTS = T

-- Stile (GrussStile.lua): fehlende Teile kommen aus den Grundtexten derselben Sprache
for _, byLang in pairs(ns.GREET_STYLE_TEXTS or {}) do
  for lang, t in pairs(byLang) do
    t.OPENER[1] = t.OPENER[2]
    t.CORE[1] = t.CORE[2]
    t.CLOSER[1] = t.CLOSER[2]
    if t.CORE_DUNGEON then t.CORE_DUNGEON[1] = t.CORE_DUNGEON[2] end
    setmetatable(t, { __index = T[lang] })
  end
end

-- style: "relaxed" (Grundtexte), "rp" oder "pro"; ohne Angabe die Option greetStyle
local function Texts(lang, style)
  style = style or ns:Opt("greetStyle")
  local styled = ns.GREET_STYLE_TEXTS and ns.GREET_STYLE_TEXTS[style or ""]
  return (styled and styled[lang or "de"]) or T[lang or "de"] or T.de
end

local BAD_TAGS = { "ninja", "toxisch", "leaver", "afk" }

local ICON = { [5] = "{rt1} " } -- Raid-Markierung „Stern“, WoW zeigt sie beim Empfänger als Symbol

-- „Die Todesminen“ > „die Todesminen“, „Der Tempel“ > „den Tempel“ (für „durch …“)
local ARTICLE = { Die = "die", Der = "den", Das = "das" }
local function Through(dungeon)
  local art, rest = dungeon:match("^(%a+) (.+)$")
  if art and ARTICLE[art] then return ARTICLE[art] .. " " .. rest end
  return dungeon
end

local function Core(t, stars, g)
  if g.tags then
    if stars >= 3 and g.tags.nett then return Pick(t.TAG_CORE.nett) end
    if stars <= 2 then
      for _, id in ipairs(BAD_TAGS) do
        if g.tags[id] then return Pick(t.TAG_CORE[id]) end
      end
    end
  end
  if t.CORE_DUNGEON and g.dungeon and math.random(3) == 1 then
    return Pick(t.CORE_DUNGEON[stars]):format(Through(g.dungeon))
  end
  return Pick(t.CORE[stars][g.role or "NONE"] or t.CORE[stars].NONE)
end

-- Text des Flüsterns. g = { name, stars 1-5, role, class, tags, dungeon, ignore, lang, style }
function ns:GreetingText(g)
  local t = Texts(g.lang, g.style)
  local stars = math.max(1, math.min(5, g.stars))
  local myClass = ns.Clean((select(2, UnitClass("player"))))
  local parts = { (ICON[stars] or "") .. Pick(t.OPENER[stars]):format(g.name or "du"), Core(t, stars, g) }
  if t.RATED[stars] then parts[#parts + 1] = Pick(t.RATED[stars]) end
  if stars == 1 and g.ignore then
    parts[#parts + 1] = Pick(t.IGNORE_LINE)
  elseif stars >= 4 and myClass and t.CLASS_CLOSER[myClass] and math.random(3) == 1 then
    parts[#parts + 1] = Pick(t.CLASS_CLOSER[myClass])
  else
    parts[#parts + 1] = Pick(t.CLOSER[stars])
  end
  local msg = table.concat(parts, " ")
  if #msg > MAX_LEN then msg = parts[1] .. " " .. parts[#parts] end
  return msg
end

-- Wiedersehens-Gruß (Wiedersehen.lua) in der Sprache des Spielers
function ns:ReunionText(name, lang, style)
  return Pick(Texts(lang, style).REUNION):format(name or "")
end

-- Rabenschlag ---------------------------------------------------------------------------------------
local function InInstance()
  local inInstance = IsInInstance and IsInInstance()
  return inInstance and true or false
end

local function AlreadyGreeted(p, gs)
  local last = p.greet
  if not last then return false end
  if gs and last.gs == gs then return true end
  return time() - (last.t or 0) < ns.MERGE_SECONDS
end

local gen = 0
-- Aus ns:Rate: Brief für p vormerken (immer der neueste Stand der Bewertung e)
function ns:QueueGreeting(p, e)
  if ns.demo then return end -- Beispieldaten: nie flüstern
  if not (ns:Opt("greetWhisper") or ns:Opt("ignoreOneStar")) then return end
  if not (p and p.name and e and e.stars) then return end
  local sess = ns:SessionOf(p)
  local member = sess and (sess.members[p.guid] or sess.members[p.name])
  if member and member.circle then return end -- Gilde und Freunde bekommen keinen Brief
  if AlreadyGreeted(p, sess and sess.id or e.gs) then return end
  ns.outbox[p.id] = { p = p, e = e, gs = sess and sess.id or e.gs, dungeon = sess and sess.instance,
                      raid = sess and sess.raid,
                      role = (sess and (sess.members[p.guid] or sess.members[p.name]) or {}).role or e.role }
  gen = gen + 1
  local mine = gen
  C_Timer.After(DEBOUNCE, function() if mine == gen then ns:FlushGreetings() end end)
end

local function Send(msg, target)
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not send then return false end
  return pcall(send, msg, "WHISPER", nil, target)
end

-- Für andere Module (Wiedersehen): ein Flüstern senden, true bei Erfolg
function ns:Whisper(msg, target)
  return Send(msg, target) and true or false
end

local function Ignore(target)
  local fl = C_FriendList
  local add = (fl and fl.AddIgnore) or AddIgnore
  if not add then return false end
  if fl and fl.IsIgnored and fl.IsIgnored(target) then return true end
  return pcall(add, target)
end

local function Pending()
  local n = 0
  for _ in pairs(ns.outbox) do n = n + 1 end
  return n
end

-- Briefe losschicken; in Instanz oder Kampf später
function ns:FlushGreetings()
  local n = Pending()
  if n == 0 then return 0 end
  if InInstance() then
    if not ns.ravenWaiting then
      ns.ravenWaiting = true
      ns:Print(n == 1 and L["Your raven waits until you leave the instance (1 letter)."]
        or L["Your raven waits until you leave the instance (%d letters)."]:format(n))
    end
    return 0
  end
  if InCombatLockdown and InCombatLockdown() then ns.flushAfterCombat = true return 0 end
  ns.ravenWaiting = nil
  local sent, names, ignored = 0, {}, {}
  for id, g in pairs(ns.outbox) do
    ns.outbox[id] = nil
    local p, e = g.p, g.e
    local stars = e.stars
    local target = p.name
    if stars and ns.db.players[p.id] and not AlreadyGreeted(p, g.gs) then
      local ignore = stars == 1 and ns:Opt("ignoreOneStar")
      local wanted = stars == 5 or stars == 1 or ns:Opt("greetMid")
      if ns:Opt("greetWhisper") and wanted and not g.raid then -- im Raid nie von selbst flüstern
        local s = ns:Summary(p)
        local msg = ns:GreetingText({ name = target:match("^[^%-]+"), stars = stars, role = g.role or e.role, class = p.class,
                                      tags = e.tags or s.tags, dungeon = g.dungeon, ignore = ignore, lang = ns.Lang(p) })
        if Send(msg, target) then
          sent = sent + 1
          names[#names + 1] = ns.ShortName(target)
        else
          ns:Print(L["Letter to %s could not be sent."]:format(ns.ShortName(target)))
        end
      end
      p.greet = { t = time(), gs = g.gs, stars = stars }
      if ignore then
        -- nach dem Flüstern, damit der Brief noch rausgeht
        C_Timer.After(1, function()
          if Ignore(target) then ns:Print(L["%s is now on your ignore list."]:format(ns.ShortName(target))) end
        end)
        ignored[#ignored + 1] = target
      end
    end
  end
  if sent > 0 then
    ns:Print(sent == 1 and L["Your raven is on its way: 1 letter (%s)."]:format(table.concat(names, ", "))
      or L["Your raven is on its way: %d letters (%s)."]:format(sent, table.concat(names, ", ")))
  end
  return sent
end

-- Wartende Briefe über /reload retten (gespeichert wird nur, wer; der Text entsteht beim Senden)
ns:On("PLAYER_LOGOUT", function()
  if not ns.db then return end
  local list = {}
  for id, g in pairs(ns.outbox) do
    list[#list + 1] = { id = id, gs = g.gs, dungeon = g.dungeon, role = g.role, t = time() }
  end
  ns.db.outbox = list[1] and list or nil
end)
ns:On("ADDON_LOADED", function(name)
  if name ~= ns.ADDON or not ns.db then return end
  local list = ns.db.outbox
  ns.db.outbox = nil
  for _, g in ipairs(type(list) == "table" and list or {}) do
    local p = ns.db.players[g.id]
    local e = p and ns:LastRating(p)
    if e and e.stars and time() - (g.t or 0) < 3 * 3600 then
      ns.outbox[g.id] = { p = p, e = e, gs = g.gs, dungeon = g.dungeon, role = g.role }
    end
  end
end)

ns:On("PLAYER_ENTERING_WORLD", function()
  if not InInstance() then C_Timer.After(3, function() ns:FlushGreetings() end) end
end)
ns:On("PLAYER_REGEN_ENABLED", function()
  if ns.flushAfterCombat then ns.flushAfterCombat = nil ns:FlushGreetings() end
end)

-- /wf gruss [de|en|fr] [rp|pro|relaxed]: ein Beispiel je Sternzahl, nur im eigenen Chat. /wf gruss leeren: wartende Briefe verwerfen.
function ns:PreviewGreetings(arg)
  local lang, style = ns:DefaultWhisperLang(), nil
  for word in (arg or ""):gmatch("%S+") do
    if ns.LANG_BY_ID[word] then lang = word end
    if ns.GREET_STYLE_TEXTS[word] or word == "relaxed" then style = word end
  end
  if arg == "leeren" or arg == "clear" then
    local n = Pending()
    wipe(ns.outbox)
    ns.ravenWaiting = nil
    ns:Print(L["%d waiting letters discarded."]:format(n))
    return
  end
  local s = ns.session or ns.lastSession
  local dungeon = s and s.instance or "Die Todesminen"
  local samples = {
    { name = "Lia", role = "HEALER", class = "PRIEST" }, { name = "Brakk", role = "TANK", class = "WARRIOR" },
    { name = "Vexa", role = "DAMAGER", class = "MAGE" }, { name = "Gorn", role = "DAMAGER", class = "HUNTER" },
    { name = "Zul", role = "TANK", class = "DRUID", ignore = ns:Opt("ignoreOneStar") },
  }
  ns:Print(ns:Opt("greetMid") and L["This is how your whispers sound (only you see this):"]
    or L["This is how your whispers sound (only you see this; only 5 and 1 star are sent):"])
  for i, g in ipairs(samples) do
    g.stars, g.dungeon, g.lang, g.style = 6 - i, dungeon, lang, style
    ns:Print(ns.Stars(g.stars, 10) .. " |cffff80ff" .. ns:GreetingText(g) .. "|r")
  end
  local n = Pending()
  if n > 0 then ns:Print(L["%d letters still waiting. /wf greet clear discards them."]:format(n)) end
end
