-- Weggefährten: Stile des Botenraben (Option greetStyle). „relaxed“ sind die Grundtexte in Gruss.lua.
--   rp  = Rollenspiel: Ihr/Euch, Abenteuer-Ton, kein Spieljargon
--   pro = ehrgeizig („Schwitzer“): GG wp, Pulls, Rotation, kurz und sachlich
-- Ein Stil ersetzt nur Anrede, Kern, Hinweis auf die Sterne, Abschied, Ignorieren und Wiedersehen. Markierungen und
-- Klassengruß kommen aus den Grundtexten. Gleiche Regeln wie dort: nichts über den Verlauf des Runs behaupten,
-- 1-2 Sterne höflich und ohne Wertung der Person, keine Sterne bei 1-3, keine Zeichen außerhalb der WoW-Schrift.
local _, ns = ...

ns.GREET_STYLES = {
  { id = "relaxed", text = "Relaxed",     tip = "Casual and friendly, like most people chat." },
  { id = "rp",      text = "Roleplay",    tip = "In character: thee and thou, adventure and fate." },
  { id = "pro",     text = "Competitive", tip = "Short and to the point: GG wp, pulls, rotation." },
}

local S = {}

S.rp = {
  de = {
    OPENER = {
      [5] = { "Seid gegrüßt, %s!", "Heil Euch, %s!", "%s, habt Dank!" },
      [4] = { "Seid gegrüßt, %s!", "Habt Dank, %s!" },
      [3] = { "Gruß Euch, %s.", "Habt Dank, %s." },
      [2] = { "Gruß Euch, %s,", "%s," },
    },
    CORE = {
      [5] = {
        TANK = { "Ihr standet wie ein Bollwerk vor uns.", "Euer Schild war unsere Mauer." },
        HEALER = { "Euer Licht hat uns geleitet.", "Eure Heilkunst ist eine wahre Gabe." },
        DAMAGER = { "Eure Angriffe waren gefürchtet.", "Ihr habt mit großer Macht zugeschlagen." },
        NONE = { "Es war mir eine Ehre, an Eurer Seite zu streiten.", "Eine würdige Gefährtenschaft." },
      },
      [4] = {
        TANK = { "Ihr habt die Front gut gehalten.", "Ein standhafter Schild, habt Dank." },
        HEALER = { "Eure Heilung war uns eine Stütze.", "Gut habt Ihr über uns gewacht." },
        DAMAGER = { "Eure Angriffe saßen gut.", "Ihr habt kräftig zugeschlagen." },
        NONE = { "Gute Gesellschaft auf dieser Reise.", "Es war mir eine Freude." },
      },
      [3] = {
        TANK = { "Habt Dank, dass Ihr vorangegangen seid." },
        HEALER = { "Habt Dank für Eure Heilung." },
        DAMAGER = { "Habt Dank für Eure Hilfe." },
        NONE = { "Habt Dank für die gemeinsame Reise.", "Eine solide Reise, habt Dank." },
      },
      [2] = {
        TANK = { "habt Dank fürs Vorangehen, das Schicksal war heute launisch." },
        HEALER = { "habt Dank für Eure Heilung, das Glück war heute nicht mit uns." },
        DAMAGER = { "die Feinde waren heute zäh, nicht wahr?" },
        NONE = { "die Reise war heute beschwerlich.", "nicht unser glücklichster Tag." },
      },
    },
    CORE_DUNGEON = {
      [5] = { "Die Reise durch %s an Eurer Seite war mir eine Ehre." },
      [4] = { "Habt Dank für die Reise durch %s." },
      [3] = { "Habt Dank für die Reise durch %s." },
      [2] = { "die Reise durch %s war heute beschwerlich." },
    },
    RATED = {
      [5] = { "In meiner Chronik tragt Ihr nun 5 Sterne.", "5 Sterne in meinem Buch der Gefährten." },
      [4] = { "4 Sterne in meiner Chronik.", "In meinem Buch der Gefährten: 4 Sterne." },
    },
    CLOSER = {
      [5] = { "Mögen sich unsere Wege wieder kreuzen!", "Bis zum nächsten Abenteuer!", "Möge das Glück mit Euch sein!" },
      [4] = { "Bis zum nächsten Abenteuer!", "Möge das Glück mit Euch sein!" },
      [3] = { "Lebt wohl!", "Gute Reise!" },
      [2] = { "Lebt wohl und viel Glück.", "Möge der nächste Weg leichter sein." },
    },
    IGNORE_LINE = { "Unsere Wege trennen sich hier. Lebt wohl!", "Hier scheiden sich unsere Pfade. Alles Gute!" },
    REUNION = { "Seid gegrüßt, %s! Das Schicksal führt uns erneut zusammen.", "%s! Welch Freude, Euch wiederzusehen.",
                "Ah, %s! Gemeinsam ziehen wir erneut los." },
  },
  en = {
    OPENER = {
      [5] = { "Well met, %s!", "Hail, %s!", "%s, my thanks!" },
      [4] = { "Well met, %s!", "My thanks, %s!" },
      [3] = { "Greetings, %s.", "My thanks, %s." },
      [2] = { "Greetings, %s,", "%s," },
    },
    CORE = {
      [5] = {
        TANK = { "You stood like a bulwark before us.", "Your shield was our wall." },
        HEALER = { "Your light guided us.", "Your healing is a true gift." },
        DAMAGER = { "Your strikes were fearsome.", "You struck with great might." },
        NONE = { "It was an honor to fight at your side.", "A worthy fellowship." },
      },
      [4] = {
        TANK = { "You held the line well.", "A steadfast shield, my thanks." },
        HEALER = { "Your healing was a great support.", "You watched over us well." },
        DAMAGER = { "Your strikes landed true.", "You struck hard, well done." },
        NONE = { "Good company on this journey.", "It was a pleasure." },
      },
      [3] = {
        TANK = { "My thanks for leading the way." },
        HEALER = { "My thanks for your healing." },
        DAMAGER = { "My thanks for your aid." },
        NONE = { "My thanks for the journey.", "A fine journey, my thanks." },
      },
      [2] = {
        TANK = { "thanks for leading the way, fate was fickle today." },
        HEALER = { "thanks for your healing, fortune was against us today." },
        DAMAGER = { "our foes were stubborn today, were they not?" },
        NONE = { "a hard road today.", "not our luckiest day." },
      },
    },
    RATED = {
      [5] = { "You now bear 5 stars in my chronicle.", "5 stars in my book of companions." },
      [4] = { "4 stars in my chronicle.", "In my book of companions: 4 stars." },
    },
    CLOSER = {
      [5] = { "May our paths cross again!", "Until the next adventure!", "May fortune favor you!" },
      [4] = { "Until the next adventure!", "May fortune favor you!" },
      [3] = { "Farewell!", "Safe travels!" },
      [2] = { "Farewell and good luck.", "May your next road be easier." },
    },
    IGNORE_LINE = { "Our paths part here. Farewell!", "Here our roads divide. All the best!" },
    REUNION = { "Well met again, %s! Fate brings us together once more.", "%s! What a joy to see you again.",
                "Ah, %s! Together we ride again." },
  },
  fr = {
    OPENER = {
      [5] = { "Salutations, %s !", "Bien le bonjour, %s !", "%s, merci à vous !" },
      [4] = { "Salutations, %s !", "Merci à vous, %s !" },
      [3] = { "Salutations, %s.", "Merci, %s." },
      [2] = { "Salutations, %s,", "%s," },
    },
    CORE = {
      [5] = {
        TANK = { "Vous étiez un rempart devant nous.", "Votre bouclier fut notre muraille." },
        HEALER = { "Votre lumière nous a guidés.", "Vos soins sont un vrai don." },
        DAMAGER = { "Vos coups étaient redoutables.", "Vous avez frappé avec force." },
        NONE = { "Ce fut un honneur de combattre à vos côtés.", "Une compagnie digne de ce nom." },
      },
      [4] = {
        TANK = { "Vous avez bien tenu la ligne.", "Un bouclier solide, merci." },
        HEALER = { "Vos soins nous ont bien soutenus.", "Vous avez bien veillé sur nous." },
        DAMAGER = { "Vos coups ont fait mouche.", "Vous avez frappé fort, bravo." },
        NONE = { "Bonne compagnie pour ce voyage.", "Ce fut un plaisir." },
      },
      [3] = {
        TANK = { "Merci d'avoir ouvert la voie." },
        HEALER = { "Merci pour vos soins." },
        DAMAGER = { "Merci pour votre aide." },
        NONE = { "Merci pour ce voyage.", "Un bon voyage, merci." },
      },
      [2] = {
        TANK = { "merci d'avoir ouvert la voie, le destin était capricieux aujourd'hui." },
        HEALER = { "merci pour vos soins, la chance n'était pas avec nous." },
        DAMAGER = { "nos ennemis étaient coriaces aujourd'hui, n'est-ce pas ?" },
        NONE = { "la route fut rude aujourd'hui.", "pas notre jour le plus chanceux." },
      },
    },
    RATED = {
      [5] = { "Vous portez désormais 5 étoiles dans ma chronique.", "5 étoiles dans mon livre des compagnons." },
      [4] = { "4 étoiles dans ma chronique." },
    },
    CLOSER = {
      [5] = { "Que nos chemins se croisent à nouveau !", "À la prochaine aventure !", "Que la fortune vous sourie !" },
      [4] = { "À la prochaine aventure !", "Que la fortune vous sourie !" },
      [3] = { "Adieu !", "Bon voyage !" },
      [2] = { "Adieu et bonne chance.", "Que votre prochaine route soit plus douce." },
    },
    IGNORE_LINE = { "Nos chemins se séparent ici. Adieu !", "Ici nos routes divergent. Bonne chance !" },
    REUNION = { "Salutations, %s ! Le destin nous réunit encore.", "%s ! Quelle joie de vous revoir.",
                "Ah, %s ! Repartons ensemble." },
  },
}

S.pro = {
  de = {
    OPENER = {
      [5] = { "GG %s!", "%s, GG wp!", "Stark, %s!" },
      [4] = { "GG %s!", "GG wp %s!" },
      [3] = { "GG %s.", "%s, gg." },
      [2] = { "%s,", "GG %s," },
    },
    CORE = {
      [5] = {
        TANK = { "Pulls on point, Cooldowns sauber.", "Saubere Routen, starkes Tempo." },
        HEALER = { "Heals on point, absolut stabil.", "Starkes Mana-Management, Respekt." },
        DAMAGER = { "Dein Schaden war on point.", "Starke Rotation, Respekt.", "Krasse Zahlen, wp." },
        NONE = { "Starke Leistung, wp.", "Echt sauber gespielt." },
      },
      [4] = {
        TANK = { "Gute Pulls, solide Cooldowns.", "Sauber getankt, wp." },
        HEALER = { "Gute Heals, wp.", "Solide geheilt." },
        DAMAGER = { "Guter Schaden, wp.", "Solide Rotation." },
        NONE = { "Solide gespielt, wp.", "Gut mitgezogen." },
      },
      [3] = {
        TANK = { "Danke fürs Tanken." },
        HEALER = { "Danke für die Heals." },
        DAMAGER = { "Danke fürs Mitspielen." },
        NONE = { "Danke für den Run.", "Danke, gg." },
      },
      [2] = {
        TANK = { "danke fürs Tanken, nächstes Mal holen wir alle mehr raus." },
        HEALER = { "danke fürs Heilen, da ist bei uns allen noch Luft nach oben." },
        DAMAGER = { "beim nächsten Mal geht bei uns allen mehr." },
        NONE = { "war heute nicht unser Run.", "nächstes Mal holen wir mehr raus." },
      },
    },
    CORE_DUNGEON = {
      [5] = { "Danke für den Run durch %s, starke Leistung." },
      [4] = { "Danke für den Run durch %s, wp." },
      [3] = { "Danke für den Run durch %s." },
      [2] = { "der Run durch %s war heute nicht unserer." },
    },
    RATED = {
      [5] = { "5 Sterne von mir.", "Volle 5 Sterne, wp." },
      [4] = { "4 Sterne von mir." },
    },
    CLOSER = {
      [5] = { "Add mich gern für den nächsten Run.", "Jederzeit wieder, gern auch schwerer.", "Gerne wieder!" },
      [4] = { "Gerne wieder.", "Bis zum nächsten Run." },
      [3] = { "Bis dann.", "gg" },
      [2] = { "Viel Erfolg weiterhin.", "Beim nächsten Mal klappt's." },
    },
    IGNORE_LINE = { "Passt glaub ich nicht so. Viel Erfolg!", "Unsere Wege trennen sich hier. gl!" },
    REUNION = { "%s! Wieder zusammen, jetzt wird gepusht.", "Yo %s, das Team von letztem Mal. Auf geht's.",
                "GG %s, schon wieder! Let's go." },
  },
  en = {
    OPENER = {
      [5] = { "GG %s!", "%s, gg wp!", "Huge, %s!" },
      [4] = { "GG %s!", "gg wp %s!" },
      [3] = { "GG %s.", "%s, gg." },
      [2] = { "%s,", "GG %s," },
    },
    CORE = {
      [5] = {
        TANK = { "Pulls on point, clean cooldowns.", "Clean routes, great pace." },
        HEALER = { "Heals on point, rock solid.", "Great mana management, respect." },
        DAMAGER = { "Your damage was on point.", "Strong rotation, respect.", "Huge numbers, wp." },
        NONE = { "Strong performance, wp.", "Really clean play." },
      },
      [4] = {
        TANK = { "Good pulls, solid cooldowns.", "Clean tanking, wp." },
        HEALER = { "Good heals, wp.", "Solid healing." },
        DAMAGER = { "Good damage, wp.", "Solid rotation." },
        NONE = { "Solid play, wp.", "Good pace from you." },
      },
      [3] = {
        TANK = { "Thanks for tanking." },
        HEALER = { "Thanks for the heals." },
        DAMAGER = { "Thanks for joining." },
        NONE = { "Thanks for the run.", "Thanks, gg." },
      },
      [2] = {
        TANK = { "thanks for tanking, we can all squeeze out more next time." },
        HEALER = { "thanks for healing, room to improve for all of us." },
        DAMAGER = { "more in the tank next time, for all of us." },
        NONE = { "not our run today.", "we'll get more out of it next time." },
      },
    },
    RATED = {
      [5] = { "5 stars from me.", "Full 5 stars, wp." },
      [4] = { "4 stars from me." },
    },
    CLOSER = {
      [5] = { "Add me for the next run.", "Anytime again, harder ones too.", "Happy to go again!" },
      [4] = { "Happy to go again.", "See you next run." },
      [3] = { "Cya.", "gg" },
      [2] = { "Good luck out there.", "Next time it'll click." },
    },
    IGNORE_LINE = { "Not a great fit, I think. gl!", "Our paths split here. gl!" },
    REUNION = { "%s! Together again, time to push.", "Yo %s, the team from last time. Let's go.", "GG %s, again! Let's go." },
  },
  fr = {
    OPENER = {
      [5] = { "GG %s !", "%s, gg wp !", "Énorme, %s !" },
      [4] = { "GG %s !", "gg wp %s !" },
      [3] = { "GG %s.", "%s, gg." },
      [2] = { "%s,", "GG %s," },
    },
    CORE = {
      [5] = {
        TANK = { "Pulls carrés, cooldowns propres.", "Routes propres, super rythme." },
        HEALER = { "Soins au top, solide comme un roc.", "Super gestion du mana, respect." },
        DAMAGER = { "Tes dégâts étaient au top.", "Rotation propre, respect.", "Gros chiffres, wp." },
        NONE = { "Grosse perf, wp.", "Jeu vraiment propre." },
      },
      [4] = {
        TANK = { "Bons pulls, cooldowns solides.", "Bien tanké, wp." },
        HEALER = { "Bons soins, wp.", "Soins solides." },
        DAMAGER = { "Bons dégâts, wp.", "Rotation solide." },
        NONE = { "Bien joué, wp.", "Bon rythme de ta part." },
      },
      [3] = {
        TANK = { "Merci pour le tanking." },
        HEALER = { "Merci pour les soins." },
        DAMAGER = { "Merci pour l'aide." },
        NONE = { "Merci pour le run.", "Merci, gg." },
      },
      [2] = {
        TANK = { "merci pour le tanking, on peut tous faire mieux la prochaine fois." },
        HEALER = { "merci pour les soins, on a tous de la marge." },
        DAMAGER = { "on fera mieux la prochaine fois, tous ensemble." },
        NONE = { "pas notre run aujourd'hui.", "on fera mieux la prochaine fois." },
      },
    },
    RATED = {
      [5] = { "5 étoiles de ma part.", "5 étoiles pleines, wp." },
      [4] = { "4 étoiles de ma part." },
    },
    CLOSER = {
      [5] = { "Ajoute-moi pour le prochain run.", "Quand tu veux, même plus dur.", "Avec plaisir pour la suite !" },
      [4] = { "Avec plaisir pour la suite.", "À la prochaine." },
      [3] = { "À plus.", "gg" },
      [2] = { "Bonne chance pour la suite.", "La prochaine fois ça passera." },
    },
    IGNORE_LINE = { "Je crois que ça ne colle pas. gl !", "Nos chemins se séparent ici. gl !" },
    REUNION = { "%s ! Encore ensemble, on va pousser.", "Yo %s, l'équipe de la dernière fois. C'est parti.",
                "GG %s, encore toi ! C'est parti." },
  },
}

ns.GREET_STYLE_TEXTS = S
