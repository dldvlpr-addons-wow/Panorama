-- Bouton de minimap : logo Panorama par LibDBIcon, que les addons qui rangent les boutons de
-- minimap reconnaissent. Clic gauche : panneau. Clic droit : préréglages, annulation,
-- rétablissement, redémarrage du moteur. Position et masquage : NS.db.minimap (minimapPos, hide).
local addonName, NS = ...
local L = NS.L

-- Icône 32 px détourée en rond : le logo 256 px, sans mipmaps, crénelait à la taille du bouton.
local ICON = "Interface\\AddOns\\" .. addonName .. "\\Media\\minimap-icon"
local icon = LibStub("LibDBIcon-1.0")

local function ShowMenu(owner)
    NS.OpenContextMenu(owner, function(_, root)
        root:CreateTitle(L.OPT_PRESETS)
        for index, preset in ipairs(NS.presets) do
            root:CreateButton(preset.label, function() NS.CommitTyping() NS.ApplyPreset(index) end)
        end
        root:CreateDivider()
        if NS.CanUndo and NS.CanUndo() then
            root:CreateButton(L.OPT_UNDO, function() NS.CommitTyping() NS.Undo() end)
        end
        if NS.CanRedo and NS.CanRedo() then
            root:CreateButton(L.OPT_REDO, function() NS.CommitTyping() NS.Redo() end)
        end
        root:CreateButton(L.OPT_RESTART, NS.RestartGraphics)
    end)
end

function NS.UpdateMinimapButton()
    if not icon:IsRegistered(addonName) then return end
    NS.db.minimap.hide = not NS.db.minimap.show
    if NS.db.minimap.show then icon:Show(addonName) else icon:Hide(addonName) end
end

function NS.BuildMinimapButton()
    local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(addonName, {
        type = "launcher",
        icon = ICON,
        OnClick = function(frame, mouseButton)
            if mouseButton == "RightButton" then
                ShowMenu(frame)
            elseif NS.OpenOptions then
                NS.OpenOptions()
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("Panorama")
            tooltip:AddLine(L.MINIMAP_TIP_OPEN, 1, 1, 1)
            tooltip:AddLine(L.MINIMAP_TIP_MENU, 1, 1, 1)
            tooltip:AddLine(L.MINIMAP_TIP_DRAG, 1, 1, 1)
        end,
    })
    icon:Register(addonName, launcher, NS.db.minimap)
end

-- Libellés du raccourci (Bindings.xml) dans Options > Raccourcis : globales lues par le jeu,
-- posées à ADDON_LOADED (Panorama.lua, avant BuildOptions) pour suivre la langue choisie dans Panorama.
function NS.LabelBindings()
    BINDING_HEADER_PANORAMA = "Panorama"
    BINDING_NAME_PANORAMA_TOGGLE_FILTERS = L.BINDING_TOGGLE_FILTERS
    for _, action in ipairs(NS.CAMERA_BINDINGS) do
        _G["BINDING_NAME_PANORAMA_CAMERA_" .. action:upper()] = L["CAMERA_" .. action:upper()]
    end
end

-- Compartiment des addons (bouton de la minimap du jeu), déclaré dans Panorama.toc : globales
-- imposées par le jeu. Clic gauche : fenêtre ; clic droit : couper ou remettre les filtres.
function Panorama_OnAddonCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then
        NS.ToggleFilters()
    elseif NS.OpenOptions then
        NS.OpenOptions()
    end
end

function Panorama_OnAddonCompartmentEnter(_, frame)
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    GameTooltip:AddLine("Panorama")
    GameTooltip:AddLine(L.MINIMAP_TIP_OPEN, 1, 1, 1)
    GameTooltip:AddLine(L.COMPARTMENT_TIP_FILTERS, 1, 1, 1)
    GameTooltip:Show()
end

function Panorama_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
