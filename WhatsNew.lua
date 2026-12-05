-- Fenêtre des nouveautés : ouverte une fois, à la connexion qui suit une mise à jour
-- (PanoramaDB.newsSeen), jamais au premier lancement. NEWS_VERSION change seulement quand le
-- contenu change : une version sans nouveauté à montrer ne rouvre pas la fenêtre.
-- Titres et textes repris des libellés et infobulles des réglages, déjà traduits.
local _, NS = ...
local L = NS.L

local NEWS_VERSION = "1.10.0"
-- Curseurs qui vont plus loin depuis NEWS_VERSION : libellé et nouveau maximum.
local RAISED_LIMITS = { groundEffectDist = true, horizonStart = true, shadowTextureSize = true, HDRFactor = true }

local function Blocks()
    local blocks = {
        { "h1", L.NEWS_TITLE:format(NEWS_VERSION) },
        { "h2", L.USER_PRESETS }, { "p", L.USER_PRESETS_TIP },
        { "h2", L.test_cameraOverShoulder }, { "p", L.test_cameraOverShoulder_tip },
        { "h2", L.NEWS_SLIDER_LIMITS },
    }
    for _, setting in ipairs(NS.settings) do
        if setting.cvar and RAISED_LIMITS[setting.cvar] and NS.Exists(setting) then
            local max = setting.max or setting.choices[#setting.choices]
            blocks[#blocks + 1] = { "row", L[setting.cvar], tostring(max) }
        end
    end
    return blocks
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
