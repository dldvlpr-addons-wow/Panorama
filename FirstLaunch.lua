-- Choix guidé : ouvert au premier lancement (Panorama.lua, PLAYER_LOGIN), rouvrable depuis le menu
-- Options. Un préréglage graphique et un mode d'ambiance, appliqués par le bouton Appliquer.
-- Par défaut rien ne change : « Mes réglages » et le mode d'ambiance en cours, bouton Fermer. Fermer
-- la fenêtre n'écrit rien.
local _, NS = ...
local L = NS.L

local WIDTH, HEIGHT = 380, 236
local LABEL_X, MENU_X = 16, 150
local MODES = { { id = "off", label = "AMBIANCE_FIXED", tip = "MODE_FIXED_TIP" },
                { id = "daynight", label = "autoDayNight", tip = "MODE_DAYNIGHT_TIP" },
                { id = "auto", label = "AMBIANCE_AUTO", tip = "MODE_AUTO_TIP" } }
local PRESET_TIPS = { "PRESET_LOW_DESC", "PRESET_MEDIUM_DESC", "PRESET_HIGH_DESC", "PRESET_EXTRA_DESC" }

local window
-- modeChoice nil : mode pas choisi ici, celui en cours est montré et gardé, même changé ailleurs
-- pendant que la fenêtre est ouverte.
local presetChoice, modeChoice = 0, nil

local function CurrentMode()
    return NS.db.ambiance.enabled and "auto" or NS.db.filters.autoDayNight and "daynight" or "off"
end

-- Préréglage puis mode d'ambiance choisis : un seul pas d'annulation. NS.ApplyPreset pose le sien
-- avant d'écrire, mode d'ambiance encore inchangé ; sans préréglage, posé ici.
local function Apply()
    local modeChanged = modeChoice ~= nil and modeChoice ~= CurrentMode()
    if presetChoice == 0 and not modeChanged then
        window:Hide()
        return
    end
    NS.CommitTyping()
    if presetChoice > 0 then
        NS.ApplyPreset(presetChoice)
    elseif modeChanged then
        NS.Checkpoint()
    end
    if modeChanged then
        NS.db.ambiance.enabled = modeChoice == "auto"
        NS.db.filters.autoDayNight = modeChoice == "daynight"
    end
    NS.ApplyFilters()
    if NS.RefreshOptions then NS.RefreshOptions() end
    window:Hide()
end

-- Rien de choisi qui change : le bouton dit Fermer, pas Appliquer.
local function UpdateApply()
    local unchanged = presetChoice == 0 and (modeChoice or CurrentMode()) == CurrentMode()
    window.apply:SetText(unchanged and CLOSE or L.FIRST_LAUNCH_APPLY)
end

local function Label(text, y)
    local label = window:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetPoint("LEFT", window, "TOPLEFT", LABEL_X, y)
    label:SetWidth(MENU_X - LABEL_X - 8)
    label:SetJustifyH("LEFT")
    label:SetText(text)
end

local function Build()
    window = CreateFrame("Frame", "PanoramaFirstLaunchFrame", UIParent, "BasicFrameTemplate")
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    tinsert(UISpecialFrames, "PanoramaFirstLaunchFrame")
    window.TitleText:SetText(L.FIRST_LAUNCH_TITLE)

    local intro = window:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    intro:SetPoint("TOPLEFT", LABEL_X, -36)
    intro:SetPoint("TOPRIGHT", -LABEL_X, -36)
    intro:SetJustifyH("LEFT")
    intro:SetText(L.FIRST_LAUNCH_TEXT)

    Label(L.FIRST_LAUNCH_PRESET, -112)
    local preset = NS.CreateDropdown(window, WIDTH - MENU_X - LABEL_X)
    preset:SetPoint("LEFT", window, "TOPLEFT", MENU_X, -112)
    local function IsPreset(index) return presetChoice == index end
    local function SetPreset(index) presetChoice = index; UpdateApply() end
    preset:SetupMenu(function(_, root)
        root:CreateRadio(L.PRESET_MINE, IsPreset, SetPreset, 0)
        for index = 1, NS.BUILTIN_PRESETS do
            local radio = root:CreateRadio(NS.presets[index].label, IsPreset, SetPreset, index)
            if PRESET_TIPS[index] then NS.MenuTooltip(radio, NS.presets[index].label, L[PRESET_TIPS[index]]) end
        end
    end)
    window.preset = preset

    Label(L.FIRST_LAUNCH_AMBIANCE, -148)
    local mode = NS.CreateDropdown(window, WIDTH - MENU_X - LABEL_X)
    mode:SetPoint("LEFT", window, "TOPLEFT", MENU_X, -148)
    local function IsMode(id) return (modeChoice or CurrentMode()) == id end
    local function SetMode(id) modeChoice = id; UpdateApply() end
    mode:SetupMenu(function(_, root)
        for _, entry in ipairs(MODES) do
            NS.MenuTooltip(root:CreateRadio(L[entry.label], IsMode, SetMode, entry.id), L[entry.label], L[entry.tip])
        end
    end)
    window.mode = mode

    local apply = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    apply:SetSize(120, 24)
    apply:SetPoint("BOTTOMRIGHT", -16, 14)
    apply:SetScript("OnClick", Apply)
    window.apply = apply
end

-- Ouvre la fenêtre sur l'état actuel : « Mes réglages » et le mode d'ambiance en cours.
function NS.ShowFirstLaunch()
    if not window then Build() end
    presetChoice, modeChoice = 0, nil
    window.preset:GenerateMenu()
    window.mode:GenerateMenu()
    UpdateApply()
    window:Show()
end
