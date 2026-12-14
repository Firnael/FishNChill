-- Fish 'n' Chill: every word the player reads. Code asks for L["English sentence"]; a missing
-- translation falls back to that English, so nothing ever shows blank. Loaded first, so every
-- other file can take ns.L as it loads.
--
-- Adding a language: a table like `fr` below, keyed the same, listed in BY_LOCALE. Keep whole
-- sentences (never glue pieces together) and keep %s / %d in the English order: Lua's
-- string.format can't reorder them. French says "vous", as the game does.

local _, ns = ...

local L = setmetatable({}, { __index = function(_, english) return english end })
ns.L = L

local locale = GetLocale and GetLocale() or "enUS"

-- How History writes a session's start (ns.SessionDate): "Oct 21, 2:17 AM" by default.
local DATE_STYLES = {
    default = { dayFirst = false, clock24 = false },
    frFR = { dayFirst = true, clock24 = true },     -- "21 oct. à 14:17"
}
ns.DATE_STYLE = DATE_STYLES[locale] or DATE_STYLES.default

local fr = {}
do
    -- Bootstrap.lua
    fr["%s: no fishing key yet. Pick one in Options > %s > Fish 'n' Chill, or type /fnc."] =
        "%s : aucune touche de pêche pour l'instant. Choisissez-en une dans Options > %s > Fish 'n' Chill, ou tapez /fnc."
    fr["%s: equip a fishing pole, then press %s to fish."] =
        "%s : équipez une canne à pêche, puis appuyez sur %s pour pêcher."

    -- Options.lua
    fr["%s can't open its options during combat."] = "%s ne peut pas ouvrir ses options en combat."
    fr["With a fishing pole in hand, one key does it all: press it to cast, press it again when a fish bites, and with Auto Loot off, once more to loot. If the bobber lands out of reach, aim at it, then press."] =
        "Canne à pêche en main, une seule touche pour tout : appuyez pour lancer, appuyez encore quand ça mord et, si le butin automatique est désactivé, une dernière fois pour ramasser. Si le flotteur tombe hors de portée, visez-le, puis appuyez."
    fr["Fishing Key"] = "Touche de pêche"
    fr["Click here, then press the key you want: keyboard, mouse (middle or side buttons) or controller. Escape to cancel."] =
        "Cliquez ici, puis appuyez sur la touche voulue : clavier, souris (bouton du milieu ou latéraux) ou manette. Échap pour annuler."
    fr["Not set"] = "Aucune"
    fr["Clear"] = "Effacer"
    fr["Waiting for a key..."] = "En attente d'une touche..."
    fr["This key already does something else. Fish 'n' Chill takes it over while you hold a fishing pole."] =
        "Cette touche sert déjà à autre chose. Fish 'n' Chill la prend quand vous tenez une canne à pêche."
    fr["This key is already bound to %s. Fish 'n' Chill takes it over while you hold a fishing pole."] =
        "Cette touche est déjà assignée à %s. Fish 'n' Chill la prend quand vous tenez une canne à pêche."
    fr["Louder Splash"] = "Plouf plus fort"
    fr["Your sound effects get louder while you fish, so the splash stands out. Everything else keeps its volume."] =
        "Vos effets sonores montent pendant la pêche pour que le plouf ressorte. Le reste garde son volume."
    fr["How Much Louder"] = "Amplification"
    fr["A multiple of your own effects volume, capped at the loudest the game allows."] =
        "Un multiple de votre volume d'effets, plafonné au maximum permis par le jeu."
    fr["Mute Other Sounds"] = "Couper les autres sons"
    fr["While you fish, music, ambience, dialog and pet sounds go quiet."] =
        "Pendant la pêche, la musique, l'ambiance, les dialogues et les sons des familiers se taisent."
    fr["Sound in Background"] = "Son en arrière-plan"
    fr["While you fish, sound keeps playing even when the game isn't the active window, so you hear the splash from elsewhere."] =
        "Pendant la pêche, le son continue même quand le jeu n'est pas la fenêtre active : vous entendez le plouf d'ailleurs."
    fr["Icon Over the Bobber"] = "Icône sur le flotteur"
    fr["While you fish, an icon marks your bobber once your fishing key can reach it."] =
        "Pendant la pêche, une icône marque votre flotteur dès que votre touche de pêche peut l'atteindre."
    fr["Lure Before Casting"] = "Appât avant de lancer"
    fr["When your pole has no lure, your fishing key first puts on the one ticked in the Fishing Log's lure row; the next press casts. No lure where your skill is already enough to miss nothing."] =
        "Quand votre canne n'a pas d'appât, votre touche de pêche fixe d'abord celui coché dans la ligne d'appât du journal ; l'appui suivant lance. Aucun appât là où votre compétence suffit déjà pour ne rien rater."
    fr["Fishing Log"] = "Journal de pêche"
    fr["Opens a window while you fish with your catches, catches per hour, their value and your Fishing skill. Also /fnc log."] =
        "Ouvre une fenêtre pendant la pêche : vos prises, les prises par heure, leur valeur et votre compétence de Pêche. Aussi avec /fnc log."
    fr["Celebrate Great Catches"] = "Fêter les belles prises"
    fr["Rare or better catches, and crates or chests to open, light up the log and play a fanfare. The skill bar shines when you gain a point."] =
        "Les prises rares ou mieux, et les caisses ou coffres à ouvrir, illuminent le journal et jouent une fanfare. La barre de compétence brille quand vous gagnez un point."
    fr["Use Auctionator's Prices"] = "Utiliser les prix d'Auctionator"
    fr["With Auctionator installed, the log can price your catch with its data too, using whichever price is fresher, its own or Scan AH's."] =
        "Si Auctionator est installé, le journal peut aussi estimer vos prises avec ses données, en prenant le prix le plus récent entre le sien et celui du Scan HV."
    fr["Weapons Back When You Close the Log"] = "Rééquiper vos armes en fermant le journal"
    fr["When you close the Fishing Log, the weapons your fishing pole replaced go back on."] =
        "En fermant le journal de pêche, vous rééquipez les armes que la canne avait remplacées."
    fr["Lures in the Log"] = "Appâts dans le journal"
    fr["When your pole has no lure, the Fishing Log shows up to three lures from your bags; click one to put it on."] =
        "Quand votre canne n'a pas d'appât, le journal de pêche montre jusqu'à trois appâts de vos sacs ; cliquez sur l'un d'eux pour le fixer."
    fr["Open Fishing Log"] = "Ouvrir le journal de pêche"

    -- Cast.lua
    fr["Bobber too far for the key. Aim at it and press %s, or press %s to recast."] =
        "Flotteur trop loin pour la touche. Visez-le et appuyez sur %s, ou appuyez sur %s pour relancer."

    -- FishingLog.lua
    fr["Lure"] = "Appât"
    fr["%s left"] = "encore %s"
    fr["No lure on your fishing pole"] = "Aucun appât sur votre canne"
    fr["No lure: not needed here"] = "Aucun appât : pas besoin ici"
    fr["Your skill of %d is enough to miss nothing here (%d): your fishing key casts without one."] =
        "Votre compétence de %d suffit pour ne rien rater ici (%d) : la touche de pêche lance sans appât."
    fr["%d cast · %d%% landed"] = "%d lancer · %d %% de réussite"
    fr["%d casts · %d%% landed"] = "%d lancers · %d %% de réussite"
    fr["No prices yet: open the Auction House and press Scan AH."] =
        "Pas encore de prix : ouvrez l'hôtel des ventes et cliquez sur Scan HV."
    fr["%s per hour"] = "%s par heure"
    fr["Catches"] = "Prises"
    fr["Per hour"] = "Par heure"
    fr["Value"] = "Valeur"
    fr["Your catches will show up here once you cast."] = "Vos prises s'afficheront ici dès votre premier lancer."
    fr["Latest catch"] = "Dernière prise"
    fr["Rare catch"] = "Prise rare"
    fr["Epic catch"] = "Prise épique"
    fr["Legendary catch"] = "Prise légendaire"
    fr["Artifact catch"] = "Prise d'artefact"
    fr["Heirloom catch"] = "Prise d'héritage"
    fr["Scan AH"] = "Scan HV"
    fr["Looks up what your catch sells for at the Auction House, which must be open."] =
        "Cherche le prix de vos prises à l'hôtel des ventes, qui doit être ouvert."
    fr["History"] = "Historique"
    fr["New session"] = "Nouvelle session"
    fr["Open"] = "Ouvrir"
    fr["Fishing"] = "Pêche"
    fr["The skill this zone asks for isn't known."] = "La compétence demandée par cette zone n'est pas connue."
    fr["This zone's level is an estimate, from what players catch there."] =
        "Le niveau de cette zone est une estimation, d'après les prises des joueurs."
    fr["Skill to miss nothing"] = "Compétence pour ne rien rater"
    fr["Your skill"] = "Votre compétence"
    fr["Casts that land"] = "Lancers réussis"
    fr["Holds %s, from %d opened."] = "Contenu : %s, sur %d ouvert."
    fr["Holds %s on average, from %d opened."] = "Contenu : %s en moyenne, sur %d ouverts."
    fr["Fishing settings"] = "Réglages de pêche"
    fr["Fishing History"] = "Historique de pêche"
    fr["%d catch"] = "%d prise"
    fr["%d catches"] = "%d prises"
    fr[" · Fishing +%d"] = " · Pêche +%d"
    fr["The Fishing Log stays closed until your next session. /fnc log brings it back."] =
        "Le journal de pêche reste fermé jusqu'à votre prochaine session. /fnc log le rouvre."

    -- Lure.lua
    fr["Click to put it on your fishing pole."] = "Cliquez pour le fixer sur votre canne."
    fr["Your fishing key puts this one on."] = "C'est celui que votre touche de pêche fixe."
    fr["Click a lure at the right of this row to put it on."] = "Cliquez sur un appât à droite de cette ligne pour le fixer."
    fr["You have no lures in your bags."] = "Vous n'avez aucun appât dans vos sacs."
    fr["None in your bags"] = "Aucun dans vos sacs"
    fr["Lure on your pole: %s left."] = "Appât sur votre canne : encore %s."

    -- Format.lua, LogWindow.lua
    fr["just now"] = "à l'instant"
    fr["%d min ago"] = "il y a %d min"
    fr["%d h ago"] = "il y a %d h"
    fr["%s, %s"] = "%s à %s"   -- a date in History: the day, the time
    fr["Jan"] = "janv."
    fr["Feb"] = "févr."
    fr["Mar"] = "mars"
    fr["Apr"] = "avr."
    fr["May"] = "mai"
    fr["Jun"] = "juin"
    fr["Jul"] = "juil."
    fr["Aug"] = "août"
    fr["Sep"] = "sept."
    fr["Oct"] = "oct."
    fr["Nov"] = "nov."
    fr["Dec"] = "déc."
    fr["under a minute"] = "moins d'une minute"
    fr["%d of %d items looked up. Leave the Auction House open."] =
        "%d objets sur %d consultés. Laissez l'hôtel des ventes ouvert."
    fr["Click to stop."] = "Cliquez pour arrêter."
    fr["Finished sessions are listed here."] = "Les sessions terminées s'affichent ici."
    fr["1 session"] = "1 session"
    fr["%d sessions"] = "%d sessions"
    fr["+%d this session"] = "+%d cette session"
    fr["Maxed"] = "Max"
    fr["+%d more"] = "+%d autres"

    -- AHScan.lua, FullScan.lua, Prices.lua
    fr["1 price updated."] = "1 prix mis à jour."
    fr["%d prices updated."] = "%d prix mis à jour."
    fr["1 isn't on sale at the moment."] = "1 n'est pas en vente en ce moment."
    fr["%d aren't on sale at the moment."] = "%d ne sont pas en vente en ce moment."
    fr["1 item got no answer; scan again to retry it."] = "1 objet sans réponse ; relancez le scan pour le retenter."
    fr["%d items got no answer; scan again to retry them."] = "%d objets sans réponse ; relancez le scan pour les retenter."
    fr["Scan stopped: the Auction House closed."] = "Scan arrêté : l'hôtel des ventes a fermé."
    fr["Scan stopped."] = "Scan arrêté."
    fr["Scan finished."] = "Scan terminé."
    fr["The Auction House needs to be open."] = "L'hôtel des ventes doit être ouvert."
    fr["Your log is empty, so there's nothing to price."] = "Votre journal est vide : rien à estimer."
    fr["Looking up %d items at the Auction House..."] = "Recherche de %d objets à l'hôtel des ventes..."
    fr["%d on sale at the Auction House, median %s."] = "%d en vente à l'hôtel des ventes, médiane %s."
    fr["At least %d on sale at the Auction House."] = "Au moins %d en vente à l'hôtel des ventes."
    fr["Another addon's full Auction House scan gave 1 new price."] =
        "Le scan complet d'un autre addon a donné 1 nouveau prix."
    fr["Another addon's full Auction House scan gave %d new prices."] =
        "Le scan complet d'un autre addon a donné %d nouveaux prix."
    fr["Another addon's full Auction House scan is being read; try again in a moment."] =
        "Lecture du scan complet d'un autre addon en cours ; réessayez dans un instant."
end

local BY_LOCALE = { frFR = fr }
for english, text in pairs(BY_LOCALE[locale] or {}) do rawset(L, english, text) end
