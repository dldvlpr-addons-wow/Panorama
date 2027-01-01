-- Test temporaire. Valeurs relevées juste après suppression de Config.wtf (détection du matériel).
-- CVar absente du relevé : le jeu ne l'a pas écrite, valeur attendue = défaut moteur.
-- Clés en minuscules : la casse des noms de CVar varie.
local detected = {
    cameradistancemaxzoomfactor = "1",
    depthbasedopacity = "0",
    doodadlodscale = "75",
    entityloddist = "5",
    farclip = "3000",
    lodobjectfadescale = "80",
    projectedtextures = "1",
    rippledetail = "0",
    shadowtexturesize = "512",
    spellclutter = "1",
    volumefoglevel = "1",
    weatherdensity = "0",
}
local names = {
    "bloomUserMult",
    "Brightness",
    "cameraDistanceMaxZoomFactor",
    "cameraZoomSpeed",
    "Contrast",
    "DepthBasedOpacity",
    "detailDoodleDensity",
    "doodadLodScale",
    "entityLodDist",
    "farclip",
    "ffxDeath",
    "Gamma",
    "groundEffectDensity",
    "groundEffectDist",
    "groundEffectFade",
    "gxMultisample",
    "HDRBrightness",
    "HDRFactor",
    "HDROutput",
    "HDRPeakBrightness",
    "horizonfarclip",
    "horizonStart",
    "lodObjectCullSize",
    "lodObjectFadeScale",
    "LowLatencyMode",
    "particleMTDensity",
    "physicsLevel",
    "ProjectedTextures",
    "rawMouseEnable",
    "reflectionMode",
    "ResampleAlwaysSharpen",
    "ResampleSharpness",
    "rippleDetail",
    "screenshotQuality",
    "shadowLevel",
    "shadowSoft",
    "shadowTextureSize",
    "skyCloudLod",
    "spellClutter",
    "SSAO",
    "SSFX",
    "sunShafts",
    "terrainLodDist",
    "useHDRBrightness",
    "useHDRPeakBrightness",
    "violenceLevel",
    "volumeFog",
    "volumeFogLevel",
    "waterDetail",
    "WeatherDensity",
    "wmoLodDist",
}

local function Same(a, b)
    local x, y = tonumber(a), tonumber(b)
    if x and y then return math.abs(x - y) < 0.001 end
    return a == b
end

local function Check()
    local same, checked = 0, 0
    print("|cff33ff99DetectionCheck|r hwDetect = " .. tostring(GetCVar("hwDetect")))
    for _, name in ipairs(names) do
        local value = GetCVar(name)
        if value ~= nil then
            checked = checked + 1
            local expected = detected[name:lower()] or GetCVarDefault(name)
            if Same(value, expected) then
                same = same + 1
            else
                print(("  %s = %s, détection %s%s"):format(name, value, tostring(expected),
                    detected[name:lower()] and "" or " (défaut moteur)"))
            end
        end
    end
    print(("|cff33ff99DetectionCheck|r %d / %d identiques à la détection"):format(same, checked))
end

-- /detectcheck bounds : bornes réelles des CVars dont Panorama n'a pas relevé la plage. Pour chaque
-- CVar, écriture puis relecture : valeur relue égale = acceptée ; autre valeur = refusée, ou bornée
-- par le moteur (la valeur relue est alors la borne). Dichotomie entre la valeur actuelle et
-- ±cap, à la résolution `step` ; cap : 10 pour les CVars à niveaux (qualités du menu), environ dix
-- fois le maximum du curseur de Panorama sinon. Hors combat, une CVar toutes les BOUND_DELAY
-- secondes. Une CVar de qualité peut réécrire d'autres CVars : toutes les CVars de `names` et de
-- `probed` sont relevées avant et remises à la fin. Désactiver Panorama avant : il recopie dans
-- PanoramaDB chaque CVar écrite (CVAR_UPDATE).
local BOUND_DELAY = 0.5
-- { CVar, pas, cap }. Jamais shadowNumCascades : 0 avec des ombres actives fait planter le client.
local probed = {
    { "lodObjectCullSize", 1, 1000 }, { "lodObjectFadeScale", 1, 4000 }, { "groundEffectFade", 1, 4000 },
    { "terrainLodDist", 1, 10000 }, { "wmoLodDist", 1, 10000 }, { "entityLodDist", 1, 500 },
    { "doodadLodScale", 1, 1000 }, { "horizonStart", 1, 80000 }, { "bloomUserMult", 0.1, 10 },
    { "HDRPeakBrightness", 1, 20000 }, { "HDRBrightness", 1, 10000 }, { "HDRFactor", 0.1, 100 },
    { "graphicsComputeEffects", 1, 10 }, { "graphicsLightMode", 1, 10 }, { "graphicsSpellDensity", 1, 10 },
    { "particleDensity", 1, 1000 }, { "shadowMode", 1, 10 },
    { "componentTexLoadLimit", 1, 1280 }, { "componentTexCacheSize", 1, 1280 }, { "bodyQuota", 1, 2000 },
}
-- Valeurs relevées avant la passe, remises à la fin.
local snapshot = {}

-- Rend la valeur relue si `value` est acceptée telle quelle, sinon false et la valeur relue.
local function Try(name, value, step)
    C_CVar.SetCVar(name, tostring(value))
    local read = tonumber(C_CVar.GetCVar(name))
    return read ~= nil and math.abs(read - value) < step / 2, read
end

-- Borne dans la direction `sign` (1 : max, -1 : min), depuis `start` acceptée.
local function Bound(name, step, cap, start, sign)
    local far = sign * cap
    -- Valeur de départ remise : un refus la laisse en place, une autre valeur relue est une borne.
    C_CVar.SetCVar(name, tostring(start))
    local accepted, read = Try(name, far, step)
    if accepted then return (sign > 0 and ">= " or "<= ") .. far end
    -- Bornée par le moteur : la valeur relue est la borne.
    if read and math.abs(read - start) >= step / 2 then return tostring(read) .. " (bornée)" end
    local good, bad = start, far
    while math.abs(bad - good) > step do
        local middle = math.floor((good + bad) / 2 / step + 0.5) * step
        if middle == good or middle == bad then break end
        if Try(name, middle, step) then good = middle else bad = middle end
    end
    return tostring(good)
end

local function ProbeBounds(index)
    index = index or 1
    local entry = probed[index]
    if not entry or InCombatLockdown() then
        for name, value in pairs(snapshot) do
            if C_CVar.GetCVar(name) ~= value then C_CVar.SetCVar(name, value) end
        end
        return print("|cff33ff99DetectionCheck|r bornes : " .. (entry and "arrêté, en combat" or "fini")
            .. ", valeurs d'avant la passe remises.")
    end
    local name, step, cap = entry[1], entry[2], entry[3]
    local original = C_CVar.GetCVar(name)
    local start = tonumber(original)
    if start then
        local ok, low, high = pcall(function()
            return Bound(name, step, cap, start, -1), Bound(name, step, cap, start, 1)
        end)
        C_CVar.SetCVar(name, original)
        if ok then
            print(("  %s : min %s, max %s (actuelle %s)"):format(name, low, high, original))
        else
            print(("  %s : erreur %s"):format(name, tostring(low)))
        end
    else
        print(("  %s : absente du client"):format(name))
    end
    C_Timer.After(BOUND_DELAY, function() ProbeBounds(index + 1) end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(3, Check)
end)
SLASH_DETECTIONCHECK1 = "/detectcheck"
SlashCmdList.DETECTIONCHECK = function(message)
    if strtrim(message or ""):lower() == "bounds" then
        print("|cff33ff99DetectionCheck|r bornes : " .. #probed .. " CVars, une toutes les " .. BOUND_DELAY .. " s.")
        snapshot = {}
        for _, name in ipairs(names) do snapshot[name] = C_CVar.GetCVar(name) end
        for _, entry in ipairs(probed) do snapshot[entry[1]] = C_CVar.GetCVar(entry[1]) end
        return ProbeBounds()
    end
    Check()
end
