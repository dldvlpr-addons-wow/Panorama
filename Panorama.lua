-- Panorama : liste des réglages, sauvegarde et écriture des CVars.
-- Le panneau d'options est dans Options.lua.
local addonName, NS = ...

-- Langue de Panorama : NS.language, celle du client jusqu'à ADDON_LOADED, qui lit PanoramaDB.locale.
-- enUS pour toute clé non traduite. Les traductions sont dans Locale/.
NS.language = GetLocale()
local L = setmetatable({}, { __index = function(_, key)
    local locale = NS.locales[NS.language]
    return locale and locale[key] or NS.locales.enUS[key]
end })
NS.L = L

-- Une ligne sans `cvar` est un titre de section ou un sous-titre. Libellé et bulle d'aide : L[cvar] et L[cvar .. "_tip"].
-- `title`, `menu`, `names` et les `label` de NS.presets sont des clés de locale (voir Localize).
-- Les bornes min/max sont celles du curseur du panneau. Une valeur posée hors bornes par
-- /console est gardée et réappliquée telle quelle.
-- Une CVar inconnue du client est ignorée : ni affichée, ni écrite.
-- Bornes de groundEffectDist (500), horizonStart (8000), shadowTextureSize (4096), HDRFactor (10) :
-- valeurs acceptées et relues en jeu (2026-12-03) ; au-delà, non relevé.
-- `levels` : valeurs des préréglages, dans l'ordre de NS.presets. Sans `levels`, un préréglage
-- ne touche pas au réglage (caméra, souris, confort).
-- Bas, Moyen, Élevé : valeurs écrites par les niveaux Bas, Moyen, Élevé du menu Graphismes
-- (relevé en jeu 2026-11-14), pour les CVars présentes sur Forever ; celles absentes du client
-- (horizonfarclip, detailDoodleDensity, shadowLevel, SSFX, gxMultisample) gardent des valeurs
-- estimées. Extra : Élevé, et farclip 7000.
-- `tab` (titre de section) : onglet de la fenêtre, parmi NS.tabs. `subtitle` : sous-titre dans une
-- section (clé de locale), sans repli. `requires` : réglage grisé tant que la CVar nommée est coupée
-- (false ou 0).
-- `basic` : ligne montrée en mode simple (sélecteur Simple / Avancé de l'en-tête).
-- `menu` : option du jeu qui écrit aussi la CVar (relevé dans le source 1.60.1.70862, ticket #12).
-- Le menu natif ne relit pas les CVars : après Panorama, il peut afficher un autre niveau.
NS.settings = {
    { title = "SECTION_VIEW", tab = "image" },
    { cvar = "farclip", basic = true, menu = "MENU_VIEW_DISTANCE", min = 185, max = 10000, step = 5, default = 1300, levels = { 400, 800, 2600, 7000 } },
    { cvar = "horizonfarclip", menu = "MENU_VIEW_DISTANCE", min = 1000, max = 5000, step = 8, default = 2112, levels = { 1304, 1704, 2112, 5000 } },

    { title = "SECTION_VEGETATION", tab = "image" },
    { cvar = "detailDoodleDensity", menu = "MENU_ENVIRONMENT", min = 0, max = 100, step = 1, default = 100, levels = { 25, 50, 75, 100 } },
    { cvar = "groundEffectDensity", menu = "MENU_GROUND_CLUTTER", min = 16, max = 256, step = 8, default = 256, levels = { 32, 96, 256, 256 } },
    { cvar = "groundEffectDist", menu = "MENU_GROUND_CLUTTER", min = 0, max = 500, step = 5, default = 140, levels = { 40, 80, 300, 300 } },

    { title = "SECTION_SHADOWS", tab = "image" },
    { cvar = "shadowLevel", basic = true, menu = "MENU_SHADOWS", min = 0, max = 2, step = 1, default = 2, levels = { 0, 1, 2, 2 } },
    { cvar = "shadowSoft", menu = "MENU_SHADOWS", default = true, levels = { false, false, true, true } },
    { cvar = "shadowTextureSize", menu = "MENU_SHADOWS", choices = { 1024, 2048, 4096 }, default = 2048, levels = { 1024, 1024, 2048, 2048 } },
    { cvar = "SSAO", basic = true, menu = "MENU_SSAO", min = 0, max = 3, step = 1, default = 3, levels = { 0, 1, 3, 3 } },
    { cvar = "SSFX", default = true, levels = { false, true, true, true } },
    { cvar = "sunShafts", min = 0, max = 2, step = 1, default = 2, levels = { 0, 1, 2, 2 } },
    -- Menu natif, sans redémarrage (source 1.60.1.70862) : graphicsComputeEffects 0-4 ; graphicsLightMode
    -- 0-3, montré seulement si le client le prend en charge (`supported` : fonction de C_VideoOptions).
    { cvar = "graphicsComputeEffects", menu = "MENU_COMPUTE_EFFECTS", advanced = true, min = 0, max = 4, step = 1, default = 3 },
    { cvar = "graphicsLightMode", menu = "MENU_LIGHTING", supported = "IsSecondaryLightingSupported", advanced = true,
      min = 0, max = 3, step = 1, default = 2 },

    { title = "SECTION_ENVIRONMENT", tab = "image" },
    -- waterDetail 3 fait planter le client à l'entrée des Ruines de Lordaeron (signalé par un joueur) :
    -- plafond 2, imposé même à une valeur sauvegardée ou posée par /console (`hardMax`).
    { cvar = "waterDetail", basic = true, menu = "MENU_LIQUID", min = 0, max = 2, hardMax = true, step = 1, default = 2, levels = { 0, 1, 2, 2 } },
    { cvar = "skyCloudLod", min = 0, max = 3, step = 1, default = 3, levels = { 0, 1, 3, 3 } },
    { cvar = "WeatherDensity", min = 0, max = 3, step = 1, default = 3, levels = { 0, 1, 3, 3 } },
    { cvar = "volumeFog", default = false, levels = { false, false, true, true } },
    -- Défaut 3 relevé en jeu (1.60.1.70790). La CVar accepte 0-4 ; plafond 3 à la demande, imposé
    -- (`hardMax`) : le jeu la repasse parfois à 4, que le curseur ne sait pas afficher.
    { cvar = "volumeFogLevel", requires = "volumeFog", min = 0, max = 3, hardMax = true, step = 1, default = 3, levels = { 0, 1, 3, 3 } },
    -- Le menu natif demande de relancer le client (ClientRestart, Graphics.lua:1427, 1.60.1.70862).
    { cvar = "physicsLevel", menu = "MENU_PHYSICS", restart = "client", min = 0, max = 2, step = 1, default = 2, levels = { 0, 1, 2, 2 } },

    { title = "SECTION_EFFECTS", tab = "image" },
    { cvar = "ffxDeath", default = false },
    { cvar = "violenceLevel", min = 0, max = 5, step = 1, default = 5 },
    { cvar = "ProjectedTextures", menu = "MENU_PROJECTED", default = true, levels = { false, true, true, true } },
    -- spellClutter : écrit par aucun menu du jeu (source 1.60.1.70862). Le menu Densité des sorts écrit
    -- graphicsSpellDensity, montré juste après quand le client le prend en charge.
    { cvar = "spellClutter", default = false, levels = { true, false, false, false } },
    { cvar = "graphicsSpellDensity", menu = "MENU_SPELL_DENSITY", supported = "IsSpellVisualDensitySystemSupported",
      advanced = true, min = 0, max = 2, step = 1, default = 1 },

    { title = "SECTION_IMAGE", tab = "image" },
    { cvar = "gxMultisample", basic = true, menu = "MENU_MSAA", restart = true, choices = { 1, 2, 4, 8 }, default = 8, levels = { 1, 1, 4, 8 } },
    { cvar = "ResampleAlwaysSharpen", default = true },
    -- Sens inverse du nom : 0 = netteté la plus forte, 2 = la plus faible (menu natif, 1.60.1.70938).
    { cvar = "ResampleSharpness", basic = true, menu = "MENU_SHARPNESS", min = 0, max = 2, step = 0.1, default = 0.5 },
    -- Bloom du rendu linéaire : seul réglage à effet visible (relevé en jeu 2026-11-21). ffxGlow et
    -- bloomEnable n'en ont pas : pas de ligne, pour ne pas laisser croire que le bloom est coupé.
    -- Curseur natif 0 à 1 par pas de 0.2 (Blizzard_SettingsDefinitions_Shared/Graphics.lua:1588).
    -- `advanced` : écrit seulement après modification, défaut du jeu borné au curseur.
    { cvar = "bloomUserMult", menu = "MENU_BLOOM", advanced = true, min = 0, max = 1, step = 0.2, default = 1 },

    { title = "SECTION_SCREEN", tab = "image" },
    -- Image du jeu entier. `place` : clé du réglage du filtre du joueur (NS.customFilterSettings) qui peut imposer sa valeur (NS.PlacePreset).
    { cvar = "Contrast", basic = true, menu = "MENU_CONTRAST", place = "contrast", advanced = true, min = 0, max = 100, step = 1, default = 50 },
    { cvar = "Brightness", basic = true, menu = "MENU_BRIGHTNESS", place = "brightness", advanced = true, min = 0, max = 100, step = 1, default = 50 },
    { cvar = "Gamma", menu = "MENU_GAMMA", place = "gamma", advanced = true, min = 0.3, max = 2.8, step = 0.1, default = 1 },

    { title = "SECTION_CAMERA", tab = "camera" },
    -- Max du curseur : relevés joueurs (/console accepte 4, et farclip 10000 gardé par le jeu). Le menu Forever
    -- borne la caméra à 2.0 (ControlsOverrides.lua) ; aucune borne Lua pour farclip.
    { cvar = "cameraDistanceMaxZoomFactor", basic = true, menu = "MENU_CAMERA", min = 1, max = 4, step = 0.1, default = 2.6 },
    -- Absente du menu Forever. `advanced` : défaut du jeu borné au curseur (NS.GameDefault).
    -- cameraZoomSpeed : lue par Blizzard_GamepadTargeting/TargetLogic.lua ; le moteur accepte 1 à 50 (relevé 1.60.1.70938).
    { cvar = "cameraZoomSpeed", advanced = true, min = 1, max = 50, step = 1, default = 20 },
    -- Caméra décalée sur le côté (vue par-dessus l'épaule) : absente des menus, défaut 0 et effet
    -- relevés en jeu (1.60.1.70790, 2026-12-03). Bloquée par CameraKeepCharacterCentered (case
    -- « mal des transports », Accessibility.lua:56-62) : coupée pendant le décalage, rendue à 0
    -- (FollowCameraOffset).
    { cvar = "test_cameraOverShoulder", advanced = true, min = -4, max = 4, step = 0.1, default = 0 },
    { cvar = "rawMouseEnable", default = true },
    -- Valeurs relevées en jeu (1.60.1.70790) : 0 auto, 1 aucun, 2 intégré, 3 Reflex, 4 Reflex + Boost, 5 XeLL.
    { cvar = "LowLatencyMode", menu = "MENU_LOW_LATENCY", min = 0, max = 5, step = 1, default = 0,
      names = { [0] = "LATENCY_AUTO", "OPT_OFF", "LATENCY_BUILTIN", "Reflex", "Reflex + Boost", "XeLL" } },
    { cvar = "screenshotQuality", min = 1, max = 10, step = 1, default = 10 },
    -- Barres de vie, taille du texte, texte de combat flottant : retirés. Une CVar touchée est
    -- réécrite à chaque connexion, par-dessus les addons d'interface qui gèrent ces réglages.

    -- HDR : absent des menus et de l'interface Blizzard Forever. Défauts relevés en jeu (2026-11-15).
    -- Sans useHDRPeakBrightness ou useHDRBrightness, HDROutput seul assombrit l'image (forum
    -- Blizzard) ; HDRFactor actif seulement sous useHDRPeakBrightness. Bornes des curseurs choisies par
    -- Panorama, celles du moteur non relevées.
    -- Onglet à part : réglages de l'écran, pas de la scène. Simple : sortie HDR et luminosité de crête.
    { title = "SECTION_HDR", tab = "hdr" },
    { cvar = "HDROutput", advanced = true, basic = true, default = false },
    { cvar = "useHDRPeakBrightness", advanced = true, basic = true, default = false },
    { cvar = "HDRPeakBrightness", requires = "useHDRPeakBrightness", advanced = true, basic = true, min = 80, max = 2000, step = 10, default = 400 },
    { cvar = "HDRFactor", requires = "useHDRPeakBrightness", advanced = true, min = 0, max = 10, step = 0.1, default = 2 },
    { cvar = "useHDRBrightness", advanced = true, default = false },
    { cvar = "HDRBrightness", requires = "useHDRBrightness", advanced = true, min = 80, max = 1000, step = 1, default = 203 },
    -- RenderFormat (précision des couleurs, 0-3) écarté : image violette ou blanche sur macOS, à
    -- toutes les valeurs (relevé en jeu 2026-12-03), non testé sous Windows.

    -- Experts : réglages rares, la plupart absents des menus du jeu (relevé dans Config.wtf et
    -- BlizzardInterfaceCode). `advanced` : défaut du jeu borné au curseur, comme plus haut.
    -- Bornes relevées en jeu (1.60.1.70938) : le moteur refuse une valeur hors bornes et garde
    -- l'ancienne. reflectionMode accepte 0 à 4, effet de 4 non vu : curseur à 3.
    -- rippleDetail max 2, particleMTDensity max 100. LOD et doodadLodScale : aucune borne moteur,
    -- maximum du curseur choisi par Panorama.
    -- Experts : repliée par défaut (Options.lua).
    { title = "SECTION_EXPERT", tab = "image" },
    -- Sous-titres par thème. Bornes de lodObjectCullSize, lodObjectFadeScale, horizonStart, groundEffectFade
    -- et DepthBasedOpacity : absentes du source UI, défauts relevés en jeu (1.60.1.70790), curseurs choisis
    -- par Panorama. particleDensity, shadowMode, component*, bodyQuota, M2UseThreads :
    -- bornes reprises de l'addon GraphicsTweaks, à relever en jeu (/detectcheck bounds), redémarrage non relevé.
    { subtitle = "SUBTITLE_DETAIL" },
    { cvar = "terrainLodDist", menu = "MENU_ENVIRONMENT", advanced = true, min = 50, max = 1000, step = 10, default = 200 },
    { cvar = "wmoLodDist", menu = "MENU_ENVIRONMENT", advanced = true, min = 50, max = 1000, step = 10, default = 250 },
    { cvar = "entityLodDist", menu = "MENU_ENVIRONMENT", advanced = true, min = 1, max = 50, step = 1, default = 5 },
    { cvar = "doodadLodScale", menu = "MENU_ENVIRONMENT", advanced = true, min = 0, max = 100, step = 5, default = 50 },
    { cvar = "lodObjectCullSize", advanced = true, min = 0, max = 100, step = 1, default = 15 },
    { cvar = "lodObjectFadeScale", advanced = true, min = 25, max = 400, step = 5, default = 100 },
    { cvar = "horizonStart", advanced = true, min = 100, max = 8000, step = 50, default = 800 },
    { subtitle = "SUBTITLE_VEGETATION" },
    { cvar = "groundEffectFade", advanced = true, min = 0, max = 310, step = 5, default = 70 },
    { subtitle = "SUBTITLE_SHADOWS" },
    { cvar = "shadowMode", advanced = true, min = 0, max = 4, step = 1, default = 0 },
    -- 0 avec des ombres actives (shadowMode 3) fait planter le client (ERROR #132, 1.60.1.71619, 2027-01-01) :
    -- minimum 1, imposé même à une valeur sauvegardée (`hardMin`).
    { cvar = "shadowNumCascades", advanced = true, min = 1, hardMin = true, max = 4, step = 1, default = 1 },
    { subtitle = "SUBTITLE_WATER" },
    { cvar = "reflectionMode", menu = "MENU_LIQUID", advanced = true, min = 0, max = 3, step = 1, default = 0 },
    { cvar = "rippleDetail", menu = "MENU_LIQUID", advanced = true, min = 0, max = 2, step = 1, default = 0 },
    { cvar = "DepthBasedOpacity", advanced = true, default = false },
    { subtitle = "SUBTITLE_PARTICLES" },
    { cvar = "particleMTDensity", menu = "MENU_PARTICLES", advanced = true, min = 10, max = 100, step = 5, default = 20 },
    { cvar = "particleDensity", advanced = true, min = 10, max = 100, step = 5, default = 100 },
    { subtitle = "SUBTITLE_CHARACTERS" },
    { cvar = "componentTexLoadLimit", advanced = true, min = 8, max = 128, step = 8, default = 16 },
    { cvar = "componentTexCacheSize", advanced = true, min = 16, max = 128, step = 16, default = 32 },
    { cvar = "componentCompress", advanced = true, default = true },
    { cvar = "bodyQuota", advanced = true, min = 10, max = 200, step = 10, default = 100 },
    { cvar = "M2UseThreads", advanced = true, default = true },
}

-- Coût estimé en images par seconde, dit dans la bulle d'aide : 1 faible, 2 moyen, 3 élevé. Ordre de
-- grandeur tiré des retours de joueurs et des addons voisins, pas d'une mesure. Réglage absent :
-- coût négligeable, ou réglage qui fait gagner des images (spellClutter coché, lodObjectCullSize monté) : rien n'est dit.
NS.fpsCost = {
    farclip = 3, horizonfarclip = 2, volumeFog = 2, volumeFogLevel = 2,
    detailDoodleDensity = 1, groundEffectDensity = 2, groundEffectDist = 2, groundEffectFade = 1,
    shadowLevel = 3, shadowSoft = 1, shadowTextureSize = 2, shadowMode = 2, shadowNumCascades = 2,
    sunShafts = 1, SSAO = 3, SSFX = 1, waterDetail = 2, reflectionMode = 2, skyCloudLod = 1,
    WeatherDensity = 1, physicsLevel = 1, gxMultisample = 3, ProjectedTextures = 1,
    terrainLodDist = 2, wmoLodDist = 2, entityLodDist = 1, doodadLodScale = 1,
    lodObjectFadeScale = 1, horizonStart = 1, particleMTDensity = 2, particleDensity = 2,
    DepthBasedOpacity = 1, graphicsComputeEffects = 3, graphicsLightMode = 3, graphicsSpellDensity = 2,
    bodyQuota = 1,
}

-- Onglets de la fenêtre, dans l'ordre. Le premier est ouvert au premier lancement.
-- Image : réglages graphiques du jeu ; HDR : sortie HDR de l'écran ; Look : filtres ;
-- Ambiance : automatismes par lieu et moment.
NS.tabs = { "image", "camera", "hdr", "ambiance", "myfilters" }

NS.presets = {
    { id = "low", label = "PRESET_LOW" },
    { id = "medium", label = "PRESET_MEDIUM" },
    { id = "high", label = "PRESET_HIGH" },
    { id = "extra", label = "PRESET_EXTRA" },
}

-- Nom de CVar en minuscules -> réglage, pour l'événement CVAR_UPDATE.
local settingsByCVar = {}
for _, setting in ipairs(NS.settings) do
    if setting.cvar then
        settingsByCVar[setting.cvar:lower()] = setting
    end
end

-- Onglet de chaque réglage (`pageTab`), celui du titre de section qui le précède.
do
    local tab
    for _, setting in ipairs(NS.settings) do
        if setting.title then tab = setting.tab elseif setting.cvar then setting.pageTab = tab end
    end
end

-- Presets du joueur (PanoramaDB.userPresets = { { name, values = { cvar = valeur } } }) : rangés
-- dans NS.presets après les presets livrés, avec `values` à la place des `levels` des réglages.
-- Ils gardent les onglets Image et Caméra, sauf les réglages à redémarrage (InUserPreset). Un réglage absent
-- de `values` (CVar absente à l'enregistrement, réglage ajouté depuis) n'est pas touché par le preset.
NS.BUILTIN_PRESETS = #NS.presets
local function InUserPreset(setting)
    return setting.cvar ~= nil and (setting.pageTab == "image" or setting.pageTab == "camera") and not setting.restart
end
-- CVars portées par un preset du joueur, depuis le chargement : tenues par le lieu comme les `levels`
-- (IsPlacePresetSetting). Jamais retirées pendant la session : un preset supprimé alors qu'un lieu
-- le tient doit encore voir ses réglages rendus au joueur.
local userPresetCVars = {}
local USER_PRESET_NAME_BYTES = 96   -- 24 caractères saisis, 4 octets au plus chacun
local USER_PRESET_MAX = 50

-- Valeur que le preset `index` donne au réglage, non validée ; nil : le preset ne le touche pas.
function NS.PresetValue(setting, index)
    local preset = NS.presets[index]
    if not preset then return nil end
    if preset.values then return preset.values[setting.cvar] end
    return setting.levels and setting.levels[index]
end

-- Nom comparé sans casse, accents latins et cyrillique compris (NS.Fold d'Options.lua, chargé après :
-- appelé seulement à l'exécution) ; repli en minuscules ASCII hors du jeu.
local function FoldName(name)
    return NS.Fold and NS.Fold(name) or name:lower()
end

-- `|` : code d'échappement du jeu, refusé dans un nom affiché.
local function ValidPresetName(name)
    return type(name) == "string" and name:find("%S") ~= nil and #name <= USER_PRESET_NAME_BYTES
        and not name:find("|", 1, true)
end

-- NS.presets reconstruit depuis db.userPresets ; le choix de preset d'un lieu (Ambiance.lua) suit
-- la liste (borne et noms).
function NS.RebuildPresets(db)
    for index = #NS.presets, NS.BUILTIN_PRESETS + 1, -1 do NS.presets[index] = nil end
    for _, user in ipairs(db.userPresets) do
        NS.presets[#NS.presets + 1] = { label = user.name, values = user.values }
        for cvar in pairs(user.values) do userPresetCVars[cvar] = true end
    end
    for _, setting in ipairs(NS.placeSettings or {}) do
        if setting.key == "preset" then
            for index in pairs(setting.names) do
                if index > NS.BUILTIN_PRESETS then setting.names[index] = nil end
            end
            for index = NS.BUILTIN_PRESETS + 1, #NS.presets do setting.names[index] = NS.presets[index].label end
            setting.max = #NS.presets
        end
    end
end

-- Presets du joueur lus dans PanoramaDB : entrée invalide, doublon de nom (casse ignorée) ou au-delà
-- de USER_PRESET_MAX oubliés ; valeur d'un réglage inconnu ou de mauvais type retirée.
-- Mots de /pano ajoutés en 1.12 (mouvement de caméra, mesure) : un preset du joueur déjà nommé ainsi
-- n'est plus joignable par /pano <nom>, il est renommé « <nom> 2 » (ou 3, 4… si pris).
local NEW_COMMAND_WORDS = { orbit = true, stop = true, hideplayer = true, camera = true, measure = true }

function NS.LoadPresets(db)
    local saved = type(db.userPresets) == "table" and db.userPresets or {}
    local kept, seen, names = {}, {}, {}
    for _, user in ipairs(saved) do
        if type(user) == "table" and type(user.name) == "string" then names[FoldName(user.name)] = true end
    end
    for _, user in ipairs(saved) do
        if type(user) == "table" and type(user.name) == "string" and NEW_COMMAND_WORDS[strtrim(user.name):lower()] then
            local number = 2
            while names[FoldName(strtrim(user.name) .. " " .. number)] do number = number + 1 end
            user.name = strtrim(user.name) .. " " .. number
            names[FoldName(user.name)] = true
        end
    end
    for _, user in ipairs(saved) do
        if type(user) == "table" and ValidPresetName(user.name) and type(user.values) == "table"
                and not seen[FoldName(user.name)] and #kept < USER_PRESET_MAX then
            local values = {}
            for cvar, value in pairs(user.values) do
                local setting = type(cvar) == "string" and settingsByCVar[cvar:lower()]
                if setting and setting.cvar == cvar and InUserPreset(setting) and type(value) == type(setting.default)
                        and (type(value) ~= "number" or value == value and math.abs(value) ~= math.huge) then
                    values[cvar] = value
                end
            end
            seen[FoldName(user.name)] = true
            kept[#kept + 1] = { name = user.name, values = values }
        end
    end
    db.userPresets = kept
    NS.RebuildPresets(db)
end

-- Les tables de réglages portent des clés de locale (titre, menu, noms de valeur, préréglages) :
-- traduites une fois à ADDON_LOADED, quand la langue choisie est connue. `idField` : cvar ou key.
local function Localize(settings, idField)
    for _, setting in ipairs(settings) do
        if setting.title then setting.titleKey, setting.title = setting.title, L[setting.title] end
        if setting.subtitle then setting.subtitle = L[setting.subtitle] end
        if setting.menu then setting.menu = L[setting.menu] end
        -- Nom sans clé de locale ("Reflex") : gardé tel quel.
        for value, key in pairs(setting.names or {}) do setting.names[value] = L[key] or key end
        local id = setting[idField]
        if id then setting.label, setting.tip = L[id], L[id .. "_tip"] end
    end
end

local function GetCVarValue(name)
    return C_CVar.GetCVar(name)
end

local function SetCVarValue(name, value)
    return C_CVar.SetCVar(name, value)
end

-- `supported` : réglage traité comme absent si le client dit ne pas le prendre en charge.
function NS.Exists(setting)
    if setting.supported then
        local check = C_VideoOptions and C_VideoOptions[setting.supported]
        if not (check and check()) then return false end
    end
    return GetCVarValue(setting.cvar) ~= nil
end

-- Valeur actuelle de la CVar, au type du réglage (booléen ou nombre), non bornée.
local function ReadCVar(setting)
    local raw = GetCVarValue(setting.cvar)
    if type(setting.default) == "boolean" then return raw ~= "0" end
    return tonumber(raw)
end

-- Valide le type d'une valeur lue dans PanoramaDB ou dans le jeu (pas de borne min/max).
-- `anyChoice` : valeur déjà portée par le jeu ou par un preset, gardée même hors `choices`.
function NS.Sanitize(setting, value, anyChoice)
    if type(setting.default) == "boolean" then
        if type(value) ~= "boolean" then return setting.default end
        return value
    end
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return setting.default end
    if setting.choices and not anyChoice then
        for _, choice in ipairs(setting.choices) do
            if choice == value then return value end
        end
        -- Valeur du jeu hors liste (/console, Config.wtf) : gardée telle quelle, aucun choix coché.
        if value == ReadCVar(setting) then return value end
        return setting.default
    end
    -- Pas de borne min/max : une valeur posée par /console au-delà du curseur est gardée.
    -- Le moteur borne lui-même ce qu'il accepte. Sauf `hardMax` et `hardMin` : valeur au-delà refusée.
    if setting.hardMax then return math.min(value, setting.max) end
    if setting.hardMin then return math.max(value, setting.min) end
    return value
end

-- Réglage oui/non : « oui » garde la valeur du jeu qui le dit déjà, sinon le niveau qu'il avait avant
-- le dernier « non », sinon le défaut du client (spellClutter "4"), sinon 1. Écrire 1 remplacerait
-- le niveau propre au jeu.
-- shortcut: niveau d'avant le « non » gardé pour la session seulement, à sauvegarder si un joueur le perd au /reload.
local onLevel = {}
local function BooleanText(cvar, on)
    local current = GetCVarValue(cvar) or "0"
    if not on then
        if current ~= "" and current ~= "0" then onLevel[cvar] = current end
        return "0"
    end
    for _, raw in ipairs({ current, onLevel[cvar] or "0", GetCVarDefault(cvar) or "0" }) do
        if raw ~= "" and raw ~= "0" then return raw end
    end
    return "1"
end

-- Une écriture, même à valeur égale, peut recharger le décor ou les shaders (gel à la connexion,
-- où tous les réglages touchés sont réécrits) : n'écrire que ce qui change.
-- Rend false si le client refuse l'écriture.
local function SameCVarValue(current, value)
    return current == value or (tonumber(current) ~= nil and tonumber(current) == tonumber(value))
end
local function WriteIfChanged(name, value)
    if SameCVarValue(GetCVarValue(name), value) then return true end
    local written = SetCVarValue(name, value)
    if written ~= nil then return written end
    -- nil : précondition non remplie côté client, écriture incertaine. La CVar relue tranche.
    return SameCVarValue(GetCVarValue(name), value)
end

-- Décalage de caméra écrit : CameraKeepCharacterCentered le bloque. Coupée tant que le décalage
-- n'est pas nul, sa valeur d'avant gardée dans PanoramaDB.keepCentered (jusqu'au décalage nul,
-- même d'une session à l'autre), puis rendue. Déjà coupée par le joueur : rien de gardé, rien rendu.
local KEEP_CENTERED = "CameraKeepCharacterCentered"
local function FollowCameraOffset(setting, value)
    if setting.cvar ~= "test_cameraOverShoulder" or GetCVarValue(KEEP_CENTERED) == nil then return end
    if (tonumber(value) or 0) ~= 0 then
        local centered = GetCVarValue(KEEP_CENTERED)
        if centered ~= "0" then
            if NS.db.keepCentered == nil then NS.db.keepCentered = centered end
            WriteIfChanged(KEEP_CENTERED, "0")
        end
    elseif NS.db.keepCentered ~= nil then
        if WriteIfChanged(KEEP_CENTERED, NS.db.keepCentered) then NS.db.keepCentered = nil end
    end
end

-- Réglages à écrire à la sortie du combat, touchés ou non (une annulation rend un réglage au jeu).
local pending = {}
-- Défaut cliqué en combat : le réglage est rendu au jeu quand l'écriture différée passe.
local returnToGame = {}
local events = CreateFrame("Frame")

-- Réglages du lieu (NS.PlacePreset d'Ambiance.lua, quel que soit le mode d'ambiance) : préréglage
-- graphique (index de NS.presets) et distance de vue, écrits dans le jeu par-dessus les réglages
-- du joueur, sans toucher NS.db.values, les réglages touchés ni l'annulation. À la sortie du
-- lieu, à la déconnexion et au /reload, les valeurs de NS.db.values sont réécrites.
-- nil : réglages du joueur. Un réglage changé dans Panorama pendant ce temps est gardé dans
-- NS.db.values et écrit à la sortie du lieu.
local placePreset, placeViewDistance
-- Contraste, luminosité, gamma imposés par le filtre du joueur appliqué (ou ouvert, en aperçu) :
-- valeur de CVar par clé `place` du réglage.
local placeImage = {}
-- Faux jusqu'à la fin du chargement, où les valeurs du jeu sont encore relues dans NS.db.values.
local placePresetReady = false

-- Pas les réglages à redémarrage : sans effet dans le lieu, ils resteraient au redémarrage suivant.
local function IsPlacePresetSetting(setting)
    return (setting.levels ~= nil or setting.place ~= nil or userPresetCVars[setting.cvar] ~= nil) and not setting.restart
end

-- Valeur imposée par le lieu pour ce réglage ; nil : réglage du joueur. La distance de vue du
-- lieu passe avant celle de son préréglage.
-- Vrai au chargement quand la session d'avant a laissé des réglages de lieu dans le jeu
-- (PanoramaDB.placePreset) : NS.ApplyPlacePreset réécrit tout, même sans changement de lieu.
local placeStale = false
-- Valeur relue après l'écriture du lieu, par CVar : le client peut l'arrondir ou la borner.
local placeHeld = {}
local writingPlace = false
-- Réglage tenu par le lieu que le joueur a changé dans le menu du jeu ou par /console : ses
-- changements suivants sont les siens, même revenus à la valeur du lieu. Jusqu'à l'écriture suivante.
local placeOverridden = {}
-- Réglage dont l'écriture de la valeur du lieu a été refusée : le jeu porte encore celle du joueur.
local placeRefused = {}
-- Écriture du lieu refusée par le client hors combat : reprise aux passes suivantes de l'ambiance
-- (chaque minute et à chaque changement de lieu), PLACE_RETRIES fois au plus par lieu.
local PLACE_RETRIES = 3
local placeRetries = 0
-- Réglages refusés à la dernière écriture, valeur du lieu ou du joueur : nommés au joueur.
local placeFailed = {}
-- Réglages du lieu posés dans le jeu (pas seulement détectés : l'écriture attend la fin du combat).
function NS.AppliedPlacePreset()
    return placePreset, placeViewDistance, placeImage.contrast, placeImage.brightness, placeImage.gamma
end

local function PlaceValue(setting)
    if setting.cvar == "farclip" and placeViewDistance then return placeViewDistance end
    -- Image du filtre du joueur appliqué d'abord, puis le preset du lieu (preset du joueur : contraste…).
    if setting.place and placeImage[setting.place] ~= nil then return placeImage[setting.place] end
    if placePreset and IsPlacePresetSetting(setting) then
        local value = NS.PresetValue(setting, placePreset)
        if value ~= nil then return NS.Sanitize(setting, value, true) end
    end
end

-- Pour la mesure (Measure.lua), qui écrit dans le jeu sans passer par les réglages du joueur.
NS.GetCVarValue, NS.ReadCVar, NS.WriteCVar = GetCVarValue, ReadCVar, WriteIfChanged
NS.SameCVarValue, NS.PlaceValue = SameCVarValue, PlaceValue

-- Écriture d'un réglage refusée hors combat (client occupé, CVar verrouillée un instant) : la valeur
-- demandée est reprise APPLY_RETRY_SECONDS plus tard, APPLY_RETRIES fois au plus par réglage, puis
-- les réglages encore refusés sont nommés au joueur. La valeur est gardée ici : NS.Change a déjà
-- recopié celle du jeu dans NS.db.values (ReadBack), qu'un réessai réussi remplace.
local APPLY_RETRIES, APPLY_RETRY_SECONDS = 3, 2
-- [setting] = { value = "…" écrite, wanted = valeur du joueur, base = CVar au refus,
--             place = valeur du lieu au refus, attempts = n,
--             states = { { state = état d'historique, wanted = valeur demandée qu'il retient }, … } }
local applyRefused, applyRetryScheduled = {}, false
-- Réglage dont la dernière écriture a été refusée, essais épuisés compris (/pano diag).
local lastRefused = {}

local function ScheduleRetry()
    if applyRetryScheduled then return end
    applyRetryScheduled = true
    C_Timer.After(APPLY_RETRY_SECONDS, function()
        applyRetryScheduled = false
        NS.RetryRefused()
    end)
end

-- Réessai abandonné : les états d'historique pris pendant l'attente retenaient la valeur demandée ;
-- ils prennent celle que le jeu garde, pour qu'Annuler ne réécrive pas une valeur refusée.
local function ForgetWanted(setting, refusal)
    for _, held in ipairs(refusal.states) do
        if NS.SameValue(setting, held.state.values[setting.cvar], held.wanted) then
            held.state.values[setting.cvar] = NS.db.values[setting.cvar]
        end
    end
end

function NS.RetryRefused()
    -- En combat, ou pendant une mesure (Measure.lua) : rien n'est tenté ni compté, reprise au prochain tour.
    if InCombatLockdown() or NS.MeasureBusy and NS.MeasureBusy() then ScheduleRetry() return end
    local exhausted = {}
    for setting, refusal in pairs(applyRefused) do
        local cvar = setting.cvar
        local place = PlaceValue(setting)
        local held = place ~= nil
        if not SameCVarValue(GetCVarValue(cvar), refusal.base) or place ~= refusal.place then
            -- Changé depuis le refus (menu du jeu, /console, lieu) : la valeur refusée est périmée.
            applyRefused[setting], lastRefused[cvar] = nil, nil
            ForgetWanted(setting, refusal)
            if returnToGame[setting] then NS.ReturnToGame(setting) end
        else
            -- Valeur du joueur posée avant l'écriture : le CVAR_UPDATE qui suit n'est pas pris
            -- pour un changement externe (historique Annuler intact).
            local previous = NS.db.values[cvar]
            if not held then NS.db.values[cvar] = refusal.wanted end
            if WriteIfChanged(cvar, refusal.value) then
                applyRefused[setting], lastRefused[cvar] = nil, nil
                FollowCameraOffset(setting, refusal.value)
                local read
                if not held then read = ReadCVar(setting) end
                if read ~= nil then NS.db.values[cvar] = NS.Sanitize(setting, read) end
                if returnToGame[setting] then NS.ReturnToGame(setting) end
            else
                if not held then NS.db.values[cvar] = previous end
                refusal.attempts = refusal.attempts + 1
                if refusal.attempts >= APPLY_RETRIES then
                    applyRefused[setting] = nil
                    ForgetWanted(setting, refusal)
                    exhausted[#exhausted + 1] = setting.label or cvar
                    -- Défaut refusé : le réglage suit quand même le jeu, à la valeur qu'il garde.
                    if returnToGame[setting] then NS.ReturnToGame(setting) end
                end
            end
        end
    end
    if next(applyRefused) ~= nil then ScheduleRetry() end
    if #exhausted > 0 then print(L.PREFIX .. L.MSG_APPLY_REFUSED:format(table.concat(exhausted, ", "))) end
    if NS.RefreshOptions then NS.RefreshOptions() end
end

function NS.Apply(setting)
    if not NS.Exists(setting) then return end
    -- Mesure en cours : arrêtée et ses valeurs rendues avant l'écriture, qui fait foi ensuite.
    if NS.MeasureYield then NS.MeasureYield() end
    -- Réglage tenu par le lieu : sa valeur reste dans le jeu, celle du joueur attend dans NS.db.values.
    local value = PlaceValue(setting)
    local held = value ~= nil
    if not held then value = NS.db.values[setting.cvar] end
    if type(value) == "boolean" then value = BooleanText(setting.cvar, value) end
    -- Certaines CVars refusent l'écriture en combat : écrites à la sortie du combat.
    if InCombatLockdown() then
        if NS.MeasureSettle then NS.MeasureSettle(setting.cvar, tostring(value)) end
        pending[setting] = true
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local wasRefused = placeRefused[setting.cvar]
    -- Avant l'écriture : son CVAR_UPDATE immédiat reconnaît la valeur du lieu.
    if held then placeOverridden[setting.cvar], placeRefused[setting.cvar] = nil, nil end
    if WriteIfChanged(setting.cvar, tostring(value)) then
        lastRefused[setting.cvar], applyRefused[setting] = nil, nil
        if NS.MeasureSettle then NS.MeasureSettle(setting.cvar) end
        FollowCameraOffset(setting, value)
        return
    end
    if NS.MeasureSettle then NS.MeasureSettle(setting.cvar, tostring(value)) end
    lastRefused[setting.cvar] = true
    placeRefused[setting.cvar] = wasRefused
    -- Nouvelle valeur refusée : tous ses essais. Les états qui retenaient la valeur d'avant restent
    -- suivis : à l'abandon, ils prendront eux aussi la valeur du jeu.
    local replaced = applyRefused[setting]
    applyRefused[setting] = { value = tostring(value), wanted = NS.db.values[setting.cvar],
        base = GetCVarValue(setting.cvar), place = PlaceValue(setting), attempts = 0,
        states = replaced and replaced.states or {} }
    ScheduleRetry()
end

-- Écrit chaque réglage couvert : valeur du lieu, sinon réglage du joueur. Rend false si le client
-- a refusé une écriture. `retry` : reprise dans le même lieu, un réglage que le joueur a changé
-- entre-temps dans le menu du jeu n'est pas réécrit.
local function WritePlaceValues(retry)
    -- Un CVAR_UPDATE reçu pendant l'écriture n'est pas un choix du joueur (IsPlacePresetValue).
    writingPlace = true
    placeFailed = {}
    local written = true
    for _, setting in ipairs(NS.settings) do
        local cvar = setting.cvar
        if IsPlacePresetSetting(setting) and NS.Exists(setting) and not (retry and placeOverridden[cvar]) then
            -- Marqué d'avance : une erreur Lua sur ce réglage le nomme aussi au joueur (essais épuisés).
            placeFailed[cvar] = true
            local held = PlaceValue(setting)
            local value = held
            if value == nil then value = NS.db.values[cvar] end
            if type(value) == "boolean" then value = BooleanText(cvar, value) end
            -- Valeur de base inconnue : CVar laissée telle quelle.
            local accepted = value == nil or WriteIfChanged(cvar, tostring(value))
            if not accepted then written = false end
            if accepted and value ~= nil then FollowCameraOffset(setting, value) end
            placeHeld[cvar] = held ~= nil and accepted and ReadCVar(setting) or nil
            placeRefused[cvar] = held ~= nil and not accepted or nil
            placeOverridden[cvar] = nil
            placeFailed[cvar] = not accepted or nil
        end
    end
    writingPlace = false
    return written
end

function NS.ApplyPlacePreset()
    if not placePresetReady or not NS.PlacePreset then return end
    -- Mesure en cours : le jeu porte des valeurs d'essai. Repris par Measure.lua dès qu'elles sont rendues.
    if NS.MeasureBusy and NS.MeasureBusy() then return end
    local index, viewDistance, contrast, brightness, gamma = NS.PlacePreset()
    local changed = index ~= placePreset or viewDistance ~= placeViewDistance or contrast ~= placeImage.contrast
        or brightness ~= placeImage.brightness or gamma ~= placeImage.gamma
    if not changed and not placeStale then return end
    -- Écriture refusée en combat : reprise à la sortie du combat.
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if changed then placeRetries = 0 end
    placeStale = false
    -- Avant l'écriture : un CVAR_UPDATE immédiat reconnaît la valeur du lieu.
    placePreset, placeViewDistance = index, viewDistance
    placeImage.contrast, placeImage.brightness, placeImage.gamma = contrast, brightness, gamma
    -- Enregistré : après un /reload ou une déconnexion en combat, les réglages du lieu restent dans
    -- le jeu et ne doivent pas être relus comme réglages du joueur (FinishLoading). 0 : sans préréglage.
    -- Posé avant l'écriture (une erreur en cours d'écriture ne le perd pas), gardé si le client
    -- refuse de rendre les réglages du joueur.
    local marker = index or ((viewDistance or contrast or brightness or gamma) and 0) or nil
    NS.db.placePreset = marker or 0
    local retry = not changed
    -- Erreur en cours d'écriture : signalée avec sa pile, puis traitée comme un refus (reprise bornée).
    local ok, written = xpcall(function() return WritePlaceValues(retry) end,
        function(message) geterrorhandler()(message) end)
    -- CVAR_UPDATE ne doit pas rester ignoré après une erreur (IsPlacePresetValue).
    writingPlace = false
    written = ok and written
    if written then NS.db.placePreset = marker end
    if not written and placeRetries < PLACE_RETRIES then
        placeRetries = placeRetries + 1
        placeStale = true
    elseif not written then
        -- Essais épuisés : le joueur sait quel réglage du jeu n'a pas suivi le lieu.
        for cvar in pairs(placeFailed) do
            local setting = settingsByCVar[cvar:lower()]
            print(L.PREFIX .. L.MSG_PLACE_REFUSED:format(setting and setting.label or cvar))
        end
    end
    -- Panneau rafraîchi par l'appelant (bouton « Par lieu ») : un seul rafraîchissement par changement.
end

-- Valeur du jeu posée par le lieu : pas un choix du joueur, NS.db.values ne la suit pas.
local function IsPlacePresetValue(setting)
    if writingPlace then return IsPlacePresetSetting(setting) end
    local value = PlaceValue(setting)
    if value == nil or placeOverridden[setting.cvar] or placeRefused[setting.cvar] then return false end
    local game = ReadCVar(setting)
    return game == value or game == placeHeld[setting.cvar]
end

-- Seuls les réglages modifiés dans Panorama sont réécrits : les autres suivent le jeu et son menu
-- Graphismes. Exception : une valeur du jeu hors de `hardMax` ou `hardMin` est toujours ramenée à la borne,
-- avant le reste : rallumer les ombres sur des cascades à 0 ferait planter le client.
-- `capOnly` : seulement ces bornes (premier lancement, réapplication coupée).
local function OutOfHardBounds(setting)
    if not (setting.hardMax or setting.hardMin) then return false end
    local value = ReadCVar(setting)
    if type(value) ~= "number" then return false end
    return (setting.hardMax and value > setting.max) or (setting.hardMin and value < setting.min) or false
end
function NS.ApplyAll(capOnly)
    for _, setting in ipairs(NS.settings) do
        if setting.cvar and OutOfHardBounds(setting) then NS.Apply(setting) end
    end
    if capOnly then return end
    for _, setting in ipairs(NS.settings) do
        if setting.cvar and NS.db.touched[setting.cvar] then NS.Apply(setting) end
    end
end

-- Défaut d'un réglage : valeur du jeu avant le premier changement dans Panorama (NS.db.origin),
-- sinon GetCVarDefault, sinon setting.default. GetCVarDefault ne donne pas les valeurs de la
-- détection du matériel : il ne sert qu'aux réglages touchés avant que l'origine soit gardée.
function NS.GameDefault(setting)
    local origin = NS.db and NS.db.origin[setting.cvar]
    if origin ~= nil then return setting.hardMin and NS.Sanitize(setting, origin) or origin end
    local raw = GetCVarDefault(setting.cvar)
    if raw == nil or raw == "" then return setting.default end
    -- Même lecture que ReadCVar : tout sauf "0" vaut vrai (spellClutter "4").
    if type(setting.default) == "boolean" then return raw ~= "0" end
    local number = tonumber(raw)
    if number and setting.advanced then return math.max(setting.min, math.min(number, setting.max)) end
    if number then return NS.Sanitize(setting, number) end
    return setting.default
end

-- Vrai pendant un préréglage ou une annulation : le panneau est rafraîchi une fois, à la fin.
local batching = false

-- Le client peut refuser ou arrondir une valeur sans erreur (rendu, matériel, CVar protégée) :
-- un changement du joueur est relu après l'écriture, pour que le panneau montre ce que le jeu
-- applique. Pas à la connexion, où un refus passager effacerait la valeur gardée.
-- Changé en combat : relu à la sortie du combat, après l'écriture différée.
local readBackAfterCombat = {}
-- Intensité météo changée : l'ambiance météo apparaît ou disparaît (Ambiance.lua), filtres reposés.
local function RefreshWeatherAmbiance(setting)
    if setting.cvar ~= "WeatherDensity" then return end
    -- Ambiance coupée : le préréglage du lieu suit quand même la météo (NS.PlacePreset).
    if NS.db.ambiance.enabled then NS.ApplyFilters() else NS.ApplyPlacePreset() end
end
-- Écart sous le demi-pas : curseur arrondi (0.30000000000000004) contre CVar relue ("0.3").
function NS.SameValue(setting, a, b)
    if type(a) ~= "number" or type(b) ~= "number" then return a == b end
    return math.abs(a - b) < (setting.step or 1) / 2
end
-- Rend true si le jeu a gardé une autre valeur que celle demandée (refus, arrondi, plafond).
-- CVar illisible : valeur demandée gardée, pas remplacée par le défaut de Panorama.
-- `wanted` relevé avant l'écriture : le CVAR_UPDATE de SetCVar a déjà recopié la valeur du jeu.
local function ReadBack(setting, wanted)
    -- Réglage tenu par le lieu : le jeu porte la valeur du lieu, pas celle que le joueur vient de choisir.
    if NS.Exists(setting) and PlaceValue(setting) == nil then
        local read = ReadCVar(setting)
        -- Écriture refusée alors que le jeu porte encore une valeur d'essai de la mesure : Measure.lua reprend
        -- la valeur demandée, aussi à la prochaine connexion.
        if read == nil or NS.db.measureHeld and NS.db.measureHeld[setting.cvar] ~= nil then
            NS.db.values[setting.cvar] = wanted
            return false
        end
        NS.db.values[setting.cvar] = NS.Sanitize(setting, read)
        return not NS.SameValue(setting, wanted, NS.db.values[setting.cvar])
    end
    return false
end
-- Valeurs ajustées par le jeu pendant un préréglage, une annulation ou /pano apply : un seul message.
local adjustedCount, lastAdjusted = 0, nil
local function ReportAdjusted(setting)
    print(L.PREFIX .. L.MSG_VALUE_ADJUSTED:format(setting.label or setting.cvar))
end
local function CountAdjusted(setting)
    adjustedCount, lastAdjusted = adjustedCount + 1, setting
end
-- Un seul réglage : nommé plutôt que compté.
local function ReportAdjustedCount()
    if adjustedCount == 1 then
        ReportAdjusted(lastAdjusted)
    elseif adjustedCount > 1 then
        print(L.PREFIX .. L.MSG_VALUES_ADJUSTED:format(adjustedCount))
    end
    adjustedCount, lastAdjusted = 0, nil
end

-- Appelé à chaque changement du joueur (panneau, préréglage, annulation) : NS.db.values est
-- déjà à jour. Le panneau relit les valeurs pour que ses contrôles suivent.
-- `previous` : valeur d'avant le changement. Réglage pas encore touché : c'est celle du jeu
-- (détection du matériel, menu Graphismes), gardée comme défaut, même quand le lieu tient le
-- réglage ou qu'une écriture attend la fin du combat (la CVar ne la porte pas alors).
function NS.Change(setting, previous)
    returnToGame[setting] = nil
    if not NS.db.touched[setting.cvar] and previous ~= nil then
        NS.db.origin[setting.cvar] = previous
    end
    NS.db.touched[setting.cvar] = true
    local wanted = NS.db.values[setting.cvar]
    NS.Apply(setting)
    if InCombatLockdown() then
        readBackAfterCombat[setting] = wanted
    elseif ReadBack(setting, wanted) then
        if batching then CountAdjusted(setting) else ReportAdjusted(setting) end
    end
    RefreshWeatherAmbiance(setting)
    if NS.RefreshOptions and not batching then NS.RefreshOptions() end
end

local function SetValue(setting, value)
    local previous = NS.db.values[setting.cvar]
    NS.db.values[setting.cvar] = value
    NS.Change(setting, previous)
end

-- Historique Annuler / Rétablir, en mémoire de session (vidé au /reload) : état d'avant chaque
-- modification du joueur (CVars et réglages touchés, filtres, ambiance, filtres du joueur).
-- NS.Checkpoint est appelé juste avant d'écrire ; une nouvelle modification vide Rétablir.
local HISTORY_SIZE = 20
local undoStack, redoStack = {}, {}

local function Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = Copy(inner) end
    return copy
end

local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do
        if not Same(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

local function Snapshot()
    local db = NS.db
    local state = { values = Copy(db.values), touched = Copy(db.touched), origin = Copy(db.origin), filters = Copy(db.filters),
                    ambiance = Copy(db.ambiance), customFilters = Copy(db.customFilters),
                    userPresets = Copy(db.userPresets), camera = Copy(db.camera),
                    hwDetect = GetCVarValue("hwDetect") }
    -- Écriture refusée en attente de réessai : l'historique retient la valeur demandée, pas celle du
    -- jeu recopiée au refus (ReadBack). Sinon le pas refusé paraît sans effet et Annuler saute au pas d'avant.
    -- Valeur du jeu changée depuis le refus (menu, /console) : le réessai sera abandonné, elle prime.
    for setting, refusal in pairs(applyRefused) do
        if refusal.place == nil and refusal.wanted ~= nil
                and SameCVarValue(GetCVarValue(setting.cvar), refusal.base) then
            state.values[setting.cvar] = Copy(refusal.wanted)
            refusal.states[#refusal.states + 1] = { state = state, wanted = refusal.wanted }
        end
    end
    -- Défaut en attente d'écriture (combat, refus) : l'état le retient rendu au jeu, Rétablir aussi.
    for setting in pairs(returnToGame) do
        state.touched[setting.cvar], state.origin[setting.cvar] = nil, nil
    end
    -- Cache des noms de donjon : ni un choix du joueur ni un pas d'historique.
    state.ambiance.instanceNames = nil
    -- Personnage masqué : état de la session, pas un réglage.
    if state.camera then state.camera.playerHidden = nil end
    return state
end

-- État au dernier point posé : Rétablir n'est vidé que si la modification qui suit change vraiment
-- quelque chose (curseur relâché sur sa valeur, préréglage déjà actif : Rétablir gardé).
local checkpointState

-- Écritures groupées : une erreur au milieu est signalée et `batching` remis quand même, sinon le
-- panneau ne se rafraîchit plus jusqu'au /reload.
local function Batch(write)
    batching, adjustedCount = true, 0
    xpcall(write, function(message) geterrorhandler()(message) end)
    batching = false
end

-- Point suivi d'une vraie modification : Rétablir vidé. Point sans effet : retiré, il ne prend
-- pas l'un des 20 pas.
local function DropStaleRedo()
    if not checkpointState then return end
    if not Same(checkpointState, Snapshot()) then
        for index = #redoStack, 1, -1 do redoStack[index] = nil end
    elseif undoStack[#undoStack] == checkpointState then
        undoStack[#undoStack] = nil
    end
    checkpointState = nil
end

function NS.Checkpoint()
    DropStaleRedo()
    checkpointState = Snapshot()
    undoStack[#undoStack + 1] = checkpointState
    if #undoStack > HISTORY_SIZE then table.remove(undoStack, 1) end
end

-- Changement fait hors de Panorama (menu du jeu, /console) : reporté dans les états de l'historique
-- qui avaient la valeur d'avant, pour qu'Annuler ne le défasse pas avec le pas annulé.
local function FollowExternalChange(setting, previous, value)
    for _, stack in ipairs({ undoStack, redoStack }) do
        for _, state in ipairs(stack) do
            if NS.SameValue(setting, state.values[setting.cvar], previous) then state.values[setting.cvar] = value end
        end
    end
end

-- Remet l'état `state` : CVars changées réécrites (relues comme un changement du joueur), puis
-- marque « touché » d'origine ; un réglage rendu au jeu le redevient.
local function Restore(state)
    local deferred = false   -- CVar rendue en combat : écrite à la sortie du combat
    local function RestoreSettings(masters)
        for _, setting in ipairs(NS.settings) do
            local cvar = setting.cvar
            local master = cvar ~= nil and cvar:find("^graphics") ~= nil
            if master ~= masters then cvar = nil end
            -- Réessai en attente d'une autre valeur que celle de l'état remis : abandonné.
            local refusal = cvar and applyRefused[setting]
            if refusal and state.values[cvar] ~= nil and not NS.SameValue(setting, state.values[cvar], refusal.wanted) then
                applyRefused[setting], lastRefused[cvar], returnToGame[setting] = nil, nil, nil
            end
            if cvar and state.values[cvar] ~= nil and NS.Exists(setting)
                    and (not NS.SameValue(setting, state.values[cvar], NS.db.values[cvar])
                         or state.touched[cvar] ~= NS.db.touched[cvar]) then
                SetValue(setting, NS.Sanitize(setting, state.values[cvar], true))
                NS.db.touched[cvar] = state.touched[cvar]
                if InCombatLockdown() then deferred = true end
            end
            -- Remis à Panorama : il n'est plus rendu au jeu quand l'écriture en attente passe.
            if cvar and state.touched[cvar] then returnToGame[setting] = nil end
        end
    end
    -- CVars maîtresses d'abord : en écrire une peut changer les autres, comparées et réécrites ensuite.
    Batch(function()
        RestoreSettings(true)
        RestoreSettings(false)
    end)
    NS.db.origin = Copy(state.origin)
    -- Reset all annulé : la détection du matériel demandée pour le prochain lancement est retirée.
    if state.hwDetect ~= nil and GetCVarValue("hwDetect") ~= state.hwDetect then
        pcall(SetCVarValue, "hwDetect", state.hwDetect)
        -- Relue plutôt que le retour : nil (précondition) ne dit pas si l'écriture a eu lieu.
        if GetCVarValue("hwDetect") ~= state.hwDetect then
            print(L.PREFIX .. (state.hwDetect == "1" and L.MSG_REDETECT_REFUSED or L.MSG_REDETECT_KEPT))
        end
    end
    local instanceNames = NS.db.ambiance.instanceNames
    NS.db.filters, NS.db.ambiance, NS.db.customFilters = state.filters, state.ambiance, state.customFilters
    NS.db.ambiance.instanceNames = instanceNames
    NS.db.userPresets = state.userPresets
    if state.camera and NS.RestoreCamera then NS.RestoreCamera(state.camera) end
    NS.PresetsChanged()
    NS.LoadFilters(NS.db)   -- relève le nombre de filtres du joueur (choix `customFilter`)
    NS.ApplyFilters()
    if NS.RefreshOptions then NS.RefreshOptions() end
    ReportAdjustedCount()
    return deferred
end

-- Dépile `from` jusqu'à un état différent de l'actuel (une modification sans effet ne compte pas),
-- l'état actuel passe sur `to`. Rend false si rien ne diffère ; sinon true, puis vrai si une CVar attend la fin du combat.
local function Step(from, to)
    DropStaleRedo()
    local current = Snapshot()
    while #from > 0 do
        local state = table.remove(from)
        if not Same(state, current) then
            to[#to + 1] = current
            return true, Restore(state)
        end
    end
    if NS.RefreshOptions then NS.RefreshOptions() end   -- boutons grisés : pile vidée d'états sans effet
    return false
end

function NS.CanUndo()
    return #undoStack > 0
end

function NS.CanRedo()
    DropStaleRedo()
    return #redoStack > 0
end

-- En combat, les CVars rendues attendent la sortie du combat : le message le dit.
local function ReportStep(doneMessage, nothingMessage, done, deferred)
    print(L.PREFIX .. (done and doneMessage or nothingMessage))
    if deferred then print(L.PREFIX .. L.MSG_APPLIED_AFTER_COMBAT) end
end

function NS.Undo()
    ReportStep(L.MSG_UNDONE, L.MSG_NOTHING_TO_UNDO, Step(undoStack, redoStack))
end

function NS.Redo()
    ReportStep(L.MSG_REDONE, L.MSG_NOTHING_TO_REDO, Step(redoStack, undoStack))
end

function NS.ApplyPreset(index)
    NS.Checkpoint()
    Batch(function()
        for _, setting in ipairs(NS.settings) do
            local value = NS.PresetValue(setting, index)
            if value ~= nil and NS.Exists(setting) then
                SetValue(setting, NS.Sanitize(setting, value, true))
            end
        end
    end)
    if NS.RefreshOptions then NS.RefreshOptions() end
    print(L.PREFIX .. L.MSG_PRESET:format(NS.presets[index].label))
    if InCombatLockdown() then print(L.PREFIX .. L.MSG_APPLIED_AFTER_COMBAT) end
    ReportAdjustedCount()
    -- Le lieu tient ses réglages : le jeu ne bouge pas avant que le joueur le quitte.
    if placePreset or placeViewDistance then print(L.PREFIX .. L.MSG_PRESET_HELD) end
end

-- Applique plusieurs valeurs en un seul pas d'annulation (proposition de la mesure, Measure.lua) :
-- `changes` = { { setting, value }, … }.
function NS.ApplyValues(changes)
    NS.Checkpoint()
    Batch(function()
        for _, change in ipairs(changes) do
            SetValue(change.setting, NS.Sanitize(change.setting, change.value, true))
        end
    end)
    if NS.RefreshOptions then NS.RefreshOptions() end
    if InCombatLockdown() then print(L.PREFIX .. L.MSG_APPLIED_AFTER_COMBAT) end
    ReportAdjustedCount()
end

-- Liste des presets du joueur changée (enregistrement, suppression, annulation) : NS.presets et le
-- choix de preset des lieux la suivent ; un preset tenu par le lieu est réécrit, son contenu ou son
-- index a pu changer.
function NS.PresetsChanged()
    NS.RebuildPresets(NS.db)
    if placePreset then placeStale = true end
    NS.ApplyPlacePreset()
    if NS.RefreshOptions then NS.RefreshOptions() end
end

local function FindUserPreset(name)
    for index = NS.BUILTIN_PRESETS + 1, #NS.presets do
        if FoldName(NS.presets[index].label) == FoldName(name) then return index end
    end
end

-- Enregistre les réglages du joueur (pas ceux qu'un lieu tient) sous `name`. Nom déjà pris par un
-- preset du joueur : ses valeurs sont remplacées. Nom ou id d'un preset livré, mot de commande
-- de /pano (le preset ne serait pas appliqué par /pano <nom>) : refusé. Annulable.
local COMMAND_WORDS = { apply = true, restart = true, undo = true, redo = true, reset = true, status = true,
                        diag = true, filters = true, minimap = true, orbit = true, stop = true,
                        hideplayer = true, camera = true, measure = true }
-- Commandes de filtre : le mot suivi d'un seul argument (« grain 10 ») part vers le filtre.
local FILTER_WORDS = { blackbars = true, grain = true, vignette = true }
function NS.SaveUserPreset(name)
    name = strtrim(name or "")
    if not ValidPresetName(name) then print(L.PREFIX .. L.MSG_USER_PRESET_INVALID) return end
    local lower = name:lower()
    local word = lower:match("^(%a+)%s*%S*$")
    local taken = COMMAND_WORDS[lower] or word and FILTER_WORDS[word] or false
    for index = 1, NS.BUILTIN_PRESETS do
        local preset = NS.presets[index]
        taken = taken or FoldName(preset.label) == FoldName(name) or preset.id == name:lower()
    end
    if taken then
        print(L.PREFIX .. L.MSG_USER_PRESET_TAKEN:format(name))
        return
    end
    local existing = FindUserPreset(name)
    if not existing and #NS.db.userPresets >= USER_PRESET_MAX then
        print(L.PREFIX .. L.MSG_USER_PRESET_LIMIT:format(USER_PRESET_MAX))
        return
    end
    local values = {}
    for _, setting in ipairs(NS.settings) do
        if InUserPreset(setting) and NS.Exists(setting) then values[setting.cvar] = NS.db.values[setting.cvar] end
    end
    NS.Checkpoint()
    if existing then
        NS.db.userPresets[existing - NS.BUILTIN_PRESETS] = { name = name, values = values }
    else
        NS.db.userPresets[#NS.db.userPresets + 1] = { name = name, values = values }
    end
    NS.PresetsChanged()
    print(L.PREFIX .. (existing and L.MSG_USER_PRESET_UPDATED or L.MSG_USER_PRESET_SAVED):format(name))
end

-- Supprime le preset du joueur d'index `index` (dans NS.presets). Les lieux et zones qui le
-- choisissaient passent à « Mes réglages » ; ceux qui choisissaient un preset suivant suivent son
-- nouvel index. Annulable.
function NS.DeleteUserPreset(index)
    local preset = index > NS.BUILTIN_PRESETS and NS.presets[index]
    if not preset then return end
    NS.Checkpoint()
    table.remove(NS.db.userPresets, index - NS.BUILTIN_PRESETS)
    local function Follow(values)
        local chosen = values.preset
        if chosen == index then
            values.preset = 0
        elseif type(chosen) == "number" and chosen > index then
            values.preset = chosen - 1
        end
    end
    for _, values in pairs(NS.db.ambiance.contexts) do Follow(values) end
    for _, values in pairs(NS.db.ambiance.zones) do Follow(values) end
    NS.PresetsChanged()
    print(L.PREFIX .. L.MSG_USER_PRESET_DELETED:format(preset.label))
end

-- Remise à zéro complète : chaque CVar modifiée dans Panorama à son défaut (NS.GameDefault), puis
-- rendue au jeu (plus réécrite à la connexion) ; les autres suivent déjà le jeu et restent telles
-- quelles. CVar modifiée sans valeur d'origine gardée (versions d'avant la 1.9.1) : hwDetect à 1,
-- le jeu refait la détection du matériel au prochain lancement. Chaque filtre à son défaut, ambiance coupée et remise aux valeurs livrées, zones
-- oubliées, filtres du joueur remis à neuf. Annulable comme toute modification.
function NS.ResetAll()
    NS.Checkpoint()
    local restartNote = ""
    local withoutOrigin = false
    Batch(function()
        for _, setting in ipairs(NS.settings) do
            if setting.cvar and NS.db.touched[setting.cvar] and NS.Exists(setting) then
                withoutOrigin = withoutOrigin or NS.db.origin[setting.cvar] == nil
                local default = NS.GameDefault(setting)
                if setting.restart and NS.db.values[setting.cvar] ~= default then
                    if setting.restart == "client" then
                        restartNote = " " .. L.OPT_NEEDS_CLIENT_RESTART
                    elseif restartNote == "" then
                        restartNote = " " .. L.OPT_NEEDS_RESTART
                    end
                end
                SetValue(setting, default)
                -- Écriture en attente : même règle que NS.ResetSetting.
                if InCombatLockdown() or applyRefused[setting] then
                    returnToGame[setting] = true
                else
                    NS.db.touched[setting.cvar] = nil
                    NS.db.origin[setting.cvar] = nil
                end
            end
        end
    end)
    for _, setting in ipairs(NS.filterSettings) do
        if setting.key then NS.db.filters[setting.key] = setting.default end
    end
    NS.db.customFilters = nil
    NS.LoadFilters(NS.db)
    -- Noms des donjons visités gardés : le jeu ne les redonne qu'à la prochaine visite.
    NS.db.ambiance = { instanceNames = NS.db.ambiance and NS.db.ambiance.instanceNames }
    NS.LoadAmbiance(NS.db)
    -- Caméra : vitesses et orbite à leurs défauts, mouvement arrêté ; le personnage masqué le reste.
    if NS.LoadCamera then
        local hidden = NS.db.camera and NS.db.camera.playerHidden
        NS.db.camera = { playerHidden = hidden }
        NS.LoadCamera(NS.db)
        -- Après LoadCamera : l'arrêt rafraîchit les vues caméra avec les vitesses par défaut.
        NS.CameraStopAll()
    end
    NS.ApplyFilters()
    if NS.RefreshOptions then NS.RefreshOptions() end
    local redetect = false
    if withoutOrigin and GetCVarValue("hwDetect") ~= nil then
        local ok, written = pcall(SetCVarValue, "hwDetect", "1")
        -- nil : précondition non remplie, écriture incertaine. La CVar relue tranche.
        redetect = ok and (written == true or written == nil and GetCVarValue("hwDetect") == "1")
    end
    if redetect then
        print(L.PREFIX .. L.MSG_RESET_REDETECT)
    elseif withoutOrigin then
        -- Détection refusée : libellé du bouton Défauts des réglages du jeu, traduit par le client.
        print(L.PREFIX .. L.MSG_RESET_ALL:format(SETTINGS_DEFAULTS or "Defaults") .. restartNote)
    else
        print(L.PREFIX .. L.MSG_RESET_DONE .. restartNote)
    end
    if next(returnToGame) and InCombatLockdown() then print(L.PREFIX .. L.MSG_APPLIED_AFTER_COMBAT) end
    ReportAdjustedCount()
end

-- Bouton Défaut d'une ligne : même règle que Reset all pour un seul réglage. Valeur d'avant le
-- premier changement dans Panorama, puis réglage rendu au jeu (plus réécrit à la connexion, suit
-- de nouveau le menu Graphismes). Annulable.
function NS.ResetSetting(setting)
    NS.Checkpoint()
    SetValue(setting, NS.GameDefault(setting))
    -- En combat ou refusé, l'écriture attend : le réglage reste à Panorama (réécrit à la connexion
    -- si le jeu se ferme d'ici là), rendu au jeu quand l'écriture passe. Annuler ou Rétablir pendant
    -- l'attente remet un état qui le retient déjà rendu au jeu : plus réécrit à la connexion.
    if InCombatLockdown() or applyRefused[setting] then
        returnToGame[setting] = true
        if NS.RefreshOptions then NS.RefreshOptions() end
        return
    end
    NS.ReturnToGame(setting)
end

-- Réglage rendu au jeu : Panorama ne le réécrit plus à la connexion.
function NS.ReturnToGame(setting)
    returnToGame[setting] = nil
    NS.db.touched[setting.cvar] = nil
    NS.db.origin[setting.cvar] = nil
    if NS.RefreshOptions then NS.RefreshOptions() end
end

-- Diagnostic (/pano diag) : par réglage présent sur le client, valeur du jeu, défaut du client
-- (GetCVarDefault), changé dans Panorama (avec la valeur d'avant) ou suivi du jeu, tenu par le
-- lieu, refusé par le jeu à la dernière écriture.
local function DiagValue(value)
    if type(value) == "boolean" then return value and "1" or "0" end
    -- Défauts bruts du client (« 1.000000 ») : écrits comme les autres nombres.
    return value == nil and "?" or tostring(tonumber(value) or value)
end

function NS.PrintDiagnostic()
    local present, touched, missing = 0, 0, {}
    for _, setting in ipairs(NS.settings) do
        if setting.cvar and NS.Exists(setting) then
            present = present + 1
            if NS.db.touched[setting.cvar] then touched = touched + 1 end
        elseif setting.cvar then
            missing[#missing + 1] = setting.cvar
        end
    end
    print(L.PREFIX .. L.DIAG_HEADER:format(present, touched))
    for _, setting in ipairs(NS.settings) do
        if setting.cvar and NS.Exists(setting) then
            local cvar = setting.cvar
            -- Origine notée seulement depuis 1.9.1 : sans elle, le dire plutôt qu'un « ? ».
            local origin = NS.db.origin[cvar]
            local state = not NS.db.touched[cvar] and L.DIAG_FOLLOWS
                or origin == nil and L.DIAG_TOUCHED_UNKNOWN or L.DIAG_TOUCHED:format(DiagValue(origin))
            if PlaceValue(setting) ~= nil and not placeOverridden[cvar] then state = state .. ", " .. L.DIAG_HELD end
            if lastRefused[cvar] or placeRefused[cvar] then state = state .. ", " .. L.DIAG_REFUSED end
            if applyRefused[setting] or pending[setting] then state = state .. ", " .. L.DIAG_PENDING end
            print(L.DIAG_LINE:format(setting.label or cvar, cvar, DiagValue(GetCVarValue(cvar)),
                DiagValue(GetCVarDefault(cvar)), state))
        end
    end
    if #missing > 0 then print(L.PREFIX .. L.DIAG_MISSING:format(table.concat(missing, ", "))) end
end

function NS.RestartGraphics()
    ConsoleExec("gxRestart")
    -- Bouton du pied comme /pano restart : le panneau reprend l'état « en attente » à zéro.
    if NS.OnGraphicsRestarted then NS.OnGraphicsRestarted() end
end

-- Réglage qui suit le jeu : jamais touché dans Panorama, ou réapplication coupée. Sauf valeur d'essai de la
-- mesure que le jeu refuse encore de rendre (Measure.lua) : celle enregistrée fait foi.
local function FollowsGame(db, setting)
    if db.measureHeld and db.measureHeld[setting.cvar] ~= nil then return false end
    return not db.applyOnLogin or not db.touched[setting.cvar]
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
-- Le client charge encore des CVars après PLAYER_LOGIN (stockées serveur, posées par l'interface
-- par défaut) : VARIABLES_LOADED n'a pas d'ordre garanti, parfois après PLAYER_ENTERING_WORLD
-- (warcraft.wiki.gg). Deuxième passe une fois les deux reçus, avant d'écouter CVAR_UPDATE.
-- VARIABLES_LOADED part bien sur Forever : le panneau Settings de Blizzard l'attend aussi
-- (Blizzard_SettingsRegistrar.lua, source 1.60.1.70862).
events:RegisterEvent("VARIABLES_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
-- Déconnexion ou /reload : le préréglage du lieu ne reste pas dans Config.wtf.
events:RegisterEvent("PLAYER_LOGOUT")
-- Ambiance (Ambiance.lua) : contexte relu à chaque changement de zone, d'intérieur, de météo ou de repos.
local AMBIANCE_EVENTS = { ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true, ZONE_CHANGED_NEW_AREA = true,
                          WEATHER_CHANGED = true, DIEL_CYCLE_CHANGED = true, PLAYER_UPDATE_RESTING = true }
-- pcall : DIEL_CYCLE_CHANGED (bascule jour/nuit du jeu) absent d'un build = minuteur de 60 s seul.
-- Événement refusé : nommé dans /pano status.
NS.missingEvents = {}
-- Début de combat : bandes d'entrée de lieu retirées (Filter.lua).
events:RegisterEvent("PLAYER_REGEN_DISABLED")
for event in pairs(AMBIANCE_EVENTS) do
    if not pcall(events.RegisterEvent, events, event) then NS.missingEvents[#NS.missingEvents + 1] = event end
end
local firstRun = false
local variablesLoaded, enteredWorld, loginSettled = false, false, false
-- Délai après PLAYER_LOGIN avant la passe finale : le client peut encore changer des CVars après
-- l'entrée dans le monde. KelaGraphics attend 4 s avant de comparer ses valeurs, puis 0,35 s avant
-- de les réécrire.
local LOGIN_SETTLE_SECONDS = 4.35
-- VARIABLES_LOADED ou PLAYER_ENTERING_WORLD jamais reçu : passe finale faite quand même après ce délai.
local LOAD_FALLBACK_SECONDS = 30
local loadingFinished = false
-- Réglages de filtre enregistrés invalides remis à zéro au chargement : dit au joueur à PLAYER_LOGIN.
local filtersReset = 0

-- Fin du chargement : les réglages qui suivent le jeu relisent sa valeur définitive, les réglages
-- touchés sont réécrits par-dessus ce que le client a chargé, puis CVAR_UPDATE est écouté.
-- Écouté plus tôt, il enregistrerait dans PanoramaDB les valeurs chargées par le client.
local function FinishLoading()
    loadingFinished = true
    -- Avant la relecture du jeu : valeurs d'essai d'une mesure coupée net, rendues au joueur.
    if NS.RestoreMeasure then NS.RestoreMeasure(NS.db, true) end
    events:UnregisterEvent("VARIABLES_LOADED")
    events:UnregisterEvent("PLAYER_ENTERING_WORLD")
    -- Préréglage de lieu resté dans le jeu (session finie en combat) : le jeu n'est pas relu pour
    -- ces réglages, et NS.ApplyPlacePreset, plus bas, les réécrit tous. En combat : à la sortie du
    -- combat, repère gardé jusque-là.
    local overlaid = NS.db.placePreset ~= nil
    placeStale = overlaid
    for _, setting in ipairs(NS.settings) do
        if setting.cvar and NS.Exists(setting) and FollowsGame(NS.db, setting)
            and not (overlaid and IsPlacePresetSetting(setting)) then
            NS.db.values[setting.cvar] = NS.Sanitize(setting, ReadCVar(setting))
        end
    end
    NS.ApplyAll(not NS.db.applyOnLogin or firstRun)
    events:RegisterEvent("CVAR_UPDATE")
    placePresetReady, NS.ready = true, true
    NS.ApplyPlacePreset()
    if NS.RefreshOptions then NS.RefreshOptions() end
end
events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        firstRun = type(PanoramaDB) ~= "table" or type(PanoramaDB.values) ~= "table"
        PanoramaDB = type(PanoramaDB) == "table" and PanoramaDB or {}
        local db = PanoramaDB
        -- Langue choisie dans la fenêtre ; absente ou inconnue : langue du client.
        if db.locale ~= nil and not NS.locales[db.locale] then db.locale = nil end
        NS.language = db.locale or GetLocale()
        Localize(NS.settings, "cvar")
        if NS.filterSettings then Localize(NS.filterSettings, "key") end
        if NS.placeSettings then Localize(NS.placeSettings, "key") end
        if NS.customFilterSettings then Localize(NS.customFilterSettings, "key") end
        for _, preset in ipairs(NS.presets) do preset.label = L[preset.label] end
        -- Avant les réglages : un preset du joueur posé par le lieu à la session d'avant est reconnu.
        NS.LoadPresets(db)
        if type(db.values) ~= "table" then db.values = {} end
        if db.applyOnLogin == nil then db.applyOnLogin = true end
        if type(db.touched) ~= "table" then db.touched = {} end
        -- Valeur du jeu avant le premier changement dans Panorama (NS.Change), rendue par Défaut.
        if type(db.origin) ~= "table" then db.origin = {} end
        -- Avant le schéma 2, tout réglage non avancé était réécrit à la connexion. Migration : un
        -- réglage dont la valeur sauvegardée diffère du jeu est marqué touché, pour la garder.
        -- Réapplication coupée : rien n'était réécrit, rien à garder.
        local migrate = not firstRun and db.schema ~= 2 and db.applyOnLogin
        db.schema = 2
        -- Ancienne annulation du dernier préréglage, sauvegardée : remplacée par l'historique de session.
        db.undo, db.undoTouched = nil, nil
        -- Mode simple au premier lancement ; un joueur qui avait déjà Panorama garde toutes ses lignes.
        if type(db.advancedMode) ~= "boolean" then db.advancedMode = not firstRun end
        -- Fenêtre à onglets (layout 2) : sections toutes dépliées, l'ancien « Avancé replié » tombe une fois.
        if type(db.collapsed) ~= "table" or db.layout ~= 2 then db.collapsed = {} end
        db.layout = 2
        -- Section ouverte de l'onglet Image (Options.lua) : clé de locale, false (aucune) ou nil (la première).
        if db.openSection ~= false and type(db.openSection) ~= "string" then db.openSection = nil end
        local knownTab = false
        for _, tab in ipairs(NS.tabs) do knownTab = knownTab or db.tab == tab end
        -- Onglets disparus : Filtres (« filters » avant la 1.9, puis « look ») est fondu dans Ambiance,
        -- les autres donnent le premier onglet.
        if not knownTab then db.tab = (db.tab == "filters" or db.tab == "look") and "ambiance" or NS.tabs[1] end
        if type(db.minimap) ~= "table" then db.minimap = {} end
        -- Position lue et écrite par LibDBIcon (minimapPos) ; `angle` est celle du bouton d'avant la 1.10.
        if type(db.minimap.minimapPos) ~= "number" then
            db.minimap.minimapPos = type(db.minimap.angle) == "number" and db.minimap.angle or 200
        end
        db.minimap.angle = nil
        if type(db.minimap.show) ~= "boolean" then db.minimap.show = true end
        db.minimap.hide = not db.minimap.show
        -- Compteur d'images par seconde à l'écran (FpsCounter.lua) : caché par défaut, position libre.
        if type(db.fpsCounter) ~= "table" then db.fpsCounter = {} end
        if type(db.fpsCounter.show) ~= "boolean" then db.fpsCounter.show = false end
        -- Valeur de CameraKeepCharacterCentered d'avant le décalage de caméra (FollowCameraOffset).
        if type(db.keepCentered) ~= "string" then db.keepCentered = nil end
        -- Mesure coupée net à la session d'avant : valeurs du joueur rendues avant que le jeu soit relu.
        if NS.LoadMeasure then NS.LoadMeasure(db) end
        for _, setting in ipairs(NS.settings) do
            if setting.cvar then
                local value = db.values[setting.cvar]
                local origin = db.origin[setting.cvar]
                if origin ~= nil then
                    -- Type seul vérifié : une origine hors `choices` (ombres 512) reste celle du jeu.
                    local valid = type(origin) == type(setting.default)
                        and (type(origin) ~= "number" or origin == origin and math.abs(origin) ~= math.huge)
                    -- Pas de `and origin or nil` : une origine « non » (false) serait perdue.
                    if not (db.touched[setting.cvar] and valid) then db.origin[setting.cvar] = nil end
                end
                if migrate and not setting.advanced and value ~= nil and NS.Exists(setting) then
                    local saved, game = NS.Sanitize(setting, value), NS.Sanitize(setting, ReadCVar(setting))
                    -- Curseur arrondi (0.30000000000000004) contre CVar relue ("0.3") : écart sous le pas.
                    if type(saved) == "number" and math.abs(saved - game) >= (setting.step or 1) / 2
                            or type(saved) == "boolean" and saved ~= game then
                        db.touched[setting.cvar] = true
                    end
                end
                -- Premier lancement, réapplication coupée, ou réglage jamais touché dans Panorama :
                -- on part des valeurs actuelles du jeu.
                -- Sauf préréglage de lieu resté dans le jeu : la valeur enregistrée fait foi, et un
                -- réglage sans valeur enregistrée prend celle par défaut, pas celle du lieu.
                if db.placePreset ~= nil and IsPlacePresetSetting(setting) then
                    -- Réglage ajouté depuis : la version d'avant ne l'a pas écrit, le jeu porte la
                    -- valeur du joueur. Valeur par défaut seulement si le jeu porte celle du lieu.
                    if value == nil and NS.Exists(setting) then
                        local held = NS.PresetValue(setting, db.placePreset)
                        value = ReadCVar(setting)
                        if held ~= nil and value == NS.Sanitize(setting, held, true) then
                            value = NS.GameDefault(setting)
                        end
                    end
                elseif NS.Exists(setting) and (value == nil or FollowsGame(db, setting)) then
                    value = ReadCVar(setting)
                end
                -- Lieu resté dans le jeu : la CVar porte sa valeur, elle ne dit rien de celle enregistrée.
                db.values[setting.cvar] = NS.Sanitize(setting, value, db.placePreset ~= nil)
            end
        end
        -- Posé avant les modules : une erreur de chargement des filtres ne laisse pas NS.db vide.
        NS.db = db
        if NS.LoadFilters then filtersReset = filtersReset + NS.LoadFilters(db) end
        if NS.LoadAmbiance then filtersReset = filtersReset + NS.LoadAmbiance(db) end
        if NS.LoadCamera then NS.LoadCamera(db) end
        -- Libellés du raccourci posés d'abord : une erreur dans la fenêtre ne les laisse pas vides.
        if NS.LabelBindings then NS.LabelBindings() end
        if NS.BuildOptions then NS.BuildOptions() end
        if NS.BuildMinimapButton then NS.BuildMinimapButton() end
        if NS.UpdateFpsCounter then NS.UpdateFpsCounter() end
    elseif event == "PLAYER_LOGIN" then
        -- Réécrit les réglages modifiés dans Panorama, au cas où le jeu les aurait changés entre-temps
        -- (Config.wtf, détection automatique). Premier lancement : les valeurs viennent du jeu, rien à écrire.
        -- Les bornes `hardMax` et `hardMin` sont écrites dans tous les cas.
        -- Minuteur armé avant ApplyAll : une erreur d'écriture ne coupe ni l'ambiance ni la passe finale.
        -- Fenêtres d'accueil, armées avant tout le reste : une erreur plus bas dans la connexion ne les
        -- empêche pas. Nouveautés après une mise à jour (WhatsNew.lua) ; au premier lancement, choix
        -- guidé du préréglage et du mode d'ambiance (FirstLaunch.lua). Erreur remontée, pas avalée.
        C_Timer.After(1, function()
            if not NS.db then return end
            if NS.ShowNewsOnce then xpcall(NS.ShowNewsOnce, geterrorhandler(), firstRun) end
            if firstRun and NS.ShowFirstLaunch then xpcall(NS.ShowFirstLaunch, geterrorhandler()) end
        end)
        C_Timer.After(LOGIN_SETTLE_SECONDS, function()
            loginSettled = true
            -- Repli armé avant l'ambiance : une erreur de StartAmbiance ne bloque pas la passe finale.
            C_Timer.After(LOAD_FALLBACK_SECONDS, function()
                if not loadingFinished and NS.db then FinishLoading() end
            end)
            -- Minuteur armé d'abord : une erreur de la passe finale ne le coupe pas.
            if NS.StartAmbiance then NS.StartAmbiance() end
            if variablesLoaded and enteredWorld and NS.db then FinishLoading() end
            -- Lieu de départ des bandes d'entrée : retenu ici, sans bandes, pour que le premier
            -- changement de zone après la connexion les montre.
            if NS.CheckZoneEntrance then NS.CheckZoneEntrance() end
            -- Carte parfois inconnue au PLAYER_LOGIN : biome relu une fois le monde chargé.
            if NS.UpdateAmbiance then NS.UpdateAmbiance() end
        end)
        NS.ApplyAll(not NS.db.applyOnLogin or firstRun)
        -- Les filtres ne sont pas des CVars : toujours reposés, réapplication coupée ou non.
        if NS.ApplyFilters then NS.ApplyFilters() end
        if filtersReset > 0 then print(L.PREFIX .. L.MSG_FILTERS_RESET:format(filtersReset)) end
    elseif AMBIANCE_EVENTS[event] then
        -- Bandes d'entrée de lieu (Filter.lua) : un seul passage des filtres, qui reprend aussi l'ambiance.
        if NS.db and NS.CheckZoneEntrance and event:find("^ZONE_CHANGED") and NS.CheckZoneEntrance() then
            NS.ApplyFilters(true)
            if NS.RefreshOptions then NS.RefreshOptions() end
        elseif NS.db and NS.UpdateAmbiance then
            NS.UpdateAmbiance()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if NS.db and NS.EndZoneEntrance then NS.EndZoneEntrance() end
    elseif event == "VARIABLES_LOADED" or event == "PLAYER_ENTERING_WORLD" then
        if event == "VARIABLES_LOADED" then variablesLoaded = true else enteredWorld = true end
        if variablesLoaded and enteredWorld and loginSettled and NS.db then FinishLoading() end
    elseif event == "CVAR_UPDATE" then
        -- Valeur d'essai de la mesure : pas un choix du joueur. Un autre changement arrête la mesure.
        if NS.MeasureCVarUpdate and type(arg1) == "string" and NS.MeasureCVarUpdate(arg1) then return end
        -- Changement venu du menu Graphismes ou de /console : le panneau suit la vraie valeur.
        local setting = NS.db and type(arg1) == "string" and settingsByCVar[arg1:lower()]
        if setting and not IsPlacePresetValue(setting) then
            if PlaceValue(setting) ~= nil then
                -- Hors des bornes, tenu par le lieu : valeur du lieu reposée, celle du joueur attend.
                if OutOfHardBounds(setting) then
                    NS.Apply(setting)
                    return
                end
                placeOverridden[setting.cvar] = true
            end
            local previous = NS.db.values[setting.cvar]
            NS.db.values[setting.cvar] = NS.Sanitize(setting, ReadCVar(setting))
            if not batching then FollowExternalChange(setting, previous, NS.db.values[setting.cvar]) end
            -- Décalage de caméra changé par /console : le centrage du personnage suit aussi.
            FollowCameraOffset(setting, GetCVarValue(setting.cvar))
            -- Hors de `hardMax` ou `hardMin` (menu du jeu, /console) : ramenée à la borne.
            if OutOfHardBounds(setting) then NS.Apply(setting) end
            -- Valeur inchangée (réglages rendus en sortant d'un lieu) : le fondu en cours n'est pas coupé.
            if NS.db.values[setting.cvar] ~= previous then RefreshWeatherAmbiance(setting) end
            if NS.RefreshOptions and not batching then NS.RefreshOptions() end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        local settings = pending
        pending = {}
        -- CVars maîtresses d'abord : en écrire une peut changer les autres, jusque dans NS.db.values.
        local chosen = {}
        for setting in pairs(settings) do chosen[setting] = NS.db.values[setting.cvar] end
        -- Bornes dures avant tout, comme NS.ApplyAll : cascades relevées avant de rallumer les ombres.
        for setting in pairs(settings) do
            if OutOfHardBounds(setting) then NS.Apply(setting) end
        end
        for _, masters in ipairs({ true, false }) do
            for setting in pairs(settings) do
                if (setting.cvar:find("^graphics") ~= nil) == masters then
                    NS.db.values[setting.cvar] = chosen[setting]
                    NS.Apply(setting)
                    if returnToGame[setting] and not applyRefused[setting] then NS.ReturnToGame(setting) end
                end
            end
        end
        local readBack = readBackAfterCombat
        readBackAfterCombat = {}
        adjustedCount = 0
        for setting, wanted in pairs(readBack) do
            if ReadBack(setting, wanted) then CountAdjusted(setting) end
        end
        ReportAdjustedCount()
        NS.ApplyPlacePreset()
        if NS.RefreshOptions then NS.RefreshOptions() end
    elseif event == "PLAYER_LOGOUT" then
        -- Valeurs d'essai rendues d'abord : ce sont celles du lieu, rendues au joueur juste après.
        if NS.StopMeasure then NS.StopMeasure("logout") end
        if placePreset or placeViewDistance or NS.db.placePreset ~= nil then
            placePreset, placeViewDistance = nil, nil
            placeImage.contrast, placeImage.brightness, placeImage.gamma = nil, nil, nil
            -- Écriture refusée (en combat surtout) : repère gardé pour la prochaine session.
            -- Erreur d'écriture : signalée avec sa pile, repère gardé comme pour un refus.
            local ok, written = xpcall(WritePlaceValues, function(message) geterrorhandler()(message) end)
            writingPlace = false
            if ok and written and not InCombatLockdown() then NS.db.placePreset = nil end
        end
    end
end)

-- Filtres de base (onglet Ambiance) réglables par commande, pour une macro : mot de la commande -> clé.
local FILTER_COMMANDS = { blackbars = "letterbox", grain = "grain", vignette = "vignette" }

-- `/pano grain 10`, `/pano blackbars off` : même effet que le curseur (point d'annulation, panneau à jour).
local function SetFilterByCommand(name, argument)
    local key = FILTER_COMMANDS[name]
    local setting
    for _, candidate in ipairs(NS.filterSettings) do
        if candidate.key == key then setting = candidate end
    end
    -- Même lecture que la boîte de saisie : virgule acceptée, arrondi au pas du curseur.
    local value, inRange = 0, true
    if argument ~= "off" then value, inRange = NS.ParseInput(setting, argument) end
    if not value or not inRange then
        return print(L.PREFIX .. L.MSG_FILTER_RANGE:format(name, setting.max, name))
    end
    -- Ligne grisée dans le panneau (filtre du joueur, mode Selon le lieu) : rien ne changerait à l'écran.
    local reason = NS.UnavailableReason(setting)
    if reason then return print(L.PREFIX .. reason) end
    if NS.CommitTyping then NS.CommitTyping() end
    NS.Checkpoint()
    NS.db.filters[key] = value
    NS.ApplyFilters()
    if NS.RefreshOptions then NS.RefreshOptions() end
end

SLASH_PANORAMA1 = "/pano"
SLASH_PANORAMA2 = "/panorama"
SlashCmdList.PANORAMA = function(message)
    local command = strtrim(message or ""):lower()
    local filterName, filterArgument = command:match("^(%a+)%s*(%S*)$")
    if FILTER_COMMANDS[filterName] then
        SetFilterByCommand(filterName, filterArgument)
    elseif command == "apply" then
        -- Réessai en attente : NS.db.values montre la valeur du jeu, la valeur demandée est dans le refus.
        for setting, refusal in pairs(applyRefused) do
            if refusal.place == nil and NS.db.touched[setting.cvar]
                    and SameCVarValue(GetCVarValue(setting.cvar), refusal.base) then
                NS.db.values[setting.cvar] = refusal.wanted
            end
        end
        local wantedValues = {}
        for _, setting in ipairs(NS.settings) do
            if setting.cvar and NS.db.touched[setting.cvar] then wantedValues[setting] = NS.db.values[setting.cvar] end
        end
        NS.ApplyAll()
        if InCombatLockdown() then
            for setting, wanted in pairs(wantedValues) do readBackAfterCombat[setting] = wanted end
            print(L.PREFIX .. L.MSG_APPLIED_AFTER_COMBAT)
        else
            -- Valeur refusée ou arrondie par le jeu : le panneau montre ce qui est appliqué.
            adjustedCount = 0
            for setting, wanted in pairs(wantedValues) do
                if ReadBack(setting, wanted) then CountAdjusted(setting) end
                if returnToGame[setting] and not applyRefused[setting] then NS.ReturnToGame(setting) end
            end
            if NS.RefreshOptions then NS.RefreshOptions() end
            print(L.PREFIX .. L.MSG_APPLIED)
            ReportAdjustedCount()
        end
    elseif command == "restart" then
        NS.RestartGraphics()
    elseif command == "undo" then
        if NS.CommitTyping then NS.CommitTyping() end
        NS.Undo()
    elseif command == "redo" then
        if NS.CommitTyping then NS.CommitTyping() end
        NS.Redo()
    elseif command == "reset" then
        if NS.CommitTyping then NS.CommitTyping() end
        NS.ResetAll()
    elseif command == "status" then
        NS.PrintStatus()
    elseif command == "diag" then
        NS.PrintDiagnostic()
    elseif command == "filters" then
        NS.ToggleFilters()
    elseif command == "orbit" then
        NS.CameraToggleOrbit()
    elseif command == "stop" then
        NS.CameraStopAll()
    elseif command == "hideplayer" then
        NS.TogglePlayerHidden()
    elseif command == "camera" then
        NS.ToggleCameraWindow()
    elseif command == "measure" then
        NS.ToggleMeasureWindow()
    elseif command == "minimap" then
        NS.db.minimap.show = not NS.db.minimap.show
        if NS.UpdateMinimapButton then NS.UpdateMinimapButton() end
        if NS.RefreshOptions then NS.RefreshOptions() end
        print(L.PREFIX .. (NS.db.minimap.show and L.MSG_MINIMAP_SHOWN or L.MSG_MINIMAP_HIDDEN))
    elseif command ~= "" then
        for index, preset in ipairs(NS.presets) do
            -- Preset livré par son id (low…), preset du joueur par son nom, casse ignorée.
            if preset.id == command or not preset.id and FoldName(preset.label) == FoldName(command) then
                if NS.CommitTyping then NS.CommitTyping() end
                return NS.ApplyPreset(index)
            end
        end
        print(L.PREFIX .. L.MSG_UNKNOWN_COMMAND)
    elseif NS.OpenOptions then
        NS.OpenOptions()
    end
end
