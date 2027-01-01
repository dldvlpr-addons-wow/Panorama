-- Mode Selon le lieu : les filtres suivent le contexte détecté, sur deux axes.
-- Lieu (donjon, auberge, intérieur, météo, ville, sous-zone ou zone réglée par le joueur, biome de la zone) : filtre du joueur,
-- teinte, son intensité, vignette, grain. Chaque lieu porte aussi un préréglage graphique et une distance de
-- vue (NS.placeSettings), appliqués quel que soit le mode d'ambiance.
-- Moment de la journée (jour, aube et crépuscule, nuit) : dégradé du ciel, dehors seulement.
-- Rien n'est écrit dans PanoramaDB.filters :
-- l'ambiance vit dans PanoramaDB.ambiance (contexts : par contexte ; zones : uiMapID -> valeurs
-- propres à une zone, mêmes clés que son biome ; un donjon ou un raid y est rangé sous l'opposé de
-- son instanceID, son nom dans instanceNames ; une sous-zone sous "<uiMapID>|<nom affiché>", le jeu ne
-- donnant pas d'identifiant de sous-zone : la règle ne suit pas un changement de langue du client).
local _, NS = ...
local L = NS.L

-- Clés de NS.filterSettings que l'ambiance remplace.
NS.ambianceKeys = { "customFilter", "tint", "tintStrength", "vignette", "grain", "sky", "skyStrength" }

-- Réglages graphiques d'un lieu, écrits dans le jeu tant que le joueur y est (NS.ApplyPlacePreset).
-- `preset` : 0 = réglages du joueur, sinon index de NS.presets. `viewDistance` : 0 = réglages du
-- joueur, sinon index de NS.placeViewDistances (valeur de farclip), qui passe avant le préréglage.
-- Pas des filtres : absents de NS.filterSettings et de NS.ambianceKeys.
NS.placeViewDistances = { 400, 800, 1300, 2600, 4000, 7000, 10000 }
local viewDistanceNames = { [0] = "PRESET_MINE" }
for index, distance in ipairs(NS.placeViewDistances) do viewDistanceNames[index] = tostring(distance) end
NS.placeSettings = {
    { key = "preset", min = 0, max = #NS.presets, step = 1, default = 0,
      names = { [0] = "PRESET_MINE", "PRESET_LOW", "PRESET_MEDIUM", "PRESET_HIGH", "PRESET_EXTRA" } },
    { key = "viewDistance", min = 0, max = #NS.placeViewDistances, step = 1, default = 0, names = viewDistanceNames },
}

-- Ordre du menu de l'éditeur : lieux par priorité, puis moments. `group` : titre du menu (clé de
-- locale). `values` : valeurs livrées, et clés éditées pour ce contexte.
-- Teinte et ciel = index de NS.tints (1 sépia, 2 chaude, 3 froide, 4 nuit, 5 émeraude, 6 crépuscule).
-- `customFilter` : 0, ou index d'un filtre du joueur (PanoramaDB.customFilters).
-- Biomes réglés sur des captures des zones (wikis, captures Forever, nov. 2026) : le filtre ne fait
-- qu'assombrir (mode MOD), teinte nulle ou légère là où la zone est déjà saturée (volcan, désert).
NS.ambianceContexts = {
    { id = "dungeon", label = "AMBIANCE_DUNGEON", group = "AMBIANCE_GROUP_CLOSED", values = { customFilter = 0, tint = 4, tintStrength = 25, vignette = 40, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "indoor", label = "AMBIANCE_INDOOR", group = "AMBIANCE_GROUP_CLOSED", values = { customFilter = 0, tint = 2, tintStrength = 20, vignette = 30, grain = 0, preset = 0, viewDistance = 0 } },
    -- Zones de repos (IsResting : auberge, ville), groupées dans le menu. Priorité de détection
    -- (DetectAmbiance) : dedans, avant Intérieur ; dehors, après la météo et avant le type de zone,
    -- une zone réglée par le joueur passant avant.
    { id = "inn", label = "AMBIANCE_INN", group = "AMBIANCE_GROUP_REST", tip = "AMBIANCE_REST_TIP", values = { customFilter = 0, tint = 2, tintStrength = 30, vignette = 25, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "city", label = "AMBIANCE_CITY", group = "AMBIANCE_GROUP_REST", tip = "AMBIANCE_REST_TIP", values = { customFilter = 0, tint = 2, tintStrength = 10, vignette = 15, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "rain", label = "AMBIANCE_RAIN", group = "AMBIANCE_GROUP_WEATHER", values = { customFilter = 0, tint = 3, tintStrength = 30, vignette = 25, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "snow", label = "AMBIANCE_SNOW", group = "AMBIANCE_GROUP_WEATHER", values = { customFilter = 0, tint = 3, tintStrength = 20, vignette = 15, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "sandstorm", label = "AMBIANCE_SANDSTORM", group = "AMBIANCE_GROUP_WEATHER", values = { customFilter = 0, tint = 1, tintStrength = 35, vignette = 25, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "temperate", label = "AMBIANCE_TEMPERATE", group = "AMBIANCE_GROUP_BIOME", values = { customFilter = 0, tint = 2, tintStrength = 15, vignette = 15, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "desert", label = "AMBIANCE_DESERT", group = "AMBIANCE_GROUP_BIOME", values = { customFilter = 0, tint = 2, tintStrength = 10, vignette = 20, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "frozen", label = "AMBIANCE_FROZEN", group = "AMBIANCE_GROUP_BIOME", values = { customFilter = 0, tint = 3, tintStrength = 15, vignette = 20, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "jungle", label = "AMBIANCE_JUNGLE", group = "AMBIANCE_GROUP_BIOME", values = { customFilter = 0, tint = 5, tintStrength = 15, vignette = 25, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "corrupted", label = "AMBIANCE_CORRUPTED", group = "AMBIANCE_GROUP_BIOME", values = { customFilter = 0, tint = 4, tintStrength = 15, vignette = 30, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "volcanic", label = "AMBIANCE_VOLCANIC", group = "AMBIANCE_GROUP_BIOME", values = { customFilter = 0, tint = 0, tintStrength = 15, vignette = 30, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "arcane", label = "AMBIANCE_ARCANE", group = "AMBIANCE_GROUP_BIOME", values = { customFilter = 0, tint = 6, tintStrength = 15, vignette = 20, grain = 0, preset = 0, viewDistance = 0 } },
    { id = "day", label = "AMBIANCE_DAY", group = "AMBIANCE_GROUP_SKY", values = { sky = 3, skyStrength = 20 } },
    { id = "dusk", label = "AMBIANCE_DUSK", group = "AMBIANCE_GROUP_SKY", tip = "AMBIANCE_DUSK_TIP", values = { sky = 1, skyStrength = 35 } },
    { id = "night", label = "AMBIANCE_NIGHT", group = "AMBIANCE_GROUP_SKY", values = { sky = 4, skyStrength = 70 } },
}

-- uiMapID des zones de Forever 1.60.1 (table UiMap du build 70938) -> biome. Zone absente :
-- carte parente cherchée, puis tempéré.
local BIOMES = {
    temperate = { 1412, 1417, 1424, 1425, 1429, 1432, 1433, 1436, 1439, 1440, 1442, 1453, 1456, 2521, 2665 },
    desert = { 1411, 1413, 1418, 1441, 1446, 1451, 1454 },
    frozen = { 1416, 1426, 1452, 1455 },
    jungle = { 1434, 1435, 1437, 1444, 1445, 1449, 2548, 2652 },
    corrupted = { 1419, 1420, 1421, 1422, 1423, 1430, 1431, 1443, 1448, 1458 },
    volcanic = { 1427, 1428 },
    arcane = { 1438, 1447, 1450, 1457, 2482 },
}
local ZONE_BIOMES = {}
-- Toutes les zones connues, pour le menu de l'éditeur.
NS.zoneMaps = {}
for biome, maps in pairs(BIOMES) do
    for _, mapID in ipairs(maps) do
        ZONE_BIOMES[mapID] = biome
        NS.zoneMaps[#NS.zoneMaps + 1] = mapID
    end
end

-- Enum.WeatherType de Forever 1.60.1 : 0 clair, 1 pluie, 2 neige, 3 tempête de sable, 4 autre.
local WEATHER_CONTEXTS = { [1] = "rain", [2] = "snow", [3] = "sandstorm" }
local TICK_SECONDS = 60   -- l'heure du jeu n'a pas d'événement : relue chaque minute
local MAX_MAP_DEPTH = 10  -- garde contre une boucle de cartes parentes

local function FilterSetting(key)
    for _, setting in ipairs(NS.placeSettings) do
        if setting.key == key then return setting end
    end
    for _, setting in ipairs(NS.filterSettings) do
        if setting.key == key then return setting end
    end
end

local function ShippedValues(id)
    for _, context in ipairs(NS.ambianceContexts) do
        if context.id == id then return context.values end
    end
end

-- Carte de la zone (première carte connue en remontant les parentes, sinon la carte de départ) et
-- son biome, tempéré si aucune carte n'est connue.
local function FindZone(mapID)
    local start = mapID
    for _ = 1, MAX_MAP_DEPTH do
        if not mapID or mapID == 0 then break end
        if ZONE_BIOMES[mapID] then return mapID, ZONE_BIOMES[mapID] end
        local info = C_Map.GetMapInfo(mapID)
        mapID = info and info.parentMapID
    end
    return start ~= 0 and start or nil, "temperate"
end

local function InDungeon()
    local inInstance, instanceType = IsInInstance()
    return inInstance and (instanceType == "party" or instanceType == "raid")
end

-- Zone du joueur et son biome. Carte illisible (écran de chargement) : dernière zone lue gardée,
-- pour ne pas retomber sur le tempéré le temps du chargement.
-- Donjon ou raid : opposé de son instanceID (jamais un uiMapID), biome « dungeon ».
local lastZone, lastBiome = nil, "temperate"
-- Carte illisible au-delà de ce délai (zone sans carte) : la zone d'avant n'est plus gardée.
local MAP_LOST_SECONDS = 300
local mapLostSince
function NS.CurrentZone()
    if InDungeon() then
        mapLostSince = nil   -- le temps passé en donjon ne compte pas comme carte perdue
        local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
        if not instanceID or instanceID <= 0 then return nil, "dungeon" end
        -- Nom gardé : hors du donjon, le jeu ne le donne plus.
        if name and name ~= "" then NS.db.ambiance.instanceNames[-instanceID] = name end
        return -instanceID, "dungeon"
    end
    local mapID = C_Map.GetBestMapForUnit("player")
    if mapID and mapID ~= 0 then
        lastZone, lastBiome = FindZone(mapID)
        mapLostSince = nil
    else
        mapLostSince = mapLostSince or GetTime()
        if GetTime() - mapLostSince > MAP_LOST_SECONDS then lastZone, lastBiome = nil, "temperate" end
    end
    return lastZone, lastBiome
end

-- Clé d'une sous-zone dans PanoramaDB.ambiance.zones : "<uiMapID>|<nom>". Rend la carte et le nom,
-- nil pour une autre clé.
local function ParseSubzone(key)
    if type(key) ~= "string" then return nil end
    local mapID, name = key:match("^(%d+)|(.+)$")
    return tonumber(mapID), name
end

-- Zone parente d'une sous-zone, nil pour une zone ou un contexte.
function NS.ParentZone(key)
    return (ParseSubzone(key))
end

-- Clé de zone (uiMapID, donjon négatif) ou de sous-zone, par opposition à un contexte livré.
function NS.IsZoneKey(id)
    return type(id) == "number" or ParseSubzone(id) ~= nil
end

-- Sous-zone du joueur dans la zone `zone` (NS.CurrentZone) : clé et nom ; nil en donjon, sans
-- zone ou sans sous-zone.
function NS.CurrentSubzone(zone)
    if not zone or zone < 0 or not GetSubZoneText then return nil end
    local name = GetSubZoneText()
    if type(name) ~= "string" or name == "" then return nil end
    return zone .. "|" .. name, name
end

-- Zone dont la règle s'applique : sous-zone réglée par le joueur, sinon zone. Puis le biome.
function NS.RuleZone()
    local zone, biome = NS.CurrentZone()
    local subzone = NS.CurrentSubzone(zone)
    if subzone and NS.db.ambiance.zones[subzone] then return subzone, biome end
    return zone, biome
end

-- Biome d'une zone rendue par NS.CurrentZone : carte connue, ou carte inconnue comptée tempérée.
-- Sous-zone : biome de sa zone.
function NS.ZoneBiome(mapID)
    mapID = ParseSubzone(mapID) or mapID
    if mapID < 0 then return "dungeon" end
    return ZONE_BIOMES[mapID] or "temperate"
end

function NS.ZoneName(mapID)
    local parent, subzone = ParseSubzone(mapID)
    if parent then return subzone .. " · " .. NS.ZoneName(parent) end
    if mapID < 0 then
        local name = NS.db.ambiance.instanceNames[mapID]
        return type(name) == "string" and name or L.AMBIANCE_DUNGEON
    end
    local info = C_Map.GetMapInfo(mapID)
    return info and info.name or L.AMBIANCE_ZONE_UNKNOWN:format(mapID)
end

-- Nom du continent d'une zone, pour ranger le menu « Toutes les zones » ; nil si le jeu ne le dit pas.
function NS.ZoneContinent(mapID)
    for _ = 1, MAX_MAP_DEPTH do
        local info = C_Map.GetMapInfo(mapID)
        if not info then return nil end
        if info.mapType == Enum.UIMapType.Continent then return info.name end
        mapID = info.parentMapID
        if not mapID or mapID == 0 then return nil end
    end
end

-- Valeurs dont part une zone sans réglage propre, et qu'elle retrouve au bouton Défaut : sa zone
-- réglée pour une sous-zone, sinon son biome.
function NS.ZoneSource(mapID)
    return NS.db.ambiance.zones[ParseSubzone(mapID) or false] or NS.db.ambiance.contexts[NS.ZoneBiome(mapID)]
end

-- Réglage propre à une zone, copié de son biome : la zone garde ensuite ses valeurs.
function NS.CustomizeZone(mapID)
    local zones = NS.db.ambiance.zones
    if zones[mapID] then return zones[mapID] end
    local biome = NS.ZoneBiome(mapID)
    local source = NS.ZoneSource(mapID)
    local values = {}
    for key in pairs(ShippedValues(biome)) do values[key] = source[key] end
    zones[mapID] = values
    return values
end

-- Valeurs lues dans PanoramaDB : contexte absent ou valeur invalide remplacé par la valeur livrée ;
-- zone illisible supprimée, valeur invalide d'une zone remplacée par celle de son biome (sous-zone :
-- de sa zone réglée d'abord). Rend le
-- nombre de valeurs présentes mais invalides.
function NS.LoadAmbiance(db)
    local reset = 0
    local function Reset(values, key, default)
        if values[key] ~= nil then reset = reset + 1 end
        values[key] = default
    end
    if type(db.ambiance) ~= "table" then Reset(db, "ambiance", {}) end
    local ambiance = db.ambiance
    if type(ambiance.enabled) ~= "boolean" then Reset(ambiance, "enabled", false) end
    -- Selon le lieu et Jour et nuit ne marchent pas ensemble : Selon le lieu garde la main.
    if ambiance.enabled and type(db.filters) == "table" then db.filters.autoDayNight = false end
    if type(ambiance.contexts) ~= "table" then Reset(ambiance, "contexts", {}) end
    for _, context in ipairs(NS.ambianceContexts) do
        local values = ambiance.contexts[context.id]
        if type(values) ~= "table" then
            values = {}
            Reset(ambiance.contexts, context.id, values)
        end
        for key, shipped in pairs(context.values) do
            if not NS.IsValidFilter(FilterSetting(key), values[key]) then Reset(values, key, shipped) end
        end
    end
    if type(ambiance.zones) ~= "table" then Reset(ambiance, "zones", {}) end
    if type(ambiance.instanceNames) ~= "table" then ambiance.instanceNames = {} end
    for mapID, values in pairs(ambiance.zones) do
        if not NS.IsZoneKey(mapID) or type(values) ~= "table" then
            reset = reset + 1
            ambiance.zones[mapID] = nil
        else
            local biome = NS.ZoneBiome(mapID)
            -- Sous-zone : valeur de sa zone réglée si elle est valide, sinon du biome.
            local parent = ambiance.zones[ParseSubzone(mapID) or false]
            if type(parent) ~= "table" then parent = nil end
            for key in pairs(ShippedValues(biome)) do
                local setting = FilterSetting(key)
                if not NS.IsValidFilter(setting, values[key]) then
                    local fallback = parent and parent[key]
                    if not NS.IsValidFilter(setting, fallback) then fallback = ambiance.contexts[biome][key] end
                    Reset(values, key, fallback)
                end
            end
        end
    end
    return reset
end

-- Moment de la journée : signal jour/nuit du jeu (celui de l'indicateur de la minicarte), heure en
-- repli. Aube et crépuscule n'ont pas de signal : heure du serveur, dans la part « jour » du jeu.
function NS.CurrentMoment()
    local hour = GetGameTime()
    local isDay = C_DateAndTime and C_DateAndTime.IsDayTime and C_DateAndTime.IsDayTime()
    if isDay == nil then isDay = hour >= 5 and hour < 21 end
    if not isDay then return "night" end
    return (hour < 7 or hour >= 19) and "dusk" or "day"
end

-- Part de nuit, de 0 (jour) à 1 (nuit) : 1 quand le jeu dit nuit ; le jour, montée de 19 h à 21 h
-- et descente de 5 h à 7 h (heure du serveur), relue à chaque minute par le minuteur de l'ambiance.
function NS.NightFactor()
    if NS.CurrentMoment() == "night" then return 1 end
    local hour, minute = GetGameTime()
    local time = hour + minute / 60
    if time >= 19 then return math.min(1, (time - 19) / 2) end
    if time < 7 then return math.min(1, (7 - time) / 2) end
    return 0
end

-- Poids de l'aube et de l'heure dorée, de 0 à 1 : pleins à 6 h et à 18 h (heure du serveur), nuls
-- à une heure de distance. Relus à chaque minute par le minuteur de l'ambiance.
function NS.PhaseFactors()
    local hour, minute = GetGameTime()
    local time = hour + minute / 60
    local function Peak(center) return math.max(0, 1 - math.abs(time - center)) end
    return Peak(6), Peak(18)
end

-- Lieu, du plus précis au plus général : donjon ou raid, auberge, intérieur, météo, ville, biome. Puis moment de la
-- journée (signal jour/nuit du jeu, heure du serveur pour l'aube et le crépuscule) ;
-- nil sous un toit (donjon, intérieur) : pas de ciel. Avec le biome ou le donjon,
-- identifiant de la zone (sous-zone réglée par le joueur, sinon NS.CurrentZone), dont le réglage propre passe avant.
function NS.DetectAmbiance()
    if InDungeon() then return "dungeon", nil, (NS.CurrentZone()) end
    if IsIndoors() then return IsResting() and "inn" or "indoor" end
    local moment = NS.CurrentMoment()
    -- Effets météo coupés par le joueur (WeatherDensity 0) : rien à l'écran, pas d'ambiance météo.
    -- Réglage du joueur, pas la CVar : un préréglage de lieu qui coupe la météo ferait sinon quitter
    -- le lieu « pluie », donc son préréglage, à chaque passage.
    local weather = NS.db.values.WeatherDensity ~= 0 and C_Weather and C_Weather.GetCurrentWeather
        and C_Weather.GetCurrentWeather()
    if weather and WEATHER_CONTEXTS[weather.type] then return WEATHER_CONTEXTS[weather.type], moment end
    local zone, biome = NS.RuleZone()
    if IsResting() and not (zone and NS.db.ambiance.zones[zone]) then return "city", moment end
    return biome, moment, zone
end

local applied = {}
-- Valeurs posées sur le monde : filtres de base, ou ambiance du lieu et du moment en mode Selon le lieu.
-- NS.previewCustomFilter (onglet Mes filtres ouvert) : filtres de base avec le filtre du joueur ouvert.
local previewed = {}
function NS.AppliedFilters()
    local base = NS.db.filters
    if NS.previewCustomFilter then
        for key, value in pairs(base) do previewed[key] = value end
        previewed.customFilter = NS.previewCustomFilter
        return previewed
    end
    if not NS.db.ambiance.enabled then return base end
    local contexts = NS.db.ambiance.contexts
    local place, moment, zone = NS.DetectAmbiance()
    for key, value in pairs(zone and NS.db.ambiance.zones[zone] or contexts[place]) do applied[key] = value end
    if moment then
        applied.sky, applied.skyStrength = contexts[moment].sky, contexts[moment].skyStrength
    else
        applied.sky, applied.skyStrength = 0, 0
    end
    return applied
end

-- Réglages graphiques du lieu détecté, quel que soit le mode d'ambiance : index du préréglage, puis
-- distance de vue (valeur de farclip) ; nil : réglages du joueur.
-- Puis contraste, luminosité et gamma (valeurs des CVars) du filtre du joueur posé sur le monde
-- (aperçu de l'onglet Mes filtres compris) ; nil : réglages du joueur.
-- Préréglage ou distance d'un intérieur ou d'une météo laissé sur « Mes réglages » : la zone (réglage
-- propre, sinon biome) décide. Le filtre du joueur, lui, n'en hérite pas : il suit le rendu.
function NS.PlacePreset()
    local contexts, zones = NS.db.ambiance.contexts, NS.db.ambiance.zones
    local place, _, zone = NS.DetectAmbiance()
    local values, fallback = zone and zones[zone] or contexts[place], nil
    if not zone and place ~= "dungeon" then
        local current, biome = NS.RuleZone()
        fallback = current and zones[current] or contexts[biome]
    end
    local function Choice(key)
        local value = values[key]
        if value == 0 and fallback then value = fallback[key] end
        return value ~= 0 and value or nil
    end
    local viewDistance = Choice("viewDistance")
    local custom = NS.db.customFilters[NS.AppliedFilters().customFilter]
    local function Image(key)
        local index = custom and custom[key]
        return index and index ~= 0 and NS.imageValues[key][index] or nil
    end
    return Choice("preset"), viewDistance and NS.placeViewDistances[viewDistance],
        Image("contrast"), Image("brightness"), Image("gamma")
end

-- Réglages graphiques d'un lieu en clair (« Bas · 400 ») ; nil : réglages du joueur.
function NS.PlacePresetText(preset, viewDistance)
    -- Preset du lieu supprimé en combat : index périmé jusqu'à la réécriture du lieu.
    local text = preset and NS.presets[preset] and NS.presets[preset].label
    if viewDistance then text = (text and text .. " · " or "") .. viewDistance end
    return text
end

local function ContextLabel(id)
    for _, context in ipairs(NS.ambianceContexts) do
        if context.id == id then return L[context.label] end
    end
end

-- Contexte détecté, en clair : lieu (ou zone réglée), puis moment de la journée dehors.
function NS.DetectedText()
    local place, moment, zone = NS.DetectAmbiance()
    local detected = zone and NS.db.ambiance.zones[zone] and NS.ZoneName(zone) or ContextLabel(place)
    if not zone then
        -- Donjon, intérieur ou météo : le réglage propre de la zone attend, le dire.
        local current = NS.RuleZone()
        if current and NS.db.ambiance.zones[current] then
            detected = L.AMBIANCE_OVER_ZONE:format(detected, NS.ZoneName(current))
        end
    end
    if moment then detected = detected .. " · " .. ContextLabel(moment) end
    local graphics = NS.PlacePresetText(NS.PlacePreset())
    if graphics then detected = detected .. " · " .. graphics end
    return detected
end

-- Diagnostic (/pano status) : contexte détecté et valeurs posées sur le monde, dans le chat. Filtre du
-- joueur nommé : il remplace la teinte, la vignette et le grain affichés.
-- Intensités des teintes : celles du rendu (voir RenderValues), part de nuit comprise ; pendant un
-- fondu, valeurs visées.
function NS.PrintStatus()
    local function Values(filters, keys)
        local parts = {}
        for _, key in ipairs(keys) do
            local setting, value = FilterSetting(key), filters[key]
            if setting.names then
                value = setting.names[value]
            elseif type(value) == "boolean" then
                value = value and YES or NO
            end
            -- Valeur sans nom (fichier édité à la main) : « ? », pas « nil » ni un identifiant.
            parts[#parts + 1] = setting.label .. ": " .. (value == nil and "?" or tostring(value))
        end
        return table.concat(parts, ", ")
    end
    local base, shown = NS.db.filters, {}
    local night = base.autoDayNight and NS.NightFactor() or 0
    for _, key in ipairs(NS.ambianceKeys) do shown[key] = NS.AppliedFilters()[key] end
    if base.autoDayNight then shown.tint, shown.tintStrength = base.tintDay, base.tintDayStrength end
    -- La teinte de nuit remplace la teinte, qui s'efface d'autant.
    shown.tintStrength = math.floor(shown.tintStrength * (1 - night) + 0.5)
    print(L.PREFIX .. L.AMBIANCE_AUTO .. ": " .. (NS.db.ambiance.enabled and YES or NO) .. ". "
        .. L.AMBIANCE_DETECTED:format(NS.DetectedText()))
    print(L.PREFIX .. Values(shown, NS.ambianceKeys) .. ", " .. Values(base, { "letterbox" }))
    local line = Values(base, { "autoDayNight" })
    if base.autoDayNight then
        shown.tintNight = base.tintNight
        shown.tintNightStrength = math.floor(base.tintNightStrength * night + 0.5)
        line = line .. ", " .. Values(shown, { "tintNight", "tintNightStrength" }) .. ", "
            .. L.AMBIANCE_NIGHT .. ": " .. math.floor(night * 100 + 0.5) .. " %"
        -- Aube et heure dorée en cours : teinte et part.
        local dawn, golden = NS.PhaseFactors()
        for _, phase in ipairs({ { "tintDawn", dawn }, { "tintGolden", golden } }) do
            local key, weight = phase[1], phase[2]
            if weight > 0 and base[key] ~= 0 then
                line = line .. ", " .. Values(base, { key }) .. " " .. math.floor(weight * 100 + 0.5) .. " %"
            end
        end
    end
    print(L.PREFIX .. line)
    if NS.FiltersHidden() then print(L.PREFIX .. L.STATUS_FILTERS_HIDDEN) end
    if #NS.missingEvents > 0 then
        print(L.PREFIX .. L.STATUS_EVENTS_MISSING:format(table.concat(NS.missingEvents, ", ")))
    end
end

-- Zone, intérieur, météo ou heure changés : filtres reposés en fondu si l'ambiance ou le jour/nuit
-- automatique est actif, réglages graphiques du lieu posés dans tous les cas (NS.ApplyFilters s'en
-- charge), ligne d'état relue.
function NS.UpdateAmbiance()
    if NS.db.ambiance.enabled or NS.db.filters.autoDayNight then
        NS.ApplyFilters(true)
    else
        NS.ApplyPlacePreset()
    end
    if NS.RefreshOptions then NS.RefreshOptions() end
end

local function Tick()
    C_Timer.After(TICK_SECONDS, Tick)   -- réarmé d'abord : une erreur ne coupe pas le minuteur
    NS.UpdateAmbiance()
end

function NS.StartAmbiance()
    C_Timer.After(TICK_SECONDS, Tick)
end
