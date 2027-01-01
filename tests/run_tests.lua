-- Vérification hors du jeu : lua tests/run_tests.lua (depuis la racine de l'addon).
local cvars, combat, handler, written
C_CVar = {
    GetCVar = function(name) return cvars[name] end,
    SetCVar = function(name, value) cvars[name] = value; written[#written + 1] = name end,
}
InCombatLockdown = function() return combat end
GetCVarDefault = function() return nil end
-- Minuteries gardées sans être lancées : le test les déclenche lui-même.
local timers = {}
-- Minuterie à 1 s de PLAYER_LOGIN (fenêtres Nouveautés et Bienvenue) rangée à part : elle ne
-- décale pas l'ordre des minuteries que les tests déclenchent avec table.remove(timers, 1).
local welcomeTimers = {}
C_Timer = { After = function(delay, callback)
    local list = delay == 1 and welcomeTimers or timers
    list[#list + 1] = { delay = delay, callback = callback }
end }
-- Horloge du jeu, avancée à la main par les tests.
local now = 0
GetTime = function() return now end
-- Midi, jour : remplacés plus bas par les tests de l'ambiance.
GetGameTime = function() return 12, 0 end
C_DateAndTime = { IsDayTime = function() return true end }
local bands
frame = { events = {},
          RegisterEvent = function(self, event) self.events[event] = true end,
          UnregisterEvent = function(self, event) self.events[event] = nil end,
          SetScript = function(self, script, fn)
              if script == "OnEvent" then handler = fn elseif script == "OnUpdate" then self.onUpdate = fn end
          end,
          -- Calque des filtres (Filter.lua) : écran de 1000 de haut.
          SetAllPoints = function() end, SetFrameStrata = function() end, SetFrameLevel = function() end, GetHeight = function() return 1000 end,
          GetWidth = function() return 1600 end,
          SetShown = function(self, shown) self.shown = shown end,
          CreateTexture = function()
              local noop = function() end
              local texture = { SetPoint = noop, SetAllPoints = noop, SetTexture = noop, SetBlendMode = noop,
                                SetTexCoord = noop,
                                SetHeight = function(self, height) self.height = height end,
                                SetGradient = function(self, _, bottom, top) self.gradient = { bottom, top } end,
                                SetColorTexture = function(self, r, g, b) self.color = { r, g, b } end,
                                SetShown = function(self, shown) self.shown = shown end,
                                SetAlpha = function(self, alpha) self.alpha = alpha end }
              bands[#bands + 1] = texture
              return texture
          end }
WorldFrame = {}
CreateColor = function(r, g, b, a)
    return { r = r, g = g, b = b, a = a,
             SetRGBA = function(self, nr, ng, nb, na) self.r, self.g, self.b, self.a = nr, ng, nb, na end }
end
CreateFrame = function() return frame end
SlashCmdList = {}
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
GetLocale = function() return "frFR" end
local LOCALES = { "enUS", "frFR", "deDE", "esES", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

-- .toc : chaque fichier listé existe et compile en Lua 5.1 (loadfile = luac -p), et chaque .lua
-- livré est listé. tests/ et .claude/ ne sont pas livrés (.pkgmeta).
local listed = {}
for rawLine in io.lines("Panorama.toc") do
    local line = rawLine:gsub("\r$", "")
    if line ~= "" and not line:find("^#") then
        local path = line:gsub("%s*%[.*$", ""):gsub("\\", "/")
        listed[path] = true
        assert(loadfile(path))
    end
end
-- Windows : chemins absolus, dossier courant retiré.
local windows = package.config:sub(1, 1) == "\\"
local folder = windows and io.popen("cd"):read("*l") or "."
local found = io.popen(windows and "dir /b /s /a-d *.lua" or "find . -name '*.lua'")
local foundCount = 0
for foundPath in found:lines() do
    local path = foundPath:gsub("\r$", ""):sub(#folder + 2):gsub("\\", "/")
    if not path:find("^tests/") and not path:find("^%.") then
        foundCount = foundCount + 1
        assert(listed[path], path .. " absent du .toc")
    end
end
found:close()
assert(foundCount > 0, "aucun fichier .lua trouvé : contrôle du .toc sans effet")

-- `beforeLoaded` : reçoit l'addon juste avant ADDON_LOADED, pour charger d'autres fichiers comme le jeu.
local function Load(savedVariables, extraCVars, beforeLoaded)
    cvars = { cameraDistanceMaxZoomFactor = "2.6", farclip = "1000", ffxDeath = "1", gxMultisample = "1", rippleDetail = "2" }
    for name, value in pairs(extraCVars or {}) do cvars[name] = value end
    combat, written = false, {}
    frame.events = {}
    for index = #timers, 1, -1 do timers[index] = nil end
    for index = #welcomeTimers, 1, -1 do welcomeTimers[index] = nil end
    local ns = {}
    for _, code in ipairs(LOCALES) do assert(loadfile("Locale/" .. code .. ".lua"))("Panorama", ns) end
    assert(loadfile("Panorama.lua"))("Panorama", ns)
    assert(loadfile("Filter.lua"))("Panorama", ns)
    assert(loadfile("Ambiance.lua"))("Panorama", ns)
    if beforeLoaded then beforeLoaded(ns) end
    PanoramaDB = savedVariables
    handler(frame, "ADDON_LOADED", "Panorama")
    return ns
end

-- Premier lancement : les valeurs actuelles du jeu sont reprises, pas le preset.
-- Ambiance. Contexte du joueur simulé : hors instance, dehors, temps clair, midi, en Elwynn (1429).
-- Cartes : 1426 Dun Morogh -> 1415 Royaumes de l'Est -> 947 Azeroth ; 9999 inconnue sous 1414 Kalimdor.
local instance, indoors, weather, hour, mapID = { false }, false, { type = 0, intensity = 0 }, 12, 1429
local parents = { [1426] = 1415, [1415] = 947, [947] = 0, [9999] = 1414, [1414] = 947, [5555] = 1426 }
IsInInstance = function() return instance[1], instance[2] end
IsIndoors = function() return indoors end
-- Zone de repos (auberge, ville) et nom de la sous-zone affiché par le jeu.
local resting, subzoneText = false, ""
IsResting = function() return resting end
GetSubZoneText = function() return subzoneText end
C_Weather = { GetCurrentWeather = function() return weather end }
local minute = 0
GetGameTime = function() return hour, minute end
local isDayTime   -- nil : signal du jeu absent, heure seule
C_DateAndTime = { IsDayTime = function() return isDayTime end }
C_Map = { GetBestMapForUnit = function() return mapID end,
          GetMapInfo = function(id)
              return parents[id] and { mapID = id, parentMapID = parents[id], mapType = id == 1415 and 2 or 3,
                                       name = id == 1415 and "Royaumes de l'Est" or nil }
          end }
Enum = { UIMapType = { Continent = 2 } }
-- Donjon ou raid : nom et instanceID (1er et 8e retours de GetInstanceInfo).
local instanceName, instanceID
GetInstanceInfo = function() return instanceName, instance[2], nil, nil, nil, nil, nil, instanceID end
local function FindSetting(list, cvar)
    for _, setting in ipairs(list) do if setting.cvar == cvar then return setting end end
end
local ns = Load(nil)

-- Traductions : aucune clé hors de enUS, chaque réglage a son libellé et sa bulle d'aide.
for _, code in ipairs(LOCALES) do
    for key in pairs(ns.locales[code]) do
        assert(ns.locales.enUS[key], code .. " : clé inconnue de enUS " .. key)
    end
end
-- Chaque clé lue par le code (L.X) existe dans enUS : une clé absente lève à la concaténation.
for sourcePath in pairs(listed) do
    local code = assert(io.open(sourcePath, "rb")):read("*a")
    -- Les traductions (Locale/) sont vérifiées plus haut.
    for key in (sourcePath:find("/") and "" or code):gmatch("%f[%w_]L%.([%u_][%u%d_]*)") do
        assert(ns.locales.enUS[key], sourcePath .. " : clé absente de enUS " .. key)
    end
end
-- Titre de section traduit au chargement (setting.title), clé dans setting.titleKey : comparer la clé.
local optionsCode = assert(io.open("Options.lua", "rb")):read("*a")
assert(not optionsCode:find("ReloadUI%s*%("), "ReloadUI est bloqué depuis un addon sur WoW Forever")
assert(not optionsCode:find('setting%.title == "SECTION_') and optionsCode:find('setting.titleKey == "SECTION_LOOK_FILTER"', 1, true),
    "Options : sections de règle créées sur la clé du titre")
for _, list in ipairs({ ns.settings, ns.filterSettings, ns.customFilterSettings }) do
    for _, setting in ipairs(list) do
        assert(setting.title or setting.subtitle or (setting.label and setting.tip),
            "texte manquant " .. tostring(setting.cvar or setting.key))
    end
end
local doubled = 0
for _, setting in ipairs(ns.settings) do
    if setting.menu then doubled = doubled + 1 end
end
assert(doubled == 30 and ns.L.ALSO_IN_MENU:format(ns.L.MENU_SSAO):find("SSAO"), "menus du jeu marqués")
assert(ns.presets[3].label == "Élevé" and ns.L.PREFIX == ns.locales.frFR.PREFIX, "langue du client")
assert(PanoramaDB.values.farclip == 1000 and PanoramaDB.values.ffxDeath == true
    and PanoramaDB.values.gxMultisample == 1, "valeurs du jeu reprises")
handler(frame, "PLAYER_LOGIN")
assert(cvars.farclip == "1000" and cvars.ffxDeath == "1" and cvars.gxMultisample == "1", "rien de changé")

-- Changement hors du panneau (/console) : PanoramaDB suit la CVar, même au-delà du curseur.
cvars.farclip = "9000"
handler(frame, "CVAR_UPDATE", "farClip")
assert(PanoramaDB.values.farclip == 9000, "CVAR_UPDATE suivi sans borne")

-- Le client charge ses CVars après PLAYER_LOGIN : réglage touché réécrit par-dessus, réglage du
-- jeu relu, CVAR_UPDATE écouté seulement une fois VARIABLES_LOADED, PLAYER_ENTERING_WORLD et le
-- délai après PLAYER_LOGIN passés, dans n'importe quel ordre.
for _, order in ipairs({ { "VARIABLES_LOADED", "PLAYER_ENTERING_WORLD", "timer" },
                         { "PLAYER_ENTERING_WORLD", "timer", "VARIABLES_LOADED" },
                         { "timer", "VARIABLES_LOADED", "PLAYER_ENTERING_WORLD" } }) do
    Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } })
    handler(frame, "PLAYER_LOGIN")
    assert(cvars.farclip == "3000" and not frame.events.CVAR_UPDATE, "CVAR_UPDATE pas écouté à PLAYER_LOGIN")
    assert(#timers == 1 and timers[1].delay == 4.35 and #welcomeTimers == 1, "délai programmé à PLAYER_LOGIN")
    cvars.farclip, cvars.cameraDistanceMaxZoomFactor = "1000", "3.5"
    local function Step(name)
        if name == "timer" then table.remove(timers, 1).callback() else handler(frame, name) end
    end
    Step(order[1])
    Step(order[2])
    assert(cvars.farclip == "1000" and not frame.events.CVAR_UPDATE, "attente de la dernière étape")
    Step(order[3])
    assert(cvars.farclip == "3000" and PanoramaDB.values.farclip == 3000, "réglage touché réécrit après le chargement")
    assert(PanoramaDB.values.cameraDistanceMaxZoomFactor == 3.5, "réglage du jeu relu après le chargement")
    assert(frame.events.CVAR_UPDATE and not frame.events.PLAYER_ENTERING_WORLD, "CVAR_UPDATE écouté, une seule passe")
end

-- Valeurs sauvegardées hors limites, de mauvais type ou hors choix.
Load({ values = { farclip = 9000, cameraDistanceMaxZoomFactor = 4, ffxDeath = "oui", gxMultisample = 3 } })
assert(PanoramaDB.values.farclip == 9000, "farclip /console gardé")
assert(PanoramaDB.values.cameraDistanceMaxZoomFactor == 4, "zoom caméra /console gardé")
assert(PanoramaDB.values.ffxDeath == false, "booléen invalide remplacé par défaut")
assert(PanoramaDB.values.gxMultisample == 8, "choix invalide remplacé par défaut")
-- shadowNumCascades 0 avec des ombres actives fait planter le client : jamais écrit, jamais mesuré.
do
    local nsC = Load({ schema = 2, values = { shadowNumCascades = 0 }, touched = { shadowNumCascades = true },
        origin = { shadowNumCascades = 0 } }, { shadowNumCascades = "3", shadowMode = "3" })
    local cascades
    for _, setting in ipairs(nsC.settings) do
        if setting.cvar == "shadowNumCascades" then cascades = setting end
    end
    handler(frame, "PLAYER_LOGIN")
    assert(PanoramaDB.values.shadowNumCascades == 1 and cvars.shadowNumCascades == "1", "cascades : minimum 1")
    assert(nsC.GameDefault(cascades) == 1, "cascades : défaut jamais 0")
    nsC.ApplyValues({ { setting = cascades, value = 0 } })
    assert(cvars.shadowNumCascades == "1", "cascades : 0 appliqué devient 1")
    -- 0 porté par le jeu : réglage non touché, réapplication coupée, /console.
    Load({ schema = 2, values = {} }, { shadowNumCascades = "0" })
    handler(frame, "PLAYER_LOGIN")
    assert(cvars.shadowNumCascades == "1", "cascades : non touché, 0 du jeu relevé")
    Load({ applyOnLogin = false, values = {} }, { shadowNumCascades = "0" })
    handler(frame, "PLAYER_LOGIN")
    assert(cvars.shadowNumCascades == "1", "cascades : réapplication coupée")
    cvars.shadowNumCascades = "0"
    handler(frame, "CVAR_UPDATE", "shadowNumCascades")
    assert(cvars.shadowNumCascades == "1", "cascades : /console à 0 relevé")
    -- Les cascades sont relevées avant que les ombres sauvegardées soient rallumées.
    Load({ schema = 2, values = { shadowMode = 3 }, touched = { shadowMode = true } },
        { shadowMode = "0", shadowNumCascades = "0" })
    local realSet, safe = C_CVar.SetCVar, true
    C_CVar.SetCVar = function(name, ...)
        if name == "shadowMode" and cvars.shadowNumCascades == "0" then safe = false end
        return realSet(name, ...)
    end
    handler(frame, "PLAYER_LOGIN")
    C_CVar.SetCVar = realSet
    assert(safe and cvars.shadowMode == "3" and cvars.shadowNumCascades == "1", "cascades : avant les ombres")
    -- Même ordre à la sortie du combat : réglages en attente parcourus ombres d'abord, le pire cas.
    Load({ schema = 2, values = { shadowMode = 3 }, touched = { shadowMode = true } },
        { shadowMode = "0", shadowNumCascades = "0" })
    combat = true
    handler(frame, "PLAYER_LOGIN")
    assert(cvars.shadowMode == "0" and cvars.shadowNumCascades == "0", "cascades : rien d'écrit en combat")
    combat, safe = false, true
    C_CVar.SetCVar = function(name, ...)
        if name == "shadowMode" and cvars.shadowNumCascades == "0" then safe = false end
        return realSet(name, ...)
    end
    local realPairs = pairs
    pairs = function(source)
        local keys, index = {}, 0
        for key in realPairs(source) do
            local first = type(key) == "table" and key.cvar == "shadowMode"
            table.insert(keys, first and 1 or #keys + 1, key)
        end
        return function()
            index = index + 1
            if keys[index] ~= nil then return keys[index], source[keys[index]] end
        end
    end
    handler(frame, "PLAYER_REGEN_ENABLED")
    pairs, C_CVar.SetCVar = realPairs, realSet
    assert(safe and cvars.shadowMode == "3" and cvars.shadowNumCascades == "1", "cascades : sortie de combat")
    local source = io.open("Measure.lua"):read("*a")
    assert(not source:find("shadowNumCascades = ", 1, true), "cascades : pas mesuré")
end
-- waterDetail 3 fait planter le client : une valeur sauvegardée à 3 redescend à 2.
Load({ values = { waterDetail = 3 } })
assert(PanoramaDB.values.waterDetail == 2, "waterDetail plafonné à 2")
cvars.waterDetail = "3"
handler(frame, "PLAYER_LOGIN")
assert(cvars.waterDetail == "2", "waterDetail réécrit à 2 à la connexion")
-- Plafond aussi au premier lancement, réapplication coupée, et après un CVAR_UPDATE à 3.
Load(nil, { waterDetail = "3" })
handler(frame, "PLAYER_LOGIN")
assert(cvars.waterDetail == "2", "plafond au premier lancement")
Load({ applyOnLogin = false, values = {} }, { waterDetail = "3" })
handler(frame, "PLAYER_LOGIN")
assert(cvars.waterDetail == "2" and #written == 1, "plafond seul, réapplication coupée")
cvars.waterDetail = "3"
handler(frame, "CVAR_UPDATE", "waterDetail")
assert(cvars.waterDetail == "2", "plafond après CVAR_UPDATE")
-- Brouillard : le jeu le repasse à 4, ramené à 3 (plafond du curseur).
cvars.volumeFogLevel = "4"
handler(frame, "CVAR_UPDATE", "volumeFogLevel")
assert(cvars.volumeFogLevel == "3" and PanoramaDB.values.volumeFogLevel == 3, "volumeFogLevel plafonné à 3")
Load({ values = { farclip = 9000, cameraDistanceMaxZoomFactor = 4, ffxDeath = "oui", gxMultisample = 3 } })
assert(PanoramaDB.applyOnLogin == true)

-- En combat : rien n'est écrit, tout part à la sortie du combat.
combat = true
handler(frame, "PLAYER_LOGIN")
assert(#written == 0, "aucune écriture en combat")
combat = false
handler(frame, "PLAYER_REGEN_ENABLED")
assert(cvars.farclip == "9000" and cvars.ffxDeath == "0" and cvars.gxMultisample == "8")
-- Seules les CVars connues du client sont écrites.
assert(cvars.cameraDistanceMaxZoomFactor == "4", "zoom caméra réécrit à 4")
assert(#written == 4, "CVars inconnues ignorées, écrit " .. #written)

-- Ticket #11 : seul un réglage touché dans Panorama est réécrit ; les autres suivent le jeu.
Load({ schema = 2, values = { farclip = 2000, ffxDeath = false }, touched = { ffxDeath = true } })
assert(PanoramaDB.values.farclip == 1000 and PanoramaDB.values.ffxDeath == false, "non touché : valeur du jeu")
handler(frame, "PLAYER_LOGIN")
assert(cvars.farclip == "1000" and cvars.ffxDeath == "0" and #written == 1, "seul le réglage touché écrit")
-- Valeur déjà égale dans le jeu : aucune écriture (une écriture peut recharger le décor).
written = {}
handler(frame, "PLAYER_LOGIN")
assert(#written == 0, "valeur égale réécrite")
-- Migration depuis une ancienne sauvegarde : valeur égale au jeu non marquée, différente marquée.
Load({ values = { farclip = 1000, gxMultisample = 4 }, touched = {} })
assert(PanoramaDB.schema == 2 and not PanoramaDB.touched.farclip and PanoramaDB.touched.gxMultisample,
    "migration des réglages touchés")
Load({ values = { ResampleSharpness = 0.1 + 0.2 } }, { ResampleSharpness = "0.3" })
assert(PanoramaDB.values.ResampleSharpness == 0.3, "CVar de test présente")
assert(not PanoramaDB.touched.ResampleSharpness, "migration : arrondi du curseur ignoré")
Load({ applyOnLogin = false, values = { gxMultisample = 4 }, touched = {} })
assert(not PanoramaDB.touched.gxMultisample, "migration ignorée si réapplication coupée")

-- Réapplication coupée : PanoramaDB reprend les valeurs du jeu au chargement.
Load({ applyOnLogin = false, values = { farclip = 2000 } })
assert(PanoramaDB.values.farclip == 1000, "valeur du jeu reprise")
-- Préréglage : seules les CVars avec `levels` changent, les autres restent intactes.
print = function() end
Load(nil)
SlashCmdList.PANORAMA("low")
assert(cvars.farclip == "400" and cvars.gxMultisample == "1", "préréglage Bas écrit")
assert(cvars.ffxDeath == "1", "ffxDeath hors préréglage")
SlashCmdList.PANORAMA("extra")
assert(PanoramaDB.values.farclip == 7000 and cvars.gxMultisample == "8", "préréglage Extra écrit")

-- Avancé : jamais écrit à la connexion tant que non touché, écrit après NS.Change.
local ns2 = Load({ values = { rippleDetail = 0 } })
written = {}
handler(frame, "PLAYER_LOGIN")
for _, name in ipairs(written) do assert(name ~= "rippleDetail", "avancé non touché écrit") end
for _, setting in ipairs(ns2.settings) do
    if setting.cvar == "rippleDetail" then
        PanoramaDB.values.rippleDetail = 1
        ns2.Change(setting)
    end
end
assert(PanoramaDB.touched.rippleDetail and cvars.rippleDetail == "1", "NS.Change écrit et marque touché")
-- Écriture refusée sans erreur par le client : le panneau reprend la valeur du jeu.
local setCVar = C_CVar.SetCVar
C_CVar.SetCVar = function() return false end
for _, setting in ipairs(ns2.settings) do
    if setting.cvar == "farclip" then
        PanoramaDB.values.farclip = 3000
        ns2.Change(setting)
    end
end
assert(PanoramaDB.values.farclip == 1000, "valeur refusée remplacée par celle du jeu")
-- Même refus pour un changement fait en combat : relu après l'écriture de sortie de combat.
combat = true
for _, setting in ipairs(ns2.settings) do
    if setting.cvar == "farclip" then
        PanoramaDB.values.farclip = 3000
        ns2.Change(setting)
    end
end
assert(PanoramaDB.values.farclip == 3000, "en combat : valeur gardée jusqu'à l'écriture")
combat = false
handler(frame, "PLAYER_REGEN_ENABLED")
C_CVar.SetCVar = setCVar
assert(PanoramaDB.values.farclip == 1000, "refus après le combat : valeur du jeu reprise")
-- Annulation : le préréglage est défait, rien à annuler ensuite.
ns2 = Load(nil)
assert(not ns2.CanUndo(), "rien à annuler au départ")
SlashCmdList.PANORAMA("low")
assert(cvars.farclip == "400" and ns2.CanUndo())
SlashCmdList.PANORAMA("undo")
assert(cvars.farclip == "1000" and PanoramaDB.values.farclip == 1000, "annulation restaure")
assert(not ns2.CanUndo(), "annulation consommée")
assert(not PanoramaDB.touched.farclip, "annulation : réglage rendu au jeu")
-- Annulation en combat : écrite à la sortie du combat, même pour un réglage rendu au jeu.
SlashCmdList.PANORAMA("low")
combat = true
SlashCmdList.PANORAMA("undo")
assert(cvars.farclip == "400", "rien d'écrit en combat")
combat = false
handler(frame, "PLAYER_REGEN_ENABLED")
assert(cvars.farclip == "1000", "annulation écrite après le combat")

-- Remise à zéro complète : CVars à la valeur du jeu d'avant le premier changement (détection du
-- matériel : 3000) et rendues au jeu, filtres au défaut, annulable.
local nsReset = Load({ values = {}, filters = { grain = 50, letterbox = 10 } }, { farclip = "3000", hwDetect = "0" })
SlashCmdList.PANORAMA("low")
assert(PanoramaDB.origin.farclip == 3000, "origine gardée au premier changement")
SlashCmdList.PANORAMA("medium")
assert(PanoramaDB.origin.farclip == 3000, "origine gardée une seule fois")
cvars.cameraZoomSpeed = "35"   -- réglé par le jeu, jamais touché dans Panorama
SlashCmdList.PANORAMA("reset")
assert(cvars.cameraZoomSpeed == "35", "réglage non touché laissé au jeu")
assert(cvars.farclip == "3000" and not PanoramaDB.touched.farclip and nsReset.CanUndo(), "CVars remises au jeu")
assert(PanoramaDB.origin.farclip == nil, "origine oubliée avec le réglage rendu au jeu")
assert(cvars.hwDetect == "0", "toutes les origines gardées : pas de nouvelle détection du matériel")
assert(PanoramaDB.filters.grain == 0 and PanoramaDB.filters.letterbox == 0, "filtres remis au défaut")
bands = {}   -- calque de filtres créé par l'annulation (grain rendu)
SlashCmdList.PANORAMA("undo")
assert(cvars.farclip == "800" and PanoramaDB.touched.farclip and PanoramaDB.filters.grain == 50, "reset annulé")
assert(PanoramaDB.origin.farclip == 3000, "annulation : origine rendue")
-- Réglages touchés sans origine gardée (versions d'avant) : défaut du jeu pour tous les réglages : nombre, booléen "4" lu vrai, défaut vide ou hors `choices`
-- remplacé par celui de Panorama.
GetCVarDefault = function(name)
    return ({ farclip = "1000", spellClutter = "4", sunShafts = "", shadowTextureSize = "512" })[name]
end
cvars.spellClutter, cvars.sunShafts, cvars.shadowTextureSize = "0", "0", "1024"
PanoramaDB.values.spellClutter, PanoramaDB.values.sunShafts, PanoramaDB.values.shadowTextureSize = false, 0, 1024
PanoramaDB.touched.spellClutter, PanoramaDB.touched.sunShafts, PanoramaDB.touched.shadowTextureSize = true, true, true
SlashCmdList.PANORAMA("reset")
assert(cvars.hwDetect == "1", "réglage sans origine : détection du matériel au prochain lancement")
assert(cvars.farclip == "3000" and cvars.spellClutter == "4" and cvars.sunShafts == "2"
    and cvars.shadowTextureSize == "2048", "reset : défaut du jeu, repli sur le défaut de Panorama")
GetCVarDefault = function() return nil end
SlashCmdList.PANORAMA("undo")
assert(cvars.hwDetect == "0", "reset annulé : détection du matériel retirée")

-- Origine « non » (false) gardée au chargement, pas lue comme absente.
Load({ values = { shadowSoft = true }, touched = { shadowSoft = true }, origin = { shadowSoft = false } })
assert(PanoramaDB.origin.shadowSoft == false, "origine false gardée au chargement")

-- Réglage oui/non : « oui » après « non » rend le niveau du jeu d'avant (spellClutter 2), pas 1 ni le défaut.
do
    local nsLevel = Load(nil)
    local clutter = FindSetting(nsLevel.settings, "spellClutter")
    cvars.spellClutter = "2"
    PanoramaDB.values.spellClutter = false
    nsLevel.Apply(clutter)
    assert(cvars.spellClutter == "0", "non : 0 écrit")
    PanoramaDB.values.spellClutter = true
    nsLevel.Apply(clutter)
    assert(cvars.spellClutter == "2", "oui : niveau du jeu d'avant rendu")
end

-- Historique : plusieurs pas, Rétablir, file Rétablir vidée par une modification, 20 pas au plus.
local nsHistory = Load(nil)
SlashCmdList.PANORAMA("low")
nsHistory.Checkpoint()
PanoramaDB.filters.vignette = 40
SlashCmdList.PANORAMA("undo")
assert(PanoramaDB.filters.vignette == 0 and cvars.farclip == "400" and nsHistory.CanRedo(), "un pas annulé")
SlashCmdList.PANORAMA("undo")
assert(cvars.farclip == "1000" and not nsHistory.CanUndo(), "deux pas annulés")
SlashCmdList.PANORAMA("redo")
SlashCmdList.PANORAMA("redo")
assert(cvars.farclip == "400" and PanoramaDB.filters.vignette == 40 and not nsHistory.CanRedo(), "deux pas rétablis")
SlashCmdList.PANORAMA("undo")
nsHistory.Checkpoint()   -- modification sans effet : Rétablir gardé
assert(nsHistory.CanRedo(), "point sans effet : Rétablir gardé")
nsHistory.Checkpoint()
PanoramaDB.filters.vignette = 10
assert(not nsHistory.CanRedo(), "modification : Rétablir vidé")
for step = 1, 25 do
    nsHistory.Checkpoint()
    PanoramaDB.filters.grain = step
end
for _ = 1, 25 do SlashCmdList.PANORAMA("undo") end
assert(PanoramaDB.filters.grain == 5, "20 pas gardés")
-- Nouvelle modification après une annulation, même suivie d'un point sans effet : Rétablir vidé.
nsHistory = Load(nil)
for _, command in ipairs({ "low", "undo", "high", "high" }) do SlashCmdList.PANORAMA(command) end
assert(not nsHistory.CanRedo(), "point sans effet après une modification : Rétablir vidé")
-- Points sans effet : ne prennent pas de pas.
nsHistory = Load(nil)
for _ = 1, 22 do SlashCmdList.PANORAMA("low") end
SlashCmdList.PANORAMA("medium")
for _ = 1, 25 do SlashCmdList.PANORAMA("undo") end
assert(cvars.farclip == "1000", "points sans effet hors des 20 pas")
-- Changement fait dans le menu du jeu entre deux pas : Annuler ne le défait pas.
nsHistory = Load(nil)
SlashCmdList.PANORAMA("low")
cvars.cameraDistanceMaxZoomFactor = "1.5"
handler(frame, "CVAR_UPDATE", "cameraDistanceMaxZoomFactor")
SlashCmdList.PANORAMA("undo")
assert(cvars.farclip == "1000" and cvars.cameraDistanceMaxZoomFactor == "1.5", "changement du jeu gardé par Annuler")
-- Annuler en combat : le message dit que l'écriture attend la fin du combat.
nsHistory = Load(nil)
SlashCmdList.PANORAMA("low")
local historyPrinted, historyPrint = {}, print
print = function(text) historyPrinted[#historyPrinted + 1] = text end
combat = true
SlashCmdList.PANORAMA("undo")
combat = false
print = historyPrint
assert(historyPrinted[#historyPrinted]:find(nsHistory.L.MSG_APPLIED_AFTER_COMBAT, 1, true) and cvars.farclip == "400",
    "Annuler en combat : écriture annoncée pour la fin du combat")
handler(frame, "PLAYER_REGEN_ENABLED")
assert(cvars.farclip == "1000", "Annuler en combat : écrit à la sortie du combat")
-- Annuler : le filtre choisi dans l'onglet Look au moment du pas est rechoisi.
nsHistory = Load(nil)
PanoramaDB.filters.customFilter = 1
nsHistory.Checkpoint()
PanoramaDB.filters.customFilter = 0
SlashCmdList.PANORAMA("undo")
assert(PanoramaDB.filters.customFilter == 1, "Annuler rechoisit le filtre choisi au moment du pas")
-- Erreur pendant un préréglage : signalée, et le panneau se rafraîchit encore ensuite.
nsHistory = Load(nil)
local refreshed, reported = 0, nil
nsHistory.RefreshOptions = function() refreshed = refreshed + 1 end
geterrorhandler = function() return function(message) reported = message end end
local setCVar = C_CVar.SetCVar
C_CVar.SetCVar = function() error("refusé") end
SlashCmdList.PANORAMA("low")
C_CVar.SetCVar = setCVar
refreshed = 0
for _, setting in ipairs(nsHistory.settings) do
    if setting.cvar == "farclip" then
        nsHistory.db.values.farclip = 600
        nsHistory.Change(setting)
    end
end
assert(reported and reported:find("refusé") and refreshed == 1, "erreur de préréglage : panneau encore rafraîchi")
geterrorhandler = nil
-- Mode simple au premier lancement, mode avancé pour un joueur qui avait déjà Panorama.
Load(nil)
assert(PanoramaDB.advancedMode == false, "nouveau joueur : mode simple")
Load({ values = {} })
assert(PanoramaDB.advancedMode == true, "joueur existant : mode avancé")

-- Recherche : casse ignorée hors ASCII (latin accentué, cyrillique).
local options = { L = ns.L }
assert(loadfile("Options.lua"))("Panorama", options)
assert(options.Fold("Écran ÀÞ Дальность ЯЁ") == "écran àþ дальность яё", "recherche sans casse")

-- Filtres : rien n'est créé à 0, valeur invalide remplacée par le défaut.
-- Textures créées dans l'ordre : teinte, vignette, grain, ciel, bande du haut, bande du bas.
bands = {}
Load(nil)
handler(frame, "PLAYER_LOGIN")
assert(PanoramaDB.filters.tint == 0 and PanoramaDB.filters.tintStrength == 50 and #bands == 0,
    "aucun calque sans filtre")
Load({ values = {}, filters = { grain = 101, tint = 1.5, vignette = "oui" } })
assert(PanoramaDB.filters.grain == 0 and PanoramaDB.filters.tint == 0 and PanoramaDB.filters.vignette == 0,
    "filtres invalides remplacés")
-- Filtres du joueur : liste suivie depuis 1 (le 6, après un trou, oublié), valeurs invalides remplacées, nom invalide oublié.
local nsCustom = Load({ values = {}, filters = { tint = 7, customFilter = 6 },
                        customFilters = { { tintRed = 40, grain = "x", contrast = 99, name = "Désert" },
                                          "x", { name = "a|cffff0000b" }, { name = "  " }, nil, {} } })
local customFilters = PanoramaDB.customFilters
assert(#customFilters == 4 and customFilters[6] == nil and nsCustom.filterSettings[2].max == 4
    and customFilters[1].tintRed == 40 and customFilters[1].grain == 0
    and customFilters[1].contrast == 0 and customFilters[2].tintBlue == 100 and customFilters[4].tintStrength == 50,
    "filtres du joueur chargés")
assert(PanoramaDB.filters.tint == 0 and PanoramaDB.filters.customFilter == 0
    and PanoramaDB.ambiance.contexts.temperate.customFilter == 0, "teinte 7 et filtre 6 inconnus remplacés")
assert(customFilters[3].name == nil and customFilters[4].name == nil and nsCustom.CustomFilterName(1) == "Désert"
    and nsCustom.CustomFilterName(3) == "Filtre 3" and nsCustom.CustomFilterName(6) == nil
    and nsCustom.filterSettings[2].names[1] == "Désert" and nsCustom.filterSettings[2].names[0] == "Réglages ci-dessous",
    "noms des filtres du joueur")
-- Bandes noires à 10 % d'un écran de 1000 de haut : 100 chacune.
local ns3 = Load({ values = {}, filters = { letterbox = 10, vignette = 50 } })
handler(frame, "PLAYER_LOGIN")
assert(#bands == 6 and frame.shown and bands[2].shown and not bands[1].shown and not bands[3].shown
    and not bands[4].shown, "vignette visible, ni teinte, ni grain, ni ciel")
-- Bandes qui glissent : départ à 0, moitié à mi-fondu (1,5 s), 100 à la fin.
assert(bands[5].height == 0 and frame.onUpdate, "bandes noires : glissement lancé")
frame.onUpdate(frame, 0.75)
assert(bands[5].height == 50, "bandes noires : à mi-chemin")
frame.onUpdate(frame, 0.75)
assert(bands[5].shown and bands[6].shown and bands[5].height == 100 and bands[6].height == 100,
    "bandes noires à 10 %")
PanoramaDB.filters.letterbox = 0
-- Teinte choisie mais intensité à 0 : rien. Sépia à 100 % : couleur sépia multipliée.
PanoramaDB.filters.vignette, PanoramaDB.filters.tint, PanoramaDB.filters.tintStrength = 0, 1, 0
ns3.ApplyFilters()
-- Bandes retirées : elles glissent jusqu'à 0, le calque reste montré le temps du fondu.
assert(frame.shown and frame.onUpdate, "bandes retirées : glissement")
frame.onUpdate(frame, 1.5)
assert(frame.shown == false and #bands == 6, "calque caché à 0, sans recréation")
PanoramaDB.filters.tintStrength = 100
ns3.ApplyFilters()
assert(frame.shown and bands[1].shown and bands[1].color[2] == 0.82, "teinte sépia")
-- Aucun filtre enregistré : un filtre ; deux ajoutés, aux valeurs par défaut.
assert(#PanoramaDB.customFilters == 1 and ns3.AddCustomFilter() == 2 and ns3.AddCustomFilter() == 3
    and PanoramaDB.customFilters[3].tintStrength == 50 and ns3.filterSettings[2].max == 3, "filtres ajoutés")
-- Filtre du joueur choisi : sa couleur, sa vignette et son grain remplacent ceux de l'onglet Filtres.
local custom = PanoramaDB.customFilters[2]
custom.tintRed, custom.tintGreen, custom.tintStrength, custom.vignette = 50, 25, 100, 40
PanoramaDB.filters.customFilter = 2
ns3.ApplyFilters()
assert(bands[1].color[1] == 0.5 and bands[1].color[2] == 0.25 and bands[2].shown and bands[2].alpha == 0.4,
    "filtre du joueur posé")
-- Mode Selon le lieu : le look vient de la règle du lieu, pas du look de base.
PanoramaDB.ambiance.enabled = true
assert(ns3.AppliedFilters() ~= PanoramaDB.filters, "selon le lieu : look de la règle")
PanoramaDB.ambiance.enabled, PanoramaDB.filters.customFilter = false, 0
-- Suppression : ce qui choisissait le filtre passe à Aucun, ce qui choisissait un suivant le suit.
PanoramaDB.filters.customFilter, PanoramaDB.ambiance.contexts.desert.customFilter = 3, 2
PanoramaDB.ambiance.zones[1] = { customFilter = 3 }
ns3.DeleteCustomFilter(2)
assert(#PanoramaDB.customFilters == 2 and PanoramaDB.filters.customFilter == 2
    and PanoramaDB.ambiance.contexts.desert.customFilter == 0 and PanoramaDB.ambiance.zones[1].customFilter == 2
    and ns3.filterSettings[2].max == 2 and ns3.CustomFilterName(2) == "Filtre 3", "filtre supprimé, choix suivis")
ns3.DeleteCustomFilter(1)
ns3.DeleteCustomFilter(1)
assert(#PanoramaDB.customFilters == 1 and PanoramaDB.filters.customFilter == 1, "un filtre reste toujours")
-- Ajout : premier nom par défaut libre (« Filtre 3 » est pris par le filtre restant).
assert(ns3.AddCustomFilter() == 2 and ns3.CustomFilterName(2) == "Filtre 1" and ns3.AddCustomFilter() == 3
    and ns3.CustomFilterName(3) == "Filtre 2", "nom du filtre ajouté")
ns3.DeleteCustomFilter(3)
ns3.DeleteCustomFilter(2)
PanoramaDB.filters.customFilter, PanoramaDB.ambiance.zones[1] = 0, nil
PanoramaDB.filters.tint, PanoramaDB.filters.vignette, PanoramaDB.filters.grain = 0, 50, 100
ns3.ApplyFilters()
assert(not bands[1].shown and bands[2].shown and bands[2].alpha == 0.5 and bands[3].shown,
    "vignette et grain")
-- Ciel nuit à 100 % : couleur pleine en haut, 40 % de sa force en bas.
PanoramaDB.filters.vignette, PanoramaDB.filters.grain, PanoramaDB.filters.sky, PanoramaDB.filters.skyStrength = 0, 0, 4, 100
ns3.ApplyFilters()
local bottom, top = bands[4].gradient[1], bands[4].gradient[2]
assert(frame.shown and bands[4].shown and top.r == 0.55 and top.b == 1 and math.abs(bottom.r - 0.82) < 1e-9,
    "ciel en dégradé")
PanoramaDB.filters.skyStrength = 0
ns3.ApplyFilters()
assert(frame.shown == false, "ciel à 0 : calque caché")

-- Ambiance : coupée par défaut, valeurs livrées par contexte, valeur invalide remplacée.
local ns5 = Load({ values = {}, filters = { tint = 5, tintStrength = 80 },
                   ambiance = { enabled = true, contexts = { night = { sky = 99, skyStrength = 60 }, rain = "x" } } })
assert(ns5.AppliedFilters() ~= PanoramaDB.filters, "ambiance enregistrée active")
assert(PanoramaDB.ambiance.contexts.night.sky == 4 and PanoramaDB.ambiance.contexts.night.skyStrength == 60
    and PanoramaDB.ambiance.contexts.rain.tint == 3, "ambiance invalide remplacée, valeur choisie gardée")
assert(PanoramaDB.ambiance.contexts.night.tint == nil and PanoramaDB.ambiance.contexts.desert.sky == nil,
    "un contexte ne garde que ses clés")
assert(Load(nil) and PanoramaDB.ambiance.enabled == false and PanoramaDB.ambiance.contexts.temperate.tint == 2,
    "ambiance coupée par défaut")
-- Lieu : biome de la zone, de sa carte parente, sinon tempéré. Moment : heure du serveur.
local function Detect()
    local place, moment = ns5.DetectAmbiance()
    return place .. (moment and " " .. moment or "")
end
assert(Detect() == "temperate day", "Elwynn de jour")
hour = 20
assert(Detect() == "temperate dusk", "crépuscule")
hour = 2
assert(Detect() == "temperate night", "nuit")
-- Signal jour/nuit du jeu prioritaire sur l'heure ; aube et crépuscule à l'heure, dans son jour.
hour, isDayTime = 12, false
assert(Detect() == "temperate night", "jeu dit nuit à midi : nuit")
hour, isDayTime = 22, true
assert(Detect() == "temperate dusk", "jeu dit jour à 22 h : crépuscule")
hour, isDayTime = 2, nil
mapID = 1426
assert(Detect() == "frozen night", "Dun Morogh enneigé")
mapID = 5555
assert(Detect() == "frozen night" and select(3, ns5.DetectAmbiance()) == 1426, "sous-zone : biome et zone parents")
mapID = 9999
assert(Detect() == "temperate night" and select(3, ns5.DetectAmbiance()) == 9999, "zone inconnue : tempéré")
mapID = 1426
Detect()
mapID = nil
assert(Detect() == "frozen night" and select(3, ns5.DetectAmbiance()) == 1426, "carte illisible : dernière zone gardée")
-- Carte illisible plus de 5 minutes : zone d'avant oubliée, tempéré.
now = now + 301
assert(Detect() == "temperate night" and select(3, ns5.DetectAmbiance()) == nil, "carte perdue : zone oubliée")
mapID = 1426
Detect()
mapID = nil
assert(Detect() == "frozen night", "carte relue : délai repris de zéro")
mapID = 1427
weather.type = 2
assert(Detect() == "snow night", "météo avant le biome")
-- Réglage du joueur, pas la CVar : un préréglage de lieu peut couper la météo sans quitter le lieu.
cvars.WeatherDensity = "0"
assert(Detect() == "snow night", "météo coupée dans le jeu seulement : ambiance météo gardée")
cvars.WeatherDensity = nil
ns5.db.values.WeatherDensity = 0
assert(Detect() == "volcanic night", "effets météo coupés : pas d'ambiance météo")
ns5.db.values.WeatherDensity = nil
indoors = true
assert(Detect() == "indoor", "intérieur : pas de ciel")
resting = true
assert(Detect() == "inn", "auberge : repos et intérieur")
indoors = false
assert(Detect() == "snow night", "repos dehors (ville) : pas l'auberge, météo d'abord")
weather.type = 0
assert(Detect() == "city night" and select(3, ns5.DetectAmbiance()) == nil, "repos dehors, temps clair : ville")
ns5.db.ambiance.zones[1427] = {}
assert(Detect() == "volcanic night" and select(3, ns5.DetectAmbiance()) == 1427, "zone réglée : passe avant la ville")
ns5.db.ambiance.zones[1427] = nil
weather.type = 2
indoors, resting = true, false
instance = { true, "pvp" }
assert(Detect() == "indoor", "champ de bataille : pas un donjon")
instance = { true, "raid" }
assert(Detect() == "dungeon", "raid")
-- Ambiance active : lieu et ciel du moment, filtres de base intacts.
ns5 = Load({ values = {}, filters = { tint = 5, tintStrength = 80 }, ambiance = { enabled = true } })
local applied = ns5.AppliedFilters()
assert(applied.tint == 4 and applied.vignette == 40 and applied.sky == 0 and applied.skyStrength == 0,
    "ambiance donjon appliquée, sans ciel")
instance, indoors, weather.type, hour, mapID = { false }, false, 0, 2, 1427
applied = ns5.AppliedFilters()
assert(applied.tint == 0 and applied.tintStrength == 15 and applied.sky == 4 and applied.skyStrength == 70,
    "Gorge des Vents brûlants de nuit")
assert(PanoramaDB.filters.tint == 5 and PanoramaDB.filters.tintStrength == 80 and PanoramaDB.filters.vignette == 0,
    "filtres de base intacts")
-- Zone réglée : copie de son biome, puis ses propres valeurs ; sous la pluie, la météo passe avant.
local volcano = ns5.CustomizeZone(1427)
assert(volcano.tint == 0 and volcano.vignette == 30 and volcano.sky == nil and ns5.CustomizeZone(1427) == volcano,
    "zone copiée de son biome")
volcano.vignette = 70
assert(ns5.AppliedFilters().vignette == 70 and PanoramaDB.ambiance.contexts.volcanic.vignette == 30, "zone réglée appliquée")
weather.type = 1
assert(ns5.AppliedFilters().vignette == 25, "pluie avant la zone")
weather.type = 0
PanoramaDB.ambiance.enabled = false
assert(ns5.AppliedFilters() == PanoramaDB.filters, "ambiance coupée : filtres de base")
-- Fondu : changement de contexte de l'ambiance, de l'écran vers les valeurs du nouveau contexte ;
-- réglage du joueur posé tout de suite. bands[2] = vignette, bands[1] = teinte.
bands = {}
local ns6 = Load({ values = {}, ambiance = { enabled = true } })
hour, mapID = 12, 1429
ns6.ApplyFilters()
assert(bands[2].alpha == 0.15 and not frame.onUpdate, "Elwynn posé sans fondu")
mapID = 1427
ns6.UpdateAmbiance()
assert(bands[2].alpha == 0.15 and frame.onUpdate, "fondu lancé vers le volcan")
frame.onUpdate(frame, 0.75)
assert(math.abs(bands[2].alpha - 0.225) < 1e-9 and bands[1].shown, "mi-fondu")
frame.onUpdate(frame, 1)
assert(bands[2].alpha == 0.3 and not bands[1].shown and not frame.onUpdate, "fondu fini, sans grain livré")
PanoramaDB.ambiance.enabled = false
ns6.UpdateAmbiance()
ns6.ApplyFilters()
assert(frame.shown == false and not frame.onUpdate, "ambiance coupée : calque caché sans fondu")
-- Préréglage du lieu : écrit dans le jeu par-dessus les réglages du joueur, qui restent intacts
-- dans PanoramaDB ; réglages du joueur réécrits en sortant du lieu et à la déconnexion.
instance, indoors, weather.type, hour, mapID = { false }, false, 0, 12, 1429
local nsPlace = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true },
                       ambiance = { contexts = { volcanic = { preset = 1 }, indoor = { viewDistance = 2 } },
                                    zones = { [1426] = { preset = 4 } } } })
assert(PanoramaDB.ambiance.enabled == false, "réglages du lieu : sans l'ambiance auto")
assert(PanoramaDB.ambiance.contexts.temperate.preset == 0 and PanoramaDB.ambiance.contexts.day.preset == nil
    and PanoramaDB.ambiance.zones[1426].preset == 4, "préréglage de lieu relu, absent des moments")
assert(nsPlace.placeSettings[1].names[0] == "Mes réglages" and nsPlace.placeSettings[1].label == "Préréglage"
    and nsPlace.placeSettings[2].label == "Distance des décors" and nsPlace.placeSettings[2].names[2] == "800",
    "réglages de lieu traduits")
assert(PanoramaDB.ambiance.contexts.temperate.viewDistance == 0 and PanoramaDB.ambiance.zones[1426].viewDistance == 0
    and PanoramaDB.ambiance.contexts.day.viewDistance == nil, "distance de lieu complétée, absente des moments")
assert(#nsPlace.zoneMaps > 40, "zones connues listées pour le menu")
mapID = 1427
nsPlace.ApplyFilters()
assert(cvars.farclip == "1000", "préréglage de lieu attendu jusqu'à la fin du chargement")
handler(frame, "PLAYER_LOGIN")
handler(frame, "VARIABLES_LOADED")
handler(frame, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1).callback()
assert(cvars.farclip == "400" and PanoramaDB.values.farclip == 3000 and PanoramaDB.undo == nil,
    "préréglage du volcan posé, réglages du joueur intacts")
assert(nsPlace.DetectedText():find(nsPlace.presets[1].label, 1, true), "préréglage du lieu dans l'état")
handler(frame, "CVAR_UPDATE", "farclip")
assert(PanoramaDB.values.farclip == 3000, "valeur du préréglage de lieu : pas un réglage du joueur")
cvars.farclip = "5000"
handler(frame, "CVAR_UPDATE", "farclip")
assert(PanoramaDB.values.farclip == 5000, "changement du joueur dans le lieu : suivi")
-- Revenu à la valeur du lieu dans le menu du jeu : c'est son dernier choix, il est gardé.
cvars.farclip = "400"
handler(frame, "CVAR_UPDATE", "farclip")
assert(PanoramaDB.values.farclip == 400, "retour du joueur à la valeur du lieu : suivi")
combat, mapID = true, 1426
nsPlace.UpdateAmbiance()
assert(cvars.farclip == "400", "préréglage de lieu différé en combat")
combat = false
handler(frame, "PLAYER_REGEN_ENABLED")
assert(cvars.farclip == "7000" and PanoramaDB.values.farclip == 400, "préréglage de la zone posé après le combat")
handler(frame, "CVAR_UPDATE", "farclip")
assert(PanoramaDB.values.farclip == 400, "nouveau lieu : sa valeur n'est plus un choix du joueur")
PanoramaDB.values.farclip = 5000
assert(cvars.gxMultisample == "1", "préréglage du lieu : réglage à redémarrage laissé au joueur")
mapID = 1429
nsPlace.UpdateAmbiance()
assert(cvars.farclip == "5000", "lieu sans préréglage : réglages du joueur rendus")
mapID = 1427
nsPlace.UpdateAmbiance()
handler(frame, "PLAYER_LOGOUT")
assert(cvars.farclip == "5000", "déconnexion : réglages du joueur rendus")
mapID = 1426
nsPlace.UpdateAmbiance()
assert(cvars.farclip == "7000", "réglages du lieu reposés après la déconnexion annulée")
-- Distance du lieu : passe avant le préréglage ; intérieur sans préréglage : celui de la zone reste.
indoors = true
nsPlace.UpdateAmbiance()
assert(cvars.farclip == "800" and cvars.gxMultisample == "1", "distance de l'intérieur avant celle du préréglage")
for _, setting in ipairs(nsPlace.settings) do
    if setting.cvar == "farclip" then nsPlace.farclipSetting = setting end
end
local placeIndex, placeDistance = nsPlace.PlacePreset()
assert(placeIndex == 4 and placeDistance == 800, "intérieur sur Mes réglages : préréglage de la zone gardé")
assert(nsPlace.DetectedText():find("800", 1, true), "distance du lieu dans l'état")
-- Réglage changé dans Panorama pendant que le lieu le tient : gardé, écrit en sortant du lieu.
PanoramaDB.touched.farclip, PanoramaDB.origin.farclip = nil, nil
local playerFarclip = PanoramaDB.values.farclip
PanoramaDB.values.farclip = 6000
nsPlace.Change(nsPlace.farclipSetting, playerFarclip)
assert(cvars.farclip == "800" and PanoramaDB.values.farclip == 6000, "réglage tenu par le lieu : choix du joueur gardé")
assert(playerFarclip ~= 800 and PanoramaDB.origin.farclip == playerFarclip,
    "réglage tenu par le lieu : origine = valeur du joueur, pas celle du lieu")
nsPlace.ApplyAll()
assert(cvars.farclip == "800", "tout réappliquer : réglage du lieu gardé")
-- Donjon : réglage propre, rangé sous l'opposé de son instanceID, nom gardé.
indoors, instance, instanceName, instanceID = false, { true, "party" }, "Mortemines", 36
nsPlace.UpdateAmbiance()
assert(cvars.farclip == "6000", "donjon sans réglage : réglages du joueur")
assert(nsPlace.CurrentZone() == -36 and nsPlace.ZoneName(-36) == "Mortemines" and nsPlace.ZoneBiome(-36) == "dungeon",
    "donjon : zone propre nommée")
nsPlace.CustomizeZone(-36).viewDistance = 1
nsPlace.UpdateAmbiance()
assert(cvars.farclip == "400" and PanoramaDB.placePreset == 0, "distance propre au donjon posée, repère gardé")
instanceID = 48
nsPlace.UpdateAmbiance()
assert(cvars.farclip == "6000", "autre donjon : réglages du joueur")
instance, instanceName, instanceID, mapID = { false }, nil, nil, 1429
nsPlace.UpdateAmbiance()
assert(cvars.farclip == "6000", "lieu sans réglage : réglages du joueur rendus")
assert(PanoramaDB.placePreset == nil, "repère du préréglage de lieu effacé une fois les réglages rendus")

mapID = 1429
-- Session finie en combat avec un préréglage de lieu : il reste dans le jeu. Il n'est pas relu
-- comme réglage du joueur, et les réglages enregistrés sont réécrits.
Load({ schema = 2, values = { farclip = 3000 }, placePreset = 1 }, { farclip = "400" })
assert(PanoramaDB.values.farclip == 3000, "préréglage resté dans le jeu : pas relu au chargement")
handler(frame, "PLAYER_LOGIN")
handler(frame, "VARIABLES_LOADED")
handler(frame, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1).callback()
assert(cvars.farclip == "3000" and PanoramaDB.values.farclip == 3000 and PanoramaDB.placePreset == nil,
    "préréglage resté dans le jeu : réglages du joueur réécrits")
Load({ schema = 2, values = { farclip = 3000 } }, { farclip = "400" })
assert(PanoramaDB.values.farclip == 400, "sans repère : réglage qui suit le jeu relu")
-- Rechargé en combat : rien n'est écrit, le repère reste jusqu'à l'écriture de sortie de combat.
local nsCombat = Load({ schema = 2, values = { farclip = 3000 }, placePreset = 1 }, { farclip = "400" })
combat = true
handler(frame, "PLAYER_LOGIN")
handler(frame, "VARIABLES_LOADED")
handler(frame, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1).callback()
assert(cvars.farclip == "400" and PanoramaDB.placePreset == 1, "rechargé en combat : repère gardé")
combat = false
handler(frame, "PLAYER_REGEN_ENABLED")
assert(cvars.farclip == "3000" and PanoramaDB.values.farclip == 3000 and PanoramaDB.placePreset == nil,
    "sortie de combat : réglages du joueur réécrits, repère effacé")
-- Repère resté et réglage sans valeur enregistrée : valeur par défaut, pas celle du lieu.
local nsNew = Load({ schema = 2, values = {}, placePreset = 1 }, { farclip = "400" })
for _, setting in ipairs(nsNew.settings) do
    if setting.cvar == "farclip" then
        assert(PanoramaDB.values.farclip == nsNew.GameDefault(setting) and PanoramaDB.values.farclip ~= 400,
            "repère resté, réglage neuf à la valeur du lieu : valeur par défaut")
    end
end
Load({ schema = 2, values = {}, placePreset = 1 }, { farclip = "1234" })
assert(PanoramaDB.values.farclip == 1234, "repère resté, réglage neuf : valeur du jeu, celle du joueur")
-- Écriture du lieu refusée hors combat : reprise à la passe suivante.
mapID = 1426
local nsRefused = Load({ schema = 2, values = { farclip = 3000 },
                         ambiance = { zones = { [1426] = { viewDistance = 1 } } } }, { farclip = "3000" })
local acceptCVar = C_CVar.SetCVar
C_CVar.SetCVar = function() return false end
handler(frame, "PLAYER_LOGIN")
handler(frame, "VARIABLES_LOADED")
handler(frame, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1).callback()
assert(cvars.farclip == "3000", "écriture du lieu refusée")
C_CVar.SetCVar = acceptCVar
nsRefused.UpdateAmbiance()
assert(cvars.farclip == "400" and PanoramaDB.values.farclip == 3000, "écriture du lieu reprise à la passe suivante")
-- Sortie du lieu refusée : repère gardé, à la déconnexion aussi ; la valeur du lieu n'est pas relue.
C_CVar.SetCVar = function() return false end
mapID = 1429
nsRefused.UpdateAmbiance()
assert(cvars.farclip == "400" and PanoramaDB.placePreset ~= nil, "réglages du joueur non rendus : repère gardé")
-- Essais épuisés : un seul message, qui nomme le réglage par son libellé.
local refusedMessages, silentPrint = {}, print
print = function(text) refusedMessages[#refusedMessages + 1] = text end
for _ = 1, 5 do nsRefused.UpdateAmbiance() end
print = silentPrint
assert(#refusedMessages == 1 and refusedMessages[1]:find(nsRefused.L.farclip, 1, true),
    "essais épuisés : réglage nommé une fois")
handler(frame, "PLAYER_LOGOUT")
assert(PanoramaDB.placePreset ~= nil, "déconnexion refusée : repère gardé")
C_CVar.SetCVar = acceptCVar
Load(PanoramaDB, { farclip = "400" })
assert(PanoramaDB.values.farclip == 3000, "session suivante : valeur du lieu pas prise pour celle du joueur")
handler(frame, "PLAYER_LOGIN")
handler(frame, "VARIABLES_LOADED")
handler(frame, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1).callback()
assert(cvars.farclip == "3000" and PanoramaDB.placePreset == nil, "session suivante : réglages du joueur rendus")
-- Écriture du lieu refusée, puis le joueur choisit la valeur du lieu dans le menu du jeu : suivi.
mapID = 1426
local nsChosen = Load({ schema = 2, values = { farclip = 3000 },
                        ambiance = { zones = { [1426] = { viewDistance = 1 } } } }, { farclip = "3000" })
C_CVar.SetCVar = function() return false end
handler(frame, "PLAYER_LOGIN")
handler(frame, "VARIABLES_LOADED")
handler(frame, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1).callback()
C_CVar.SetCVar = acceptCVar
cvars.farclip = "400"
handler(frame, "CVAR_UPDATE", "farclip")
assert(PanoramaDB.values.farclip == 400, "lieu refusé : choix du joueur égal à la valeur du lieu suivi")
-- Reprise : le réglage changé par le joueur entre-temps n'est pas réécrit.
cvars.farclip = "2000"
handler(frame, "CVAR_UPDATE", "farclip")
nsChosen.UpdateAmbiance()
assert(cvars.farclip == "2000" and PanoramaDB.values.farclip == 2000, "reprise : choix du joueur laissé dans le jeu")
mapID = 1429
-- Continent d'une zone, pour ranger « Toutes les zones ».
assert(nsCombat.ZoneContinent(1426) == "Royaumes de l'Est" and nsCombat.ZoneContinent(5555) == "Royaumes de l'Est"
    and nsCombat.ZoneContinent(1429) == nil, "continent d'une zone, nil si le jeu ne le dit pas")
-- Zone illisible supprimée, valeur invalide remplacée par celle du biome enregistré.
Load({ ambiance = { contexts = { frozen = { vignette = 55 } },
                    zones = { [1426] = { tint = 3, tintStrength = 40, vignette = "x" }, abc = {}, [1429] = 5 } } })
local zones = PanoramaDB.ambiance.zones
assert(zones[1426].tintStrength == 40 and zones[1426].vignette == 55 and zones[1426].grain == 0
    and zones.abc == nil and zones[1429] == nil, "zones relues")

-- Jour/nuit automatique : teinte de jour Aucune le jour, fondu de 60 s vers la teinte de nuit au
-- changement de moment. bands[1] = teinte.
Load({ values = {}, filters = { autoDayNight = "oui" } })
assert(PanoramaDB.filters.autoDayNight == false, "booléen de filtre invalide remplacé")
-- Ambiance auto et jour/nuit automatiques enregistrés ensemble : l'ambiance garde la main.
Load({ values = {}, filters = { autoDayNight = true }, ambiance = { enabled = true } })
assert(PanoramaDB.ambiance.enabled and PanoramaDB.filters.autoDayNight == false, "ambiance et jour/nuit exclusifs")
bands, hour, isDayTime, mapID = {}, 12, true, 1429
local nsDay = Load({ values = {}, filters = { tint = 0, tintNight = 4, tintNightStrength = 100, autoDayNight = true } })
nsDay.ApplyFilters()
assert(frame.shown == false, "jour sans teinte de jour : calque caché")
isDayTime = false
nsDay.UpdateAmbiance()
assert(frame.shown and not bands[1].shown and frame.onUpdate, "fondu lancé depuis l'écran sans teinte")
frame.onUpdate(frame, 30)
assert(math.abs(bands[1].color[1] - 0.775) < 1e-9, "fondu lent à mi-chemin")
frame.onUpdate(frame, 30)
assert(math.abs(bands[1].color[1] - 0.55) < 1e-9 and not frame.onUpdate, "nuit atteinte, plus d'OnUpdate")
nsDay.UpdateAmbiance()
assert(not frame.onUpdate, "même moment : aucun fondu")
-- Changement de lieu pendant le fondu lent : temps restant gardé.
isDayTime = true
nsDay.UpdateAmbiance()
frame.onUpdate(frame, 10)
nsDay.UpdateAmbiance()
frame.onUpdate(frame, 1.5)
assert(frame.onUpdate and bands[1].shown, "fondu lent non abrégé")
frame.onUpdate(frame, 50)
assert(not frame.onUpdate, "jour atteint")
-- Crépuscule (jeu dit jour, 20 h) : teinte de nuit à moitié ; 22 h : pleine.
hour = 20
nsDay.ApplyFilters()
assert(math.abs(bands[1].color[1] - 0.775) < 1e-9, "crépuscule : mi-nuit")
hour = 6
nsDay.ApplyFilters()
assert(math.abs(bands[1].color[1] - 0.775) < 1e-9, "aube : mi-nuit")
hour = 22
nsDay.ApplyFilters()
assert(math.abs(bands[1].color[1] - 0.55) < 1e-9, "jeu dit jour à 22 h : pleine nuit")
hour, minute = 19, 30
nsDay.ApplyFilters()
assert(math.abs(bands[1].color[1] - 0.8875) < 1e-9, "19 h 30 : quart de nuit")
hour, minute = 12, 0
-- Teinte de jour (chaude, bleu 0.72) : remplace celle de l'onglet Filtres (nuit, bleu 1) tant que
-- jour/nuit est coché.
PanoramaDB.filters.tint, PanoramaDB.filters.tintStrength = 4, 100
PanoramaDB.filters.tintDay, PanoramaDB.filters.tintDayStrength = 2, 100
nsDay.ApplyFilters()
assert(math.abs(bands[1].color[3] - 0.72) < 1e-9, "jour : teinte de jour, pas celle des filtres")
PanoramaDB.filters.autoDayNight = false
nsDay.ApplyFilters()
assert(bands[1].color[3] == 1, "auto coupé : teinte de l'onglet Filtres")
PanoramaDB.filters.tint = 0
nsDay.ApplyFilters()
assert(frame.shown == false, "auto coupé : teinte de jour Aucune, calque caché")
isDayTime = nil
-- Teinte de jour livrée : chaude à 25 %. Jour/nuit déjà coché sans teinte de jour enregistrée
-- (version d'avant) : la teinte de l'onglet Filtres est gardée le jour.
Load(nil)
assert(PanoramaDB.filters.tintDay == 2 and PanoramaDB.filters.tintDayStrength == 25, "teinte de jour livrée")
Load({ values = {}, filters = { autoDayNight = true, tint = 3, tintStrength = 40 } })
assert(PanoramaDB.filters.tintDay == 3 and PanoramaDB.filters.tintDayStrength == 40, "jour/nuit déjà coché : jour inchangé")
Load({ values = {}, filters = { autoDayNight = true, tint = 99 } })
assert(PanoramaDB.filters.tintDay == 0 and PanoramaDB.filters.tintDayStrength == 50, "reprise après validation")

-- Fenêtre : onglet invalide remis au premier, sections dépliées par défaut.
local ns4 = Load({ tab = "inconnu" })
assert(PanoramaDB.tab == "image" and next(PanoramaDB.collapsed) == nil, "onglet et sections par défaut")
Load({ tab = "filters" })
assert(PanoramaDB.tab == "ambiance", "ancien onglet Filtres (avant 1.9) : Ambiance")
Load({ tab = "look" })
assert(PanoramaDB.tab == "ambiance", "onglet Filtres (look) fondu dans Ambiance")
Load({ tab = "myfilters" })
assert(PanoramaDB.tab == "myfilters", "onglet Mes filtres gardé")
Load({ collapsed = { ["Advanced"] = true } })
assert(next(PanoramaDB.collapsed) == nil and PanoramaDB.layout == 2, "ancien repli de la 1.6.0 purgé")
Load({ collapsed = { ["Advanced"] = true }, layout = 2 })
assert(PanoramaDB.collapsed.Advanced, "repli choisi gardé")
ns4 = Load(nil)
assert(loadfile("Options.lua"))("Panorama", ns4)
-- Saisie : virgule acceptée, bornée, arrondie au pas ; texte non numérique refusé.
local fov = { min = 0, max = 2, step = 0.1 }
local value, inRange = ns4.ParseInput(fov, " 0,5 ")
assert(math.abs(value - 0.5) < 1e-9 and inRange, "virgule décimale")
value, inRange = ns4.ParseInput(fov, "7")
assert(value == 2 and not inRange, "borne haute")
value = ns4.ParseInput({ min = 0, max = 100, step = 5 }, "42")
assert(value == 40, "arrondi au pas")
assert(ns4.ParseInput(fov, "abc") == nil and ns4.ParseInput(fov, "") == nil and ns4.ParseInput(fov, "inf") == nil,
    "saisie refusée")
-- Ligne grisée tant que le réglage requis est coupé.
PanoramaDB.values.volumeFog = false
assert(not ns4.IsAvailable({ cvar = "volumeFogLevel", requires = "volumeFog" }), "brouillard coupé")
PanoramaDB.values.volumeFog = true
assert(ns4.IsAvailable({ cvar = "volumeFogLevel", requires = "volumeFog" }), "brouillard actif")
PanoramaDB.filters.tint = 0
assert(not ns4.IsAvailable({ key = "tintStrength", requires = "tint" }), "teinte aucune")
assert(ns4.IsAvailable({ cvar = "farclip" }), "sans dépendance")
local strengthSetting
for _, setting in ipairs(ns4.filterSettings) do
    if setting.key == "tintStrength" then strengthSetting = setting end
end
assert(not ns4.IsAvailable(strengthSetting), "intensité grisée sans teinte")
for _, setting in ipairs(ns4.filterSettings) do
    if setting.key == "tintNightStrength" then strengthSetting = setting end
end
PanoramaDB.filters.autoDayNight, PanoramaDB.filters.tintNight = true, 4
assert(ns4.IsAvailable(strengthSetting), "intensité de nuit active")
assert(not ns4.IsAvailable({ key = "tint" }) and ns4.IsAvailable({ key = "vignette" }),
    "jour/nuit coché : teinte de base grisée, pas le reste")
PanoramaDB.filters.autoDayNight = false
assert(not ns4.IsAvailable(strengthSetting), "intensité de nuit grisée sans jour/nuit")
local dayNightLabel
for _, setting in ipairs(ns4.filterSettings) do
    if setting.key == "autoDayNight" then dayNightLabel = setting.label end
end
assert(dayNightLabel and ns4.UnavailableReason(strengthSetting):find(dayNightLabel, 1, true),
    "raison : jour/nuit auto, pas la teinte")
-- Jour et nuit coché, teinte à Aucune : l'intensité nomme sa teinte, pas elle-même.
PanoramaDB.filters.autoDayNight = true
for _, pair in ipairs({ { "tintDay", "tintDayStrength" }, { "tintNight", "tintNightStrength" },
                        { "tintDawn", "tintDawnStrength" }, { "tintGolden", "tintGoldenStrength" } }) do
    local tintLabel, strength
    for _, setting in ipairs(ns4.filterSettings) do
        if setting.key == pair[1] then tintLabel = setting.label end
        if setting.key == pair[2] then strength = setting end
    end
    PanoramaDB.filters[pair[1]] = 0
    assert(ns4.UnavailableReason(strength) == ns4.L.UNAVAILABLE_REQUIRES:format(tintLabel),
        "raison de " .. pair[2] .. " : sa teinte")
end
PanoramaDB.filters.autoDayNight = false
-- Bandes à l'arrivée désactivées : hauteur et durée grisées, raison = le menu Bandes à l'arrivée.
local zoneBarsLabel, zoneBarsHeightSetting
for _, setting in ipairs(ns4.filterSettings) do
    if setting.key == "zoneBars" then zoneBarsLabel = setting.label end
    if setting.key == "zoneBarsHeight" then zoneBarsHeightSetting = setting end
end
assert(not ns4.IsAvailable(zoneBarsHeightSetting)
    and ns4.UnavailableReason(zoneBarsHeightSetting):find(zoneBarsLabel, 1, true), "raison : bandes à l'arrivée")
-- Mode Selon le lieu : look de base grisé (la règle le remplace), bandes noires et éditeur de règle réglables.
ns4.db.ambiance.enabled = true
assert(ns4.UnavailableReason({ key = "vignette" }) == ns4.L.UNAVAILABLE_BY_PLACE, "selon le lieu : vignette de base grisée")
assert(ns4.IsAvailable({ key = "letterbox" }), "selon le lieu : bandes noires réglables")
assert(ns4.IsAvailable({ key = "autoDayNight", default = false }), "jour/nuit actif sous l'ambiance")
assert(ns4.IsAvailable({ key = "vignette", ambiance = true }), "éditeur actif")
ns4.db.ambiance.enabled = false
-- Chaque `requires` nomme un réglage de la même liste : une faute de frappe ne grise jamais rien.
for _, list in ipairs({ ns4.settings, ns4.filterSettings }) do
    local names = {}
    for _, setting in ipairs(list) do
        if setting.cvar or setting.key then names[setting.cvar or setting.key] = true end
    end
    for _, setting in ipairs(list) do
        assert(not setting.requires or type(setting.requires) == "function" or names[setting.requires],
            "requires inconnu " .. tostring(setting.requires))
    end
end
for _, id in ipairs(ns4.tabs) do
    assert(ns4.L["TAB_" .. id:upper()], "onglet sans libellé " .. id)
end
-- Préréglage reconnu après application.
SlashCmdList.PANORAMA("low")
assert(ns4.CurrentPreset() == 1, "préréglage Faible reconnu")
SlashCmdList.PANORAMA("extra")
assert(ns4.CurrentPreset() == 4, "préréglage Extra reconnu")
assert(ns4.PresetSummary() == ns4.presets[4].label, "résumé : préréglage reconnu nommé")
SlashCmdList.PANORAMA("low")
ns4.db.values.farclip = 9000
assert(ns4.PresetSummary() == ns4.L.PRESET_MODIFIED:format(ns4.presets[1].label), "résumé : préréglage le plus proche, modifié")
for _, setting in ipairs(ns4.settings) do
    if setting.cvar and setting.levels then ns4.db.values[setting.cvar] = 99 end
end
assert(ns4.PresetSummary() == ns4.L.PRESET_CUSTOM, "résumé : loin de tout préréglage, personnalisé")
-- Seuil : la moitié des valeurs comparées du préréglage le plus proche (arrondie au-dessus) donne
-- « modifié », une de moins « personnalisé ». Les autres valeurs (99) ne vont à aucun préréglage.
local lowCompared = {}
for _, setting in ipairs(ns4.settings) do
    if setting.cvar and ns4.PresetValue(setting, 1) ~= nil and ns4.Exists(setting) then lowCompared[#lowCompared + 1] = setting end
end
local function KeepLow(kept)
    for position, setting in ipairs(lowCompared) do
        ns4.db.values[setting.cvar] = position <= kept and ns4.Sanitize(setting, ns4.PresetValue(setting, 1)) or 99
    end
end
local half = math.ceil(#lowCompared / 2)
KeepLow(half)
assert(ns4.PresetSummary() == ns4.L.PRESET_MODIFIED:format(ns4.presets[1].label), "résumé : moitié gardée, modifié")
KeepLow(half - 1)
assert(ns4.PresetSummary() == ns4.L.PRESET_CUSTOM, "résumé : moins de la moitié, personnalisé")
SlashCmdList.PANORAMA("low")

-- Coûts estimés : chaque clé est une CVar de NS.settings, coût 1 à 3, libellé présent.
for cvar, cost in pairs(ns4.fpsCost) do
    local setting = FindSetting(ns4.settings, cvar)
    assert(setting, "coût d'une CVar inconnue " .. cvar)
    assert(cost == 1 or cost == 2 or cost == 3, "coût hors 1-3 " .. cvar)
    assert(ns4.locales.enUS["FPS_COST_" .. cost], "libellé de coût absent " .. cost)
end

-- `supported` : réglage absent tant que le client ne le prend pas en charge.
local lightMode = FindSetting(ns4.settings, "graphicsLightMode")
cvars.graphicsLightMode = "2"
C_VideoOptions = nil
assert(not ns4.Exists(lightMode), "prise en charge inconnue : réglage absent")
C_VideoOptions = { IsSecondaryLightingSupported = function() return false end }
assert(not ns4.Exists(lightMode), "non pris en charge : réglage absent")
C_VideoOptions.IsSecondaryLightingSupported = function() return true end
assert(ns4.Exists(lightMode), "pris en charge : réglage présent")
C_VideoOptions, cvars.graphicsLightMode = nil, nil
-- Chaque `supported` nomme une fonction : réglage présent quand elle dit oui.
for _, setting in ipairs(ns4.settings) do
    if setting.supported then
        C_VideoOptions = { [setting.supported] = function() return true end }
        cvars[setting.cvar] = "1"
        assert(ns4.Exists(setting), "supported pris en charge : présent " .. setting.cvar)
        cvars[setting.cvar] = nil
    end
end
C_VideoOptions = nil

-- Langue choisie : remplace celle du client (frFR) partout, langue inconnue retombe sur le client.
local de = Load({ locale = "deDE" })
local tint
for _, setting in ipairs(de.filterSettings) do if setting.key == "tint" then tint = setting end end
assert(de.presets[3].label == de.locales.deDE.PRESET_HIGH and de.L.OPT_UNDO == de.locales.deDE.OPT_UNDO and de.L.PREFIX == de.locales.enUS.PREFIX
    and de.settings[1].title == de.locales.deDE.SECTION_VIEW and de.settings[2].menu == de.locales.deDE.MENU_VIEW_DISTANCE
    and de.filterSettings[1].title == de.L.SECTION_LOOK_FILTER and tint.names[1] == de.locales.deDE.TINT_SEPIA
    and tint.label == de.locales.deDE.tint, "langue choisie appliquée")
local lowLatency
for _, setting in ipairs(de.settings) do if setting.cvar == "LowLatencyMode" then lowLatency = setting end end
assert(lowLatency.names[0] == de.locales.deDE.LATENCY_AUTO and lowLatency.names[3] == "Reflex", "noms de valeur traduits")
local unknown = Load({ locale = "xxXX" })
assert(PanoramaDB.locale == nil and unknown.presets[3].label == "Élevé", "langue inconnue : langue du client")
-- Menu des contextes : chaque contexte a un groupe au titre traduit.
for _, context in ipairs(unknown.ambianceContexts) do
    assert(unknown.locales.enUS[context.group], "groupe de menu sans titre : " .. context.id)
end

-- Guide en jeu : Guide/<code>.lua à jour de son .md (sinon : lua5.1 tests/build_guide.lua),
-- blocs connus, plus de markdown brut, une ligne de tableau a ses deux colonnes.
local build = dofile("tests/build_guide.lua")
local guides = {}
for _, code in ipairs(build.codes) do
    local file = assert(io.open("Guide/" .. code .. ".lua", "rb"))
    -- Fins de ligne ignorées : le dépôt est extrait en CRLF sous Windows, Generate écrit des LF.
    assert((file:read("*a"):gsub("\r\n", "\n")) == build.Generate(code), "Guide/" .. code .. ".lua périmé : lua5.1 tests/build_guide.lua")
    file:close()
    assert(loadfile("Guide/" .. code .. ".lua"))("Panorama", guides)
    local blocks = guides.guides[code]
    assert(blocks[1][1] == "h1" and #blocks > 40, "guide " .. code .. " incomplet")
    for _, block in ipairs(blocks) do
        assert(({ h1 = 1, h2 = 1, h3 = 1, p = 1, li = 1, row = 1 })[block[1]], "bloc inconnu " .. block[1])
        assert(block[1] ~= "row" or block[3] ~= "", "colonne vide dans " .. code)
        for _, text in ipairs(block) do
            assert(not text:find("%*%*") and not text:find("`") and not text:find("%]%("), "markdown brut dans " .. code)
        end
    end
end
assert(guides.guides.esMX == guides.guides.esES, "esMX lit le guide espagnol")
-- Contraste et gamma du filtre du joueur d'une zone : écrits dans la zone, réglages du joueur rendus à la sortie.
mapID = 1426
local nsImage = Load({ schema = 2, values = { Contrast = 50, Brightness = 50, Gamma = 1 },
                       customFilters = { { contrast = 12, gamma = 3 } },
                       ambiance = { enabled = true, zones = { [1426] = { customFilter = 1 } } } },
                     { Contrast = "50", Brightness = "50", Gamma = "1" })
handler(frame, "PLAYER_LOGIN")
handler(frame, "VARIABLES_LOADED")
handler(frame, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1).callback()
assert(cvars.Contrast == "60" and cvars.Gamma == "0.5" and cvars.Brightness == "50", "image de la zone écrite")
assert(PanoramaDB.values.Contrast == 50 and PanoramaDB.values.Gamma == 1 and PanoramaDB.placePreset == 0,
    "image de la zone : réglages du joueur gardés, repère posé")
assert(nsImage.PlacePresetText(nsImage.AppliedPlacePreset()) == nil, "image du filtre : pas un réglage graphique du lieu")
mapID = 1429
nsImage.UpdateAmbiance()
assert(cvars.Contrast == "50" and cvars.Gamma == "1" and PanoramaDB.placePreset == nil, "image rendue à la sortie")
-- Tout réinitialiser : réglages rendus au jeu, filtres et ambiance par défaut, annulable.
local nsReset = Load(nil)
SlashCmdList.PANORAMA("low")
PanoramaDB.filters.vignette, PanoramaDB.ambiance.enabled, PanoramaDB.ambiance.zones[1] = 50, true, {}
PanoramaDB.customFilters[1].tintRed, PanoramaDB.customFilters[1].name, PanoramaDB.filters.customFilter = 0, "Nuit", 1
SlashCmdList.PANORAMA("reset")
assert(#PanoramaDB.customFilters == 1 and PanoramaDB.customFilters[1].tintRed == 85 and PanoramaDB.customFilters[1].name == nil
    and PanoramaDB.filters.customFilter == 0, "reset : filtres du joueur remis à neuf")
assert(next(PanoramaDB.touched) == nil and nsReset.CanUndo(), "reset : réglages rendus au jeu")
assert(PanoramaDB.filters.vignette == 0, "reset : filtres par défaut")
assert(not PanoramaDB.ambiance.enabled and next(PanoramaDB.ambiance.zones) == nil, "reset : ambiance par défaut")
-- /pano status : contexte détecté et valeurs posées, ambiance active.
YES, NO = "Yes", "No"   -- chaînes globales du jeu
local nsStatus, printed = Load(nil), {}
handler(frame, "PLAYER_LOGIN")
PanoramaDB.ambiance.enabled, PanoramaDB.filters.letterbox = true, 10
local realPrint = print
print = function(text) printed[#printed + 1] = text end
SlashCmdList.PANORAMA("status")
print = realPrint
local place = nsStatus.DetectAmbiance()
assert(#printed == 3 and printed[1]:find(nsStatus.DetectedText(), 1, true), "status : contexte détecté")
assert(printed[2]:find(": " .. PanoramaDB.ambiance.contexts[place].vignette .. ",", 1, true)
    and printed[2]:find(": 10", 1, true), "status : valeurs du contexte et bandes de base")

-- Ambiance coupée, pleine nuit : la teinte de nuit remplace la teinte, dont l'intensité tombe à 0.
PanoramaDB.ambiance.enabled, PanoramaDB.filters.autoDayNight = false, true
PanoramaDB.filters.tint, PanoramaDB.filters.tintStrength, PanoramaDB.filters.tintNightStrength = 1, 50, 40
PanoramaDB.filters.skyStrength = 30   -- seule la teinte vaut 50
isDayTime, printed = false, {}
print = function(text) printed[#printed + 1] = text end
SlashCmdList.PANORAMA("status")
print = realPrint
isDayTime = true
assert(printed[2]:find(": 0,", 1, true) and not printed[2]:find(": 50", 1, true), "status : teinte effacée la nuit")
assert(printed[3]:find(": 40,", 1, true) and printed[3]:find(": 100 %", 1, true), "status : teinte de nuit pleine")

-- Échecs auparavant muets : chacun dit quelque chose au joueur.
local captured
local function Capture(fn)
    captured = {}
    local silent = print
    print = function(text) captured[#captured + 1] = text end
    fn()
    print = silent
end
mapID = 1429
local nsQuiet = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true },
                       filters = { tint = "violet" } })
local quietL = nsQuiet.L
Capture(function() handler(frame, "PLAYER_LOGIN") end)
assert(#captured == 1 and captured[1] == quietL.PREFIX .. quietL.MSG_FILTERS_RESET:format(1),
    "filtre enregistré invalide : remis à zéro et dit à la connexion")
-- Table illisible remise à zéro : comptée ; table absente : non comptée.
assert(nsQuiet.LoadFilters({ filters = 5 }) == 1 and nsQuiet.LoadFilters({}) == 0, "table de filtres illisible comptée")
assert(nsQuiet.LoadAmbiance({ ambiance = { enabled = "oui", contexts = 5 } }) == 2
    and nsQuiet.LoadAmbiance({}) == 0, "tables d'ambiance illisibles comptées")
-- VARIABLES_LOADED et PLAYER_ENTERING_WORLD jamais reçus : passe finale faite après le repli.
cvars.farclip = "1000"
table.remove(timers, 1).callback()
local fallback
for index, timer in ipairs(timers) do if timer.delay == 30 then fallback = table.remove(timers, index) break end end
assert(fallback and not frame.events.CVAR_UPDATE, "repli programmé, passe finale pas encore faite")
fallback.callback()
assert(frame.events.CVAR_UPDATE and cvars.farclip == "3000", "passe finale faite sans les événements de chargement")
-- Valeur gardée par le jeu différente de celle choisie : réglage nommé, valeur du jeu affichée.
local farclipSetting
for _, setting in ipairs(nsQuiet.settings) do if setting.cvar == "farclip" then farclipSetting = setting end end
local storeCVar = C_CVar.SetCVar
-- CVAR_UPDATE envoyé pendant SetCVar, comme en jeu : la valeur du jeu est recopiée avant la relecture.
C_CVar.SetCVar = function(name) cvars[name] = "1500" handler(frame, "CVAR_UPDATE", name) return true end
Capture(function()
    nsQuiet.db.values.farclip = 2000
    nsQuiet.Change(farclipSetting)
end)
assert(nsQuiet.db.values.farclip == 1500 and #captured == 1
    and captured[1] == quietL.PREFIX .. quietL.MSG_VALUE_ADJUSTED:format(farclipSetting.label),
    "valeur ajustée par le jeu : dite")
C_CVar.SetCVar = storeCVar
Capture(function()
    nsQuiet.db.values.farclip = 2000
    nsQuiet.Change(farclipSetting)
end)
assert(#captured == 0, "valeur acceptée : aucun message")
-- CVar illisible : la valeur choisie reste, pas le défaut de Panorama.
C_CVar.SetCVar = function(name) cvars[name] = "" handler(frame, "CVAR_UPDATE", name) return true end
nsQuiet.db.values.farclip = 2500
nsQuiet.Change(farclipSetting)
assert(nsQuiet.db.values.farclip == 2500, "CVar illisible : valeur choisie gardée")
-- /pano apply : un seul réglage ajusté, nommé plutôt que compté.
C_CVar.SetCVar = function(name, value)
    cvars[name] = name == "farclip" and "1500" or value
    handler(frame, "CVAR_UPDATE", name)
    return true
end
nsQuiet.db.values.farclip = 2000
Capture(function() SlashCmdList.PANORAMA("apply") end)
assert(captured[#captured] == quietL.PREFIX .. quietL.MSG_VALUE_ADJUSTED:format(farclipSetting.label),
    "un seul réglage ajusté : nommé")
C_CVar.SetCVar = storeCVar
-- /pano minimap : l'état est dit.
Capture(function() SlashCmdList.PANORAMA("minimap") end)
assert(captured[1] == quietL.PREFIX .. quietL.MSG_MINIMAP_HIDDEN, "bouton de minicarte masqué : dit")
Capture(function() SlashCmdList.PANORAMA("minimap") end)
assert(captured[1] == quietL.PREFIX .. quietL.MSG_MINIMAP_SHOWN, "bouton de minicarte affiché : dit")
-- /pano blackbars|grain|vignette : filtre de base réglé, off = 0, hors bornes refusé, annulable.
assert(loadfile("Options.lua"))("Panorama", nsQuiet)
SlashCmdList.PANORAMA("blackbars 10")
SlashCmdList.PANORAMA("GRAIN 15")
assert(nsQuiet.db.filters.letterbox == 10 and nsQuiet.db.filters.grain == 15, "filtres réglés par commande")
SlashCmdList.PANORAMA("grain off")
assert(nsQuiet.db.filters.grain == 0, "grain off : 0")
nsQuiet.Undo()
assert(nsQuiet.db.filters.grain == 15, "commande de filtre annulable")
Capture(function() SlashCmdList.PANORAMA("blackbars 50") end)
assert(captured[1] == quietL.PREFIX .. quietL.MSG_FILTER_RANGE:format("blackbars", 20, "blackbars")
    and nsQuiet.db.filters.letterbox == 10, "valeur hors bornes refusée")
Capture(function() SlashCmdList.PANORAMA("vignette") end)
assert(captured[1] == quietL.PREFIX .. quietL.MSG_FILTER_RANGE:format("vignette", 100, "vignette"), "valeur absente")
SlashCmdList.PANORAMA("blackbars 0")
assert(nsQuiet.db.filters.letterbox == 0, "bandes retirées")
SlashCmdList.PANORAMA("grain 12")
assert(nsQuiet.db.filters.grain == 10, "valeur arrondie au pas du curseur")
-- Look de base en mode Selon le lieu : refusé (rien ne changerait à l'écran), sauf les bandes noires.
nsQuiet.db.ambiance.enabled = true
SlashCmdList.PANORAMA("grain 30")
assert(nsQuiet.db.filters.grain == 10, "grain en mode Selon le lieu : refusé")
SlashCmdList.PANORAMA("blackbars 5")
assert(nsQuiet.db.filters.letterbox == 5, "bandes sous ambiance auto")
nsQuiet.db.ambiance.enabled = false
nsQuiet.db.customFilters[1] = nsQuiet.db.customFilters[1] or {}
nsQuiet.db.filters.customFilter = 1
Capture(function() SlashCmdList.PANORAMA("vignette 30") end)
assert(captured[1] and nsQuiet.db.filters.vignette == 0, "vignette sous filtre du joueur : refusée")
nsQuiet.db.filters.customFilter = 0
-- Carte sans nom connu du jeu : libellé, pas le numéro seul.
assert(nsQuiet.ZoneName(9999) == quietL.AMBIANCE_ZONE_UNKNOWN:format(9999), "zone inconnue : nommée")
-- Erreur d'écriture à la déconnexion : rattrapée, repère gardé pour la session suivante.
mapID = 1426
local nsLogout = Load({ schema = 2, values = { farclip = 3000 },
                        ambiance = { zones = { [1426] = { viewDistance = 1 } } } }, { farclip = "3000" })
handler(frame, "PLAYER_LOGIN")
handler(frame, "VARIABLES_LOADED")
handler(frame, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1).callback()
assert(cvars.farclip == "400" and PanoramaDB.placePreset ~= nil, "lieu posé avant la déconnexion")
C_CVar.SetCVar = function() error("écriture impossible") end
local loggedOut = pcall(handler, frame, "PLAYER_LOGOUT")
C_CVar.SetCVar = storeCVar
assert(loggedOut and PanoramaDB.placePreset ~= nil, "erreur à la déconnexion rattrapée, repère gardé")
assert(nsLogout.db == PanoramaDB)

local realPrint = print
local printed = {}
local function CapturePrint() printed = {} print = function(message) printed[#printed + 1] = message end end

-- Écriture refusée hors combat : réessayée 3 fois à 2 s d'écart, puis nommée au joueur et
-- signalée par /pano diag ; une écriture réussie efface le signal.
local nsRetry = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } })
local farclipRetry = FindSetting(nsRetry.settings, "farclip")
C_CVar.SetCVar = function(name, value)
    if name == "farclip" then return false end
    cvars[name] = value
end
for index = #timers, 1, -1 do timers[index] = nil end
CapturePrint()
nsRetry.Apply(farclipRetry)
for attempt = 1, 3 do
    assert(#timers == 1 and timers[1].delay == 2 and #printed == 0, "réessai planifié " .. attempt)
    table.remove(timers, 1).callback()
end
assert(#timers == 0 and #printed == 1 and printed[1]:find(farclipRetry.label, 1, true), "nommé après 3 essais")
CapturePrint()
nsRetry.PrintDiagnostic()
local refusedLine
for _, line in ipairs(printed) do
    if line:find("(farclip)", 1, true) then refusedLine = line end
end
assert(refusedLine and refusedLine:find(nsRetry.L.DIAG_REFUSED, 1, true), "diag : refus signalé")
-- Origine non notée (changé avant 1.9.1) : dit en clair ; défaut brut du client écrit comme un nombre.
assert(refusedLine:find(nsRetry.L.DIAG_TOUCHED_UNKNOWN, 1, true), "diag : origine inconnue dite")
GetCVarDefault = function(name) return name == "farclip" and "1000.000000" or nil end
CapturePrint()
nsRetry.PrintDiagnostic()
GetCVarDefault = function() return nil end
for _, line in ipairs(printed) do
    if line:find("(farclip)", 1, true) then
        assert(line:find(" 1000,", 1, true) and not line:find("1000.000000", 1, true), "diag : défaut normalisé")
    end
end
C_CVar.SetCVar = storeCVar
nsRetry.Apply(farclipRetry)
CapturePrint()
nsRetry.PrintDiagnostic()
print = realPrint
assert(cvars.farclip == "3000", "écriture reprise")
for _, line in ipairs(printed) do
    assert(not line:find(nsRetry.L.DIAG_REFUSED, 1, true), "diag : refus effacé après succès")
end
-- Diagnostic : en-tête compté, CVars absentes du client nommées.
assert(printed[1]:find(nsRetry.L.PREFIX, 1, true) and printed[#printed]:find("gxMultisample", 1, true) == nil,
    "diag : en-tête, CVar présente non listée absente")
local missingPrefix = nsRetry.L.DIAG_MISSING:match("^([^%%]*)")
assert(printed[#printed]:find(missingPrefix, 1, true) and printed[#printed]:find("horizonfarclip", 1, true),
    "diag : CVar absente du client nommée")

-- Changement du joueur refusé : ReadBack remet la valeur du jeu dans le panneau, le réessai écrit
-- quand même la valeur demandée ; en attente, /pano diag le dit.
local nsWanted = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } }, { farclip = "3000" })
local farclipWanted = FindSetting(nsWanted.settings, "farclip")
C_CVar.SetCVar = function(name, value)
    if name == "farclip" then return false end
    cvars[name] = value
end
for index = #timers, 1, -1 do timers[index] = nil end
CapturePrint()
PanoramaDB.values.farclip = 3500
nsWanted.Change(farclipWanted, 3000)
assert(PanoramaDB.values.farclip == 3000 and #timers == 1, "refus : valeur du jeu relue, réessai planifié")
CapturePrint()
nsWanted.PrintDiagnostic()
local pendingLine
for _, line in ipairs(printed) do
    if line:find("(farclip)", 1, true) then pendingLine = line end
end
assert(pendingLine and pendingLine:find(nsWanted.L.DIAG_PENDING, 1, true), "diag : écriture en attente")
C_CVar.SetCVar = storeCVar
table.remove(timers, 1).callback()
print = realPrint
assert(cvars.farclip == "3500" and PanoramaDB.values.farclip == 3500 and #timers == 0,
    "réessai : valeur demandée écrite et relue")

-- Réessai avec un client qui envoie CVAR_UPDATE pendant SetCVar : l'écriture réussie n'est pas prise
-- pour un changement externe, Annuler revient à la valeur d'avant ; un changement fait dans le menu
-- du jeu ou une annulation pendant l'attente abandonne le réessai.
local refuseFarclip
local function NotifyingSetCVar(name, value)
    if refuseFarclip and name == "farclip" then return false end
    cvars[name] = value
    handler(frame, "CVAR_UPDATE", name)
    return true
end
local function RefusedChange(ns, setting, wanted)
    for index = #timers, 1, -1 do timers[index] = nil end
    refuseFarclip = true
    ns.Checkpoint()
    local before = cvars.farclip
    local previous = PanoramaDB.values.farclip
    PanoramaDB.values.farclip = wanted or 3500
    ns.Change(setting, previous)
    assert(cvars.farclip == before and PanoramaDB.values.farclip == tonumber(before) and #timers == 1,
        "refus : valeur du jeu relue, réessai planifié")
    refuseFarclip = false
end
local nsNotify = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } }, { farclip = "3000" })
local farclipNotify = FindSetting(nsNotify.settings, "farclip")
C_CVar.SetCVar = NotifyingSetCVar
CapturePrint()
RefusedChange(nsNotify, farclipNotify)
table.remove(timers, 1).callback()
assert(cvars.farclip == "3500" and PanoramaDB.values.farclip == 3500, "réessai avec CVAR_UPDATE")
nsNotify.Undo()
assert(cvars.farclip == "3000" and PanoramaDB.values.farclip == 3000, "réessai : Annuler revient à 3000")
-- Menu du jeu pendant l'attente : son choix reste.
RefusedChange(nsNotify, farclipNotify)
cvars.farclip = "800"
handler(frame, "CVAR_UPDATE", "farclip")
table.remove(timers, 1).callback()
assert(cvars.farclip == "800" and PanoramaDB.values.farclip == 800 and #timers == 0, "réessai abandonné : menu")
-- Annuler pendant l'attente : le réessai n'écrit plus rien.
RefusedChange(nsNotify, farclipNotify)
printed = {}
nsNotify.Undo()
assert(printed[1]:find(nsNotify.L.MSG_UNDONE, 1, true), "Annuler pendant l'attente : fait")
table.remove(timers, 1).callback()
print = realPrint
assert(cvars.farclip ~= "3500" and #timers == 0, "réessai abandonné : Annuler")
-- Deux pas : 3000 -> 3200 accepté, puis 3500 refusé. Annuler pendant l'attente ne défait que le
-- pas refusé ; Rétablir le reprend.
local nsTwo = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } }, { farclip = "3000" })
local farclipTwo = FindSetting(nsTwo.settings, "farclip")
nsTwo.Checkpoint()
PanoramaDB.values.farclip = 3200
nsTwo.Change(farclipTwo, 3000)
assert(cvars.farclip == "3200", "premier pas écrit")
RefusedChange(nsTwo, farclipTwo)
CapturePrint()
nsTwo.Undo()
assert(cvars.farclip == "3200" and PanoramaDB.values.farclip == 3200, "Annuler : seul le pas refusé défait")
table.remove(timers, 1).callback()
assert(cvars.farclip == "3200" and #timers == 0 and nsTwo.CanRedo(), "réessai abandonné, Rétablir possible")
nsTwo.Redo()
assert(cvars.farclip == "3500", "Rétablir : valeur refusée reprise")
-- Point posé pendant l'attente (autre réglage changé) : le réessai réussi n'est pas défait avec lui.
local nsLater = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } }, { farclip = "3000" })
local farclipLater = FindSetting(nsLater.settings, "farclip")
local cameraLater = FindSetting(nsLater.settings, "cameraDistanceMaxZoomFactor")
RefusedChange(nsLater, farclipLater)
nsLater.Checkpoint()
PanoramaDB.values.cameraDistanceMaxZoomFactor = 3
nsLater.Change(cameraLater, 2.6)
table.remove(timers, 1).callback()
assert(cvars.farclip == "3500" and cvars.cameraDistanceMaxZoomFactor == "3", "réessai réussi, caméra changée")
nsLater.Undo()
assert(cvars.cameraDistanceMaxZoomFactor == "2.6" and cvars.farclip == "3500", "Annuler : caméra seule")
-- Rétablir sans rien à refaire pendant l'attente : le réessai continue.
RefusedChange(nsLater, farclipLater, 4000)
CapturePrint()
nsLater.Redo()
assert(printed[1]:find(nsLater.L.MSG_NOTHING_TO_REDO, 1, true), "Rétablir : rien à refaire")
table.remove(timers, 1).callback()
print = realPrint
assert(cvars.farclip == "4000", "Rétablir : réessai gardé")
-- Menu du jeu pendant l'attente, après un point posé : Annuler garde le choix du menu.
local nsMenu = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } }, { farclip = "3000" })
local farclipMenu = FindSetting(nsMenu.settings, "farclip")
RefusedChange(nsMenu, farclipMenu)
nsMenu.Checkpoint()
PanoramaDB.values.cameraDistanceMaxZoomFactor = 3
nsMenu.Change(FindSetting(nsMenu.settings, "cameraDistanceMaxZoomFactor"), 2.6)
cvars.farclip = "4000"
handler(frame, "CVAR_UPDATE", "farclip")
table.remove(timers, 1).callback()
assert(cvars.farclip == "4000" and #timers == 0, "menu pendant l'attente : réessai abandonné")
CapturePrint()
nsMenu.Undo()
print = realPrint
assert(cvars.cameraDistanceMaxZoomFactor == "2.6" and cvars.farclip == "4000", "Annuler : choix du menu gardé")
-- Annuler pendant l'attente (réessai gardé, entrée recréée), menu, puis Rétablir : choix du menu gardé.
local nsRestore = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } }, { farclip = "3000" })
local farclipRestore = FindSetting(nsRestore.settings, "farclip")
RefusedChange(nsRestore, farclipRestore)
nsRestore.Checkpoint()
PanoramaDB.values.cameraDistanceMaxZoomFactor = 3
nsRestore.Change(FindSetting(nsRestore.settings, "cameraDistanceMaxZoomFactor"), 2.6)
refuseFarclip = true
CapturePrint()
nsRestore.Undo()
refuseFarclip = false
cvars.farclip = "4000"
handler(frame, "CVAR_UPDATE", "farclip")
for index = #timers, 1, -1 do table.remove(timers, index).callback() end
nsRestore.Redo()
print = realPrint
assert(cvars.cameraDistanceMaxZoomFactor == "3" and cvars.farclip == "4000", "Rétablir : choix du menu gardé")
-- Deuxième refus sur le même réglage, menu, puis Annuler : choix du menu gardé.
local nsSecond = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true } }, { farclip = "3000" })
local farclipSecond = FindSetting(nsSecond.settings, "farclip")
RefusedChange(nsSecond, farclipSecond)
nsSecond.Checkpoint()
PanoramaDB.values.cameraDistanceMaxZoomFactor = 3
nsSecond.Change(FindSetting(nsSecond.settings, "cameraDistanceMaxZoomFactor"), 2.6)
-- Réessai déjà planifié : le minuteur en cours sert aussi la nouvelle valeur.
refuseFarclip = true
nsSecond.Checkpoint()
PanoramaDB.values.farclip = 3600
nsSecond.Change(farclipSecond, 3000)
refuseFarclip = false
assert(cvars.farclip == "3000" and #timers == 1, "deuxième refus : même réessai")
cvars.farclip = "4000"
handler(frame, "CVAR_UPDATE", "farclip")
table.remove(timers, 1).callback()
CapturePrint()
nsSecond.Undo()
print = realPrint
-- Pas 3600 abandonné, devenu sans effet : Annuler défait la caméra, farclip garde le choix du menu.
assert(cvars.cameraDistanceMaxZoomFactor == "2.6" and cvars.farclip == "4000", "deuxième refus : choix du menu gardé")
C_CVar.SetCVar = storeCVar

-- Bouton Défaut d'une ligne : valeur d'avant Panorama, réglage rendu au jeu ; Annuler restaure.
local nsDefault = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true },
                         origin = { farclip = 1200 } }, { farclip = "3000" })
nsDefault.ResetSetting(FindSetting(nsDefault.settings, "farclip"))
assert(cvars.farclip == "1200" and PanoramaDB.values.farclip == 1200, "Défaut : valeur d'avant Panorama")
assert(not PanoramaDB.touched.farclip and PanoramaDB.origin.farclip == nil, "Défaut : réglage rendu au jeu")
nsDefault.Undo()
assert(cvars.farclip == "3000" and PanoramaDB.touched.farclip and PanoramaDB.origin.farclip == 1200,
    "Défaut annulé")
-- En combat : écriture différée, réglage gardé à Panorama (réécrit à la connexion si le jeu se ferme avant).
combat = true
nsDefault.ResetSetting(FindSetting(nsDefault.settings, "farclip"))
combat = false
assert(PanoramaDB.values.farclip == 1200 and PanoramaDB.touched.farclip and PanoramaDB.origin.farclip == 1200,
    "Défaut en combat : réglage gardé")
handler(frame, "PLAYER_REGEN_ENABLED")
assert(cvars.farclip == "1200" and not PanoramaDB.touched.farclip and PanoramaDB.origin.farclip == nil,
    "Défaut en combat : rendu au jeu à la sortie du combat")
-- Défaut refusé jusqu'au bout : réglage rendu au jeu à la valeur que le jeu garde.
local nsRefusedDefault = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true },
                                origin = { farclip = 1200 } }, { farclip = "3000" })
C_CVar.SetCVar = function(name, value)
    if name == "farclip" then return false end
    cvars[name] = value
end
CapturePrint()
nsRefusedDefault.ResetSetting(FindSetting(nsRefusedDefault.settings, "farclip"))
assert(PanoramaDB.touched.farclip and #timers == 1, "Défaut refusé : réglage gardé pendant les essais")
for _ = 1, 3 do table.remove(timers, 1).callback() end
print = realPrint
C_CVar.SetCVar = storeCVar
assert(cvars.farclip == "3000" and not PanoramaDB.touched.farclip and PanoramaDB.origin.farclip == nil,
    "Défaut refusé : rendu au jeu après les essais")
-- Défaut refusé, Annuler puis Rétablir : le pas rétabli rend toujours le réglage au jeu.
local nsRedoDefault = Load({ schema = 2, values = { farclip = 3000 }, touched = { farclip = true },
                             origin = { farclip = 1200 } }, { farclip = "3000" })
local refuseDefault = true
C_CVar.SetCVar = function(name, value)
    if refuseDefault and name == "farclip" then return false end
    cvars[name] = value
end
for index = #timers, 1, -1 do timers[index] = nil end
CapturePrint()
nsRedoDefault.ResetSetting(FindSetting(nsRedoDefault.settings, "farclip"))
refuseDefault = false
nsRedoDefault.Undo()
assert(PanoramaDB.touched.farclip and cvars.farclip == "3000", "Défaut refusé puis Annuler : réglage gardé")
nsRedoDefault.Redo()
print = realPrint
C_CVar.SetCVar = storeCVar
assert(cvars.farclip == "1200" and not PanoramaDB.touched.farclip and PanoramaDB.origin.farclip == nil,
    "Défaut refusé, Rétablir : rendu au jeu")

-- Filtres coupés par /pano filters (commande du raccourci de Bindings.xml) puis remis.
local nsHide = Load(nil)
CapturePrint()
assert(not nsHide.FiltersHidden())
SlashCmdList.PANORAMA("filters")
assert(nsHide.FiltersHidden() and printed[1]:find(nsHide.L.MSG_FILTERS_HIDDEN, 1, true), "filtres coupés")
SlashCmdList.PANORAMA("filters")
print = realPrint
assert(not nsHide.FiltersHidden() and printed[2]:find(nsHide.L.MSG_FILTERS_SHOWN, 1, true), "filtres remis")
local bindings = assert(io.open("Bindings.xml", "rb")):read("*a")
assert(bindings:find('name="PANORAMA_TOGGLE_FILTERS"', 1, true)
    and bindings:find('SlashCmdList.PANORAMA("filters")', 1, true), "raccourci : commande filters")
-- Compartiment des addons : fonctions nommées dans le toc définies par Minimap.lua.
local toc = assert(io.open("Panorama.toc", "rb")):read("*a")
local minimapSource = assert(io.open("Minimap.lua", "rb")):read("*a")
local compartment = 0
for name in toc:gmatch("## AddonCompartmentFunc%a*: ([%w_]+)") do
    compartment = compartment + 1
    assert(minimapSource:find("function " .. name .. "(", 1, true), "compartiment : " .. name .. " non défini")
end
assert(compartment == 3, "compartiment : clic, entrée et sortie déclarés")

-- Docs : nombre de réglages et de filtres annoncé = réglages du client Forever et filtres.
-- CVars de NS.settings absentes de WoW Forever 1.60.1 (masquées en jeu, non comptées dans les docs).
local ABSENT_ON_FOREVER = { horizonfarclip = true, detailDoodleDensity = true, shadowLevel = true, SSFX = true,
                            gxMultisample = true }
local settingCount, filterCount = 0, 0
for _, setting in ipairs(ns.settings) do
    if setting.cvar and not ABSENT_ON_FOREVER[setting.cvar] then settingCount = settingCount + 1 end
end
for _, setting in ipairs(ns.filterSettings) do
    if setting.key then filterCount = filterCount + 1 end
end
for _, path in ipairs({ "README.md", "DESCRIPTION.md" }) do
    local text = assert(io.open(path, "rb")):read("*a")
    local settingsFound, filtersFound = 0, 0
    for count in text:gmatch("(%d+)%s+%a*%s*settings") do
        settingsFound = settingsFound + 1
        assert(tonumber(count) == settingCount, path .. " : " .. count .. " settings, " .. settingCount .. " attendus")
    end
    for count in text:gmatch("(%d+)%s+%a*%s*filters") do
        filtersFound = filtersFound + 1
        assert(tonumber(count) == filterCount, path .. " : " .. count .. " filters, " .. filterCount .. " attendus")
    end
    assert(settingsFound > 0 and filtersFound > 0, path .. " : nombre de réglages et de filtres annoncé")
end

-- Filtres coupés pendant un fondu lent (changement de moment) : fondu court, pas les 60 s restantes.
bands, hour, isDayTime, mapID = {}, 12, true, 1429
local nsQuick = Load({ values = {}, filters = { tint = 0, tintNight = 4, tintNightStrength = 100, autoDayNight = true } })
nsQuick.ApplyFilters()
isDayTime = false
nsQuick.UpdateAmbiance()
frame.onUpdate(frame, 10)
CapturePrint()
nsQuick.ToggleFilters()
print = realPrint
frame.onUpdate(frame, 1.5)
assert(not frame.onUpdate and nsQuick.FiltersHidden(), "filtres coupés en 1,5 s pendant un fondu lent")

-- Presets du joueur : relus et nettoyés, appliqués, enregistrés, choisis par un lieu, supprimés, annulés.
instance, indoors, weather, hour, mapID = { false }, false, { type = 0, intensity = 0 }, 12, 1429
local function FinishLoad()
    handler(frame, "PLAYER_LOGIN")
    handler(frame, "VARIABLES_LOADED")
    handler(frame, "PLAYER_ENTERING_WORLD")
    table.remove(timers, 1).callback()
end
local nsUser = Load({ schema = 2, values = {}, userPresets = {
    { name = "Raid", values = { farclip = 900, bogus = 1, SSAO = "x" } }, { name = "raid", values = {} }, "junk" } },
    { farclip = "3000", SSAO = "3" })
assert(#PanoramaDB.userPresets == 1 and PanoramaDB.userPresets[1].values.farclip == 900
    and PanoramaDB.userPresets[1].values.bogus == nil and PanoramaDB.userPresets[1].values.SSAO == nil,
    "presets du joueur relus : doublon, entrée et valeurs invalides retirés")
assert(nsUser.presets[5].label == "Raid" and nsUser.placeSettings[1].max == 5 and nsUser.placeSettings[1].names[5] == "Raid",
    "preset du joueur listé pour les lieux")
FinishLoad()
CapturePrint()
nsUser.ApplyPreset(5)
assert(cvars.farclip == "900" and PanoramaDB.values.farclip == 900 and cvars.SSAO == "3",
    "preset du joueur : ses valeurs écrites, réglage absent du preset intact")
nsUser.SaveUserPreset("  Ville ")
nsUser.SaveUserPreset("Bas")
nsUser.SaveUserPreset("a|b")
nsUser.SaveUserPreset("Reset")
nsUser.SaveUserPreset("grain 10")
nsUser.SaveUserPreset("high")
assert(#PanoramaDB.userPresets == 2 and nsUser.presets[6].label == "Ville" and PanoramaDB.userPresets[2].values.farclip == 900
    and PanoramaDB.userPresets[2].values.SSAO == 3, "enregistré sous un nom nettoyé ; nom livré, id livré, commande et nom invalide refusés")
PanoramaDB.values.farclip = 1200
nsUser.SaveUserPreset("ville")
assert(#PanoramaDB.userPresets == 2 and PanoramaDB.userPresets[2].values.farclip == 1200
    and PanoramaDB.userPresets[2].name == "ville", "même nom : preset remplacé")
PanoramaDB.values.farclip = 900
PanoramaDB.ambiance.contexts.temperate.preset = 6
nsUser.UpdateAmbiance()
assert(cvars.farclip == "1200" and PanoramaDB.values.farclip == 900, "preset du joueur posé par le lieu")
SlashCmdList.PANORAMA("RAID")
assert(cvars.farclip == "1200" and PanoramaDB.values.farclip == 900, "/pano <nom> : preset du joueur, lieu tenu")
nsUser.DeleteUserPreset(5)
assert(#PanoramaDB.userPresets == 1 and PanoramaDB.ambiance.contexts.temperate.preset == 5 and nsUser.presets[5].label == "ville"
    and nsUser.presets[6] == nil and nsUser.placeSettings[1].max == 5 and nsUser.placeSettings[1].names[6] == nil
    and cvars.farclip == "1200", "suppression : le lieu suit l'index du preset suivant")
nsUser.Undo()
assert(#PanoramaDB.userPresets == 2 and PanoramaDB.ambiance.contexts.temperate.preset == 6 and nsUser.presets[6].label == "ville"
    and cvars.farclip == "1200", "suppression annulée")
nsUser.DeleteUserPreset(6)
assert(PanoramaDB.ambiance.contexts.temperate.preset == 0 and cvars.farclip == "900",
    "preset du lieu supprimé : réglages du joueur rendus")
print = realPrint

-- Preset du joueur : tout l'onglet Image (Experts compris), pas les réglages à redémarrage ni le HDR.
-- Deux presets qui ne diffèrent que par un réglage hors Bas à Extra restent distincts.
local nsWide = Load({ schema = 2, values = {} },
    { terrainLodDist = "200", HDRFactor = "2", gxMultisample = "1", test_cameraOverShoulder = "0",
      CameraKeepCharacterCentered = "1" })
FinishLoad()
CapturePrint()
nsWide.SaveUserPreset("toto")
local lod = FindSetting(nsWide.settings, "terrainLodDist")
PanoramaDB.values.terrainLodDist = 800
nsWide.Change(lod, 200)
nsWide.SaveUserPreset("titi")
local toto, titi = PanoramaDB.userPresets[1].values, PanoramaDB.userPresets[2].values
assert(toto.terrainLodDist == 200 and titi.terrainLodDist == 800 and toto.HDRFactor == nil and toto.gxMultisample == nil
    and toto.cameraDistanceMaxZoomFactor ~= nil, "preset du joueur : onglet Image entier, sans HDR ni redémarrage")
nsWide.ApplyPreset(5)
assert(cvars.terrainLodDist == "200" and PanoramaDB.values.terrainLodDist == 200, "toto rend son réglage Experts")
-- Lieu : un réglage hors Bas à Extra porté par le preset du joueur est tenu, puis rendu en sortant.
PanoramaDB.userPresets[2].values.test_cameraOverShoulder = 2
nsWide.PresetsChanged()
PanoramaDB.ambiance.contexts.temperate.preset = 6
nsWide.UpdateAmbiance()
assert(cvars.terrainLodDist == "800" and PanoramaDB.values.terrainLodDist == 200 and cvars.test_cameraOverShoulder == "2"
    and cvars.CameraKeepCharacterCentered == "0", "lieu : réglage Experts et décalage du preset du joueur posés")
PanoramaDB.ambiance.contexts.temperate.preset = 0
nsWide.UpdateAmbiance()
assert(cvars.terrainLodDist == "200" and cvars.test_cameraOverShoulder == "0" and cvars.CameraKeepCharacterCentered == "1",
    "sortie du lieu : réglages du joueur et centrage rendus")
print = realPrint

-- Décalage de caméra : CameraKeepCharacterCentered coupée pendant le décalage, rendue à 0.
local nsCamera = Load({ schema = 2, values = {} }, { test_cameraOverShoulder = "0", CameraKeepCharacterCentered = "1" })
FinishLoad()
local offset = FindSetting(nsCamera.settings, "test_cameraOverShoulder")
CapturePrint()
PanoramaDB.values.test_cameraOverShoulder = 1.5
nsCamera.Change(offset, 0)
assert(cvars.test_cameraOverShoulder == "1.5" and cvars.CameraKeepCharacterCentered == "0" and PanoramaDB.keepCentered == "1",
    "décalage : personnage centré coupé, valeur d'avant gardée")
PanoramaDB.values.test_cameraOverShoulder = -2
nsCamera.Change(offset, 1.5)
assert(cvars.CameraKeepCharacterCentered == "0" and PanoramaDB.keepCentered == "1", "autre décalage : valeur d'avant gardée")
nsCamera.ResetSetting(offset)
assert(cvars.test_cameraOverShoulder == "0" and cvars.CameraKeepCharacterCentered == "1" and PanoramaDB.keepCentered == nil,
    "décalage nul : personnage centré rendu")
cvars.CameraKeepCharacterCentered = "0"
PanoramaDB.values.test_cameraOverShoulder = 1
nsCamera.Change(offset, 0)
PanoramaDB.values.test_cameraOverShoulder = 0
nsCamera.Change(offset, 1)
assert(cvars.CameraKeepCharacterCentered == "0" and PanoramaDB.keepCentered == nil, "déjà coupé par le joueur : laissé")
-- Décalage remis à 0 par /console : le centrage du personnage est rendu aussi.
cvars.CameraKeepCharacterCentered = "1"
PanoramaDB.values.test_cameraOverShoulder = 1
nsCamera.Change(offset, 0)
cvars.test_cameraOverShoulder = "0"
handler(frame, "CVAR_UPDATE", "test_cameraOverShoulder")
assert(cvars.CameraKeepCharacterCentered == "1" and PanoramaDB.keepCentered == nil, "décalage nul par /console : centrage rendu")
print = realPrint

-- Fenêtre des nouveautés (WhatsNew.lua) : jamais au premier lancement, une fois après une mise à jour.
local opened = 0
local window = { SetHeight = function(self, height) self.height = height end }
local nsNews = { L = setmetatable({ NEWS_TITLE = "%s" }, { __index = function(_, key) return key end }),
                 settings = { { cvar = "bodyQuota", label = "Personnages détaillés" }, { cvar = "M2UseThreads" },
                              { cvar = "graphicsLightMode", label = "Éclairage secondaire" }, { cvar = "farclip" } },
                 -- Éclairage secondaire non géré par ce matériel : absent de la liste.
                 Exists = function(setting) return setting.cvar ~= "graphicsLightMode" end,
                 BuildTextWindow = function(_, blocks)
                     opened = opened + 1
                     window.blocks = blocks
                     return window, 100
                 end }
assert(loadfile("WhatsNew.lua"))("Panorama", nsNews)
nsNews.db = {}
nsNews.ShowNewsOnce(true)
assert(opened == 0 and nsNews.db.newsSeen == "1.12.0", "premier lancement : rien montré, nouveautés vues")
nsNews.db = {}
nsNews.ShowNewsOnce(false)
nsNews.ShowNewsOnce(false)
assert(opened == 1 and window.height == 150, "mise à jour : montrée une fois, à la taille du texte")
local hasWindow = false
for _, block in ipairs(window.blocks) do
    if block[2] == "CAMERA_WINDOW" then hasWindow = true end
end
assert(hasWindow, "nouveautés 1.12.0 : fenêtre caméra annoncée")
for _, block in ipairs(window.blocks) do
    assert(type(block[2]) == "string" and block[2] ~= "", "bloc de nouveautés sans texte")
end

-- Avis de version (VersionCheck.lua) : version 1.10.0, en guilde, hors groupe.
local sent, printed, refuseNext = {}, {}, false
C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and "1.10.0" or nil end }
C_ChatInfo = { RegisterAddonMessagePrefix = function() return 0 end,
               IsAddonMessagePrefixRegistered = function(prefix) return prefix == "Panorama" end,
               InChatMessagingLockdown = function() return false end,
               SendAddonMessage = function(prefix, text, chatType, target)
                   -- 3 = AddonMessageThrottle : refus passager.
                   if refuseNext then refuseNext = false; return 3 end
                   sent[#sent + 1] = { prefix = prefix, text = text, chatType = chatType, target = target }
                   return 0
               end }
IsInGuild = function() return true end
IsInGroup = function() return false end
IsInRaid = function() return false end
LE_PARTY_CATEGORY_INSTANCE = 2
for index = #timers, 1, -1 do timers[index] = nil end
local nsVersion = { L = { PREFIX = "", MSG_NEWER_VERSION = "%s > %s" } }
assert(loadfile("VersionCheck.lua"))("Panorama", nsVersion)
assert(nsVersion.IsNewerVersion(nsVersion.ParseVersion("1.10.0"), nsVersion.ParseVersion("1.9.4")), "1.10.0 plus récente que 1.9.4")
assert(not nsVersion.ParseVersion("1.10.0-alpha") and not nsVersion.ParseVersion("|cff1.2.3")
       and not nsVersion.ParseVersion("1.2.3-beta1|r"), "texte mal formé refusé")
assert(not nsVersion.ParseVersion("1.99999999999999999999.0"), "nombre démesuré refusé")
local beta1, beta2 = nsVersion.ParseVersion("1.10.0-beta1"), nsVersion.ParseVersion("1.10.0-beta2")
assert(nsVersion.IsNewerVersion(beta2, beta1) and nsVersion.IsNewerVersion(nsVersion.ParseVersion("1.10.0"), beta2)
       and nsVersion.IsNewerVersion(beta1, nsVersion.ParseVersion("1.9.4")), "bêta : après la précédente, avant la stable")
handler(frame, "PLAYER_ENTERING_WORLD", true, false)
assert(#sent == 0 and #timers == 1, "annonce différée après la connexion")
timers[1].callback()
assert(#sent == 1 and sent[1].chatType == "GUILD" and sent[1].text == "1.10.0", "annonce en guilde")
print = function(text) printed[#printed + 1] = text end
handler(frame, "CHAT_MSG_ADDON", "Panorama", "1.10.0", "GUILD", "Moi-Royaume")
assert(#sent == 1 and #printed == 0, "même version (nos messages) : rien")
refuseNext = true
handler(frame, "CHAT_MSG_ADDON", "Panorama", "1.9.4", "GUILD", "Ancien-Royaume")
assert(#sent == 1, "réponse refusée (débit) : rien d'envoyé")
handler(frame, "CHAT_MSG_ADDON", "Panorama", "1.9.4", "GUILD", "Ancien-Royaume")
handler(frame, "CHAT_MSG_ADDON", "Panorama", "1.9.4", "GUILD", "Ancien-Royaume")
assert(#sent == 2 and sent[2].chatType == "WHISPER" and sent[2].target == "Ancien-Royaume", "version plus ancienne : une réponse par joueur")
handler(frame, "CHAT_MSG_ADDON", "Panorama", "1.11.0", "GUILD", "Recent-Royaume")
handler(frame, "CHAT_MSG_ADDON", "Panorama", "1.12.0", "GUILD", "Autre-Royaume")
assert(#printed == 1 and printed[1] == "1.11.0 > 1.10.0", "version plus récente : un seul avis par session")
handler(frame, "CHAT_MSG_ADDON", "AutreAddon", "9.9.9", "GUILD", "X")
assert(#printed == 1 and #sent == 2, "autre préfixe ignoré")
print = realPrint

-- Menus déroulants (DropdownMenu.lua) : texte du bouton = premier choix coché, sous-menus compris.
local nsMenu = {}
assert(loadfile("DropdownMenu.lua"))("Panorama", nsMenu)
local menuRoot, chosen = nsMenu.NewMenuRoot(), nil
local function IsChosen(value) return chosen == value end
menuRoot:CreateTitle("Zones")
menuRoot:CreateRadio("A", IsChosen, function(value) chosen = value end, 1)
local menuSub = menuRoot:CreateButton("Toutes")
menuSub:SetScrollMode(320)
menuSub:CreateRadio("B", IsChosen, function(value) chosen = value end, 2)
menuRoot:CreateDivider()
assert(nsMenu.MenuSelectionText(menuRoot) == nil, "menu : rien de coché, pas de texte")
menuSub.children[1].callback(menuSub.children[1].data)
assert(chosen == 2 and nsMenu.MenuSelectionText(menuRoot) == "B", "menu : choix d'un sous-menu affiché")
chosen = 1
assert(nsMenu.MenuSelectionText(menuRoot) == "A", "menu : premier choix coché")

-- Sous-zone : règle propre sous "<uiMapID>|<nom>", copiée de sa zone réglée, passe avant la zone.
local nsSub = Load({ values = {}, ambiance = { enabled = true,
    zones = { [1429] = { tint = 6 }, ["1429|Comté-de-l'Or"] = { tint = 1 }, ["oups"] = {} } } })
instance, indoors, resting, weather.type, hour, mapID, subzoneText = { false }, false, false, 0, 12, 1429, ""
assert(PanoramaDB.ambiance.zones["oups"] == nil and PanoramaDB.ambiance.zones["1429|Comté-de-l'Or"],
    "clé de sous-zone gardée, clé illisible oubliée")
assert(select(3, nsSub.DetectAmbiance()) == 1429, "sans sous-zone : la zone")
subzoneText = "Comté-de-l'Or"
assert(select(3, nsSub.DetectAmbiance()) == "1429|Comté-de-l'Or" and nsSub.AppliedFilters().tint == 1,
    "sous-zone réglée : sa règle")
subzoneText = "Bois de l'Aube"
assert(select(3, nsSub.DetectAmbiance()) == 1429 and nsSub.AppliedFilters().tint == 6, "autre sous-zone : la zone")
local key = nsSub.CurrentSubzone(1429)
assert(key == "1429|Bois de l'Aube" and nsSub.IsZoneKey(key) and not nsSub.IsZoneKey("temperate")
    and nsSub.ZoneBiome(key) == "temperate", "clé de sous-zone")
assert(nsSub.CustomizeZone(key).tint == 6, "sous-zone copiée de sa zone réglée")
assert(nsSub.CurrentSubzone(-33) == nil, "donjon : pas de sous-zone")
subzoneText = ""

-- Aube et heure dorée : pleines à 6 h et 18 h, nulles à une heure de distance.
hour, minute = 6, 0
local dawn, golden = nsSub.PhaseFactors()
assert(dawn == 1 and golden == 0, "6 h : aube pleine")
hour, minute = 17, 30
dawn, golden = nsSub.PhaseFactors()
assert(dawn == 0 and golden == 0.5, "17 h 30 : heure dorée à moitié")
hour, minute = 12, 0
assert(nsSub.PhaseFactors() == 0, "midi : aucune phase")
-- Teinte de l'heure dorée (sépia 100 %) à 18 h, aucune teinte d'aube : sépia posé ; à midi, jour seul.
bands = {}
local nsPhase = Load({ values = {}, filters = { autoDayNight = true, tintDay = 0, tintGolden = 1,
                                                tintGoldenStrength = 100 } })
isDayTime, hour, minute = true, 18, 0
handler(frame, "PLAYER_LOGIN")
nsPhase.ApplyFilters()
-- Couleur lue dans Filter.lua (NS.tints) : le test suit un réglage de la table sans casser.
local function SameColor(color, expected)
    for index = 1, 3 do
        if math.abs(color[index] - expected[index]) > 1e-6 then return false end
    end
    return true
end
local SEPIA = nsPhase.tints[1]
assert(bands[1].shown and SameColor(bands[1].color, SEPIA), "heure dorée : sépia, trois composantes")
-- 17 h 30 : heure dorée à moitié, mêlée au jour sans teinte (blanc).
hour, minute = 17, 30
nsPhase.ApplyFilters()
assert(SameColor(bands[1].color, { 1 + (SEPIA[1] - 1) * 0.5, 1 + (SEPIA[2] - 1) * 0.5, 1 + (SEPIA[3] - 1) * 0.5 }),
    "17 h 30 : heure dorée à moitié")
minute = 0
hour = 12
nsPhase.ApplyFilters()
assert(frame.shown == false, "midi : pas de teinte, calque caché")
isDayTime = nil

-- Aube : pleine à 6 h, mêlée à mi-chemin avec la nuit à 5 h 30, ignorée sans teinte ; filtre du
-- joueur choisi : teintes de phase ignorées.
local function Near(a, b) return math.abs(a - b) < 1e-6 end
bands = {}
local nsDawn = Load({ values = {}, filters = { autoDayNight = true, tintDay = 0, tintNight = 0, tintDawn = 1,
                                               tintDawnStrength = 100 } })
handler(frame, "PLAYER_LOGIN")
isDayTime, hour, minute = nil, 6, 0
nsDawn.ApplyFilters()
assert(bands[1].shown and SameColor(bands[1].color, SEPIA), "6 h : aube sépia pleine")
hour, minute = 5, 30
nsDawn.ApplyFilters()
assert(Near(bands[1].color[2], 1 + (SEPIA[2] - 1) * 0.5), "5 h 30 : aube à moitié, nuit sans teinte")
PanoramaDB.filters.tintDawn = 0
nsDawn.ApplyFilters()
assert(frame.shown == false, "sans teinte d'aube : nuit seule (aucune)")
PanoramaDB.filters.tintDawn, hour, minute = 1, 6, 0
PanoramaDB.customFilters = { { name = "Gris", tintRed = 100, tintGreen = 100, tintBlue = 100, tintStrength = 0,
                               vignette = 30, grain = 0, contrast = 0, brightness = 0, gamma = 0 } }
PanoramaDB.filters.customFilter = 1
nsDawn.ApplyFilters()
assert(not bands[1].shown, "filtre du joueur : aube ignorée")
PanoramaDB.filters.customFilter, hour = 0, 12

-- Teinte vivante : intensité qui varie, bornée, rendue exacte quand la case est décochée.
bands = {}
local nsDrift = Load({ values = {}, filters = { tint = 1, tintStrength = 50, tintDrift = true } })
handler(frame, "PLAYER_LOGIN")
nsDrift.ApplyFilters()
local still = bands[1].color[2]
assert(frame.onUpdate, "teinte vivante : OnUpdate actif")
frame.onUpdate(frame, 10)   -- quart de période : écart au blanc x 1,15
assert(Near(1 - bands[1].color[2], (1 - still) * 1.15), "teinte vivante : +15 % à 10 s")
frame.onUpdate(frame, 20)
assert(Near(1 - bands[1].color[2], (1 - still) * 0.85), "teinte vivante : -15 % à 30 s")
PanoramaDB.filters.tintDrift = false
nsDrift.ApplyFilters()
assert(Near(bands[1].color[2], still) and not frame.onUpdate, "case décochée : teinte réglée, sans OnUpdate")

-- Repos : PLAYER_UPDATE_RESTING relit le lieu (auberge).
bands = {}
local nsInn = Load({ values = {}, ambiance = { enabled = true } })
handler(frame, "PLAYER_LOGIN")
instance, indoors, resting, weather.type, mapID = { false }, true, false, 0, 1429
assert(frame.events.PLAYER_UPDATE_RESTING, "PLAYER_UPDATE_RESTING écouté")
nsInn.ApplyFilters()
resting = true
handler(frame, "PLAYER_UPDATE_RESTING")
assert(nsInn.AppliedFilters().tintStrength == 30 and nsInn.AppliedFilters().vignette == 25, "auberge appliquée au repos")
resting, indoors = false, false

-- Sous-zone : bouton Défaut et valeur invalide repris de sa zone réglée.
Load({ values = {}, ambiance = { zones = { [1429] = { tint = 6, vignette = 70 },
                                          ["1429|Comté-de-l'Or"] = { tint = 1, vignette = "x" } } } })
assert(PanoramaDB.ambiance.zones["1429|Comté-de-l'Or"].vignette == 70, "valeur invalide de sous-zone : celle de sa zone")
assert(ns.ParentZone("1429|Comté-de-l'Or") == 1429 and ns.ParentZone(1429) == nil and ns.ParentZone("inn") == nil,
    "zone parente : sous-zone seulement")

-- Choix guidé : préréglage et mode appliqués, un seul pas d'annulation ; fermer n'écrit rien.
local function Stub()
    local object = {}
    return setmetatable(object, { __index = function(_, key)
        if key == "SetScript" then return function(self, script, fn) self[script] = fn end end
        if key == "CreateFontString" or key == "CreateTexture" then return function() return Stub() end end
        if key == "SetText" then return function(self, text) self.text = text end end
        return function() end
    end })
end
local realCreateFrame = CreateFrame
local created, dropdowns = {}, {}
local nsFirst = Load({ values = {}, filters = {} }, { farclip = "3000" })
FinishLoad()
CreateFrame = function() local object = Stub(); object.TitleText = Stub(); created[#created + 1] = object; return object end
UISpecialFrames, tinsert = {}, table.insert
nsFirst.CommitTyping, nsFirst.RefreshOptions = function() end, function() end
local tips = {}
nsFirst.MenuTooltip = function(_, title, text) tips[title] = text end
CLOSE = "Fermer"
nsFirst.CreateDropdown = function()
    local dropdown = Stub()
    dropdown.SetupMenu = function(self, generator) self.generator = generator end
    dropdowns[#dropdowns + 1] = dropdown
    return dropdown
end
assert(loadfile("FirstLaunch.lua"))("Panorama", nsFirst)
nsFirst.ShowFirstLaunch()   -- fenêtre construite à la première ouverture, frames simulées
CreateFrame = realCreateFrame
assert(created[#created].text == "Fermer", "accueil : rien de choisi, le bouton dit Fermer")
-- Choix dans un menu : radio dont la donnée vaut `data`.
local function Pick(dropdown, data)
    local picked
    dropdown.generator(dropdown, { CreateRadio = function(_, _, _, set, value) if value == data then picked = set end return {} end })
    picked(data)
end
local apply = created[#created]
Pick(dropdowns[1], 1)
Pick(dropdowns[2], "auto")
assert(apply.text == nsFirst.L.FIRST_LAUNCH_APPLY and tips[nsFirst.L.AMBIANCE_AUTO] == nsFirst.L.MODE_AUTO_TIP
    and tips[nsFirst.presets[1].label] == nsFirst.L.PRESET_LOW_DESC, "accueil : choix fait, Appliquer ; bulles des choix")
CapturePrint()
apply.OnClick()
print = realPrint
assert(PanoramaDB.ambiance.enabled and not PanoramaDB.filters.autoDayNight and cvars.farclip ~= "3000",
    "choix guidé : préréglage Bas et Selon le lieu")
CapturePrint()
nsFirst.Undo()
print = realPrint
assert(not PanoramaDB.ambiance.enabled and cvars.farclip == "3000", "choix guidé : un seul pas d'annulation")
nsFirst.ShowFirstLaunch()
Pick(dropdowns[2], "daynight")
CapturePrint()
apply.OnClick()
nsFirst.Undo()
print = realPrint
assert(not PanoramaDB.filters.autoDayNight and not PanoramaDB.ambiance.enabled, "mode seul : annulable")

-- Compteur d'images par seconde : caché par défaut, créé au premier affichage, position illisible
-- remplacée par le haut de l'écran.
local nsFps = Load({ values = {}, fpsCounter = "x" })
assert(PanoramaDB.fpsCounter.show == false, "compteur : caché par défaut, table refaite")
local counters = {}
CreateFrame = function()
    local object = Stub()
    object.SetPoint = function(self, point) self.point = point end
    object.SetShown = function(self, shown) self.shown = shown end
    counters[#counters + 1] = object
    return object
end
assert(loadfile("FpsCounter.lua"))("Panorama", nsFps)
nsFps.UpdateFpsCounter()
assert(#counters == 0, "compteur caché : aucune frame créée")
nsFps.db.fpsCounter = { show = true, point = 5, x = "a" }
nsFps.UpdateFpsCounter()
assert(#counters == 1 and counters[1].point == "TOP" and counters[1].shown == true, "compteur : affiché, position repliée")
nsFps.db.fpsCounter.point, nsFps.db.fpsCounter.x, nsFps.db.fpsCounter.y = "HAUT", 1, 1
nsFps.UpdateFpsCounter()
assert(counters[1].point == "TOP", "compteur : point inconnu replié")
nsFps.db.fpsCounter.show = false
nsFps.UpdateFpsCounter()
assert(#counters == 1 and counters[1].shown == false, "compteur : caché sans nouvelle frame")
CreateFrame = realCreateFrame

-- Bandes à l'arrivée : premier lieu retenu sans bandes ; nouvelle zone : bandes à la hauteur réglée,
-- puis retirées après la durée ; sous-zone seulement en mode 2 ; rien en combat ; combat : retirées.
bands, timers = {}, timers
local nsBars = Load({ values = {}, filters = { zoneBars = 1, zoneBarsHeight = 12, zoneBarsDuration = 4 } })
handler(frame, "PLAYER_LOGIN")
instance, indoors, weather.type, hour, mapID, subzoneText, combat = { false }, false, 0, 12, 1429, "", false
nsBars.ApplyFilters()
for index = #timers, 1, -1 do timers[index] = nil end
handler(frame, "ZONE_CHANGED_NEW_AREA")
assert(frame.shown == false and #timers == 0, "premier lieu vu : pas de bandes")
mapID = 1426
handler(frame, "ZONE_CHANGED_NEW_AREA")
assert(frame.shown and frame.onUpdate and #timers == 1 and timers[1].delay == 1.5 + 4, "nouvelle zone : bandes lancées")
frame.onUpdate(frame, 1.5)
assert(bands[5].height == 120 and bands[6].height == 120, "bandes à l'arrivée : 12 %")
table.remove(timers, 1).callback()
frame.onUpdate(frame, 1.5)
assert(frame.shown == false, "bandes à l'arrivée retirées après la durée")
subzoneText = "Kharanos"
handler(frame, "ZONE_CHANGED")
assert(#timers == 0, "mode zone : sous-zone ignorée")
PanoramaDB.filters.zoneBars, subzoneText = 2, "Brasserie"
handler(frame, "ZONE_CHANGED")
assert(#timers == 1 and frame.shown, "mode zone et sous-zone : nouvelle sous-zone")
frame.onUpdate(frame, 1.5)
handler(frame, "PLAYER_REGEN_DISABLED")
frame.onUpdate(frame, 1.5)
assert(frame.shown == false, "début de combat : bandes retirées")
table.remove(timers, 1).callback()
assert(frame.shown == false, "minuteur d'une entrée finie : sans effet")
combat, mapID = true, 1429
handler(frame, "ZONE_CHANGED_NEW_AREA")
assert(#timers == 0 and frame.shown == false, "en combat : pas de bandes")
combat = false
-- Sortie vers un lieu sans nom puis retour dans la même sous-zone : pas de nouvelles bandes.
mapID, subzoneText = 1426, ""
handler(frame, "ZONE_CHANGED_NEW_AREA")
assert(#timers == 1, "zone changée pendant le combat puis quittée : nouvelle zone")
table.remove(timers, 1).callback()
subzoneText = "Brasserie"
handler(frame, "ZONE_CHANGED")
table.remove(timers, 1).callback()
subzoneText = ""
handler(frame, "ZONE_CHANGED")
subzoneText = "Brasserie"
handler(frame, "ZONE_CHANGED")
assert(#timers == 0, "aller-retour à la limite d'une sous-zone : pas de nouvelles bandes")
if frame.onUpdate then frame.onUpdate(frame, 1.5) end
-- Mode coupé pendant que des bandes sont montrées : retirées sans attendre le minuteur.
subzoneText = "Kharanos"
handler(frame, "ZONE_CHANGED")
frame.onUpdate(frame, 1.5)
PanoramaDB.filters.zoneBars = 0
nsBars.ApplyFilters()
frame.onUpdate(frame, 1.5)
assert(frame.shown == false, "mode coupé : bandes retirées tout de suite")
table.remove(timers, 1).callback()
PanoramaDB.filters.zoneBars = 2
-- Bandes fixes plus hautes : gardées.
PanoramaDB.filters.letterbox, mapID = 15, 1429
nsBars.ApplyFilters()
frame.onUpdate(frame, 1.5)
handler(frame, "ZONE_CHANGED_NEW_AREA")
assert(#timers == 1 and not frame.onUpdate and bands[5].height == 150, "bandes fixes plus hautes gardées, sans fondu")
table.remove(timers, 1).callback()
PanoramaDB.filters.letterbox, subzoneText = 0, ""

-- Connexion : lieu retenu à la fin du chargement, le premier changement de zone montre les bandes.
mapID, subzoneText, combat = 1429, "", false
Load({ values = {}, filters = { zoneBars = 1 } })
FinishLoad()
for index = #timers, 1, -1 do timers[index] = nil end
mapID = 1426
handler(frame, "ZONE_CHANGED_NEW_AREA")
assert(#timers == 1 and timers[1].delay == 1.5 + 4, "premier changement de zone après la connexion : bandes")

-- Caméra (Camera.lua) : sens par axe, orbite, vitesse changée en mouvement, arrêt en combat,
-- personnage remontré à la déconnexion et après une session coupée.
do
    local calls, consoles, cameraHandler = {}, {}, nil
    for _, name in ipairs({ "Left", "Right", "Up", "Down", "In", "Out" }) do
        _G["MoveView" .. name .. "Start"] = function(speed) calls[#calls + 1] = name .. "Start " .. speed end
        _G["MoveView" .. name .. "Stop"] = function() calls[#calls + 1] = name .. "Stop" end
    end
    ConsoleExec = function(command) consoles[#consoles + 1] = command end
    local savedCreateFrame = CreateFrame
    CreateFrame = function()
        return { RegisterEvent = function() end, SetScript = function(_, _, fn) cameraHandler = fn end }
    end
    local cam = {}
    assert(loadfile("Camera.lua"))("Panorama", cam)
    CreateFrame = savedCreateFrame
    cam.db = {}
    cam.Checkpoint = function() end
    cam.LoadCamera(cam.db)
    assert(cam.db.camera.rotateSpeed == 3 and cam.db.camera.orbitDirection == "left", "défauts de la caméra")
    cam.CameraMove("left")
    assert(calls[#calls] == "LeftStart 0.03" and cam.CameraMoving("left"), "rotation à gauche lancée")
    cam.CameraMove("right")
    assert(calls[#calls] == "RightStart 0.03" and not cam.CameraMoving("left"), "autre sens : l'axe repart")
    cam.CameraMove("right")
    assert(not cam.CameraMoving("right"), "même sens rappelé : arrêt")
    cam.CameraToggleOrbit()
    assert(cam.CameraOrbiting() and cam.CameraMoving("left") and cam.CameraMoving("up")
        and cam.CameraMoving("zoomOut"), "orbite : trois axes")
    cam.SetCameraOption("rotateSpeed", 50)
    assert(calls[#calls] == "LeftStart 0.5", "vitesse changée en mouvement : appliquée")
    cam.SetCameraOption("orbitZoom", false)
    assert(cam.CameraOrbiting() and not cam.CameraMoving("zoomOut"), "réglage d'orbite appliqué en cours")
    local before = #calls
    cameraHandler(nil, "PLAYER_REGEN_DISABLED")
    assert(not cam.CameraOrbiting() and not cam.CameraMoving("left") and not cam.CameraMoving("up"), "combat : tout s'arrête")
    assert(#calls - before == 6, "combat : les six sens coupés")
    cam.TogglePlayerHidden()
    assert(consoles[#consoles] == "showPlayer 0" and cam.PlayerHidden(), "personnage masqué")
    cameraHandler(nil, "PLAYER_LOGOUT")
    assert(consoles[#consoles] == "showPlayer 1" and not cam.PlayerHidden(), "déconnexion : personnage remontré")
    cam.db.camera.playerHidden = true
    cameraHandler(nil, "PLAYER_LOGIN")
    assert(consoles[#consoles] == "showPlayer 1" and not cam.PlayerHidden(), "session coupée : personnage remontré")
    cam.db.camera.rotateSpeed = 500
    cam.LoadCamera(cam.db)
    assert(cam.db.camera.rotateSpeed == 3, "vitesse hors bornes : défaut")
end

-- Preset du joueur nommé comme une commande caméra : renommé au chargement, sans écraser un autre.
do
    local nsWords = Load({ values = {}, userPresets = { { name = "Stop", values = {} },
        { name = "stop 2", values = {} }, { name = "orbit", values = {} }, { name = "measure", values = {} } } })
    local names = {}
    for _, user in ipairs(nsWords.db.userPresets) do names[#names + 1] = user.name end
    assert(table.concat(names, ",") == "Stop 3,stop 2,orbit 2,measure 2", "presets renommés : " .. table.concat(names, ","))
end

-- Réinitialiser : vitesses et orbite de la caméra aux défauts, personnage masqué conservé.
do
    local nsCamReset = Load(nil)
    local savedCreateFrame = CreateFrame
    CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
    assert(loadfile("Camera.lua"))("Panorama", nsCamReset)
    CreateFrame = savedCreateFrame
    nsCamReset.LoadCamera(nsCamReset.db)
    nsCamReset.db.camera.rotateSpeed, nsCamReset.db.camera.orbitZoom = 50, false
    nsCamReset.db.camera.playerHidden = true
    nsCamReset.CameraMove("left")
    nsCamReset.ResetAll()
    local camera = nsCamReset.db.camera
    assert(camera.rotateSpeed == 3 and camera.orbitZoom == true and camera.playerHidden == true
        and not nsCamReset.CameraMoving("left"), "réinitialisation de la caméra")
    nsCamReset.Undo()
    camera = nsCamReset.db.camera
    assert(camera.rotateSpeed == 50 and camera.orbitZoom == false and camera.playerHidden == true,
        "Reset all annulé : caméra rendue, personnage toujours masqué")
    nsCamReset.Redo()
    assert(nsCamReset.db.camera.rotateSpeed == 3 and nsCamReset.db.camera.orbitZoom == true, "Rétablir : défauts")
    nsCamReset.Undo()

    -- Une vitesse est un pas à elle seule ; le mouvement en cours suit, masquer n'est pas un pas.
    nsCamReset.CameraMove("left")
    nsCamReset.SetCameraOption("rotateSpeed", 20)
    nsCamReset.SetCameraOption("rotateSpeed", 20)
    nsCamReset.SetCameraOption("orbitDirection", "right")
    nsCamReset.TogglePlayerHidden()
    nsCamReset.Undo()
    assert(nsCamReset.db.camera.orbitDirection == "left" and nsCamReset.db.camera.rotateSpeed == 20
        and nsCamReset.db.camera.playerHidden == false, "sens de l'orbite annulé seul")
    local started
    local savedStart = MoveViewLeftStart
    MoveViewLeftStart = function(speed) started = speed end
    nsCamReset.Undo()
    MoveViewLeftStart = savedStart
    assert(nsCamReset.db.camera.rotateSpeed == 50 and started == 0.5 and nsCamReset.CameraMoving("left"),
        "vitesse annulée en mouvement : appliquée")
end

-- Fenêtre caméra : construite sur des cadres factices, ouverte et fermée, Lent/Moyen/Rapide.
do
    local NUMBERS = { GetWidth = 100, GetTextWidth = 60, GetStringWidth = 60, GetValue = 1 }
    local function Widget()
        local widget = { shown = false, scripts = {} }
        return setmetatable(widget, { __index = function(_, method)
            if method == "IsShown" then return function(self) return self.shown end end
            if method == "SetShown" then return function(self, shown) self.shown = shown end end
            if method == "HasFocus" then return function() return false end end
            if method == "SetScript" or method == "HookScript" then
                return function(self, name, fn) self.scripts[name] = fn end
            end
            if method == "GetText" then return function() return "" end end
            if NUMBERS[method] then return function() return NUMBERS[method] end end
            return function() return Widget() end
        end })
    end
    local savedCreateFrame, savedSpecial = CreateFrame, UISpecialFrames
    CreateFrame = function() return Widget() end
    UISpecialFrames = {}
    tinsert = tinsert or table.insert
    GameFontHighlight = GameFontHighlight or {}
    GetBindingKey = function(action) return action == "PANORAMA_CAMERA_WINDOW" and "SHIFT-C" or nil end
    GetBindingText = function(key) return key end
    local nsWindow = Load(nil)
    assert(loadfile("Options.lua"))("Panorama", nsWindow)
    assert(loadfile("Camera.lua"))("Panorama", nsWindow)
    nsWindow.db = PanoramaDB
    nsWindow.LoadCamera(nsWindow.db)
    nsWindow.ToggleCameraWindow()
    nsWindow.UpdateCameraBlock()
    assert(UISpecialFrames[1] == "PanoramaCameraFrame", "fenêtre caméra fermée par Échap")
    nsWindow.SetCameraOption("zoomSpeed", 100)
    assert(nsWindow.db.camera.zoomSpeed == 100, "Rapide : 100 %")
    nsWindow.ToggleCameraWindow()
    CreateFrame, UISpecialFrames = savedCreateFrame, savedSpecial
end

-- Blocs dans une fonction : Lua 5.1 limite un corps à 200 variables locales.
-- Revue générale : valeurs hors liste, Reset all et préréglage en combat, réessai repris par /pano apply.
;(function()
    local function Write(name, value) cvars[name] = value written[#written + 1] = name return true end
    local refused = false
    C_CVar.SetCVar = function(name, value)
        if refused and name == "farclip" then return false end
        return Write(name, value)
    end
    local function Farclip(ns) return FindSetting(ns.settings, "farclip") end
    local function Set(ns, setting, value)
        ns.Checkpoint()
        local previous = ns.db.values[setting.cvar]
        ns.db.values[setting.cvar] = value
        ns.Change(setting, previous)
    end
    instance, mapID, now = { false }, 1429, 1000
    local lines = {}
    print = function(message) lines[#lines + 1] = message end

    local nsOdd = Load({ schema = 2, values = {} }, { shadowTextureSize = "512" })
    assert(nsOdd.db.values.shadowTextureSize == 512, "valeur du jeu hors liste reprise")
    nsOdd.ApplyPreset(1)
    assert(cvars.shadowTextureSize ~= "512", "préréglage Bas écrit sur les ombres")
    nsOdd.Undo()
    assert(cvars.shadowTextureSize == "512", "Annuler rend la valeur hors liste")

    -- Reset all en combat : réglage gardé jusqu'à l'écriture, puis rendu au jeu.
    local saved = { schema = 2, values = { farclip = 3000 }, touched = { farclip = true }, origin = { farclip = 1000 } }
    local nsFight = Load(saved, { farclip = "3000" })
    combat, lines = true, {}
    nsFight.ResetAll()
    assert(cvars.farclip == "3000" and nsFight.db.touched.farclip, "Reset all en combat : en attente")
    assert(table.concat(lines, "\n"):find(nsFight.L.MSG_APPLIED_AFTER_COMBAT, 1, true), "attente annoncée")
    combat = false
    handler(frame, "PLAYER_REGEN_ENABLED")
    assert(cvars.farclip == "1000" and not nsFight.db.touched.farclip, "fin de combat : écrit, rendu au jeu")
    -- Annulé avant la fin du combat : le réglage reste à Panorama.
    Set(nsFight, Farclip(nsFight), 2000)
    combat = true
    nsFight.ResetAll()
    nsFight.Undo()
    combat = false
    handler(frame, "PLAYER_REGEN_ENABLED")
    assert(cvars.farclip == "2000" and nsFight.db.touched.farclip, "Reset all annulé en combat")
    -- Même chose quand le défaut égale la valeur du joueur : Annuler n'a rien à réécrire.
    Set(nsFight, Farclip(nsFight), 1000)
    combat = true
    nsFight.ResetAll()
    nsFight.ApplyFilters()
    nsFight.Undo()
    combat = false
    handler(frame, "PLAYER_REGEN_ENABLED")
    assert(cvars.farclip == "1000" and nsFight.db.touched.farclip, "défaut égal : réglage gardé")

    -- /pano apply pendant un réessai : la valeur demandée, pas celle relue dans le jeu.
    local nsAgain = Load({ schema = 2, values = { farclip = 1000 } })
    refused = true
    Set(nsAgain, Farclip(nsAgain), 2500)
    refused = false
    assert(nsAgain.db.values.farclip == 1000, "refus : valeur du jeu relue")
    SlashCmdList.PANORAMA("apply")
    assert(cvars.farclip == "2500" and nsAgain.db.values.farclip == 2500, "/pano apply : valeur demandée écrite")

    -- Noms des donjons gardés par Reset all ; carte perdue non comptée en donjon.
    nsAgain.db.ambiance.instanceNames[-33] = "Ombrecroc"
    nsAgain.ResetAll()
    assert(nsAgain.db.ambiance.instanceNames[-33] == "Ombrecroc", "Reset all : noms des donjons gardés")
    assert(nsAgain.CurrentZone() == 1429, "zone connue")
    mapID = nil
    nsAgain.CurrentZone()
    instance, instanceName, instanceID, now = { true, "party" }, "Ombrecroc", 33, now + 1000
    assert(nsAgain.CurrentZone() == -33, "donjon")
    instance = { false }
    assert(nsAgain.CurrentZone() == 1429, "sortie de donjon, carte pas encore lisible : zone d'avant gardée")
    mapID = 1429

    -- Zone illisible, parente d'une sous-zone : pas d'erreur au chargement.
    local nsBroken = Load({ values = {}, ambiance = { zones = { [1429] = 5, ["1429|Ferme"] = {} } } })
    assert(nsBroken.db.ambiance.zones[1429] == nil and nsBroken.db.ambiance.zones["1429|Ferme"].tint,
        "zone illisible oubliée, sous-zone complétée")
    print = realPrint
end)()

-- Choix guidé : mode changé ailleurs pendant que la fenêtre est ouverte, puis Fermer.
nsFirst.db = PanoramaDB
nsFirst.ShowFirstLaunch()
PanoramaDB.ambiance.enabled = true
apply.OnClick()
assert(PanoramaDB.ambiance.enabled, "Fermer garde le mode changé ailleurs")

-- Menu ouvert redessiné : même sous-menu, défilement gardé ; menu contextuel fermé avec son bouton.
;(function()
    local frames = {}
    local function Region()
        local region = { shown = true, scripts = {}, offset = 0 }
        function region:IsShown() return self.shown end
        function region:Show() self.shown = true end
        function region:Hide()
            local was = self.shown
            self.shown = false
            if was and self.scripts.OnHide then self.scripts.OnHide(self) end
        end
        function region:SetShown(shown) self.shown = shown end
        function region:SetScript(name, fn) self.scripts[name] = fn end
        region.HookScript = region.SetScript
        function region:GetParent() return UIParent end
        function region:GetWidth() return 100 end
        region.GetStringWidth = region.GetWidth
        function region:IsEnabled() return true end
        function region:SetText(text) self.text = text end
        function region:GetVerticalScroll() return self.offset end
        function region:SetVerticalScroll(offset) self.offset = offset end
        function region:CreateTexture() return Region() end
        region.CreateFontString = region.CreateTexture
        return setmetatable(region, { __index = function(_, key)
            if key:find("^%u") and key ~= "OnButtonStateChanged" then return function() end end
        end })
    end
    local savedCreateFrame, savedTooltip, savedParent = CreateFrame, GameTooltip, UIParent
    UIParent, GameTooltip = Region(), Region()
    CreateFrame = function(kind)
        local region = Region()
        region.kind = kind
        frames[#frames + 1] = region
        return region
    end
    local nsList = {}
    assert(loadfile("DropdownMenu.lua"))("Panorama", nsList)
    local extra = 30
    local dropdown = nsList.CreateDropdown(UIParent, 100)
    dropdown:SetupMenu(function(_, root)
        root:CreateRadio("Seul", function() return false end, function() end, 0)
        local sub = root:CreateButton("Toutes")
        for index = 1, extra do
            sub:CreateCheckbox("Zone " .. index, function() return false end, function() end, index)
        end
    end)
    dropdown:OpenMenu()
    local scroll
    local function Row(text)
        for _, region in ipairs(frames) do
            if region.kind == "ScrollFrame" then scroll = region end
            if region.kind == "Button" and region.shown and region.text and region.text.text == text then return region end
        end
    end
    local function Click(text) local row = Row(text) row.scripts.OnClick(row) end
    Click("Toutes")
    assert(Row("Zone 30") and not Row("Seul"), "sous-menu ouvert")
    scroll.offset = 200
    dropdown:GenerateMenu()
    assert(Row("Zone 30") and scroll.offset == 200, "menu redessiné : sous-menu et défilement gardés")
    Click("Zone 12")
    assert(Row("Zone 30") and scroll.offset == 200, "case cochée : défilement gardé")
    extra = 20
    dropdown:GenerateMenu()
    assert(scroll.offset == 100, "liste plus courte : défilement borné")
    extra = 0
    dropdown:GenerateMenu()
    assert(Row("Seul") and scroll.offset == 0, "sous-menu disparu : niveau au-dessus")
    dropdown:CloseMenu()
    local button = Region()
    nsList.OpenContextMenu(button, function(_, root) root:CreateTitle("Titre") end)
    assert(Row("Titre").shown, "menu contextuel ouvert")
    local list
    for _, region in ipairs(frames) do if region.scripts.OnKeyDown then list = region end end
    assert(list.shown)
    button:Hide()
    assert(not list.shown, "bouton caché : menu contextuel fermé")
    CreateFrame, GameTooltip, UIParent = savedCreateFrame, savedTooltip, savedParent
end)()

-- Plafond hardMax dépassé dans un lieu, client qui envoie CVAR_UPDATE pendant SetCVar : valeur du lieu
-- reposée en une écriture, réglage du joueur gardé, même si le lieu avait d'abord été refusé.
for _, refusedFirst in ipairs({ false, true }) do
    (function()
        local savedSetCVar, refuseWater, writes = C_CVar.SetCVar, false, 0
        C_CVar.SetCVar = function(name, value)
            if refuseWater and name == "waterDetail" then return false end
            cvars[name] = value
            if name == "waterDetail" then
                writes = writes + 1
                handler(frame, "CVAR_UPDATE", name)
            end
            return true
        end
        instance, mapID, subzoneText, combat = { false }, 1429, "", false
        local nsCap = Load({ schema = 2, values = { waterDetail = 2 }, touched = { waterDetail = true } },
            { waterDetail = "2" })
        local placed
        nsCap.PlacePreset = function() return placed end
        handler(frame, "VARIABLES_LOADED")
        handler(frame, "PLAYER_ENTERING_WORLD")
        handler(frame, "PLAYER_LOGIN")
        FinishLoad()
        placed, refuseWater = 1, refusedFirst
        nsCap.ApplyPlacePreset()
        assert(cvars.waterDetail == (refusedFirst and "2" or "0"), "préréglage du lieu, refusé ou non")
        refuseWater, writes, cvars.waterDetail = false, 0, "4"
        handler(frame, "CVAR_UPDATE", "waterDetail")
        assert(cvars.waterDetail == "0" and writes == 1, "plafond dépassé : valeur du lieu, une écriture")
        assert(nsCap.db.values.waterDetail == 2, "plafond dépassé : réglage du joueur gardé")
        C_CVar.SetCVar = savedSetCVar
    end)()
end

-- Teinte vivante : un fondu part de la teinte à l'écran, sans saut, et continue de varier.
;(function()
    instance, mapID, subzoneText, combat, hour, isDayTime, bands = { false }, 1429, "", false, 12, true, {}
    local nsDrift = Load({ values = {}, filters = { tintDrift = true, autoDayNight = true,
        tintDay = 1, tintDayStrength = 60, tintNight = 0 } })
    nsDrift.ApplyFilters()
    local plain = bands[1].color[3]
    frame.onUpdate(frame, 2)
    local before = bands[1].color[3]
    assert(before ~= plain, "teinte vivante : varie")
    isDayTime, hour = false, 0
    nsDrift.UpdateAmbiance()
    assert(math.abs(bands[1].color[3] - before) < 1e-9, "fondu vers la nuit sans teinte : pas de saut")
end)()

-- Mesure (Measure.lua, MeasureWindow.lua) sur un PC simulé : temps d'image tiré des CVars, avec bruit.
;(function()
    instance, mapID, subzoneText, combat, hour, placed = { false }, 1429, "Goldshire", false, 12, nil
    local savedCreateFrame, savedSetCVar, savedPrint, savedGetTime = CreateFrame, C_CVar.SetCVar, print, GetTime
    local clock, moving, windowUpdates, chat, seed = 100, false, 0, {}, 7
    print = function(text) chat[#chat + 1] = text end
    GetTime = function() return clock end
    GetZoneText = function() return "Elwynn" end
    IsPlayerMoving = function() return moving end
    UnitOnTaxi = function() return false end
    InCinematic = function() return false end
    IsCpuBound = function() return false end
    UpdateWindow = function() windowUpdates = windowUpdates + 1 end
    geterrorhandler = function() return error end

    -- Widget factice : toute méthode inconnue ne fait rien.
    local function Widget()
        local widget = { scripts = {}, shown = true }
        function widget:SetScript(name, action) self.scripts[name] = action end
        widget.events = {}
        function widget:RegisterEvent(event) self.events[event] = true end
        function widget:IsShown() return self.shown end
        function widget:Show() self:SetShown(true) end
        function widget:Hide() self:SetShown(false) end
        function widget:SetShown(shown)
            if shown == self.shown then return end
            self.shown = shown
            local action = self.scripts[shown and "OnShow" or "OnHide"]
            if action then action(self) end
        end
        function widget:SetText(text) self.text = text end
        function widget:SetEnabled(enabled) self.enabled = enabled end
        function widget:GetStringWidth() return 50 end
        function widget:CreateFontString() return Widget() end
        function widget:CreateTexture() return Widget() end
        function widget:GetFontString() return Widget() end
        widget.TitleText = { SetText = function() end }
        return setmetatable(widget, { __index = function(_, key)
            if type(key) == "string" and key:find("^%u") then return function() end end
        end })
    end

    local RAW = { farclip = "2000", shadowLevel = "2", SSAO = "3", sunShafts = "2", waterDetail = "2",
        useTargetFPS = "1", targetFPS = "60", DynamicRenderScale = "0", useMaxFPS = "1", maxFPS = "60",
        useMaxFPSBk = "1", vsync = "1" }
    local noise, drifting, spike, slower
    -- Coût vrai en ms : les plafonds actifs bloquent à 60 images.
    local function FrameTime()
        local ms = 8 + tonumber(cvars.farclip) * 0.002 + tonumber(cvars.shadowLevel) * 1.5 + tonumber(cvars.SSAO) * 0.5
        seed = (seed * 16807) % 2147483647
        ms = ms * (1 + (seed / 2147483647 - 0.5) * noise)
        if drifting then ms = ms * (1 + 0.5 * math.floor(clock / 5 % 2)) end
        -- Une secousse de 2 s, une seule fois ; puis un endroit devenu plus lourd d'un coup.
        if spike and clock >= spike and clock < spike + 2 then ms = ms * 2 end
        ms = ms * (slower or 1)
        if cvars.useMaxFPS ~= "0" or cvars.vsync ~= "0" then ms = math.max(ms, 1000 / 60) end
        return ms / 1000
    end

    local nsM, driver, frames
    local refuse = {}
    local function LoadMeasureFiles(ns)
        frames = {}
        CreateFrame = function(_, name)
            local widget = Widget()
            frames[#frames + 1] = widget
            if name then frames[name] = widget end
            return widget
        end
        ns.CreateDropdown = function()
            local dropdown = Widget()
            function dropdown:SetupMenu(generator) self.generator = generator end
            return dropdown
        end
        ns.FormatValue = function(_, value) return tostring(value) end
        ns.CommitTyping = function() end
        assert(loadfile("Measure.lua"))("Panorama", ns)
        driver = frames[1]
        assert(loadfile("MeasureWindow.lua"))("Panorama", ns)
    end
    -- Comme le jeu : fichiers de la mesure chargés avant ADDON_LOADED, puis connexion complète. `refused` :
    -- CVars que le jeu refuse dès le chargement. `beforeEnd` : juste avant la fin du chargement.
    local function Session(saved, raw, refused, beforeEnd)
        for cvar in pairs(refuse) do refuse[cvar] = nil end
        for _, cvar in ipairs(refused or {}) do refuse[cvar] = true end
        noise, drifting, spike, slower, moving, combat = 0.04, false, nil, nil, false, false
        CreateFrame = savedCreateFrame
        C_CVar.SetCVar = function(name, value)
            if refuse[name] then return false end
            local changed = cvars[name] ~= value
            local result = savedSetCVar(name, value)
            -- Le jeu prévient pendant l'écriture (CVAR_UPDATE synchrone), une fois l'événement écouté.
            local function Updated(cvar) if frame.events.CVAR_UPDATE then handler(frame, "CVAR_UPDATE", cvar) end end
            Updated(name)
            -- CVar maîtresse : le jeu change aussi celles qu'elle couvre.
            if name == "graphicsComputeEffects" and changed then
                for cvar, covered in pairs({ SSAO = value == "0" and "0" or "4", sunShafts = value == "0" and "0" or "1" }) do
                    savedSetCVar(cvar, covered)
                    Updated(cvar)
                end
            end
            return result
        end
        nsM = Load(saved, raw or RAW, LoadMeasureFiles)
        nsM.RefreshOptions = nsM.RefreshMeasure
        for _, event in ipairs({ "PLAYER_LOGIN", "VARIABLES_LOADED", "PLAYER_ENTERING_WORLD" }) do handler(frame, event) end
        if beforeEnd then beforeEnd() end
        -- Seule la passe finale est lancée ici ; les reprises restent aux tests.
        for index, timer in ipairs(timers) do
            if timer.delay == 4.35 then
                table.remove(timers, index)
                timer.callback()
                break
            end
        end
        for index = #timers, 1, -1 do if timers[index].delay == 30 then table.remove(timers, index) end end
        assert(nsM.ready, "chargement terminé")
        return nsM
    end
    -- Lance les minuteries en attente, `limit` au plus.
    local function RunTimers(limit)
        local count = 0
        while #timers > 0 and count < limit do
            table.remove(timers, 1).callback()
            count = count + 1
        end
        return count
    end
    local function Tick(limit, stop)
        local count = 0
        while nsM.MeasureRunning() and count < limit and not (stop and stop()) do
            local elapsed = FrameTime()
            clock, count = clock + elapsed, count + 1
            driver.scripts.OnUpdate(driver, elapsed)
        end
        return count
    end
    local function CheckRestored(raw, label)
        for cvar, value in pairs(raw or RAW) do
            assert(cvars[cvar] == value, label .. " : " .. cvar .. " = " .. tostring(cvars[cvar]))
        end
        assert(next(nsM.db.measureHeld) == nil, label .. " : rien à rendre")
    end
    local function Near(value, expected, tolerance, label)
        assert(math.abs(value - expected) <= tolerance, label .. " : " .. value .. " au lieu de " .. expected)
    end

    -- Mesure complète : gains vrais retrouvés malgré le bruit, le reste nul, tout rendu.
    Session({ values = {} })
    nsM.ToggleMeasureWindow()
    local valuesBefore = {}
    for cvar, value in pairs(nsM.db.values) do valuesBefore[cvar] = value end
    nsM.StartMeasure()
    assert(cvars.useMaxFPS == "0" and cvars.vsync == "0" and cvars.useTargetFPS == "0", "plafonds coupés")
    Tick(1e6)
    assert(nsM.MeasureEnd() == "done", "fin : " .. tostring(nsM.MeasureEnd()))
    CheckRestored(nil, "mesure complète")
    for cvar, value in pairs(valuesBefore) do assert(nsM.db.values[cvar] == value, "réglage du joueur intact : " .. cvar) end
    assert(not nsM.CanUndo(), "mesure : aucun pas d'annulation")
    assert(windowUpdates == 2, "synchro verticale : fenêtre mise à jour deux fois")
    local measure = nsM.db.measure
    local trueMs = 8 + 4 + 3 + 1.5
    Near(measure.ms, trueMs, 0.4, "temps de base")
    local function Lowest(cvar, from)
        local best
        for _, option in ipairs((from or measure).results[cvar].options) do
            if not best or option.ms > best.ms then best = option end
        end
        return best
    end
    Near(Lowest("farclip").ms, 1600 * 0.002, 0.5, "distance")
    Near(Lowest("shadowLevel").ms, 3, 0.5, "ombres")
    Near(Lowest("SSAO").ms, 1.5, 0.5, "occlusion")
    assert(measure.results.sunShafts.state == "none" and measure.results.waterDetail.state == "none", "sans effet : nul")
    assert(#measure.results.shadowLevel.options == 2, "valeur intermédiaire mesurée")
    assert(nsM.MeasuredGain(FindSetting(nsM.settings, "shadowLevel")):find("Goldshire", 1, true), "infobulle")
    assert(nsM.MeasuredGain(FindSetting(nsM.settings, "sunShafts")):find("Goldshire", 1, true), "infobulle, nul")

    -- Objectif : atteint, à portée, hors de portée ; application vérifiée, annulable en un pas.
    measure.target = 30
    assert(nsM.MeasureProposal().state == "reached", "objectif déjà atteint")
    measure.target = 240
    assert(nsM.MeasureProposal().state == "short", "objectif hors de portée")
    measure.target = 75
    local proposal = nsM.MeasureProposal()
    assert(proposal.state == "ok" and proposal.fps >= 75 and #proposal.changes > 0, "objectif à portée")
    nsM.ApplyMeasureProposal()
    assert(nsM.MeasureRunning().kind == "verify", "vérification lancée")
    Tick(1e5)
    local reason, fps = nsM.MeasureEnd()
    assert(reason == "verified" and fps > 72, "vérifié : " .. tostring(fps))
    Near(measure.scale, 1, 0.2, "correction")
    assert(nsM.MeasureProposal().state == "reached" or nsM.MeasureFps() > 70, "après application")
    assert(cvars.useMaxFPS == "1" and cvars.vsync == "1", "plafonds rendus après vérification")
    nsM.Undo()
    for _, cvar in ipairs({ "farclip", "shadowLevel", "SSAO" }) do assert(cvars[cvar] == RAW[cvar], "annulé : " .. cvar) end
    assert(not nsM.CanUndo(), "un seul pas")

    -- Objectif 75 : une seule baisse assez forte vaut mieux que plusieurs, une par famille.
    nsM.db.measure = { place = "x", ms = 20, scale = 1, target = 60, results = {
        shadowLevel = { from = 2, state = "gain", options = { { value = 1, ms = 2, steps = 1 }, { value = 0, ms = 4, steps = 2 } } },
        shadowMode = nil,
        SSAO = { from = 3, state = "gain", options = { { value = 0, ms = 3.5, steps = 3 } } },
        sunShafts = { from = 2, state = "gain", options = { { value = 0, ms = 3.4, steps = 2 } } } } }
    proposal = nsM.MeasureProposal()
    assert(proposal.state == "ok" and #proposal.changes == 1 and proposal.changes[1].setting.cvar == "sunShafts", "moindre perte")
    -- Valeur changée depuis la mesure : réglage ignoré.
    nsM.db.values.sunShafts = 1
    proposal = nsM.MeasureProposal()
    assert(proposal.changes[1].setting.cvar == "SSAO", "valeur inconnue ignorée")

    -- Arrêts : tout est rendu, résultats partiels gardés.
    for event, expected in pairs({ PLAYER_REGEN_DISABLED = "combat", PLAYER_STARTED_MOVING = "moved",
            PLAYER_STARTED_TURNING = "moved", PLAYER_STARTED_LOOKING = "moved", LOADING_SCREEN_ENABLED = "screen",
            PLAYER_LEAVING_WORLD = "screen", CINEMATIC_START = "screen", PLAY_MOVIE = "screen",
            DISPLAY_SIZE_CHANGED = "screen", GX_RESTARTED = "screen" }) do
        Session({ values = {} })
        nsM.StartMeasure()
        Tick(1e6, function() return nsM.db.measure and nsM.db.measureHeld.shadowLevel end)
        assert(nsM.MeasureRunning(), "arrêt en cours d'essai")
        assert(driver.events[event], "événement écouté : " .. event)
        driver.scripts.OnEvent(driver, event)
        assert(nsM.MeasureEnd() == expected and not nsM.MeasureBusy(), event)
        CheckRestored(nil, event)
        assert(nsM.db.measure.results.farclip, "résultats partiels")
    end

    -- Changement du joueur pendant un essai : sa valeur gardée, le reste rendu.
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    savedSetCVar("SSAO", "1")
    handler(frame, "CVAR_UPDATE", "SSAO")
    assert(nsM.MeasureEnd() == "changed" and cvars.SSAO == "1" and nsM.db.values.SSAO == 1, "changement du joueur")
    assert(cvars.farclip == "2000" and cvars.vsync == "1" and next(nsM.db.measureHeld) == nil, "le reste rendu")
    -- Le jeu repasse le brouillard à 4 tout seul : la mesure continue et rend 3.
    local FOG = { volumeFog = "1", volumeFogLevel = "3" }
    for cvar, value in pairs(RAW) do FOG[cvar] = value end
    Session({ values = {} }, FOG)
    nsM.StartMeasure()
    savedSetCVar("volumeFogLevel", "4")
    handler(frame, "CVAR_UPDATE", "volumeFogLevel")
    assert(nsM.MeasureRunning(), "brouillard à 4 : la mesure continue")
    Tick(1e6)
    assert(nsM.MeasureEnd() == "done", "brouillard à 4 : fin")
    CheckRestored(FOG, "brouillard à 4")
    -- Par la fenêtre d'options, sur le réglage en cours d'essai.
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    nsM.db.values.farclip = 3000
    nsM.Apply(FindSetting(nsM.settings, "farclip"))
    assert(cvars.farclip == "3000" and nsM.MeasureEnd() == "changed", "réglage en cours d'essai changé")

    -- Refus de départ.
    Session({ values = {} })
    moving = true
    nsM.StartMeasure()
    assert(not nsM.MeasureRunning() and nsM.MeasureEnd() == "moved", "en mouvement")
    moving, combat = false, true
    nsM.StartMeasure()
    assert(nsM.MeasureEnd() == "combat", "en combat")
    combat, nsM.ready = false, false
    nsM.StartMeasure()
    assert(nsM.MeasureEnd() == "wait", "pas prêt")

    -- Jeu encore lent juste après la connexion : la mesure attend une base stable, sans s'arrêter.
    Session({ values = {} })
    slower = 2
    nsM.StartMeasure()
    local steadyAt = clock + 6
    Tick(1e6, function() return clock >= steadyAt end)
    slower = nil
    Tick(1e6)
    assert(nsM.MeasureEnd() == "done", "démarrage lent : " .. tostring(nsM.MeasureEnd()))
    Near(nsM.db.measure.ms, 8 + 4 + 3 + 1.5, 0.4, "démarrage lent : base stable seule")
    CheckRestored(nil, "démarrage lent")

    -- Endroit instable : la mesure s'arrête, l'ancienne est gardée.
    Session({ values = {} })
    nsM.db.measure = measure
    drifting = true
    nsM.StartMeasure()
    Tick(1e6)
    assert(nsM.MeasureEnd() == "unstable" and nsM.db.measure == measure, "instable")
    CheckRestored(nil, "instable")

    -- Instable après le calibrage : aucun résultat sûr, l'ancienne mesure est gardée.
    Session({ values = {} })
    nsM.db.measure = measure
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    drifting = true
    Tick(1e6)
    assert(nsM.MeasureEnd() == "unstable" and nsM.db.measure == measure, "instable après le calibrage")
    CheckRestored(nil, "instable après le calibrage")

    -- Écriture d'essai refusée ; plafond impossible à couper.
    Session({ values = {} })
    refuse.shadowLevel, refuse.vsync = true, true
    nsM.StartMeasure()
    Tick(1e6)
    assert(nsM.db.measure.results.shadowLevel.state == "refused" and nsM.db.measure.capped, "refusés")

    -- Restitution refusée : reprise plus tard, rien d'autre écrit entre-temps.
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    refuse.farclip = true
    nsM.StopMeasure("stopped")
    assert(nsM.MeasureBusy() and nsM.db.measureHeld.farclip == "2000", "reste à rendre")
    nsM.StartMeasure()
    assert(nsM.MeasureEnd() == "wait", "pas de mesure tant que tout n'est pas rendu")
    refuse.farclip = nil
    RunTimers(50)
    assert(not nsM.MeasureBusy(), "restes rendus")
    CheckRestored(nil, "reprise")

    -- Coupure sans restitution, PanoramaDB gardée : la connexion suivante rend tout avant de lire les réglages.
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    local crashed, left = nsM.db, {}
    for cvar in pairs(RAW) do left[cvar] = cvars[cvar] end
    assert(left.farclip ~= "2000" and left.vsync == "0", "état de la coupure")
    windowUpdates = 0
    -- Le client recharge une valeur d'essai après ADDON_LOADED : rendue à la fin du chargement.
    Session(crashed, left, nil, function()
        assert(cvars.farclip == "2000" and nsM.db.values.farclip == 2000, "rendu dès ADDON_LOADED")
        savedSetCVar("farclip", left.farclip)
    end)
    CheckRestored(nil, "coupure")
    assert(nsM.db.values.farclip == 2000 and windowUpdates == 1, "réglages du joueur et fenêtre après coupure")

    -- Erreur dans la mesure : valeurs rendues.
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    local savedRead = nsM.GetCVarValue
    local thrown
    geterrorhandler = function() return function(message) thrown = message end end
    nsM.MeasureRunning().drifts = nil
    Tick(1e6)
    nsM.GetCVarValue = savedRead
    assert(thrown and nsM.MeasureEnd() == "error", "erreur signalée")
    CheckRestored(nil, "erreur")

    -- Déconnexion, puis données sauvegardées abîmées.
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    windowUpdates = 0
    handler(frame, "PLAYER_LOGOUT")
    CheckRestored(nil, "déconnexion")
    assert(windowUpdates == 1, "/reload : synchro verticale rendue à la fenêtre")
    local broken = { measureHeld = { farclip = 5, inconnue = "1", vsync = "1" }, measure = { place = "x", ms = 16,
        scale = 1, target = 61, results = { shadowLevel = { from = "a", state = "gain", options = {} }, absent = {} } } }
    nsM.LoadMeasure(broken)
    assert(next(broken.measure.results) == nil and broken.measure.target == nil, "résultats abîmés écartés")
    assert(broken.measureHeld.farclip == nil and broken.measureHeld.inconnue == nil and broken.measureHeld.vsync == "1", "repères abîmés")
    cvars.shadowNumCascades = "3"
    local heldCascades = { measureHeld = { shadowNumCascades = "0" } }
    local realSet, lowest = C_CVar.SetCVar, 3
    C_CVar.SetCVar = function(name, value, ...)
        if name == "shadowNumCascades" then lowest = math.min(lowest, tonumber(value)) end
        return realSet(name, value, ...)
    end
    nsM.LoadMeasure(heldCascades)
    C_CVar.SetCVar = realSet
    assert(lowest == 1 and cvars.shadowNumCascades == "1", "cascades : valeur retenue jamais rendue à 0")
    cvars.shadowNumCascades = nil
    broken.measure = { place = "x", ms = 0 / 0, scale = 1, results = {} }
    nsM.LoadMeasure(broken)
    assert(broken.measure == nil, "temps non numérique")

    -- Fenêtre : fermée, la mesure s'arrête ; interface masquée, elle continue.
    Session({ values = {} })
    nsM.ToggleMeasureWindow()
    local window = frames.PanoramaMeasureFrame
    nsM.StartMeasure()
    Tick(2000)
    window.scripts.OnHide(window)
    assert(nsM.MeasureRunning(), "interface masquée")
    nsM.ToggleMeasureWindow()
    assert(nsM.MeasureEnd() == "stopped", "fenêtre fermée")
    CheckRestored(nil, "fenêtre fermée")

    -- Liste : les IPS de chaque valeur ; valeur cliquée puis bouton Appliquer, même objectif déjà atteint.
    Session({ values = {} })
    nsM.ToggleMeasureWindow()
    window = frames.PanoramaMeasureFrame
    nsM.StartMeasure()
    Tick(1e6)
    assert(nsM.MeasureEnd() == "done", "liste : mesure finie")
    nsM.SetMeasureTarget(30)
    local function ValueRow(cvar, value)
        for _, widget in ipairs(frames) do
            if widget.shown and widget.setting and widget.setting.cvar == cvar and widget.value == value then return widget end
        end
    end
    local function Click(widget) widget.scripts.OnClick(widget) end
    for cvar, values in pairs({ shadowLevel = { 0, 1, 2 }, SSAO = { 0, 1, 2, 3 } }) do
        local previous = math.huge
        for _, value in ipairs(values) do
            local row = assert(ValueRow(cvar, value), cvar .. " : ligne " .. value)
            local shown = tonumber(row.fps.text:match("%d+"))
            assert(shown <= previous, cvar .. " : IPS de " .. value)
            previous = shown
        end
        Near(previous, 1000 / nsM.db.measure.ms, 0.6, cvar .. " : IPS du réglage actuel")
    end
    Near(tonumber(ValueRow("shadowLevel", 1).fps.text:match("%d+")), 1000 / 15, 2.5, "IPS de la valeur 1")
    for _, widget in ipairs(frames) do
        local entry = widget.shown and widget.result
        assert(not entry or entry.state == "gain", "réglage sans gain listé")
    end
    -- Valeur intermédiaire sans gain : masquée, sauf si c'est la valeur actuelle.
    for _, option in ipairs(nsM.db.measure.results.shadowLevel.options) do
        if option.value == 1 then
            local ms = option.ms
            option.ms = 0
            nsM.RefreshMeasure()
            assert(not ValueRow("shadowLevel", 1) and ValueRow("shadowLevel", 0), "valeur sans gain masquée")
            nsM.db.values.shadowLevel = 1
            nsM.RefreshMeasure()
            assert(ValueRow("shadowLevel", 1), "valeur actuelle sans gain listée")
            nsM.db.values.shadowLevel, option.ms = 2, ms
            nsM.RefreshMeasure()
        end
    end
    assert(window.apply.enabled == false, "objectif atteint : rien à appliquer")
    Click(ValueRow("shadowLevel", 1))
    assert(window.apply.enabled == true, "valeur choisie : Appliquer actif")
    Near(nsM.MeasureSelection().fps, 1000 / 15, 2.5, "estimation du choix")
    Click(ValueRow("shadowLevel", 2))
    assert(window.apply.enabled == false, "valeur actuelle choisie : rien à appliquer")
    Click(ValueRow("shadowLevel", 1))
    Click(window.apply)
    assert(cvars.shadowLevel == "1" and nsM.db.values.shadowLevel == 1 and cvars.farclip == "2000", "choix appliqué, lui seul")
    Click(ValueRow("SSAO", 0))
    assert(cvars.SSAO == "3", "clic pendant la vérification ignoré")
    Tick(1e5)
    assert(nsM.MeasureEnd() == "verified" and window.apply.enabled == false, "choix vérifié, rien d'autre proposé")
    Click(window.undo)
    assert(cvars.shadowLevel == "2" and window.apply.enabled == true, "annulé : le choix peut être réappliqué")
    Click(window.apply)
    nsM.StopMeasure("stopped")
    assert(cvars.shadowLevel == "1", "choix réappliqué")
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "shadowLevel"), value = 2 } })
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "farclip"), value = 3000 } })
    Click(window.undo)
    assert(cvars.farclip == "2000" and cvars.shadowLevel == "2" and #nsM.MeasureSelection().changes == 0,
        "Annuler défait autre chose : le choix ne revient pas")
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "shadowLevel"), value = 1 } })
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "shadowLevel"), value = 0 } })
    Click(ValueRow("SSAO", 0))
    assert(#nsM.MeasureSelection().changes == 1, "choix déjà appliqué : ne revient pas sur un réglage changé depuis")
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "shadowLevel"), value = 1 } })
    Click(ValueRow("SSAO", 3))
    Click(ValueRow("shadowLevel", 2))
    Click(window.apply)
    assert(cvars.shadowLevel == "2", "valeur remontée")
    nsM.StopMeasure("stopped")
    -- Nouvel objectif : la proposition revient ; un clic la garde et s'y ajoute.
    nsM.SetMeasureTarget(75)
    local offered = #nsM.MeasureSelection().changes
    assert(offered > 0 and window.apply.enabled, "proposition revenue")
    nsM.PickMeasure(FindSetting(nsM.settings, "sunShafts"), 0)
    assert(#nsM.MeasureSelection().changes == offered + 1, "choix ajouté à la proposition")
    -- Liste vide : réglage instable, ce n'est pas « aucun gain ».
    local results = nsM.db.measure.results
    nsM.SetMeasureTarget(144)
    nsM.db.measure.results = { sunShafts = { from = 2, state = "none", options = {} } }
    nsM.RefreshMeasure()
    assert(window.estimate.text == nsM.L.MEASURE_NO_GAIN and window.hint.shown == false, "aucun gain")
    nsM.db.measure.results.waterDetail = { from = 2, state = "unstable", options = {} }
    nsM.RefreshMeasure()
    assert(window.estimate.text == nsM.L.MEASURE_END_UNSTABLE, "réglage instable")
    nsM.db.measure.results = results
    nsM.SetMeasureTarget(75)
    nsM.PickMeasure(FindSetting(nsM.settings, "sunShafts"), 0)
    -- Lieu qui tient un réglage : son choix est ignoré, son clic aussi.
    local placeValue = nsM.PlaceValue
    nsM.PlaceValue = function(setting) if setting.cvar == "sunShafts" then return 1 end return placeValue(setting) end
    nsM.RefreshMeasure()
    assert(#nsM.MeasureSelection().changes == offered, "choix tenu par le lieu ignoré")
    nsM.PickMeasure(FindSetting(nsM.settings, "sunShafts"), 1)
    nsM.PlaceValue = placeValue
    assert(#nsM.MeasureSelection().changes == offered + 1, "clic sur un réglage tenu sans effet")
    moving = true
    nsM.StartMeasure()
    moving = false
    assert(nsM.MeasureEnd() == "moved" and nsM.MeasureSelection().state == "picked", "mesure non partie : choix gardés")
    nsM.StartMeasure()
    nsM.StopMeasure("stopped")
    assert(nsM.MeasureSelection().state ~= "picked", "nouvelle mesure : choix oubliés")

    -- Restitution refusée, puis réglage changé par le joueur : la reprise n'écrase pas son choix.
    local function StopRefused()
        Session({ values = {} })
        nsM.StartMeasure()
        Tick(1e6, function() return nsM.db.measureHeld.farclip end)
        refuse.farclip = true
        nsM.StopMeasure("stopped")
        assert(nsM.db.measureHeld.farclip == "2000", "restitution refusée")
    end
    local farclip = FindSetting(nsM.settings, "farclip")
    for _, when in ipairs({ "accepté", "refusé", "combat" }) do
        StopRefused()
        farclip = FindSetting(nsM.settings, "farclip")
        if when == "accepté" then refuse.farclip = nil end
        combat = when == "combat"
        nsM.db.values.farclip = 3000
        nsM.Apply(farclip)
        combat, refuse.farclip = false, nil
        if when == "combat" then
            assert(nsM.db.measureHeld.farclip == "3000", "combat : nouveau choix retenu")
        end
        RunTimers(50)
        if when == "combat" then handler(frame, "PLAYER_REGEN_ENABLED") end
        assert(cvars.farclip == "3000" and nsM.db.values.farclip == 3000 and next(nsM.db.measureHeld) == nil,
            "choix gardé, " .. when .. " : " .. cvars.farclip)
    end
    -- Le joueur choisit justement la valeur d'essai : aucune écriture, donc aucun CVAR_UPDATE.
    StopRefused()
    nsM.db.values.farclip = tonumber(cvars.farclip)
    nsM.Apply(FindSetting(nsM.settings, "farclip"))
    refuse.farclip = nil
    RunTimers(50)
    assert(cvars.farclip == "400" and nsM.db.values.farclip == 400, "valeur d'essai choisie : gardée")
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    nsM.db.values.farclip = tonumber(cvars.farclip)
    nsM.Apply(FindSetting(nsM.settings, "farclip"))
    assert(nsM.MeasureEnd() == "changed" and cvars.farclip == "400" and cvars.vsync == "1", "valeur d'essai choisie pendant la mesure")
    StopRefused()
    refuse.farclip = nil
    C_CVar.SetCVar("farclip", "3000")
    RunTimers(50)
    assert(cvars.farclip == "3000" and nsM.db.values.farclip == 3000, "/console gardé")

    -- Reprises : rien en combat, 15 hors combat, puis les réglages sont nommés et la valeur reste retenue.
    StopRefused()
    combat = true
    assert(RunTimers(40) == 40 and nsM.MeasureBusy(), "combat : reprises non comptées")
    combat, chat = false, {}
    RunTimers(50)
    assert(not nsM.MeasureBusy() and nsM.db.measureHeld.farclip == "2000", "reprises épuisées")
    assert(#chat == 1 and chat[1]:find(FindSetting(nsM.settings, "farclip").label, 1, true), "réglage nommé")
    -- Nouvelle mesure : la valeur d'essai restée n'est pas prise pour celle du joueur.
    nsM.StartMeasure()
    assert(nsM.MeasureEnd() == "wait" and nsM.db.measureHeld.farclip == "2000", "mesure refusée, reprises relancées")
    refuse.farclip = nil
    RunTimers(50)
    CheckRestored(nil, "reprises relancées")
    nsM.StartMeasure()
    assert(nsM.MeasureRunning(), "mesure possible une fois tout rendu")

    -- Encore refusée à la connexion suivante : la valeur d'essai n'est pas lue comme réglage du joueur.
    StopRefused()
    local kept, trial = nsM.db, cvars.farclip
    left = {}
    for cvar in pairs(RAW) do left[cvar] = cvars[cvar] end
    Session(kept, left, { "farclip" })
    assert(cvars.farclip == trial and nsM.db.values.farclip == 2000 and nsM.MeasureBusy(), "toujours refusée")
    refuse.farclip = nil
    RunTimers(50)
    CheckRestored(nil, "rendue après la connexion")
    assert(nsM.db.values.farclip == 2000, "réglage du joueur")

    -- Restitution refusée entre deux relevés : mesure arrêtée, base jamais relevée sur la valeur d'essai.
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    refuse.farclip = true
    Tick(1e6)
    assert(nsM.MeasureEnd() == "wait" and nsM.db.measureHeld.farclip == "2000" and not nsM.db.measure, "essai non rendu")
    refuse.farclip = nil
    RunTimers(50)
    CheckRestored(nil, "essai non rendu")

    -- Erreur Lua pendant une reprise : signalée, la reprise suivante se fait.
    StopRefused()
    local savedWrite = nsM.WriteCVar
    thrown = nil
    nsM.WriteCVar = function() error("écriture") end
    RunTimers(10)
    assert(thrown and nsM.MeasureBusy() and #timers > 0, "erreur pendant une reprise")
    nsM.WriteCVar, refuse.farclip = savedWrite, nil
    RunTimers(50)
    CheckRestored(nil, "reprise après erreur")
    geterrorhandler = function() return error end

    -- CVar maîtresse : celles qu'elle entraîne sont retenues pendant l'essai et rendues dans tous les cas.
    local MASTER = { graphicsComputeEffects = "3" }
    for cvar, value in pairs(RAW) do MASTER[cvar] = value end
    local function MasterTrial()
        Session({ values = {} }, MASTER)
        nsM.StartMeasure()
        Tick(1e6, function() return nsM.db.measureHeld.graphicsComputeEffects end)
        assert(nsM.db.measureHeld.SSAO == "3" and nsM.db.measureHeld.sunShafts == "2", "CVars entraînées retenues")
    end
    MasterTrial()
    Tick(1e6)
    assert(nsM.MeasureEnd() == "done", "maîtresse : mesure finie")
    CheckRestored(MASTER, "maîtresse, fin")
    MasterTrial()
    nsM.StopMeasure("stopped")
    CheckRestored(MASTER, "maîtresse, arrêt")
    MasterTrial()
    kept, left = nsM.db, {}
    for cvar in pairs(MASTER) do left[cvar] = cvars[cvar] end
    Session(kept, left)
    CheckRestored(MASTER, "maîtresse, coupure")
    assert(nsM.db.values.SSAO == 3 and nsM.db.values.sunShafts == 2, "maîtresse, réglages du joueur")

    -- Maîtresse seule refusée à l'arrêt : sa reprise n'emporte pas les CVars qu'elle couvre.
    for _, reconnect in ipairs({ false, true }) do
        MasterTrial()
        refuse.graphicsComputeEffects = true
        nsM.StopMeasure("stopped")
        assert(nsM.db.measureHeld.SSAO == "3" and nsM.db.measureHeld.vsync == nil, "retenues avec la maîtresse")
        if reconnect then
            kept, left = nsM.db, {}
            for cvar in pairs(MASTER) do left[cvar] = cvars[cvar] end
            Session(kept, left)
        end
        refuse.graphicsComputeEffects = nil
        RunTimers(50)
        CheckRestored(MASTER, "maîtresse refusée")
        assert(nsM.db.values.SSAO == 3 and nsM.db.values.sunShafts == 2, "maîtresse refusée, réglages du joueur")
    end
    -- Choix du joueur pendant l'essai d'une maîtresse : gardé quand elle est rendue.
    MasterTrial()
    C_CVar.SetCVar("SSAO", "1")
    assert(nsM.MeasureEnd() == "changed" and cvars.SSAO == "1" and nsM.db.values.SSAO == 1, "choix pendant la maîtresse")
    assert(cvars.graphicsComputeEffects == "3" and cvars.sunShafts == "2", "le reste rendu")
    -- CVar que l'essai n'a pas changée, déjà au plus bas : rendre la maîtresse la change, elle est reprise.
    local LOW = {}
    for cvar, value in pairs(MASTER) do LOW[cvar] = value end
    LOW.SSAO = "0"
    Session({ values = {} }, LOW)
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.graphicsComputeEffects end)
    C_CVar.SetCVar("farclip", "3000")
    assert(cvars.SSAO == "0" and nsM.db.values.SSAO == 0 and cvars.farclip == "3000", "déjà au plus bas")
    -- Maîtresse en attente de reprise : un choix fait entre-temps (panneau, menu du jeu) lui survit, et seule
    -- la maîtresse est nommée si les reprises s'épuisent.
    for _, panel in ipairs({ true, false }) do
        MasterTrial()
        refuse.graphicsComputeEffects = true
        nsM.StopMeasure("stopped")
        if panel then
            nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "SSAO"), value = 1 } })
        else
            C_CVar.SetCVar("SSAO", "1")
        end
        chat = {}
        RunTimers(50)
        local name = FindSetting(nsM.settings, "graphicsComputeEffects").label
        assert(#chat == 1 and chat[1]:find(nsM.L.MSG_MEASURE_HELD:format(name), 1, true), "maîtresse seule nommée")
        nsM.StartMeasure()
        refuse.graphicsComputeEffects = nil
        RunTimers(50)
        assert(cvars.graphicsComputeEffects == "3" and cvars.SSAO == "1" and nsM.db.values.SSAO == 1
            and next(nsM.db.measureHeld) == nil, "choix pendant l'attente de la maîtresse")
    end
    -- Annulé en combat : même ordre à la sortie du combat.
    Session({ values = {} }, MASTER)
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "graphicsComputeEffects"), value = 0 } })
    combat = true
    nsM.Undo()
    combat = false
    handler(frame, "PLAYER_REGEN_ENABLED")
    CheckRestored(MASTER, "annulé en combat")
    -- Annuler : la maîtresse d'abord, les autres ensuite.
    Session({ values = {} }, MASTER)
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "graphicsComputeEffects"), value = 0 } })
    assert(cvars.SSAO == "0", "maîtresse appliquée")
    nsM.Undo()
    CheckRestored(MASTER, "annuler la maîtresse")
    assert(nsM.db.values.SSAO == 3 and nsM.db.values.sunShafts == 2, "annuler la maîtresse, réglages")
    -- Proposition avec une maîtresse et une CVar qu'elle couvre : la baisse de celle-ci l'emporte.
    nsM.db.measure = { place = "x", ms = 20, scale = 1, target = 240, results = {
        graphicsComputeEffects = { from = 3, state = "gain", options = { { value = 1, ms = 2, steps = 1 } } },
        SSAO = { from = 3, state = "gain", options = { { value = 1, ms = 2, steps = 1 } } } } }
    nsM.ApplyMeasureProposal()
    assert(cvars.SSAO == "1" and cvars.graphicsComputeEffects == "1", "maîtresse écrite en premier")
    nsM.Undo()
    CheckRestored(MASTER, "annuler la proposition")

    -- Changement fait dans le panneau, refusé par le jeu, puis /reload avant la reprise : le choix est gardé.
    StopRefused()
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "farclip"), value = 3000 } })
    assert(nsM.db.values.farclip == 3000, "choix refusé : gardé dans le panneau")
    kept, left = nsM.db, {}
    for cvar in pairs(RAW) do left[cvar] = cvars[cvar] end
    Session(kept, left)
    RunTimers(50)
    assert(cvars.farclip == "3000" and nsM.db.values.farclip == 3000, "choix refusé puis /reload")

    -- Lieu : réglage tenu non essayé ; changement de lieu en cours de mesure repris à la fin.
    Session({ values = {} })
    local placeDistance
    nsM.PlacePreset = function() return nil, placeDistance end
    placeDistance = 1500
    nsM.ApplyPlacePreset()
    assert(cvars.farclip == "1500", "lieu posé")
    nsM.StartMeasure()
    for _, candidate in ipairs(nsM.MeasureRunning().candidates) do
        assert(candidate.setting.cvar ~= "farclip", "réglage tenu par le lieu : pas essayé")
    end
    Tick(1e6, function() return nsM.db.measureHeld.shadowLevel end)
    placeDistance = 1000
    nsM.ApplyPlacePreset()
    assert(nsM.MeasureRunning() and cvars.farclip == "1500", "lieu : rien d'écrit pendant la mesure")
    nsM.StopMeasure("stopped")
    assert(cvars.farclip == "1000" and nsM.db.values.farclip == 2000, "lieu repris après la mesure")

    -- Réglage refusé avant la mesure : pas de reprise pendant.
    Session({ values = {} })
    refuse.waterDetail = true
    nsM.db.values.waterDetail = 1
    nsM.Apply(FindSetting(nsM.settings, "waterDetail"))
    refuse.waterDetail = nil
    nsM.StartMeasure()
    RunTimers(3)
    assert(nsM.MeasureRunning() and cvars.waterDetail == "2", "reprise repoussée")
    nsM.StopMeasure("stopped")
    RunTimers(50)
    assert(cvars.waterDetail == "1", "reprise après la mesure")

    -- Caméra : molette et orbite.
    local zoom = 10
    GetCameraZoom = function() return zoom end
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(50)
    zoom = 12
    Tick(50)
    assert(nsM.MeasureEnd() == "moved", "molette")
    nsM.StartMeasure()
    Tick(50)
    nsM.CameraOrbiting = function() return true end
    Tick(50)
    assert(nsM.MeasureEnd() == "moved", "orbite")
    nsM.CameraOrbiting = nil
    CheckRestored(nil, "caméra")
    GetCameraZoom = nil

    -- Affichage reconfiguré par la mesure elle-même : ignoré au départ seulement (fin : boucle des arrêts).
    nsM.StartMeasure()
    driver.scripts.OnEvent(driver, "DISPLAY_SIZE_CHANGED")
    assert(nsM.MeasureRunning(), "affichage reconfiguré au départ")
    nsM.StopMeasure("stopped")

    -- Famille : deux réglages d'ombre se recouvrent, un seul proposé.
    nsM.db.measure = { place = "x", ms = 20, scale = 1, target = 240, results = {
        shadowLevel = { from = 2, state = "gain", options = { { value = 0, ms = 4, steps = 2 } } },
        shadowTextureSize = { from = 2048, state = "gain", options = { { value = 1024, ms = 2, steps = 1 } } } } }
    cvars.shadowTextureSize, nsM.db.values.shadowTextureSize = "2048", 2048
    proposal = nsM.MeasureProposal()
    assert(proposal.state == "short" and #proposal.changes == 1 and proposal.changes[1].setting.cvar == "shadowLevel", "famille")

    -- Une fois prise, la famille compte pour son plus grand gain : plus rien à proposer, rien compté deux fois.
    nsM.ApplyMeasureProposal()
    nsM.StopMeasure("stopped")
    assert(cvars.shadowLevel == "0" and #nsM.MeasureProposal().changes == 0, "famille : ombres coupées")
    nsM.Undo()
    nsM.ApplyValues({ { setting = FindSetting(nsM.settings, "shadowTextureSize"), value = 1024 } })
    Near(nsM.MeasureFps(), 1000 / 18, 0.01, "famille : taille prise")
    Near(nsM.MeasureProposal().fps, 1000 / 16, 0.01, "famille : ombres après la taille")
    nsM.ApplyMeasureProposal()
    nsM.StopMeasure("stopped")
    assert(cvars.shadowLevel == "0" and cvars.shadowTextureSize == "1024", "famille : les deux prises")
    Near(nsM.MeasureFps(), 1000 / 16, 0.01, "famille : gain compté une fois")

    -- Appliquer ailleurs : pas de vérification. Combat pendant la vérification : réglages gardés.
    local function Measured()
        return { place = "Goldshire", ms = 16.5, scale = 1, target = 75, results = {
            shadowLevel = { from = 2, state = "gain", options = { { value = 0, ms = 3, steps = 2 } } },
            farclip = { from = 2000, state = "gain", options = { { value = 400, ms = 3.2, steps = 3 } } } } }
    end
    Session({ values = {} })
    nsM.db.measure = Measured()
    subzoneText = "Northshire"
    nsM.ApplyMeasureProposal()
    assert(not nsM.MeasureRunning() and nsM.MeasureEnd() == "applied" and nsM.db.measure.scale == 1, "appliqué ailleurs")
    subzoneText = "Goldshire"
    nsM.Undo()
    assert(nsM.MeasureEnd() == nil, "annulé : fin périmée")
    nsM.ApplyMeasureProposal()
    assert(nsM.MeasureRunning().kind == "verify", "vérification")
    local applied = cvars.shadowLevel .. cvars.farclip
    Tick(20)
    driver.scripts.OnEvent(driver, "PLAYER_REGEN_DISABLED")
    assert(nsM.MeasureEnd() == "applied" and cvars.shadowLevel .. cvars.farclip == applied and cvars.vsync == "1"
        and nsM.db.measure.scale == 1, "combat pendant la vérification")
    -- Endroit devenu plus lourd : pas de gain constaté, l'estimation n'est pas faussée.
    nsM.Undo()
    slower = 1.6
    nsM.ApplyMeasureProposal()
    Tick(1e5)
    assert(nsM.MeasureEnd() == "unclear" and nsM.db.measure.scale == 1, "vérification non concluante")

    -- Rien à mesurer : dit, ancienne mesure gardée, plafonds intacts.
    Session({ values = {} }, { farclip = "185", shadowLevel = "0", gxMultisample = "1", rippleDetail = "0", vsync = "1" })
    nsM.db.measure = measure
    nsM.StartMeasure()
    assert(nsM.MeasureEnd() == "empty" and nsM.db.measure == measure and cvars.vsync == "1", "rien à mesurer")
    -- Réglage dont le parent est coupé : pas essayé.
    for parent, expected in pairs({ ["0"] = false, ["1"] = true }) do
        Session({ values = {} }, { volumeFog = parent, volumeFogLevel = "3" })
        nsM.StartMeasure()
        local tried = false
        for _, candidate in ipairs(nsM.MeasureRunning().candidates) do
            tried = tried or candidate.setting.cvar == "volumeFogLevel"
        end
        assert(tried == expected, "parent coupé")
    end

    -- Bruit fort : jamais de gain inventé. Secousse isolée pendant un essai : le tour est refait.
    for try = 1, 6 do
        Session({ values = {} })
        noise, seed = 0.30, 1000 + try * 7919
        nsM.StartMeasure()
        Tick(1e6)
        local results = nsM.db.measure.results
        assert(results.sunShafts.state ~= "gain" and results.waterDetail.state ~= "gain", "faux gain, essai " .. try)
        assert(results.shadowLevel.state == "gain" and results.farclip.state == "gain", "gain manqué, essai " .. try)
    end
    Session({ values = {} })
    nsM.StartMeasure()
    Tick(1e6, function() return nsM.db.measureHeld.farclip end)
    Tick(1e6, function() return not nsM.db.measureHeld.farclip end)
    spike = clock
    Tick(1e6)
    assert(nsM.MeasureEnd() == "done", "secousse : mesure finie")
    Near(Lowest("farclip", nsM.db.measure).ms, 3.2, 0.5, "secousse : distance")

    for _, code in ipairs(LOCALES) do
        for _, name in ipairs({ "EMPTY", "UNCLEAR", "WAIT", "APPLIED", "DONE" }) do
            assert(nsM.locales[code]["MEASURE_END_" .. name], code .. " : " .. name)
        end
    end

    CreateFrame, C_CVar.SetCVar, print, GetTime = savedCreateFrame, savedSetCVar, savedPrint, savedGetTime
end)()

io.write("ok\n")
