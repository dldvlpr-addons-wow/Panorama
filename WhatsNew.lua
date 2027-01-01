-- Fenêtre des nouveautés : ouverte une fois, à la connexion qui suit une mise à jour
-- (PanoramaDB.newsSeen), jamais au premier lancement. NEWS_VERSION change seulement quand le
-- contenu change : une version sans nouveauté à montrer ne rouvre pas la fenêtre.
-- Titres et textes repris des libellés et infobulles des réglages, déjà traduits.
local _, NS = ...
local L = NS.L

local NEWS_VERSION = "1.12.0"

local function Blocks()
    return {
        { "h1", L.NEWS_TITLE:format(NEWS_VERSION) },
        { "h2", L.MEASURE_OPEN }, { "p", L.MEASURE_OPEN_TIP },
        { "h2", L.NEWS_CAMERA }, { "p", L.NEWS_CAMERA_TEXT }, { "p", L.CAMERA_ORBIT_TIP }, { "p", L.CAMERA_HIDEPLAYER_TIP },
        { "h2", L.CAMERA_WINDOW }, { "p", L.CAMERA_WINDOW_TIP }, { "p", L.NEWS_CAMERA_WINDOW_TEXT },
        { "h2", L.NEWS_ORDER }, { "p", L.NEWS_ORDER_TEXT },
    }
end

-- Appelée à PLAYER_LOGIN. `firstRun` : aucun réglage enregistré, rien de nouveau pour ce joueur.
function NS.ShowNewsOnce(firstRun)
    if NS.db.newsSeen == NEWS_VERSION then return end
    if not firstRun then
        local window, contentHeight = NS.BuildTextWindow("PanoramaNewsFrame", Blocks())
        -- Fenêtre à la taille du texte (titre 32, marge du bas 12), 640 au plus.
        window:SetHeight(math.min(640, contentHeight + 50))
    end
    -- Marquée vue après la construction : une erreur Lua laisse la fenêtre à remontrer.
    NS.db.newsSeen = NEWS_VERSION
end
