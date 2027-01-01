-- Filtres posés sur le monde : textures sur une frame à soi, enfant de WorldFrame, sous
-- l'interface. Aucune CVar écrite, donc aucun conflit avec les menus du jeu.
-- Réglages dans PanoramaDB.filters, une valeur par clé de NS.filterSettings ; ambiance : Ambiance.lua.
-- Filtres du joueur (onglet Mes filtres) : PanoramaDB.customFilters, clés de NS.customFilterSettings.
local _, NS = ...

local MEDIA = "Interface\\AddOns\\Panorama\\Media\\"
-- Couleur multipliée à l'image (mode MOD) à 100 % d'intensité, index = valeur du réglage `tint`.
local TINTS = {
    { 1, 0.82, 0.58 },   -- sépia
    { 1, 0.88, 0.72 },   -- chaude
    { 0.75, 0.88, 1 },   -- froide
    { 0.55, 0.68, 1 },   -- nuit
    { 0.7, 1, 0.78 },    -- émeraude
    { 1, 0.72, 0.88 },   -- crépuscule
}
-- Lu par les vignettes de la fenêtre (Options.lua) : mêmes couleurs que le filtre.
NS.tints = TINTS

-- Valeurs des CVars Contrast, Brightness et Gamma qu'un filtre du joueur peut imposer : index = valeur
-- de ses réglages `contrast`, `brightness`, `gamma` (0 : réglages du joueur).
NS.imageValues = { contrast = {}, brightness = {}, gamma = {} }
for value = 5, 100, 5 do
    NS.imageValues.contrast[#NS.imageValues.contrast + 1] = value
    NS.imageValues.brightness[#NS.imageValues.brightness + 1] = value
end
for tenths = 3, 28 do NS.imageValues.gamma[#NS.imageValues.gamma + 1] = tenths / 10 end

-- Filtres du joueur, réglés dans l'onglet Mes filtres : PanoramaDB.customFilters, liste de 1 à n
-- filtres (le joueur en ajoute et en supprime, il en reste toujours un), une valeur par clé de la liste ci-dessous, plus `name` (nom donné par le joueur ; nil : nom par
-- défaut). Choisi par le réglage `customFilter` (filtres de base, lieu ou zone), un filtre remplace
-- teinte, vignette et grain (RenderValues) et impose son contraste, sa luminosité et son gamma au
-- jeu (NS.PlacePreset). Couleur de la teinte en pourcentage par composante.
local CUSTOM_FILTER_NAME_BYTES = 96   -- 24 caractères saisis, 4 octets au plus chacun
NS.customFilterSettings = {
    { key = "tintRed", min = 0, max = 100, step = 1, default = 85 },
    { key = "tintGreen", min = 0, max = 100, step = 1, default = 80 },
    { key = "tintBlue", min = 0, max = 100, step = 1, default = 100 },
    { key = "tintStrength", min = 0, max = 100, step = 5, default = 50 },
    { key = "vignette", min = 0, max = 100, step = 5, default = 0 },
    { key = "grain", min = 0, max = 100, step = 5, default = 0 },
}
for _, key in ipairs({ "contrast", "brightness", "gamma" }) do
    local names = { [0] = "PRESET_MINE" }
    for index, value in ipairs(NS.imageValues[key]) do
        names[index] = key == "gamma" and ("%.1f"):format(value) or tostring(value)
    end
    NS.customFilterSettings[#NS.customFilterSettings + 1] = { key = key, min = 0, max = #NS.imageValues[key], step = 1,
                                                              default = 0, names = names }
end

-- Nom d'un filtre du joueur : celui qu'il a donné, sinon « Filtre 2 ». nil si `index` n'en désigne aucun.
function NS.CustomFilterName(index)
    local custom = NS.db.customFilters[index]
    return custom and (custom.name or NS.L.CUSTOM_FILTER_NAME:format(index))
end
local GRAIN_SIZE = 128   -- côté d'une tuile de grain, en unités d'interface
-- Teinte qui varie (réglage `tintDrift`) : intensité de ±DRIFT_AMPLITUDE autour de la valeur réglée,
-- sur DRIFT_PERIOD secondes, couleur reposée au plus toutes les DRIFT_STEP secondes.
local DRIFT_AMPLITUDE, DRIFT_PERIOD, DRIFT_STEP = 0.15, 40, 0.1
local GRAIN_FRAME = 1 / 24
local SKY_GROUND = 0.4   -- part de la couleur du ciel gardée en bas de l'écran

-- Même forme que NS.settings, avec `key` à la place de `cvar`. `names` : texte affiché par valeur.
NS.filterSettings = {
    -- Onglet Ambiance, dans l'ordre : filtre de base (modes Fixe et Jour et nuit), Jour et nuit (mode
    -- Jour et nuit), ciel et bandes noires.
    { title = "SECTION_LOOK_FILTER", tab = "ambiance" },
    -- Filtre du joueur en tête : choisi, il remplace teinte, vignette et grain. `names` : 0, puis le
    -- nom de chaque filtre, relu à chaque affichage (le joueur le renomme).
    -- `max` : nombre de filtres du joueur, relevé à chaque chargement, ajout ou suppression.
    -- `block` : choisi par le menu Filtre du bloc de l'onglet Ambiance, pas par une ligne de la liste ;
    -- les règles d'ambiance gardent leur ligne.
    { key = "customFilter", block = true, min = 0, max = 1, step = 1, default = 0,
      names = setmetatable({ [0] = "CUSTOM_FILTER_NONE" },
                           { __index = function(_, index) return NS.CustomFilterName(index) end }) },
    -- Teinte : la fenêtre l'affiche en vignettes cliquables (Options.lua).
    -- `strength` : intensité remise à son défaut quand on clique une teinte à intensité 0.
    { key = "tint", basic = true, strength = "tintStrength", min = 0, max = #TINTS, step = 1, default = 0,
      names = { [0] = "TINT_NONE", "TINT_SEPIA", "TINT_WARM", "TINT_COLD",
                "TINT_NIGHT", "TINT_EMERALD", "TINT_DUSK" } },
    { key = "tintStrength", basic = true, requires = "tint", min = 0, max = 100, step = 5, default = 50 },
    { key = "vignette", min = 0, max = 100, step = 5, default = 0 },
    { key = "grain", min = 0, max = 100, step = 5, default = 0 },
    -- Jour/nuit automatique : `tintDay` remplace `tint` le jour, `tintNight` la nuit (NS.NightFactor).
    -- Jamais avec le mode Selon le lieu : activer l'un coupe l'autre. Lu dans les filtres de base seulement.
    { title = "SECTION_DAYNIGHT", tab = "ambiance" },
    { key = "autoDayNight", default = false },
    { key = "tintDay", strength = "tintDayStrength", requires = "autoDayNight",
      min = 0, max = #TINTS, step = 1, default = 2,
      names = { [0] = "TINT_NONE", "TINT_SEPIA", "TINT_WARM", "TINT_COLD",
                "TINT_NIGHT", "TINT_EMERALD", "TINT_DUSK" } },
    { key = "tintDayStrength", min = 0, max = 100, step = 5, default = 25,
      requires = function(filters) return filters.autoDayNight and filters.tintDay ~= 0 end },
    { key = "tintNight", strength = "tintNightStrength", requires = "autoDayNight",
      min = 0, max = #TINTS, step = 1, default = 4,
      names = { [0] = "TINT_NONE", "TINT_SEPIA", "TINT_WARM", "TINT_COLD",
                "TINT_NIGHT", "TINT_EMERALD", "TINT_DUSK" } },
    { key = "tintNightStrength", min = 0, max = 100, step = 5, default = 90,
      requires = function(filters) return filters.autoDayNight and filters.tintNight ~= 0 end },
    -- Aube (5 h - 7 h) et heure dorée (17 h - 19 h), heure du serveur (NS.PhaseFactors). Aucune
    -- teinte (défaut) : la phase est ignorée, la teinte de jour et de nuit reste.
    { key = "tintDawn", strength = "tintDawnStrength", requires = "autoDayNight",
      min = 0, max = #TINTS, step = 1, default = 0,
      names = { [0] = "TINT_NONE", "TINT_SEPIA", "TINT_WARM", "TINT_COLD",
                "TINT_NIGHT", "TINT_EMERALD", "TINT_DUSK" } },
    { key = "tintDawnStrength", min = 0, max = 100, step = 5, default = 40,
      requires = function(filters) return filters.autoDayNight and filters.tintDawn ~= 0 end },
    { key = "tintGolden", strength = "tintGoldenStrength", requires = "autoDayNight",
      min = 0, max = #TINTS, step = 1, default = 0,
      names = { [0] = "TINT_NONE", "TINT_SEPIA", "TINT_WARM", "TINT_COLD",
                "TINT_NIGHT", "TINT_EMERALD", "TINT_DUSK" } },
    { key = "tintGoldenStrength", min = 0, max = 100, step = 5, default = 40,
      requires = function(filters) return filters.autoDayNight and filters.tintGolden ~= 0 end },
    -- Ciel et bandes noires : jamais dans un filtre du joueur, toujours lus ici (ou dans la règle).
    { title = "SECTION_LOOK_FRAME", tab = "ambiance" },
    -- Intensité de la teinte qui varie lentement (en tête de section), quel que soit le mode. Hors ambiance : base seule.
    { key = "tintDrift", default = false },
    -- Ciel : même palette que la teinte, en dégradé, pleine force en haut de l'écran.
    { key = "sky", min = 0, max = #TINTS, step = 1, default = 0,
      names = { [0] = "TINT_NONE", "TINT_SEPIA", "TINT_WARM", "TINT_COLD",
                "TINT_NIGHT", "TINT_EMERALD", "TINT_DUSK" } },
    { key = "skyStrength", requires = "sky", min = 0, max = 100, step = 5, default = 50 },
    -- Hauteur de chaque bande, en pourcentage de la hauteur de l'écran. 0 : pas de bandes.
    -- Hors ambiance : toujours lue dans les filtres de base.
    { key = "letterbox", min = 0, max = 20, step = 1, default = 0 },
    -- Bandes d'entrée de lieu : à chaque nouvelle zone (1), ou aussi à chaque sous-zone nommée (2),
    -- les bandes noires arrivent à `zoneBarsHeight` %, restent `zoneBarsDuration` s, puis repartent
    -- (NS.CheckZoneEntrance). Jamais en combat. Bandes fixes plus hautes : elles gardent leur hauteur.
    { key = "zoneBars", min = 0, max = 2, step = 1, default = 0,
      names = { [0] = "ZONE_BARS_OFF", "ZONE_BARS_ZONE", "ZONE_BARS_SUBZONE" } },
    { key = "zoneBarsHeight", requires = "zoneBars", min = 2, max = 20, step = 1, default = 10 },
    { key = "zoneBarsDuration", requires = "zoneBars", min = 1, max = 15, step = 1, default = 4 },
}

-- Faux pour un nombre hors bornes, hors choix ou une valeur d'un autre type.
function NS.IsValidFilter(setting, value)
    if type(setting.default) == "boolean" then return type(value) == "boolean" end
    return type(value) == "number" and value == value and value >= setting.min and value <= setting.max
        and (not setting.names or setting.names[value] ~= nil)
end

-- Ligne du réglage `customFilter`, dont la borne suit le nombre de filtres du joueur.
local function CustomFilterSetting()
    for _, setting in ipairs(NS.filterSettings) do
        if setting.key == "customFilter" then return setting end
    end
end

-- Valeurs lues dans PanoramaDB : valeur invalide remplacée par le défaut. Rend le nombre de valeurs
-- présentes mais invalides (une valeur absente, réglage ajouté depuis, n'est pas comptée).
function NS.LoadFilters(db)
    local reset = 0
    local function Reset(values, key, default)
        if values[key] ~= nil then reset = reset + 1 end
        values[key] = default
    end
    -- Filtres du joueur d'abord : le réglage `customFilter` est validé sur eux.
    if type(db.customFilters) ~= "table" then Reset(db, "customFilters", {}) end
    local customFilters = db.customFilters
    -- Liste suivie depuis 1 : une autre clé (fichier édité à la main) est oubliée, elle n'est pas validée.
    local count = 0
    while customFilters[count + 1] ~= nil do count = count + 1 end
    for key in pairs(customFilters) do
        if type(key) ~= "number" or key < 1 or key > count or key % 1 ~= 0 then Reset(customFilters, key, nil) end
    end
    for index = 1, math.max(count, 1) do
        local custom = db.customFilters[index]
        if type(custom) ~= "table" then
            custom = {}
            Reset(db.customFilters, index, custom)
        end
        for _, setting in ipairs(NS.customFilterSettings) do
            if not NS.IsValidFilter(setting, custom[setting.key]) then Reset(custom, setting.key, setting.default) end
        end
        -- `|` : code d'échappement du jeu, refusé dans un nom affiché.
        local name = custom.name
        if type(name) ~= "string" or not name:find("%S") or #name > CUSTOM_FILTER_NAME_BYTES or name:find("|", 1, true) then
            Reset(custom, "name", nil)
        end
    end
    CustomFilterSetting().max = #customFilters
    if type(db.filters) ~= "table" then Reset(db, "filters", {}) end
    local filters = db.filters
    local keepsDay = filters.autoDayNight == true and filters.tintDay == nil
    for _, setting in ipairs(NS.filterSettings) do
        if setting.key and not NS.IsValidFilter(setting, db.filters[setting.key]) then
            Reset(db.filters, setting.key, setting.default)
        end
    end
    -- Jour/nuit déjà coché avant l'ajout de la teinte de jour : le jour garde la teinte de l'onglet
    -- Filtres (valeurs validées ci-dessus).
    if keepsDay then filters.tintDay, filters.tintDayStrength = filters.tint, filters.tintStrength end
    return reset
end

-- Nouveau filtre du joueur, aux valeurs par défaut : rend son index. Nom par défaut déjà pris par
-- un autre filtre (après une suppression) : le premier « Filtre n » libre lui est donné.
function NS.AddCustomFilter()
    local custom = {}
    for _, setting in ipairs(NS.customFilterSettings) do custom[setting.key] = setting.default end
    local customFilters = NS.db.customFilters
    local taken = {}
    for index in ipairs(customFilters) do taken[NS.CustomFilterName(index)] = true end
    local number = 1
    while taken[NS.L.CUSTOM_FILTER_NAME:format(number)] do number = number + 1 end
    customFilters[#customFilters + 1] = custom
    if number ~= #customFilters then custom.name = NS.L.CUSTOM_FILTER_NAME:format(number) end
    CustomFilterSetting().max = #customFilters
    return #customFilters
end

-- Supprime un filtre du joueur, sauf le dernier qui reste. Ce qui le choisissait (look de base,
-- lieux, zones) passe à Aucun ; ce qui choisissait un filtre suivant suit son nouvel index.
function NS.DeleteCustomFilter(index)
    local customFilters = NS.db.customFilters
    if #customFilters <= 1 or not customFilters[index] then return end
    -- Filtres suivants sans nom : leur nom par défaut (numéro de place) est figé, ils ne changent pas de nom.
    for following = index + 1, #customFilters do
        customFilters[following].name = NS.CustomFilterName(following)
    end
    table.remove(customFilters, index)
    CustomFilterSetting().max = #customFilters
    local function Follow(values)
        local chosen = values.customFilter
        if chosen == index then
            values.customFilter = 0
        elseif type(chosen) == "number" and chosen > index then
            values.customFilter = chosen - 1
        end
    end
    Follow(NS.db.filters)
    for _, values in pairs(NS.db.ambiance.contexts) do Follow(values) end
    for _, values in pairs(NS.db.ambiance.zones) do Follow(values) end
    NS.ApplyFilters()
end

local layer, vignette, grain, tint, sky, topBand, bottomBand
local grainElapsed = 0
-- Ce qui est à l'écran, en valeurs de rendu : couleurs multipliées (blanc = rien), opacités.
-- Ambiance qui change de contexte : fondu de `fade.from` vers `fade.to` en FADE_SECONDS.
local NEUTRAL = { tintR = 1, tintG = 1, tintB = 1, vignette = 0, grain = 0, letterbox = 0,
                  skyR = 1, skyG = 1, skyB = 1, skyTopR = 1, skyTopG = 1, skyTopB = 1 }
local FADE_SECONDS = 1.5
-- Changement de moment de la journée (jour, aube et crépuscule, nuit) : fondu lent.
local MOMENT_FADE_SECONDS = 60
local shownMoment   -- moment de la dernière application des filtres
local shown = {}
for key, value in pairs(NEUTRAL) do shown[key] = value end
local fade
-- Filtres coupés par /pano filters, le raccourci clavier ou le compartiment des addons : rien posé
-- sur le monde, réglages gardés. Pour la session seulement : le /reload les remet.
local hidden = false
-- Teinte qui varie : facteur appliqué à l'écart de la teinte au blanc (1 : teinte réglée).
local drift, driftTime, driftElapsed = 1, 0, 0
-- Bandes d'entrée de lieu montrées ; `entranceToken` change à chaque entrée ou fin forcée, pour que
-- le minuteur d'une entrée dépassée ne retire pas les bandes de la suivante. Dernier lieu vu.
local entrance, entranceToken = false, 0
local lastZone, lastSubzone

-- Couleur multipliée à `strength` (0-1) : blanc à 0, couleur pleine à 1.
local function Blend(color, strength)
    return 1 - strength * (1 - color[1]), 1 - strength * (1 - color[2]), 1 - strength * (1 - color[3])
end

-- Tuile de grain décalée au hasard 24 fois par seconde : le grain bouge comme sur une pellicule.
local function AnimateGrain(elapsed)
    grainElapsed = grainElapsed + elapsed
    if grainElapsed < GRAIN_FRAME then return end
    -- Reste gardé : 24 i/s réelles ; modulo pour qu'un gel de l'image ne rattrape pas les tirages.
    grainElapsed = grainElapsed % GRAIN_FRAME
    local u, v = math.random(), math.random()
    grain:SetTexCoord(u, u + layer:GetWidth() / GRAIN_SIZE, v, v + layer:GetHeight() / GRAIN_SIZE)
end

-- Valeurs de rendu des filtres réglés.
local function RenderValues(filters)
    local values = {}
    for key, value in pairs(NEUTRAL) do values[key] = value end
    if hidden then return values end
    local base = NS.db.filters
    -- Filtre du joueur choisi : sa couleur, sa vignette et son grain remplacent ceux des filtres
    -- lus, teintes de jour et de nuit comprises.
    local custom = NS.db.customFilters[filters.customFilter]
    if custom then
        values.tintR, values.tintG, values.tintB = Blend(
            { custom.tintRed / 100, custom.tintGreen / 100, custom.tintBlue / 100 }, custom.tintStrength / 100)
    else
        -- Jour/nuit automatique : la teinte de jour remplace celle de base.
        local dayTint, dayStrength = filters.tint, filters.tintStrength
        if base.autoDayNight then dayTint, dayStrength = base.tintDay, base.tintDayStrength end
        local color = dayStrength > 0 and TINTS[dayTint]
        if color then values.tintR, values.tintG, values.tintB = Blend(color, dayStrength / 100) end
        -- Teinte `key` mêlée à la teinte courante selon `weight` (0-1). Aucune teinte : blanc, sauf
        -- `skipNone` (aube, heure dorée : phase ignorée).
        local function Mix(key, strengthKey, weight, skipNone)
            if weight <= 0 then return end
            local phaseColor = TINTS[base[key]]
            if not phaseColor and skipNone then return end
            local r, g, b = 1, 1, 1
            if phaseColor then r, g, b = Blend(phaseColor, base[strengthKey] / 100) end
            values.tintR = values.tintR + (r - values.tintR) * weight
            values.tintG = values.tintG + (g - values.tintG) * weight
            values.tintB = values.tintB + (b - values.tintB) * weight
        end
        -- Jour, heure dorée, nuit (0 le jour, 1 la nuit, entre les deux à l'aube et au crépuscule),
        -- puis aube par-dessus la fin de la nuit. Jamais avec Selon le lieu : l'un coupe l'autre.
        if base.autoDayNight then
            local dawn, golden = NS.PhaseFactors()
            Mix("tintGolden", "tintGoldenStrength", golden, true)
            Mix("tintNight", "tintNightStrength", NS.NightFactor(), false)
            Mix("tintDawn", "tintDawnStrength", dawn, true)
        end
    end
    values.letterbox = math.max(base.letterbox, entrance and base.zoneBars ~= 0 and base.zoneBarsHeight or 0) / 100
    local look = custom or filters
    values.vignette = look.vignette / 100
    values.grain = look.grain / 100 * 0.35
    local skyColor = filters.skyStrength > 0 and TINTS[filters.sky]
    if skyColor then
        local strength = filters.skyStrength / 100
        values.skyR, values.skyG, values.skyB = Blend(skyColor, strength * SKY_GROUND)
        values.skyTopR, values.skyTopG, values.skyTopB = Blend(skyColor, strength)
    end
    return values
end

local function Same(values, other)
    for key in pairs(NEUTRAL) do
        if values[key] ~= other[key] then return false end
    end
    return true
end

-- Bandes noires en haut et en bas : part de la hauteur du calque.
local function LayoutBands()
    local height = layer:GetHeight() * shown.letterbox
    topBand:SetHeight(height)
    bottomBand:SetHeight(height)
end

local skyBottomColor, skyTopColor = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)

local function Render()
    local hasTint = shown.tintR < 1 or shown.tintG < 1 or shown.tintB < 1
    tint:SetShown(hasTint)
    if hasTint then
        -- Teinte qui varie : écart au blanc multiplié par `drift`, borné à 0-1.
        local function Drifted(value) return math.max(0, math.min(1, 1 - (1 - value) * drift)) end
        tint:SetColorTexture(Drifted(shown.tintR), Drifted(shown.tintG), Drifted(shown.tintB), 1)
    end
    vignette:SetShown(shown.vignette > 0)
    vignette:SetAlpha(shown.vignette)
    grain:SetShown(shown.grain > 0)
    grain:SetAlpha(shown.grain)
    topBand:SetShown(shown.letterbox > 0)
    bottomBand:SetShown(shown.letterbox > 0)
    LayoutBands()
    local hasSky = shown.skyTopR < 1 or shown.skyTopG < 1 or shown.skyTopB < 1
    sky:SetShown(hasSky)
    if hasSky then
        -- VERTICAL : première couleur en bas, seconde en haut.
        -- Couleurs réutilisées : Render tourne à chaque image pendant un fondu de 60 s.
        skyBottomColor:SetRGBA(shown.skyR, shown.skyG, shown.skyB, 1)
        skyTopColor:SetRGBA(shown.skyTopR, shown.skyTopG, shown.skyTopB, 1)
        sky:SetGradient("VERTICAL", skyBottomColor, skyTopColor)
    end
end

-- Fondu en cours, puis grain animé. Fin du fondu : cible atteinte, puis filtres reposés (calque
-- caché si plus rien n'est actif, OnUpdate coupé si plus de grain ; nouveau fondu si le contexte a
-- changé sans événement, intérieur ou heure).
-- Teinte qui varie : réglage coché, filtres montrés et une teinte à l'écran ou visée.
local function HasTint(values)
    return values.tintR < 1 or values.tintG < 1 or values.tintB < 1
end
local function Drifts(values)
    return NS.db.filters.tintDrift and not hidden and HasTint(values)
end

local function OnUpdate(_, elapsed)
    if Drifts(shown) then
        driftTime = (driftTime + elapsed) % DRIFT_PERIOD
        driftElapsed = driftElapsed + elapsed
        if driftElapsed >= DRIFT_STEP then
            driftElapsed = 0
            drift = 1 + DRIFT_AMPLITUDE * math.sin(2 * math.pi * driftTime / DRIFT_PERIOD)
            if not fade then Render() end   -- le fondu dessine déjà à chaque image
        end
    end
    if fade then
        fade.elapsed = fade.elapsed + elapsed
        local progress = fade.elapsed / fade.seconds
        if progress >= 1 then
            for key, value in pairs(fade.to) do shown[key] = value end
            fade = nil
            NS.ApplyFilters(true)
            -- Réglages du lieu reposés en fin de fondu (reprise après refus) : panneau à jour.
            if NS.RefreshOptions then NS.RefreshOptions() end
            return
        end
        for key, target in pairs(fade.to) do
            -- Bandes noires : toujours en FADE_SECONDS, même pendant un fondu lent de moment.
            local part = key == "letterbox" and math.min(1, fade.elapsed / FADE_SECONDS) or progress
            shown[key] = fade.from[key] + (target - fade.from[key]) * part
        end
        Render()
    end
    if shown.grain > 0 then AnimateGrain(elapsed) end
end

local function CreateBand(point)
    local band = layer:CreateTexture(nil, "OVERLAY")
    band:SetColorTexture(0, 0, 0, 1)
    band:SetPoint(point .. "LEFT")
    band:SetPoint(point .. "RIGHT")
    return band
end

local function CreateLayer()
    layer = CreateFrame("Frame", nil, WorldFrame)
    layer:SetAllPoints()
    layer:SetFrameStrata("BACKGROUND")
    -- Niveau 0 : sous les autres enfants de WorldFrame en BACKGROUND (nameplates Blizzard), sinon le
    -- mode MOD les teinte. Strata des nameplates fixée par le moteur, à confirmer en jeu.
    layer:SetFrameLevel(0)
    -- Ordre des calques : teinte et ciel (MOD, ordre indifférent), vignette, grain, puis bandes par-dessus.
    tint = layer:CreateTexture(nil, "BACKGROUND")
    tint:SetAllPoints()
    tint:SetBlendMode("MOD")
    vignette = layer:CreateTexture(nil, "BORDER")
    vignette:SetAllPoints()
    vignette:SetTexture(MEDIA .. "vignette")
    grain = layer:CreateTexture(nil, "ARTWORK")
    grain:SetAllPoints()
    grain:SetTexture(MEDIA .. "grain", "REPEAT", "REPEAT")
    sky = layer:CreateTexture(nil, "BACKGROUND")
    sky:SetAllPoints()
    sky:SetBlendMode("MOD")
    sky:SetColorTexture(1, 1, 1, 1)
    topBand, bottomBand = CreateBand("TOP"), CreateBand("BOTTOM")
    -- Changement de résolution, letterbox des cinématiques : les bandes gardent leur proportion.
    layer:SetScript("OnSizeChanged", LayoutBands)
end

-- Calque créé au premier filtre actif : rien n'est posé sur le monde tant que tout est à 0.
-- Valeurs : filtres de base (avec le filtre ouvert dans Mes filtres en aperçu, NS.previewCustomFilter), ou ambiance du contexte (Ambiance.lua) ; filtre du joueur choisi par-dessus.
-- `smooth` : changement de contexte de l'ambiance ou d'heure, fondu depuis ce qui est à l'écran (lent si
-- le moment de la journée a changé) ; sinon (réglage du joueur) valeurs posées tout de suite.
-- `quick` : fondu court même pendant un fondu lent (filtres coupés ou remis par le joueur).
function NS.ApplyFilters(smooth, quick)
    -- Même moment que les filtres : lieu, réglage d'un lieu ou ambiance changés.
    -- Isolé : une erreur d'écriture d'un réglage du jeu ne bloque pas les filtres.
    if NS.ApplyPlacePreset then
        local applied, message = pcall(NS.ApplyPlacePreset)
        if not applied then geterrorhandler()(message) end
    end
    local filters = NS.AppliedFilters()
    local target = RenderValues(filters)
    local moment = NS.CurrentMoment()
    -- Fondu lent en cours (moment) : son temps restant gardé, un changement de lieu ne l'abrège pas.
    local remaining = fade and fade.seconds - fade.elapsed or 0
    -- Premier passage (shownMoment nil) : pas de fondu lent, rien n'a encore été montré.
    -- Fondu lent seulement si le moment compte (ambiance ou Jour et nuit) : sinon un moment noté à la
    -- connexion ferait durer 60 s le fondu des bandes d'entrée de lieu.
    local momentMatters = NS.db.ambiance.enabled or NS.db.filters.autoDayNight
    local fadeSeconds = quick and FADE_SECONDS
        or (shownMoment and moment ~= shownMoment and momentMatters) and MOMENT_FADE_SECONDS
        or math.max(FADE_SECONDS, remaining)
    shownMoment = moment
    smooth = smooth and not Same(shown, target)
    -- Bandes noires changées par le joueur : elles glissent aussi, le reste est posé tout de suite.
    local slideBars = not smooth and shown.letterbox ~= target.letterbox
    local active = not Same(target, NEUTRAL) or smooth or slideBars
    -- Fondu vers un lieu sans teinte, ou filtres coupés : variation gardée jusqu'au bout, sans saut.
    if not Drifts(target) and not (NS.db.filters.tintDrift and smooth and HasTint(shown)) then drift = 1 end
    if not layer then
        if not active then return end
        CreateLayer()
    end
    layer:SetShown(active and true or false)
    fade = nil
    if not active then
        for key, value in pairs(target) do shown[key] = value end
        layer:SetScript("OnUpdate", nil)
        return
    end

    if smooth then
        local from = {}
        for key, value in pairs(shown) do from[key] = value end
        fade = { from = from, to = target, elapsed = 0, seconds = fadeSeconds }
        Render()   -- calque montré à l'instant : textures au point de départ, pas à leur dernier état
    else
        local bars = shown.letterbox
        for key, value in pairs(target) do shown[key] = value end
        if slideBars then
            local from = {}
            for key, value in pairs(shown) do from[key] = value end
            from.letterbox, shown.letterbox = bars, bars
            fade = { from = from, to = target, elapsed = 0, seconds = FADE_SECONDS }
        end
        Render()
    end
    -- Ni fondu, ni grain, ni teinte qui varie : aucun OnUpdate.
    layer:SetScript("OnUpdate", (fade or target.grain > 0 or shown.grain > 0 or Drifts(target)) and OnUpdate or nil)
end

-- Bandes d'entrée de lieu : glissent (fondu du NS.ApplyFilters(true) de l'appelant), restent, repartent.
local function StartEntrance()
    entrance = true
    entranceToken = entranceToken + 1
    local token = entranceToken
    C_Timer.After(FADE_SECONDS + NS.db.filters.zoneBarsDuration, function()
        if token ~= entranceToken then return end
        entrance = false
        NS.ApplyFilters(true)
    end)
end

-- Changement de zone (ZONE_CHANGED*, Panorama.lua) : nouvelle zone, ou nouvelle sous-zone nommée en
-- mode 2, depuis le dernier lieu vu. Premier lieu vu (connexion) : retenu sans bandes. Rien en combat
-- ni filtres coupés. Rend vrai quand les bandes arrivent : l'appelant pose alors NS.ApplyFilters(true),
-- un seul passage par événement (chaque passage use un essai du préréglage de lieu refusé).
-- Zone sans nom entre deux passages : la sous-zone quittée reste la dernière vue, y revenir ne
-- relance pas les bandes.
function NS.CheckZoneEntrance()
    local zone = NS.CurrentZone()
    local subzone = GetSubZoneText and GetSubZoneText()
    if type(subzone) ~= "string" then subzone = "" end
    local known = lastZone ~= nil
    local newZone = zone ~= nil and zone ~= lastZone
    if newZone then lastSubzone = nil end
    local newSubzone = subzone ~= "" and subzone ~= lastSubzone
    if zone ~= nil then lastZone = zone end
    if subzone ~= "" then lastSubzone = subzone end
    local mode = NS.db.filters.zoneBars
    if not known or mode == 0 or hidden or InCombatLockdown() then return false end
    if newZone or (mode == 2 and newSubzone) then
        StartEntrance()
        return true
    end
    return false
end

-- Début d'un combat (PLAYER_REGEN_DISABLED, Panorama.lua) : bandes d'entrée retirées.
function NS.EndZoneEntrance()
    if not entrance then return end
    entrance = false
    entranceToken = entranceToken + 1
    NS.ApplyFilters(true)
end

function NS.FiltersHidden()
    return hidden
end

-- Coupe ou remet les filtres posés sur le monde, en fondu. Contraste, luminosité et gamma d'un filtre
-- du joueur restent : ce sont des réglages du jeu (NS.ApplyPlacePreset), pas un calque.
function NS.ToggleFilters()
    hidden = not hidden
    NS.ApplyFilters(true, true)
    if NS.RefreshOptions then NS.RefreshOptions() end
    print(NS.L.PREFIX .. (hidden and NS.L.MSG_FILTERS_HIDDEN or NS.L.MSG_FILTERS_SHOWN))
end
