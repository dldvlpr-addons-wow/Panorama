-- Mesure du coût réel des réglages sur ce PC (fenêtre : MeasureWindow.lua). Le joueur reste immobile,
-- chaque réglage coûteux est baissé puis rendu plusieurs fois, et le temps d'image est comparé avant,
-- pendant et après. Rien n'est écrit dans les réglages du joueur (NS.db.values) ni dans l'historique :
-- seules les CVars du jeu changent, et toutes sont rendues à l'arrêt, quelle que soit sa cause.
-- Calculs en millisecondes par image : des gains s'y additionnent, pas des images par seconde.
local _, NS = ...
local L = NS.L

-- Durées en secondes. Un bloc donne un temps d'image moyen ; un relevé est la médiane de ses blocs,
-- qu'une saccade isolée ne déplace pas.
local BLOCK_SECONDS, BLOCK_FRAMES, SAMPLE_BLOCKS = 0.25, 3, 5
-- Après une écriture : attente minimale, puis deux blocs voisins à moins de SETTLED_GAP d'écart.
local SETTLE_MIN, SETTLE_MAX, SETTLED_GAP = 0.5, 3, 0.05
-- Plafonds coupés (limite d'images, synchro verticale) : le jeu reconfigure l'affichage.
local WARMUP_SECONDS = 1.5
-- Base : BASE_SAMPLES relevés stables de suite, BASE_TRIES relevés au plus. Juste après la connexion et la
-- coupure des plafonds, le jeu met plusieurs secondes à se stabiliser.
local BASE_SAMPLES, BASE_TRIES = 4, 12
local MIN_ROUNDS, MAX_ROUNDS = 2, 5
-- Base qui bouge de plus de 15 % entre deux relevés (foule, temps, autre programme) : tour refait.
local UNSTABLE_GAP, MAX_REDONE = 0.15, 3
-- Seuil de détection : 2,5 fois le bruit du lieu, jamais sous 1 % du temps d'image ni 0,5 IPS.
local NOISE_FACTOR, MIN_SHARE, MIN_FPS = 2.5, 0.01, 0.5
-- Vérification après Appliquer : gain attendu d'au moins 3 %, sinon le bruit fausserait la correction.
local VERIFY_SHARE = 0.03
local RETRY_SECONDS, MAX_RETRIES = 2, 15

-- Réglages du jeu qui plafonnent ou corrigent les images par seconde : coupés pendant la mesure.
-- useMaxFPSBk : sinon la fenêtre du jeu en arrière-plan tomberait à 30 images.
local CAPS = { "useTargetFPS", "DynamicRenderScale", "useMaxFPS", "useMaxFPSBk", "vsync" }
local isCap = {}
for _, cvar in ipairs(CAPS) do isCap[cvar] = true end

-- Ce que perd l'image par cran baissé, de 1 (à peine visible) à 3 (saute aux yeux). Avis de
-- Panorama, pas une mesure : il classe les baisses proposées. Réglage de NS.fpsCost absent d'ici :
-- pas mesuré, son coût n'existe pas à l'arrêt hors combat (météo, sorts, nombre de personnages).
-- shadowNumCascades écarté : le baisser sans changer shadowMode a fait planter le client (voir Panorama.lua).
local VISIBLE = {
    farclip = 3, horizonfarclip = 2, volumeFog = 2, volumeFogLevel = 1, detailDoodleDensity = 2,
    groundEffectDensity = 2, groundEffectDist = 2, groundEffectFade = 1, shadowLevel = 3, shadowSoft = 1,
    shadowTextureSize = 1, shadowMode = 1, sunShafts = 1, SSAO = 1, SSFX = 1,
    waterDetail = 2, reflectionMode = 1, skyCloudLod = 1, ProjectedTextures = 2, terrainLodDist = 2,
    wmoLodDist = 2, entityLodDist = 1, doodadLodScale = 1, lodObjectFadeScale = 1, horizonStart = 1,
    particleMTDensity = 1, particleDensity = 1, DepthBasedOpacity = 1, graphicsComputeEffects = 2,
    graphicsLightMode = 2,
}
-- Réglages qui se recouvrent (couper les ombres annule le gain de leur taille) : leurs gains ne
-- s'additionnent pas, un seul par famille dans une proposition.
local FAMILY = {
    shadowLevel = "shadow", shadowSoft = "shadow", shadowTextureSize = "shadow", shadowMode = "shadow",
    volumeFog = "fog", volumeFogLevel = "fog",
    groundEffectDensity = "ground", groundEffectDist = "ground", groundEffectFade = "ground",
    particleMTDensity = "particle", particleDensity = "particle",
}
NS.MEASURE_TARGETS = { 30, 45, 60, 75, 90, 120, 144, 165, 240 }

local settingsByCVar, cvarByName = {}, {}
for _, setting in ipairs(NS.settings) do
    if setting.cvar then settingsByCVar[setting.cvar] = setting; cvarByName[setting.cvar:lower()] = setting.cvar end
end
for _, cvar in ipairs(CAPS) do cvarByName[cvar:lower()] = cvar end

-- Mesure en cours, nil au repos : { thread, raw = { cvar = valeur brute d'avant }, expected =
-- { cvar = valeur d'essai écrite }, kind, setting, index, total, capped, quietUntil, elapsed }.
local run
-- CVars portant une valeur d'essai -> valeur brute à rendre. C'est NS.db.measureHeld : valeur encore refusée
-- par le jeu à la déconnexion ou au /reload, rendue à la connexion suivante (NS.LoadMeasure).
-- shortcut: un plantage du client n'enregistre pas PanoramaDB, ces valeurs y sont perdues ; à revoir si
-- l'essai en jeu montre que Config.wtf garde alors les valeurs d'essai.
local held = {}
local writing = false
local retrying, retries = false, 0
-- lastTaken : gains déjà pris au moment d'Appliquer ; différents (Annuler, réglage changé), la fin est périmée.
local lastReason, lastFps, lastTaken
-- Valeurs choisies par le joueur dans la fenêtre, { [setting] = valeur } ; nil : proposition de Panorama.
-- `appliedPicks` : choix du dernier Appliquer, repris par le bouton Annuler de la fenêtre.
local picks, appliedPicks
local driver = CreateFrame("Frame")
driver:Hide()

local function Refresh()
    if NS.RefreshMeasure then NS.RefreshMeasure() end
end

-- ---------------------------------------------------------------- Écritures

local function ReportError(message) geterrorhandler()(message) end

-- CVar absente du jeu : rien à rendre. Erreur Lua : signalée, comptée comme un refus, les autres CVars suivent.
local function TryWrite(cvar, raw)
    local ok, written = xpcall(function()
        return NS.GetCVarValue(cvar) == nil or NS.WriteCVar(cvar, raw)
    end, ReportError)
    return ok and written
end

-- Rend les valeurs brutes de `source` qui diffèrent. Les CVars maîtresses (`graphics…`) d'abord : en
-- écrire une peut changer les autres, réécrites ensuite. Refusée : reste dans `held`.
-- Vrai si la synchro verticale a été rendue (UpdateVSync à appeler).
local function WriteBack(source, skipCaps, except)
    local vsync = held.vsync ~= nil
    local masters, others = {}, {}
    for cvar, raw in pairs(source) do
        if cvar ~= except and not (skipCaps and isCap[cvar]) then
            local list = cvar:find("^graphics") and masters or others
            list[#list + 1] = { cvar = cvar, raw = raw }
        end
    end
    local wasHeld, masterRefused = {}, false
    for cvar in pairs(held) do wasHeld[cvar] = not isCap[cvar] end
    for _, list in ipairs({ masters, others }) do
        for _, entry in ipairs(list) do
            local written = TryWrite(entry.cvar, entry.raw)
            if list == masters and not written then masterRefused = true end
            -- Maîtresse refusée : sa reprise changera encore les CVars qu'elle a entraînées, retenues avec elle.
            if written and not (masterRefused and wasHeld[entry.cvar]) then
                held[entry.cvar] = nil
            else
                held[entry.cvar] = entry.raw
            end
        end
    end
    return vsync and held.vsync == nil
end

-- Valeur de `cvar` choisie par le joueur : plus rien à rendre. Sauf maîtresse encore à rendre, dont la
-- reprise peut changer ce choix : il est alors réécrit après elle.
local function Settle(cvar, value)
    for other in pairs(held) do
        if other ~= cvar and other:find("^graphics") then
            held[cvar] = value
            return
        end
    end
    held[cvar] = nil
end

-- Valeur d'essai. Retenue avant l'écriture ; les CVars qu'une maîtresse peut entraîner le sont après.
local function WriteTrial(cvar, text)
    held[cvar] = run.raw[cvar]
    run.expected[cvar] = text
    writing = true
    local written = NS.WriteCVar(cvar, text)
    if cvar:find("^graphics") then
        -- Toutes, même égales : rendre la maîtresse peut changer celles que l'essai n'a pas changées.
        for other, raw in pairs(run.raw) do
            if not isCap[other] then held[other], run.expected[other] = raw, NS.GetCVarValue(other) end
        end
    end
    writing = false
    return written
end

local function EndTrial()
    writing = true
    WriteBack(run.raw, true)
    writing = false
    for cvar in pairs(run.expected) do
        if not isCap[cvar] then run.expected[cvar] = nil end
    end
    -- Restitution refusée : la base serait relevée sur une valeur d'essai. Mesure arrêtée, coroutine abandonnée.
    for cvar in pairs(held) do
        if not isCap[cvar] then
            NS.StopMeasure("wait")
            coroutine.yield()
        end
    end
end

-- Le jeu n'applique la synchro verticale qu'à la mise à jour de la fenêtre, comme son menu Graphismes.
local function UpdateVSync()
    if UpdateWindow then xpcall(UpdateWindow, ReportError) end
end

-- Valeurs refusées à l'arrêt : reprises toutes les RETRY_SECONDS, hors combat. Essais épuisés :
-- nommées au joueur, et rendues à la connexion suivante.
local function RetryHeld()
    if run or not retrying then return end
    if not InCombatLockdown() then
        if WriteBack(held) then UpdateVSync() end
        retries = retries + 1
    end
    if next(held) == nil or retries >= MAX_RETRIES then
        retrying = false
        if next(held) ~= nil then
            local names = {}
            for cvar, raw in pairs(held) do
                -- Retenue seulement à cause d'une maîtresse, déjà à sa valeur : pas nommée.
                if not NS.SameCVarValue(NS.GetCVarValue(cvar), raw) then
                    names[#names + 1] = settingsByCVar[cvar] and settingsByCVar[cvar].label or cvar
                end
            end
            table.sort(names)
            print(L.PREFIX .. L.MSG_MEASURE_HELD:format(table.concat(names, ", ")))
        end
        NS.ApplyPlacePreset()
        if NS.RefreshOptions then NS.RefreshOptions() end
    else
        C_Timer.After(RETRY_SECONDS, RetryHeld)
    end
end

local function StartRetries()
    if retrying or next(held) == nil then return end
    retrying, retries = true, 0
    C_Timer.After(RETRY_SECONDS, RetryHeld)
end

-- Vrai tant que le jeu porte ou peut porter des valeurs d'essai : Panorama n'y écrit rien d'autre.
function NS.MeasureBusy()
    return run ~= nil or retrying
end

function NS.MeasureRunning()
    return run
end

-- Arrête la mesure et rend tout. `reason` : fin de la clé MEASURE_END_…, en minuscules. `changed` : CVar que le joueur
-- vient de changer lui-même, gardée telle quelle ; seules les valeurs d'essai sont alors rendues, pas
-- les autres CVars que son changement a pu entraîner.
function NS.StopMeasure(reason, changed)
    if not run then return end
    driver:Hide()
    -- Vérification : les baisses appliquées restent, rien d'autre n'était changé que les plafonds.
    if run.kind == "verify" and reason ~= "verified" and reason ~= "unclear" and reason ~= "logout" then
        reason = "applied"
    end
    local chosen = changed and NS.GetCVarValue(changed)
    writing = true
    local vsync = WriteBack(changed and held or run.raw, false, changed)
    -- Une maîtresse rendue vient de changer la valeur choisie par le joueur.
    if chosen and NS.GetCVarValue(changed) ~= chosen then TryWrite(changed, chosen) end
    writing = false
    if changed then Settle(changed, chosen) end
    run, lastReason = nil, reason
    -- Avant la déconnexion aussi : un /reload garde la fenêtre du jeu telle quelle.
    if vsync then UpdateVSync() end
    if reason == "logout" then return end
    StartRetries()
    NS.ApplyPlacePreset()
    if NS.RefreshOptions then NS.RefreshOptions() end
    Refresh()
end

-- NS.Apply va écrire un réglage : la mesure s'arrête et rend tout d'abord.
function NS.MeasureYield()
    if run then NS.StopMeasure("changed") end
end

-- NS.Apply a écrit cette CVar : plus rien à rendre, ou, écriture refusée, `owed` remplace la valeur à rendre
-- pour que la reprise n'écrase pas le nouveau choix.
function NS.MeasureSettle(cvar, owed)
    if held[cvar] == nil then return end
    if owed then held[cvar] = owed else Settle(cvar, NS.GetCVarValue(cvar)) end
end

-- CVAR_UPDATE : vrai si la valeur vient de la mesure. Changement du joueur (menu du jeu, /console) :
-- mesure arrêtée, sa valeur gardée.
function NS.MeasureCVarUpdate(name)
    local cvar = cvarByName[name:lower()]
    if not cvar then return false end
    if not run then
        -- Réessai qui passe : laissé au traitement normal, qui relit la valeur rendue dans NS.db.values.
        if not writing and held[cvar] ~= nil then Settle(cvar, NS.GetCVarValue(cvar)) end
        return false
    end
    if writing then return true end
    local expected = run.expected[cvar] or run.raw[cvar]
    if NS.SameCVarValue(NS.GetCVarValue(cvar), expected) then return true end
    -- Le jeu repasse parfois volumeFogLevel à 4, au-delà de la borne dure : pas un choix du joueur, ramené
    -- à la valeur attendue avec les autres, à la fin de l'essai ou de la mesure.
    local setting = settingsByCVar[cvar]
    if setting and (setting.hardMax or setting.hardMin)
            and NS.SameCVarValue(tostring(NS.Sanitize(setting, NS.ReadCVar(setting))), expected) then return true end
    NS.StopMeasure("changed", cvar)
    return false
end

-- ---------------------------------------------------------------- Relevés (dans la coroutine)

local function Median(values)
    local sorted = {}
    for index, value in ipairs(values) do sorted[index] = value end
    table.sort(sorted)
    local middle = (#sorted + 1) / 2
    return (sorted[math.floor(middle)] + sorted[math.ceil(middle)]) / 2
end

local function Wait(seconds)
    local spent = 0
    while spent < seconds do spent = spent + coroutine.yield() end
end

-- Temps d'image moyen (ms) d'un bloc.
local function Block()
    local spent, frames = 0, 0
    while spent < BLOCK_SECONDS or frames < BLOCK_FRAMES do
        spent, frames = spent + coroutine.yield(), frames + 1
    end
    return spent / frames * 1000
end

-- Un relevé (ms), une fois l'écriture qui précède digérée par le jeu.
local function Sample()
    Wait(SETTLE_MIN)
    local previous, spent = Block(), SETTLE_MIN + BLOCK_SECONDS
    while spent < SETTLE_MAX do
        local block = Block()
        spent = spent + BLOCK_SECONDS
        local settled = math.abs(block - previous) < SETTLED_GAP * previous
        previous = block
        if settled then break end
    end
    local blocks = {}
    for index = 1, SAMPLE_BLOCKS do blocks[index] = Block() end
    return Median(blocks)
end

-- Écart de la base entre deux relevés voisins, en part du temps d'image ; tous gardés dans run.drifts,
-- qui donne le bruit du lieu.
local function Drift(before, after)
    return math.abs(after - before) / ((before + after) / 2)
end

-- Seuil d'un gain, pour `rounds` tours. Médiane de |x - y| de deux relevés de bruit s : 0,954 s. Gain d'un
-- tour (moyenne de deux relevés moins un troisième) : variance 1,5 s².
local function Threshold(rounds)
    local noise = Median(run.drifts) / 0.954
    return math.max(NOISE_FACTOR * noise * math.sqrt(1.5 / rounds), MIN_SHARE)
end

-- Part du temps d'image gagnée avec la valeur `value` (0 : pas de différence mesurable), et la valeur
-- que le jeu a réellement prise. nil et l'état sinon : "refused" ou "unstable".
local function MeasureValue(setting, value)
    local cvar = setting.cvar
    local text = value == false and "0" or tostring(value)
    local shares, redone, taken = {}, 0, nil
    while true do
        local before = run.base
        local written = WriteTrial(cvar, text)
        taken = NS.ReadCVar(setting)
        -- Borné par le jeu : la valeur prise est la bonne à attendre. Refusé : rien à mesurer.
        run.expected[cvar] = NS.GetCVarValue(cvar)
        if not written or NS.SameCVarValue(NS.GetCVarValue(cvar), run.raw[cvar]) then
            EndTrial()
            return nil, "refused"
        end
        local trial = Sample()
        EndTrial()
        run.base = Sample()
        local drift = Drift(before, run.base)
        if drift > UNSTABLE_GAP then
            redone = redone + 1
            if redone > MAX_REDONE then return nil, "unstable" end
        else
            run.drifts[#run.drifts + 1] = drift
            shares[#shares + 1] = 1 - trial / ((before + run.base) / 2)
            if #shares >= MIN_ROUNDS then
                local share, threshold = Median(shares), Threshold(#shares)
                local lowest = math.min(unpack(shares))
                local clear = share <= threshold / 2 or share >= threshold * 1.5 and lowest > 0
                if clear or #shares >= MAX_ROUNDS then
                    if share < threshold or share / (1 - share) * 1000 / run.result.ms < MIN_FPS then share = 0 end
                    return share, taken
                end
            end
        end
    end
end

-- ---------------------------------------------------------------- Ce qui est mesuré

-- Valeurs plus basses que `current` à essayer, de la plus haute à la plus basse. Réglage à grande
-- étendue sans niveaux : la moitié seulement, son minimum défigurerait l'image.
function NS.MeasureSteps(setting, current)
    if type(current) == "boolean" then return current and { false } or {} end
    if type(current) ~= "number" then return {} end
    local seen, steps = {}, {}
    local function Add(value)
        if type(value) == "number" and value < current and not seen[value] then
            seen[value] = true
            steps[#steps + 1] = value
        end
    end
    if setting.choices then
        for _, value in ipairs(setting.choices) do Add(value) end
    elseif (setting.max - setting.min) / setting.step <= 6 then
        for value = setting.min, setting.max, setting.step do Add(value) end
    elseif setting.levels then
        for _, value in ipairs(setting.levels) do Add(value) end
    else
        Add(math.max(setting.min, math.floor(current / 2 / setting.step + 0.5) * setting.step))
    end
    table.sort(steps, function(a, b) return a > b end)
    return steps
end

-- Réglages à mesurer, les plus coûteux d'abord : une mesure arrêtée tôt garde les plus utiles.
local function Candidates()
    local list = {}
    for order, setting in ipairs(NS.settings) do
        local cvar = setting.cvar
        if cvar and VISIBLE[cvar] and not setting.restart and NS.Exists(setting) and NS.PlaceValue(setting) == nil
                and not (setting.requires and NS.GetCVarValue(setting.requires) == "0") then
            -- Bornée : le jeu repasse volumeFogLevel à 4, que Panorama compte comme 3.
            local current = NS.Sanitize(setting, NS.ReadCVar(setting))
            local steps = NS.MeasureSteps(setting, current)
            if #steps > 0 then
                list[#list + 1] = { setting = setting, from = current, steps = steps, order = order,
                    cost = NS.fpsCost[cvar] or 1 }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.cost ~= b.cost then return a.cost > b.cost end
        return a.order < b.order
    end)
    return list
end

-- La plus basse valeur d'abord : sans gain là, les intermédiaires n'en ont pas non plus et ne sont pas essayées.
local function MeasureSetting(candidate)
    local steps, options = candidate.steps, {}
    local share, taken = MeasureValue(candidate.setting, steps[#steps])
    if not share then return { from = candidate.from, state = taken, options = options } end
    if share == 0 then return { from = candidate.from, state = "none", options = options } end
    local ms = run.result.ms
    options[1] = { value = taken, ms = share * ms, steps = #steps }
    for index = 1, #steps - 1 do
        local partial, value = MeasureValue(candidate.setting, steps[index])
        -- Valeur ramenée par le jeu à une autre déjà mesurée : pas comptée deux fois.
        local known = false
        for _, option in ipairs(options) do
            known = known or NS.SameValue(candidate.setting, option.value, value)
        end
        if partial and not known then
            -- Pas plus que la plus basse valeur : ce serait du bruit.
            options[#options + 1] = { value = value, ms = math.min(partial, share) * ms, steps = index }
        end
    end
    return { from = candidate.from, state = "gain", options = options }
end

-- Lieu tel que le joueur le lit : sous-zone, sinon zone.
local function PlaceName()
    local name = GetSubZoneText()
    if not name or name == "" then name = GetZoneText() end
    return name or ""
end

local function MeasureAll()
    Wait(WARMUP_SECONDS)
    local bases = {}
    for _ = 1, BASE_TRIES do
        local base = Sample()
        if #bases > 0 then
            local drift = Drift(bases[#bases], base)
            if drift > UNSTABLE_GAP then
                bases, run.drifts = {}, {}
            else
                run.drifts[#run.drifts + 1] = drift
            end
        end
        bases[#bases + 1] = base
        if #bases == BASE_SAMPLES then break end
    end
    if #bases < BASE_SAMPLES then return "unstable" end
    run.base = bases[BASE_SAMPLES]
    run.result = { ms = Median(bases), scale = 1, place = run.place, results = {}, capped = run.capped,
        target = NS.db.measure and NS.db.measure.target }
    -- true : processeur, false : carte graphique, nil : inconnu.
    if IsCpuBound then run.result.cpu = IsCpuBound() end
    for index, candidate in ipairs(run.candidates) do
        run.index, run.setting = index, candidate.setting
        Refresh()
        local result = MeasureSetting(candidate)
        run.result.results[candidate.setting.cvar] = result
        -- Dès le premier résultat utile : une mesure arrêtée garde les siens, une mesure sans rien de sûr ne
        -- remplace pas la précédente.
        if not NS.db.measure or result.state == "gain" or result.state == "none" then NS.db.measure = run.result end
    end
    return NS.db.measure == run.result and "done" or "unstable"
end

-- ---------------------------------------------------------------- Proposition

-- Gain (ms, non corrigé) et crans déjà baissés à la valeur actuelle du joueur ; nil : valeur changée
-- depuis, sans rapport avec la mesure. `chosen` ({ [setting] = valeur }) passe avant la valeur actuelle.
local function CurrentStep(setting, result, chosen)
    local value = chosen and chosen[setting]
    if value == nil then value = NS.db.values[setting.cvar] end
    if NS.SameValue(setting, value, result.from) then return 0, 0 end
    for _, option in ipairs(result.options) do
        if NS.SameValue(setting, value, option.value) then return option.ms, option.steps end
    end
end

-- Temps d'image estimé avec les réglages actuels, somme des gains mesurés déjà pris (ms, non corrigée), et
-- gain pris par famille : le plus grand de ses réglages, puisqu'ils se recouvrent.
local function CurrentTime(measure, chosen)
    local taken, byFamily = 0, {}
    for cvar, result in pairs(measure.results) do
        local family, ms = FAMILY[cvar] or cvar, CurrentStep(settingsByCVar[cvar], result, chosen) or 0
        local before = byFamily[family] or 0
        byFamily[family] = math.max(before, ms)
        taken = taken + byFamily[family] - before
    end
    return math.max(measure.ms - taken * measure.scale, 0.5), taken, byFamily
end

function NS.MeasureFps()
    local measure = NS.db.measure
    return measure and 1000 / (CurrentTime(measure))
end

-- Objectif choisi ; par défaut, le premier au-dessus des images par seconde actuelles.
function NS.MeasureTarget()
    if NS.db.measure.target then return NS.db.measure.target end
    local fps = NS.MeasureFps()
    for _, target in ipairs(NS.MEASURE_TARGETS) do
        if target > fps then return target end
    end
    return NS.MEASURE_TARGETS[#NS.MEASURE_TARGETS]
end

-- Baisses qui perdent le moins à l'image pour atteindre l'objectif : pour chaque perte totale, le plus grand
-- gain possible (une valeur au plus par famille), puis la plus petite perte qui suffit.
-- Rend { state = "reached" | "ok" | "short", fps = estimation, changes = { { setting, value }, … } }.
-- "short" : hors de portée, les changements donnent le maximum.
function NS.MeasureProposal()
    local measure = NS.db.measure
    local now, _, takenByFamily = CurrentTime(measure)
    local needed = now - 1000 / NS.MeasureTarget()
    if needed <= 0 then return { state = "reached", fps = 1000 / now, changes = {} } end
    local families = {}
    for _, setting in ipairs(NS.settings) do
        local result = setting.cvar and measure.results[setting.cvar]
        local takenMs, takenSteps
        if result and NS.MeasureChangeable(setting) then
            takenMs, takenSteps = CurrentStep(setting, result)
        end
        if takenMs then
            local family = FAMILY[setting.cvar] or setting.cvar
            takenMs = takenByFamily[family]
            if not families[family] then
                families[family] = {}
                families[#families + 1] = families[family]
            end
            for _, option in ipairs(result.options) do
                if option.steps > takenSteps and option.ms > takenMs then
                    tinsert(families[family], { setting = setting, value = option.value,
                        gain = (option.ms - takenMs) * measure.scale,
                        loss = (option.steps - takenSteps) * VISIBLE[setting.cvar] })
                end
            end
        end
    end
    local best, highest = { [0] = { gain = 0 } }, 0
    for _, options in ipairs(families) do
        local extended, highestNow = {}, highest
        for loss, entry in pairs(best) do extended[loss] = entry end
        for loss, entry in pairs(best) do
            for _, option in ipairs(options) do
                local total, gain = loss + option.loss, entry.gain + option.gain
                if not extended[total] or extended[total].gain < gain then
                    extended[total] = { gain = gain, option = option, previous = entry }
                    highestNow = math.max(highestNow, total)
                end
            end
        end
        best, highest = extended, highestNow
    end
    local chosen, state = best[0], "short"
    for loss = 0, highest do
        local entry = best[loss]
        if entry and entry.gain > chosen.gain then chosen = entry end
        if chosen.gain >= needed then
            state = "ok"
            break
        end
    end
    local changes = {}
    local entry = chosen
    while entry.option do
        local setting = entry.option.setting
        -- CVar maîtresse en premier : l'écrire peut changer les autres.
        tinsert(changes, setting.cvar:find("^graphics") and 1 or #changes + 1, { setting = setting, value = entry.option.value })
        entry = entry.previous
    end
    return { state = state, fps = 1000 / math.max(now - chosen.gain, 0.5), changes = changes }
end

-- Valeur tenue par le mode du lieu : la changer ne se verrait pas dans le jeu.
function NS.MeasureChangeable(setting)
    return NS.Exists(setting) and NS.PlaceValue(setting) == nil
end

-- Valeur choisie par le joueur dans la fenêtre. Le premier choix part de la proposition affichée.
function NS.PickMeasure(setting, value)
    if run or not NS.db.measure or not NS.MeasureChangeable(setting) then return end
    if not picks then
        picks = {}
        for _, change in ipairs(NS.MeasureProposal().changes) do picks[change.setting] = change.value end
    end
    picks[setting], appliedPicks = value, nil
    Refresh()
end

-- Annuler depuis la fenêtre de mesure : les choix appliqués redeviennent applicables, seulement si c'est
-- bien eux que ce pas défait (en place avant, plus après).
function NS.UndoMeasure()
    local kept, applied = picks, appliedPicks
    if applied then picks = applied end
    local inPlace = applied and #NS.MeasureSelection().changes == 0
    NS.Undo()
    if applied then
        if inPlace and #NS.MeasureSelection().changes > 0 then appliedPicks = nil else picks = kept end
    end
    Refresh()
end

-- Nouvel objectif : la proposition de Panorama remplace les choix du joueur.
function NS.SetMeasureTarget(fps)
    if not NS.db.measure then return end
    NS.db.measure.target, picks, appliedPicks = fps, nil, nil
    Refresh()
end

-- Ce que fera Appliquer, même forme que NS.MeasureProposal ; state = "picked" : choix du joueur.
function NS.MeasureSelection()
    if not picks then return NS.MeasureProposal() end
    local changes, chosen = {}, {}
    for _, setting in ipairs(NS.settings) do
        local value = picks[setting]
        -- Choisie avant d'entrer dans un lieu qui la tient : ignorée tant que le joueur y est.
        if value ~= nil and not NS.MeasureChangeable(setting) then value = nil end
        chosen[setting] = value
        if value ~= nil and not NS.SameValue(setting, value, NS.db.values[setting.cvar]) then
            -- CVar maîtresse en premier : l'écrire peut changer les autres.
            tinsert(changes, setting.cvar:find("^graphics") and 1 or #changes + 1, { setting = setting, value = value })
        end
    end
    return { state = "picked", fps = 1000 / (CurrentTime(NS.db.measure, chosen)), changes = changes }
end

-- Gain de la valeur mesurée, en images par seconde, avec les réglages du moment de la mesure.
function NS.MeasureGainFps(option)
    local ms = NS.db.measure.ms
    return 1000 / math.max(ms - option.ms, 0.5) - 1000 / ms
end

-- ---------------------------------------------------------------- Départ

-- Raison (même forme que NS.StopMeasure) de ne pas mesurer maintenant ; nil : rien ne l'empêche.
local function Obstacle()
    if not NS.ready then return "wait" end
    -- Valeur d'une mesure précédente encore à rendre, reprises épuisées : la prendre pour celle du joueur la perdrait.
    StartRetries()
    if retrying then return "wait" end
    if InCombatLockdown() then return "combat" end
    if IsPlayerMoving() or UnitOnTaxi("player") then return "moved" end
    if InCinematic() then return "screen" end
end

local function Begin(kind, body)
    if run then return end
    lastReason = Obstacle()
    if lastReason then return Refresh() end
    if NS.CommitTyping then NS.CommitTyping() end
    if NS.CameraStopAll then NS.CameraStopAll() end
    local candidates = Candidates()
    if kind == "measure" and #candidates == 0 then
        lastReason = "empty"
        return Refresh()
    end
    if kind == "measure" then picks, appliedPicks = nil, nil end
    run = { kind = kind, raw = {}, expected = {}, drifts = {}, place = PlaceName(), elapsed = 0,
        candidates = candidates, index = 0, total = #candidates,
        zoom = GetCameraZoom and GetCameraZoom(), quietUntil = GetTime() + WARMUP_SECONDS + 1 }
    for _, setting in ipairs(NS.settings) do
        if setting.cvar then run.raw[setting.cvar] = NS.GetCVarValue(setting.cvar) end
    end
    for _, cvar in ipairs(CAPS) do run.raw[cvar] = NS.GetCVarValue(cvar) end
    run.thread = coroutine.create(body)
    for _, cvar in ipairs(CAPS) do
        local raw = run.raw[cvar]
        if raw ~= nil and raw ~= "0" then
            WriteTrial(cvar, "0")
            if NS.GetCVarValue(cvar) ~= "0" then run.capped = true end
        end
    end
    if held.vsync ~= nil then UpdateVSync() end
    -- Arrêtée pendant les écritures (changement venu d'ailleurs) : ne pas repartir.
    if run then driver:Show() end
    Refresh()
end

function NS.StartMeasure()
    lastFps, lastTaken = nil, nil
    Begin("measure", MeasureAll)
end

-- Après Appliquer : un relevé au même endroit. Le gain réel corrige l'estimation (measure.scale), et la
-- proposition suivante part de ce qui a été mesuré.
local function Verify()
    Wait(WARMUP_SECONDS)
    local ms = Sample()
    local measure = NS.db.measure
    local _, taken = CurrentTime(measure)
    if taken >= measure.ms * VERIFY_SHARE then
        local scale = (measure.ms - ms) / taken
        -- Presque aucun gain, ou plus lent qu'avant : l'endroit a changé (foule), l'estimation reste.
        if scale < 0.1 then return "unclear" end
        measure.scale = math.min(scale, 1.5)
    end
    lastFps = 1000 / ms
    return "verified"
end

function NS.ApplyMeasureProposal()
    if run or not NS.db.measure then return end
    local changes = NS.MeasureSelection().changes
    if #changes == 0 then return end
    if NS.CommitTyping then NS.CommitTyping() end
    NS.ApplyValues(changes)
    -- Oubliés une fois appliqués : ils ne reviendraient pas sur un réglage changé ensuite dans les options.
    if picks then picks, appliedPicks = {}, picks end
    lastReason, lastFps = "applied", nil
    lastTaken = select(2, CurrentTime(NS.db.measure))
    -- Ailleurs, ou en mouvement : appliqué sans vérification, l'estimation reste celle du lieu mesuré.
    if not Obstacle() and PlaceName() == NS.db.measure.place then Begin("verify", Verify) end
    Refresh()
end

-- Dernière fin, pour la fenêtre : raison, et images par seconde relevées après Appliquer.
function NS.MeasureEnd()
    if not run and lastTaken and select(2, CurrentTime(NS.db.measure)) ~= lastTaken then return end
    return lastReason, lastFps
end

driver:SetScript("OnUpdate", function(_, elapsed)
    if not run then return driver:Hide() end
    -- Caméra : l'orbite de Panorama et la molette n'ont pas d'événement.
    local zoomed = run.zoom and math.abs(GetCameraZoom() - run.zoom) > 0.5
    if zoomed or NS.CameraOrbiting and NS.CameraOrbiting() then return NS.StopMeasure("moved") end
    run.elapsed = run.elapsed + elapsed
    local thread = run.thread
    local ok, result = coroutine.resume(thread, elapsed)
    if not ok then
        NS.StopMeasure("error")
        geterrorhandler()(result)
    elseif run and coroutine.status(thread) == "dead" then
        NS.StopMeasure(result)
    end
end)

-- PLAYER_REGEN_DISABLED part juste avant le verrouillage du combat : les valeurs peuvent encore être rendues.
local STOP_EVENTS = {
    PLAYER_REGEN_DISABLED = "combat", PLAYER_STARTED_MOVING = "moved", PLAYER_STARTED_TURNING = "moved",
    PLAYER_STARTED_LOOKING = "moved", LOADING_SCREEN_ENABLED = "screen", PLAYER_LEAVING_WORLD = "screen",
    CINEMATIC_START = "screen", PLAY_MOVIE = "screen", DISPLAY_SIZE_CHANGED = "screen", GX_RESTARTED = "screen",
}
for event in pairs(STOP_EVENTS) do driver:RegisterEvent(event) end
driver:SetScript("OnEvent", function(_, event)
    if not run then return end
    -- Affichage reconfiguré par la synchro verticale que la mesure vient de couper.
    if (event == "DISPLAY_SIZE_CHANGED" or event == "GX_RESTARTED") and GetTime() < run.quietUntil then return end
    NS.StopMeasure(STOP_EVENTS[event])
end)

-- ---------------------------------------------------------------- Sauvegarde

-- Valeurs d'essai restées dans le jeu : rendues. À ADDON_LOADED puis, `final`, à la fin du chargement, le
-- client pouvant recharger des CVars entre les deux.
function NS.RestoreMeasure(db, final)
    held = db.measureHeld
    if final then
        -- Synchro verticale déjà réécrite à ADDON_LOADED comprise : la fenêtre, elle, n'a pas suivi.
        if WriteBack(held) then UpdateVSync() end
        StartRetries()
    else
        for cvar, raw in pairs(held) do TryWrite(cvar, raw) end
    end
end

local function PositiveNumber(value)
    return type(value) == "number" and value > 0 and value < math.huge
end

local STATES = { gain = true, none = true, unstable = true, refused = true }

local function ValidResult(cvar, result)
    local setting = settingsByCVar[cvar]
    if not (setting and VISIBLE[cvar] and type(result) == "table" and STATES[result.state]
            and type(result.from) == type(setting.default) and type(result.options) == "table") then return false end
    for _, option in ipairs(result.options) do
        if type(option) ~= "table" or type(option.value) ~= type(setting.default)
            or not (option.ms == 0 or PositiveNumber(option.ms)) or not PositiveNumber(option.steps) then return false end
    end
    return result.state ~= "gain" or #result.options > 0
end

function NS.LoadMeasure(db)
    local kept = {}
    for cvar, raw in pairs(type(db.measureHeld) == "table" and db.measureHeld or {}) do
        local setting = settingsByCVar[cvar]
        if type(raw) == "string" and (isCap[cvar] or setting) then
            if setting and setting.hardMin and (tonumber(raw) or 0) < setting.min then raw = tostring(setting.min) end
            kept[cvar] = raw
        end
    end
    db.measureHeld = kept
    local measure = db.measure
    if type(measure) ~= "table" or not PositiveNumber(measure.ms) or not PositiveNumber(measure.scale)
            or type(measure.place) ~= "string" or type(measure.results) ~= "table" then
        db.measure = nil
    else
        for cvar, result in pairs(measure.results) do
            if not ValidResult(cvar, result) then
                measure.results[cvar] = nil
            end
        end
        local known = false
        for _, target in ipairs(NS.MEASURE_TARGETS) do known = known or measure.target == target end
        if not known then measure.target = nil end
    end
    NS.RestoreMeasure(db)
end
