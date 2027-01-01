-- Compteur d'images par seconde à l'écran, hors de la fenêtre : l'effet d'un réglage se lit en jeu.
-- Coché dans le menu Options de la fenêtre. Glisser pour le déplacer. Affichage et position :
-- NS.db.fpsCounter (show, point, x, y). Caché avec l'interface (Alt+Z), comme UIParent.
local _, NS = ...
local L = NS.L

local INTERVAL = 0.5   -- secondes entre deux relevés

local POINTS = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
                 BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }

local counter

local function Build()
    counter = CreateFrame("Frame", nil, UIParent)
    counter:SetSize(70, 20)
    counter:SetFrameStrata("HIGH")
    counter:SetClampedToScreen(true)
    counter:SetMovable(true)
    counter:EnableMouse(true)
    counter:RegisterForDrag("LeftButton")
    -- Fond sombre et contour : lisible sur un ciel clair ou de la neige.
    local background = counter:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.4)
    local text = counter:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
    text:SetPoint("CENTER")
    counter:SetScript("OnDragStart", counter.StartMoving)
    counter:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, _, x, y = self:GetPoint()
        NS.db.fpsCounter.point, NS.db.fpsCounter.x, NS.db.fpsCounter.y = point, x, y
    end)
    counter:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.OPT_FPS_COUNTER, 1, 1, 1)
        GameTooltip:AddLine(L.FPS_COUNTER_DRAG, 1, 1, 1)
        GameTooltip:Show()
    end)
    counter:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- OnUpdate ne part pas compteur caché : rien n'est relu tant qu'il n'est pas affiché.
    local sinceRead = INTERVAL
    counter:SetScript("OnUpdate", function(_, elapsed)
        sinceRead = sinceRead + elapsed
        if sinceRead < INTERVAL then return end
        sinceRead = 0
        text:SetText(L.OPT_FPS:format(math.floor(GetFramerate() + 0.5)))
    end)
    local saved = NS.db.fpsCounter
    -- Position enregistrée illisible (fichier édité à la main) : en haut, au centre.
    if POINTS[saved.point] and type(saved.x) == "number" and type(saved.y) == "number" then
        counter:SetPoint(saved.point, UIParent, saved.point, saved.x, saved.y)
    else
        counter:SetPoint("TOP", UIParent, "TOP", 0, -10)
    end
end

-- Compteur montré ou caché selon NS.db.fpsCounter.show ; créé au premier affichage.
function NS.UpdateFpsCounter()
    if NS.db.fpsCounter.show and not counter then Build() end
    if counter then counter:SetShown(NS.db.fpsCounter.show) end
end
