-- Menus déroulants de Panorama, sans le système de menus de Blizzard (Blizzard_Menu).
-- WoW Forever, interface manette : un menu Blizzard ouvert par un addon pose les raccourcis de la
-- manette depuis du code contaminé, et le jeu affiche « Panorama has been blocked from an action
-- only available to the Blizzard UI ». La liste ci-dessous est faite de simples boutons, que la
-- navigation de la manette parcourt comme le reste de la fenêtre.
-- Le bouton garde le gabarit WowStyle1DropdownTemplate (aspect, survol, flèche) ; seules ses
-- méthodes d'ouverture sont remplacées. Les générateurs gardent l'API des menus Blizzard utilisée
-- par Panorama : CreateRadio, CreateCheckbox, CreateButton (sous-menu s'il a des enfants),
-- CreateTitle, CreateDivider, SetScrollMode, SetTooltip.
local _, NS = ...

local ROW_HEIGHT = 20
local MAX_HEIGHT = 320
local PADDING = 8
local SCROLLBAR_WIDTH = 22

local Description = {}
Description.__index = Description

local function NewDescription(kind, text)
    return setmetatable({ kind = kind, text = text, children = {} }, Description)
end

function Description:Add(kind, text)
    local child = NewDescription(kind, text)
    self.children[#self.children + 1] = child
    return child
end

function Description:CreateTitle(text) return self:Add("title", text) end
function Description:CreateDivider() return self:Add("divider") end

function Description:CreateButton(text, callback)
    local button = self:Add("button", text)
    button.callback = callback
    return button
end

function Description:CreateRadio(text, isSelected, setSelected, data)
    local radio = self:Add("radio", text)
    radio.isSelected, radio.callback, radio.data = isSelected, setSelected, data
    return radio
end

function Description:CreateCheckbox(text, isSelected, setSelected, data)
    local checkbox = self:Add("checkbox", text)
    checkbox.isSelected, checkbox.callback, checkbox.data = isSelected, setSelected, data
    return checkbox
end

-- Toute liste plus haute que MAX_HEIGHT défile : rien à régler par menu.
function Description:SetScrollMode() end

function Description:SetTooltip(tooltipFunc) self.tooltip = tooltipFunc end

function Description:IsSelected()
    return self.isSelected ~= nil and self.isSelected(self.data) and true or false
end

function NS.NewMenuRoot() return NewDescription("root") end

-- Texte du bouton : premier choix coché, sous-menus compris (zone choisie dans « Toutes les zones »).
function NS.MenuSelectionText(description)
    for _, child in ipairs(description.children) do
        if (child.kind == "radio" or child.kind == "checkbox") and child:IsSelected() then return child.text end
        local text = NS.MenuSelectionText(child)
        if text then return text end
    end
end

-- Liste ouverte : une seule à la fois, partagée par tous les menus.
local list, rows, owner, root, level

local function Close()
    if list then list:Hide() end
end

-- Fenêtre de plus haut niveau du bouton : la liste en est un enfant, et la manette la parcourt
-- avec le reste de cette fenêtre.
local function TopFrame(region)
    local frame = region
    while frame:GetParent() and frame:GetParent() ~= UIParent do frame = frame:GetParent() end
    return frame
end

local Render

local function ShowTooltip(row)
    local description = row.description
    if not (description and description.tooltip) then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    description.tooltip(GameTooltip, description)
    GameTooltip:Show()
end

local function OnRowClick(row)
    local description = row.description
    -- Ligne de retour (sa description est le niveau parent) ou sous-menu : niveau affiché changé.
    if row.back or #description.children > 0 then
        level = description
        return Render()
    end
    local menuOwner = owner
    if description.kind == "checkbox" then
        -- Case : la liste reste ouverte, comme un menu Blizzard.
        if description.callback then description.callback(description.data) end
        -- Le choix a pu fermer la liste (propriétaire caché).
        if owner then Render(true) end
    else
        Close()
        if description.callback then description.callback(description.data) end
    end
    if menuOwner and menuOwner.GenerateMenu then menuOwner:GenerateMenu() end
end

local function CreateRow()
    local row = CreateFrame("Button", nil, list.content)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("LEFT")
    row:SetPoint("RIGHT")
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    highlight:SetBlendMode("ADD")
    highlight:SetAllPoints()
    row.check = row:CreateTexture(nil, "ARTWORK")
    row.check:SetSize(16, 16)
    row.check:SetPoint("LEFT", 2, 0)
    row.arrow = row:CreateTexture(nil, "ARTWORK")
    row.arrow:SetSize(16, 16)
    row.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 20, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.divider = row:CreateTexture(nil, "ARTWORK")
    row.divider:SetTexture("Interface\\Common\\UI-TooltipDivider-Transparent")
    row.divider:SetHeight(8)
    row.divider:SetPoint("LEFT", 4, 0)
    row.divider:SetPoint("RIGHT", -4, 0)
    row:SetScript("OnClick", OnRowClick)
    row:SetScript("OnEnter", ShowTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

-- Une ligne par élément du niveau ouvert ; un sous-menu commence par une ligne de retour.
local function SetRow(index, description, back)
    local row = rows[index] or CreateRow()
    rows[index] = row
    row.description, row.back = description, back
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    row:SetPoint("RIGHT")
    local kind = description.kind
    local clickable = back or (kind ~= "title" and kind ~= "divider")
    row:SetEnabled(clickable)
    row.divider:SetShown(kind == "divider" and not back)
    row.text:SetShown(kind ~= "divider" or back)
    row.text:SetText(description.text or "")
    if kind == "title" and not back then
        row.text:SetFontObject("GameFontNormalSmall")
    else
        row.text:SetFontObject("GameFontHighlightSmall")
    end
    local checkable = not back and (kind == "radio" or kind == "checkbox")
    row.check:SetShown(checkable)
    if checkable then
        row.check:SetTexture(kind == "radio" and "Interface\\Buttons\\UI-RadioButton"
            or "Interface\\Buttons\\UI-CheckBox-Up")
        if kind == "radio" then
            -- UI-RadioButton : 4 états côte à côte, coché = 2e quart.
            local left = description:IsSelected() and 0.25 or 0
            row.check:SetTexCoord(left, left + 0.25, 0, 1)
        else
            row.check:SetTexture(description:IsSelected() and "Interface\\Buttons\\UI-CheckBox-Check"
                or "Interface\\Buttons\\UI-CheckBox-Up")
            row.check:SetTexCoord(0, 1, 0, 1)
        end
    end
    local submenu = not back and #description.children > 0
    row.arrow:ClearAllPoints()
    row.arrow:SetShown(submenu or back)
    if back then
        row.arrow:SetPoint("LEFT", 2, 0)
        row.arrow:SetTexCoord(1, 0, 0, 1)   -- flèche vers la gauche
    else
        row.arrow:SetPoint("RIGHT", -2, 0)
        row.arrow:SetTexCoord(0, 1, 0, 1)
    end
    row:Show()
    return row
end

-- `keepScroll` : même niveau redessiné, défilement gardé. Sinon retour en haut de la liste.
function Render(keepScroll)
    local count, width = 0, 0
    if level ~= root then
        count = count + 1
        local row = SetRow(count, level.parent, true)
        row.text:SetText(level.text or "")
        width = math.max(width, row.text:GetStringWidth())
    end
    for _, child in ipairs(level.children) do
        child.parent = level
        count = count + 1
        width = math.max(width, SetRow(count, child, false).text:GetStringWidth())
    end
    for index = count + 1, #rows do rows[index]:Hide() end
    local height = count * ROW_HEIGHT
    local scrolls = height > MAX_HEIGHT
    width = math.max(owner:GetWidth() - 2 * PADDING, width + 44) + (scrolls and SCROLLBAR_WIDTH or 0)
    list.content:SetSize(width - (scrolls and SCROLLBAR_WIDTH or 0), height)
    list:SetSize(width + 2 * PADDING, math.min(height, MAX_HEIGHT) + 2 * PADDING)
    list.scroll:SetPoint("BOTTOMRIGHT", -PADDING - (scrolls and SCROLLBAR_WIDTH or 0), PADDING)
    list.scroll:SetVerticalScroll(keepScroll
        and math.min(list.scroll:GetVerticalScroll(), math.max(0, height - MAX_HEIGHT)) or 0)
end

local function CreateList()
    list = CreateFrame("Frame", nil, UIParent, "TooltipBackdropTemplate")
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    list:Hide()
    local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PADDING, -PADDING)
    scroll.scrollBarHideable = true
    list.scroll = scroll
    list.content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(list.content)
    rows = {}
    -- Clic hors de la liste et de son bouton : fermée, comme un menu Blizzard.
    list:SetScript("OnEvent", function()
        if not list:IsMouseOver() and not (owner and owner:IsMouseOver()) then Close() end
    end)
    list:SetScript("OnShow", function() list:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    -- Échap ferme la liste seule, pas la fenêtre (UISpecialFrames). Clavier relâché aux autres
    -- touches ; SetPropagateKeyboardInput est interdit en combat : Échap ferme alors aussi la fenêtre.
    list:SetScript("OnKeyDown", function(_, key)
        if InCombatLockdown() then return end
        list:SetPropagateKeyboardInput(key ~= "ESCAPE")
        if key == "ESCAPE" then Close() end
    end)
    list:SetScript("OnHide", function()
        -- Aussi appelé quand un ancêtre se cache : la liste est cachée pour de bon, sans propriétaire.
        list:Hide()
        list:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        GameTooltip:Hide()
        local closed = owner
        owner = nil
        if closed and closed.OnButtonStateChanged then closed:OnButtonStateChanged() end
    end)
end

local function Open(menuOwner, description, parent, point, relativePoint)
    if not list then CreateList() end
    Close()
    owner, root, level = menuOwner, description, description
    list:SetParent(parent)
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:ClearAllPoints()
    list:SetPoint(point, menuOwner, relativePoint, 0, -2)
    Render()
    -- Hors combat : touches relâchées au jeu dès l'ouverture, Échap seul retenu (OnKeyDown). Sinon un
    -- combat commencé avant la première touche laisserait la liste avaler le clavier.
    if InCombatLockdown() then
        list:EnableKeyboard(false)
    else
        list:SetPropagateKeyboardInput(true)
        list:EnableKeyboard(true)
    end
    list:Show()
    if menuOwner.OnButtonStateChanged then menuOwner:OnButtonStateChanged() end
end

-- Menu déroulant : gabarit Blizzard pour l'aspect, liste de Panorama pour le contenu.
function NS.CreateDropdown(parent, width)
    local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dropdown:SetWidth(width)
    local generator
    function dropdown:SetupMenu(menuGenerator)
        generator = menuGenerator
        if self:IsShown() then self:GenerateMenu() end
    end
    -- Relu à chaque affichage, ouverture et choix : le texte suit l'état du jeu.
    function dropdown:GenerateMenu()
        if not generator then return end
        local description = NS.NewMenuRoot()
        generator(self, description)
        self.menuDescription = description
        if not self.disableSelectionText then
            self:SetText(NS.MenuSelectionText(description) or self:GetDefaultText())
        end
        -- Menu ouvert (changement de zone, CVar modifiée) : liste redessinée, comme un menu Blizzard.
        if self:IsMenuOpen() then
            -- Sous-menu ouvert retrouvé par ses textes dans la nouvelle description ; disparu : son parent.
            local path, step = {}, level
            while step and step ~= root do
                tinsert(path, 1, step.text)
                step = step.parent
            end
            root, level = description, description
            local depth = 0
            for _, text in ipairs(path) do
                local opened
                for _, child in ipairs(level.children) do
                    if child.text == text and #child.children > 0 then opened = child break end
                end
                if not opened then break end
                opened.parent = level
                level, depth = opened, depth + 1
            end
            Render(depth == #path)
        end
        return description
    end
    function dropdown:IsMenuOpen() return list ~= nil and list:IsShown() and owner == self end
    function dropdown:OpenMenu()
        if not self:IsEnabled() or self:IsMenuOpen() then return end
        local description = self:GenerateMenu()
        if description then Open(self, description, TopFrame(self), "TOPLEFT", "BOTTOMLEFT") end
    end
    function dropdown:CloseMenu()
        if self:IsMenuOpen() then Close() end
    end
    dropdown:HookScript("OnHide", dropdown.CloseMenu)
    return dropdown
end

-- Menu au clic droit (bouton de minimap), ouvert sous le bouton.
local hooked = {}   -- [propriétaire] : sa disparition ferme déjà le menu
function NS.OpenContextMenu(menuOwner, generator)
    if not hooked[menuOwner] then
        hooked[menuOwner] = true
        menuOwner:HookScript("OnHide", function()
            if owner == menuOwner then Close() end
        end)
    end
    local description = NS.NewMenuRoot()
    generator(menuOwner, description)
    Open(menuOwner, description, UIParent, "TOPRIGHT", "BOTTOMLEFT")
end
