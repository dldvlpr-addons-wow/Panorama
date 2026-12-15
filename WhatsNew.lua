-- Fenêtre des nouveautés : ouverte une fois, à la connexion qui suit une mise à jour
-- (PanoramaDB.newsSeen), jamais au premier lancement. NEWS_VERSION change seulement quand le
-- contenu change : une version sans nouveauté à montrer ne rouvre pas la fenêtre.
-- Titres et textes repris des libellés et infobulles des réglages, déjà traduits.
local _, NS = ...
local L = NS.L

local NEWS_VERSION = "1.11.0"
-- Réglages experts ajoutés depuis la version précédente : listés par leur libellé s'ils existent
-- sur ce client (deux sont cachés quand le matériel ne les gère pas).
local NEW_SETTINGS = { "graphicsComputeEffects", "graphicsLightMode", "graphicsSpellDensity", "particleDensity",
                       "shadowMode", "shadowNumCascades", "componentTexLoadLimit", "componentTexCacheSize",
                       "componentCompress", "bodyQuota", "M2UseThreads" }

local function Blocks()
    local blocks = {
        { "h1", L.NEWS_TITLE:format(NEWS_VERSION) },
        { "h2", L.AMBIANCE_GROUP_REST }, { "p", L.NEWS_INN_CITY },
        { "h2", L.NEWS_SUBZONES }, { "p", L.AMBIANCE_SUBZONE_TIP },
        { "h2", L.tintDawn .. " · " .. L.tintGolden }, { "p", L.tintDawn_tip }, { "p", L.tintGolden_tip },
        { "h2", L.tintDrift }, { "p", L.tintDrift_tip },
        { "h2", L.zoneBars }, { "p", L.zoneBars_tip }, { "p", L.NEWS_BARS_SLIDE },
        { "h2", L.NEWS_EXPERTS },
    }
    local wanted = {}
    for _, cvar in ipairs(NEW_SETTINGS) do wanted[cvar] = true end
    for _, setting in ipairs(NS.settings) do
        if setting.cvar and wanted[setting.cvar] and NS.Exists(setting) then
            blocks[#blocks + 1] = { "li", setting.label or L[setting.cvar], "•" }
        end
    end
    local rest = {
        { "h2", L.NEWS_FPS_COST }, { "p", L.NEWS_FPS_COST_TEXT },
        { "h2", L.OPT_FPS_COUNTER }, { "p", L.OPT_FPS_COUNTER_TIP },
        { "h2", L.FIRST_LAUNCH_TITLE }, { "p", L.FIRST_LAUNCH_OPEN_TIP },
        { "h2", L.NEWS_GAMEPAD }, { "p", L.NEWS_GAMEPAD_TEXT },
    }
    for _, block in ipairs(rest) do blocks[#blocks + 1] = block end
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
