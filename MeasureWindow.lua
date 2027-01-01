-- Fenêtre « Mesurer mon PC » (moteur : Measure.lua) : lancer ou arrêter la mesure, IPS de chaque valeur
-- des réglages qui en font gagner, objectif d'images par seconde, baisses proposées ou choisies. Ouverte par le menu Options ou /pano measure.
local _, NS = ...
local L = NS.L

local WIDTH, HEIGHT, MARGIN = 500, 540, 16
local LIST_WIDTH = WIDTH - MARGIN - 38
local FPS_WIDTH, RIGHT_WIDTH, ROW_HEIGHT, INDENT = 80, 150, 20, 14
local HELP = 0.82
local GOLD = "|cffffd100%s|r"

local window
local rows = {}

local function Fps(gain)
    return L.MEASURE_GAIN:format(gain < 9.95 and ("%.1f"):format(gain) or ("%d"):format(gain + 0.5))
end

-- Option qui gagne le plus : la valeur la plus basse mesurée.
local function BestOption(result)
    local best
    for _, option in ipairs(result.options) do
        if not best or option.ms > best.ms then best = option end
    end
    return best
end

-- Gain mesuré sur ce PC, pour l'infobulle du réglage dans la fenêtre d'options ; nil : pas mesuré.
function NS.MeasuredGain(setting)
    local measure = NS.db.measure
    local result = measure and setting.cvar and measure.results[setting.cvar]
    if not result or result.state == "unstable" or result.state == "refused" then return end
    local best = BestOption(result)
    if not best or best.ms == 0 then return L.MEASURE_TIP_NONE:format(measure.place) end
    return L.MEASURE_TIP_GAIN:format(measure.place, Fps(NS.MeasureGainFps(best)), NS.FormatValue(setting, best.value))
end

-- Largeur sur le texte localisé, comme les boutons de la fenêtre d'options.
local function FitButton(button, minWidth)
    button:SetWidth(math.max(minWidth, button:GetFontString():GetStringWidth() + 24))
end

local function CreateButton(onClick)
    local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    button:SetHeight(24)
    button:SetScript("OnClick", onClick)
    return button
end

local function CreateText(parent, font, justify)
    local text = parent:CreateFontString(nil, "ARTWORK", font)
    text:SetJustifyH(justify or "LEFT")
    return text
end

-- Une ligne de la liste : titre d'un réglage (`value` nil), ou une de ses valeurs, cliquable.
local function CreateRow(index)
    local row = CreateFrame("Button", nil, window.content)
    row:SetSize(LIST_WIDTH, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    row.right = CreateText(row, "GameFontHighlightSmall", "RIGHT")
    row.right:SetPoint("RIGHT", -4, 0)
    row.fps = CreateText(row, "GameFontHighlightSmall", "RIGHT")
    row.fps:SetPoint("RIGHT", -RIGHT_WIDTH - 8, 0)
    row.fps:SetWidth(FPS_WIDTH)
    row.title = CreateText(row, "GameFontNormalSmall")
    row.title:SetPoint("LEFT")
    row.title:SetPoint("RIGHT", row.right, "LEFT", -8, 0)
    row.check = row:CreateTexture(nil, "ARTWORK")
    row.check:SetTexture("Interface\\Buttons\\UI-RadioButton")
    row.check:SetSize(14, 14)
    row.check:SetPoint("LEFT", INDENT, 0)
    row.label = CreateText(row, "GameFontHighlightSmall")
    row.label:SetPoint("LEFT", row.check, "RIGHT", 6, 0)
    row.label:SetPoint("RIGHT", row.fps, "LEFT", -8, 0)
    for _, text in ipairs({ row.title, row.label, row.fps, row.right }) do text:SetWordWrap(false) end
    row.hover = row:CreateTexture(nil, "HIGHLIGHT")
    row.hover:SetColorTexture(1, 1, 1, 0.06)
    row.hover:SetAllPoints()
    row:SetScript("OnClick", function(self)
        if self.value ~= nil then NS.PickMeasure(self.setting, self.value) end
    end)
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.setting.label, 1, 1, 1, 1, true)
        GameTooltip:AddLine(L.MEASURE_FROM:format(NS.FormatValue(self.setting, self.result.from)), HELP, HELP, HELP, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[index] = row
    return row
end

local function NextRow(index, entry, value)
    local row = rows[index] or CreateRow(index)
    row.setting, row.result, row.value = entry.setting, entry.result, value
    local isValue = value ~= nil
    row.title:SetShown(not isValue)
    for _, part in ipairs({ row.check, row.label, row.fps, row.hover }) do part:SetShown(isValue) end
    row:Show()
    return row
end

-- Réglages qui font gagner des IPS, plus grand gain d'abord ; les autres ne sont pas listés. Sous chacun, ses
-- valeurs qui en font gagner, de la plus basse à la plus haute, puis celle du joueur pendant la mesure.
local function FillList(measure, selection)
    local selected, list = {}, {}
    for _, change in ipairs(selection and selection.changes or {}) do selected[change.setting] = change.value end
    for order, setting in ipairs(NS.settings) do
        local result = measure and setting.cvar and measure.results[setting.cvar]
        local best = result and BestOption(result)
        if best and best.ms > 0 then
            list[#list + 1] = { setting = setting, result = result, ms = best.ms, order = order }
        end
    end
    table.sort(list, function(a, b)
        if a.ms ~= b.ms then return a.ms > b.ms end
        return a.order < b.order
    end)
    local count = 0
    for _, entry in ipairs(list) do
        local setting, result = entry.setting, entry.result
        local current, chosen = NS.db.values[setting.cvar], selected[setting]
        local changeable = NS.MeasureChangeable(setting)
        count = count + 1
        local title = NextRow(count, entry)
        title.title:SetText(setting.label)
        if chosen ~= nil then
            title.right:SetText(GOLD:format(L.MEASURE_CHANGE:format(NS.FormatValue(setting, current),
                NS.FormatValue(setting, chosen))))
        else
            title.right:SetText(changeable and "" or L.DIAG_HELD)
        end
        title.right:SetTextColor(0.5, 0.5, 0.5)
        if chosen == nil then chosen = current end
        local options = { { value = result.from, ms = 0, steps = 0 } }
        for _, option in ipairs(result.options) do
            -- Sans gain : listée seulement si c'est la valeur actuelle ou choisie, sinon aucune ne serait cochée.
            if option.ms > 0 or NS.SameValue(setting, option.value, current)
                    or NS.SameValue(setting, option.value, chosen) then
                options[#options + 1] = option
            end
        end
        table.sort(options, function(a, b) return a.steps > b.steps end)
        for _, option in ipairs(options) do
            count = count + 1
            local row = NextRow(count, entry, option.value)
            -- UI-RadioButton : 4 états côte à côte, coché = 2e quart.
            local left = NS.SameValue(setting, option.value, chosen) and 0.25 or 0
            row.check:SetTexCoord(left, left + 0.25, 0, 1)
            row.label:SetText(NS.FormatValue(setting, option.value))
            -- Tenue par le lieu : grisée, le clic ne fait rien.
            local label = changeable and 1 or 0.5
            row.label:SetTextColor(label, label, label)
            row.hover:SetShown(changeable)
            row.fps:SetText(L.OPT_FPS:format(1000 / measure.ms + NS.MeasureGainFps(option) + 0.5))
            row.right:SetText(option.ms > 0 and Fps(NS.MeasureGainFps(option)) or "")
            row.right:SetTextColor(1, 1, 1)
        end
    end
    for index = count + 1, #rows do rows[index]:Hide() end
    window.content:SetHeight(math.max(count * ROW_HEIGHT, 10))
    return #list > 0
end

-- Ligne d'état : mesure en cours, ou dernière fin et dernier relevé ; avertissements en or dessous.
local function StatusText(measure)
    local run = NS.MeasureRunning()
    local capped
    local text
    if run then
        capped = run.capped
        if run.kind == "verify" then
            text = L.MEASURE_VERIFYING
        elseif run.setting then
            text = L.MEASURE_PROGRESS:format(run.index, run.total, run.setting.label)
        else
            text = L.MEASURE_CALIBRATE
        end
    else
        local reason, fps = NS.MeasureEnd()
        if next(NS.db.measureHeld) ~= nil then
            text = L.MEASURE_END_WAIT
        elseif fps then
            text = L.MEASURE_END_VERIFIED:format(fps + 0.5)
        elseif reason and reason ~= "verified" then
            text = L["MEASURE_END_" .. reason:upper()]
        elseif measure then
            text = L.MEASURE_LAST:format(measure.place, 1000 / measure.ms + 0.5)
        else
            text = L.MEASURE_EMPTY
        end
        capped = measure and measure.capped
    end
    if capped then text = text .. "\n" .. GOLD:format(L.MEASURE_CAPPED) end
    if not run and measure and measure.cpu then text = text .. "\n" .. GOLD:format(L.MEASURE_CPU) end
    return text
end

local function EstimateText(measure, selection, hasGain)
    if not measure then return "" end
    if selection.state == "reached" then return L.MEASURE_REACHED:format(selection.fps + 0.5) end
    if #selection.changes > 0 then
        return L[selection.state == "short" and "MEASURE_SHORT" or "MEASURE_OK"]:format(selection.fps + 0.5)
    end
    if selection.state == "picked" then return "" end
    -- Gain tenu par le lieu, ou réglage non mesuré : « tout est pris » ou « aucun gain » serait faux.
    for _, setting in ipairs(NS.settings) do
        local result = setting.cvar and measure.results[setting.cvar]
        if result and result.state == "gain" and not NS.MeasureChangeable(setting) then return "" end
        if result and result.state == "unstable" and not hasGain then return L.MEASURE_END_UNSTABLE end
    end
    return hasGain and L.MEASURE_NOTHING_LEFT or L.MEASURE_NO_GAIN
end

function NS.RefreshMeasure()
    if not window or not window:IsShown() then return end
    local run, measure = NS.MeasureRunning(), NS.db.measure
    -- Pendant la mesure : gains au fur et à mesure, proposition à la fin.
    local selection = measure and not run and NS.MeasureSelection() or nil
    window.start:SetText(run and L.MEASURE_STOP or L.MEASURE_START)
    FitButton(window.start, 140)
    window.status:SetText(StatusText(measure))
    local hasGain = FillList(measure, selection)
    window.hint:SetShown(selection ~= nil and hasGain)
    window.estimate:SetText(run and "" or EstimateText(measure, selection, hasGain))
    window.target:SetEnabled(measure ~= nil and not run)
    window.target:GenerateMenu()
    window.apply:SetEnabled(selection ~= nil and #selection.changes > 0)
    window.undo:SetEnabled(not run and NS.CanUndo())
end

local function Build()
    window = CreateFrame("Frame", "PanoramaMeasureFrame", UIParent, "BasicFrameTemplate")
    window:Hide()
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
    tinsert(UISpecialFrames, "PanoramaMeasureFrame")
    window.TitleText:SetText(L.MEASURE_TITLE)

    local intro = CreateText(window, "GameFontHighlight")
    intro:SetPoint("TOPLEFT", MARGIN, -36)
    intro:SetPoint("TOPRIGHT", -MARGIN, -36)
    intro:SetText(L.MEASURE_INTRO)

    window.start = CreateButton(function()
        if NS.MeasureRunning() then NS.StopMeasure("stopped") else NS.StartMeasure() end
    end)
    window.start:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -10)
    window.status = CreateText(window, "GameFontHighlightSmall")
    window.status:SetPoint("TOPLEFT", window.start, "BOTTOMLEFT", 0, -8)
    window.status:SetWidth(WIDTH - 2 * MARGIN)

    window.hint = CreateText(window, "GameFontNormalSmall")
    window.hint:SetPoint("TOPLEFT", window.status, "BOTTOMLEFT", 0, -10)
    window.hint:SetWidth(WIDTH - 2 * MARGIN)
    window.hint:SetText(L.MEASURE_PICK)

    window.apply = CreateButton(function() NS.ApplyMeasureProposal() end)
    window.apply:SetPoint("BOTTOMRIGHT", -MARGIN, 14)
    window.apply:SetText(L.MEASURE_APPLY)
    FitButton(window.apply, 120)
    window.undo = CreateButton(function() NS.CommitTyping() NS.UndoMeasure() end)
    window.undo:SetPoint("BOTTOMLEFT", MARGIN, 14)
    window.undo:SetText(L.OPT_UNDO)
    FitButton(window.undo, 90)

    local label = CreateText(window, "GameFontNormal")
    label:SetPoint("LEFT", window, "BOTTOMLEFT", MARGIN, 60)
    label:SetText(L.MEASURE_TARGET)
    local target = NS.CreateDropdown(window, 120)
    target:SetPoint("LEFT", label, "RIGHT", 10, 0)
    local function IsTarget(fps) return NS.db.measure ~= nil and NS.MeasureTarget() == fps end
    target:SetupMenu(function(_, root)
        for _, fps in ipairs(NS.MEASURE_TARGETS) do
            root:CreateRadio(L.OPT_FPS:format(fps), IsTarget, NS.SetMeasureTarget, fps)
        end
    end)
    window.target = target

    window.estimate = CreateText(window, "GameFontHighlight")
    window.estimate:SetPoint("BOTTOMLEFT", MARGIN, 82)
    window.estimate:SetWidth(WIDTH - 2 * MARGIN)

    local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll.scrollBarHideable = true
    scroll:SetPoint("TOPLEFT", window.hint, "BOTTOMLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -38, 126)
    window.content = CreateFrame("Frame", nil, scroll)
    window.content:SetSize(LIST_WIDTH, 10)
    scroll:SetScrollChild(window.content)

    window:SetScript("OnShow", function() NS.RefreshMeasure() end)
    -- Fermée par le joueur : rien ne doit tourner sans être vu. Interface masquée (Alt+Z) : IsShown reste
    -- vrai et la mesure continue.
    window:SetScript("OnHide", function(self)
        if not self:IsShown() then NS.StopMeasure("stopped") end
    end)
end

function NS.ToggleMeasureWindow()
    if not window then Build() end
    window:SetShown(not window:IsShown())
end
