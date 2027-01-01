-- Mouvement de caméra continu (onglet Caméra, raccourcis, /pano orbit|stop|hideplayer) : rotation,
-- inclinaison, zoom, orbite, personnage masqué. Rien n'est écrit dans les CVars de Panorama.
-- Réglages : NS.db.camera (vitesses en pourcentage, options de l'orbite, playerHidden).
local _, NS = ...

-- Une direction par sens et par axe ; un seul sens à la fois sur un axe.
local DIRECTIONS = {
    left = { axis = "rotate", start = "MoveViewLeftStart", stop = "MoveViewLeftStop" },
    right = { axis = "rotate", start = "MoveViewRightStart", stop = "MoveViewRightStop" },
    up = { axis = "pitch", start = "MoveViewUpStart", stop = "MoveViewUpStop" },
    down = { axis = "pitch", start = "MoveViewDownStart", stop = "MoveViewDownStop" },
    zoomIn = { axis = "zoom", start = "MoveViewInStart", stop = "MoveViewInStop" },
    zoomOut = { axis = "zoom", start = "MoveViewOutStart", stop = "MoveViewOutStop" },
}
NS.cameraDirections = DIRECTIONS
-- Actions des raccourcis (Bindings.xml, PANORAMA_CAMERA_<ACTION>), dans l'ordre d'Options > Raccourcis.
NS.CAMERA_BINDINGS = { "left", "right", "up", "down", "zoomIn", "zoomOut", "orbit", "stop", "hidePlayer", "window" }
-- Vitesse en pourcentage (0,1 à 100), passée au jeu divisée par 100. Défauts lents : orbite de cinéma.
NS.cameraSpeeds = {
    { key = "rotateSpeed", axis = "rotate", min = 0.1, max = 100, step = 0.1, default = 3 },
    { key = "pitchSpeed", axis = "pitch", min = 0.1, max = 100, step = 0.1, default = 1 },
    { key = "zoomSpeed", axis = "zoom", min = 0.1, max = 100, step = 0.1, default = 1 },
}
local SPEED_KEY = { rotate = "rotateSpeed", pitch = "pitchSpeed", zoom = "zoomSpeed" }

local moving = {}   -- axe -> direction en cours
local orbiting = false

local function Changed()
    if NS.UpdateCameraBlock then NS.UpdateCameraBlock() end
end

-- Les deux sens de l'axe sont coupés, suivis ou non : un mouvement lancé avant un /reload ou par un
-- autre addon s'arrête aussi.
local function StopAxis(axis)
    for _, direction in pairs(DIRECTIONS) do
        if direction.axis == axis then _G[direction.stop]() end
    end
    moving[axis] = nil
end

local function StartDirection(direction)
    local axis = DIRECTIONS[direction].axis
    StopAxis(axis)
    _G[DIRECTIONS[direction].start](NS.db.camera[SPEED_KEY[axis]] / 100)
    moving[axis] = direction
end

function NS.LoadCamera(db)
    if type(db.camera) ~= "table" then db.camera = {} end
    local camera = db.camera
    for _, speed in ipairs(NS.cameraSpeeds) do
        local value = camera[speed.key]
        if type(value) ~= "number" or value < speed.min or value > speed.max then camera[speed.key] = speed.default end
    end
    if camera.orbitDirection ~= "left" and camera.orbitDirection ~= "right" then camera.orbitDirection = "left" end
    if type(camera.orbitPitch) ~= "boolean" then camera.orbitPitch = true end
    if type(camera.orbitZoom) ~= "boolean" then camera.orbitZoom = true end
    if type(camera.playerHidden) ~= "boolean" then camera.playerHidden = false end
end

function NS.CameraMoving(direction) return moving[DIRECTIONS[direction].axis] == direction end
function NS.CameraOrbiting() return orbiting end
function NS.PlayerHidden() return NS.db.camera.playerHidden end

-- Même direction rappelée : l'axe s'arrête. Autre sens : il repart dans ce sens.
function NS.CameraMove(direction)
    if NS.CameraMoving(direction) then StopAxis(DIRECTIONS[direction].axis) else StartDirection(direction) end
    orbiting = false
    Changed()
end

function NS.CameraStopAll()
    for axis in pairs(SPEED_KEY) do StopAxis(axis) end
    orbiting = false
    Changed()
end

-- Orbite : rotation dans le sens choisi, plus inclinaison vers le haut et zoom arrière si cochés,
-- aux vitesses réglées. Rappelée en cours : tout s'arrête.
function NS.CameraToggleOrbit()
    if orbiting then return NS.CameraStopAll() end
    NS.CameraStopAll()
    local camera = NS.db.camera
    StartDirection(camera.orbitDirection)
    if camera.orbitPitch then StartDirection("up") end
    if camera.orbitZoom then StartDirection("zoomOut") end
    orbiting = true
    Changed()
end

-- Changée en plein mouvement : l'axe repart tout de suite à la nouvelle vitesse, l'orbite avec son
-- nouveau réglage.
local function WriteOption(key, value)
    NS.db.camera[key] = value
    for axis, speedKey in pairs(SPEED_KEY) do
        if speedKey == key then
            if moving[axis] then StartDirection(moving[axis]) end
            return
        end
    end
    if orbiting then
        orbiting = false
        NS.CameraToggleOrbit()
    end
end

-- Vitesse ou réglage d'orbite choisi par le joueur : un pas d'historique.
function NS.SetCameraOption(key, value)
    if NS.db.camera[key] == value then return Changed() end
    NS.Checkpoint()
    WriteOption(key, value)
    Changed()
    if NS.RefreshOptions then NS.RefreshOptions() end   -- bouton Annuler
end

-- Annuler, Rétablir : seules les options différentes sont réécrites, un mouvement en cours continue.
-- `camera` vient de l'historique, sans playerHidden : le personnage masqué le reste.
function NS.RestoreCamera(camera)
    for key, value in pairs(camera) do
        if NS.db.camera[key] ~= value then WriteOption(key, value) end
    end
    Changed()
end

-- showPlayer est une commande console, pas une CVar : son état n'est pas relisible, Panorama le suit.
local function ShowPlayer(shown) ConsoleExec("showPlayer " .. (shown and "1" or "0")) end

function NS.TogglePlayerHidden()
    NS.db.camera.playerHidden = not NS.db.camera.playerHidden
    ShowPlayer(not NS.db.camera.playerHidden)
    Changed()
end

-- Global appelée par Bindings.xml.
function Panorama_Camera(action)
    if DIRECTIONS[action] then
        NS.CameraMove(action)
    elseif action == "orbit" then
        NS.CameraToggleOrbit()
    elseif action == "stop" then
        NS.CameraStopAll()
    elseif action == "hidePlayer" then
        NS.TogglePlayerHidden()
    elseif action == "window" and NS.ToggleCameraWindow then
        NS.ToggleCameraWindow()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event)
    if not NS.db then return end
    if event == "PLAYER_REGEN_DISABLED" then
        NS.CameraStopAll()
    elseif event == "PLAYER_LOGOUT" then
        NS.CameraStopAll()
        -- Personnage remontré en partant : il ne reste pas invisible à la prochaine session.
        if NS.db.camera.playerHidden then ShowPlayer(true) end
        NS.db.camera.playerHidden = false
    elseif NS.db.camera.playerHidden then
        -- Session précédente coupée sans déconnexion (plantage) : personnage remontré.
        ShowPlayer(true)
        NS.db.camera.playerHidden = false
    end
end)
