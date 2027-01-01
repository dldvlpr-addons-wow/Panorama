-- Avis de version : chaque Panorama annonce sa version par message d'addon, en guilde et dans le
-- groupe, à la connexion et en rejoignant un groupe. Version reçue plus récente : une ligne dans le
-- chat, une fois par session. Plus ancienne : la nôtre envoyée à l'émetteur en chuchotement d'addon,
-- une fois par joueur, pour qu'il l'apprenne aussi. Égale (nos propres messages compris) : rien.
-- API vérifiées dans le source Forever 1.60.1.71091 (ChatInfoDocumentation.lua) ; débit, canaux et
-- forme de l'émetteur non relevés en jeu.
local addonName, NS = ...
local L = NS.L

local PREFIX = "Panorama"
-- Délai avant l'annonce : la guilde n'est pas encore connue à l'entrée dans le monde.
local LOGIN_DELAY_SECONDS = 10

-- "1.10.0" -> { 1, 10, 0, math.huge } ; bêta "1.10.0-beta2" -> { 1, 10, 0, 2 }, sous la 1.10.0.
-- Tout autre texte (version de développement, message mal formé) : nil.
local function Parse(version)
    version = tostring(version)
    if #version > 20 then return end   -- texte reçu d'un autre joueur : nombres démesurés refusés
    local major, minor, patch, rest = version:match("^(%d+)%.(%d+)%.(%d+)(.*)$")
    if not major then return end
    local beta = rest == "" and math.huge or tonumber(rest:match("^%-beta(%d+)$"))
    if beta then return { tonumber(major), tonumber(minor), tonumber(patch), beta } end
end

-- `a` plus récente que `b`.
local function IsNewer(a, b)
    for index = 1, 4 do
        if a[index] ~= b[index] then return a[index] > b[index] end
    end
    return false
end
NS.ParseVersion, NS.IsNewerVersion = Parse, IsNewer

-- Sans API, sans version lisible dans le toc (jeton de packager non remplacé) ou sans préfixe
-- enregistré (limite atteinte) : avis de version coupé sans message, le reste de l'addon marche.
local ownText = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
local own = ownText and Parse(ownText)
if not own or not (C_ChatInfo and C_ChatInfo.SendAddonMessage and C_ChatInfo.RegisterAddonMessagePrefix
                   and C_ChatInfo.IsAddonMessagePrefixRegistered) then return end
-- Résultat Success = 0 : un test `if not result` ne verrait pas un refus. Relu par IsAddonMessagePrefixRegistered.
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
if not C_ChatInfo.IsAddonMessagePrefixRegistered(PREFIX) then return end

local SUCCESS = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success or 0

-- true si le message est parti. Verrou du chat ou refus (débit, plus dans le groupe) : annonce
-- perdue sans suite, la prochaine connexion ou le prochain groupe la refait.
local function Send(chatType, target)
    if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return false end
    return C_ChatInfo.SendAddonMessage(PREFIX, ownText, chatType, target) == SUCCESS
end

local function AnnounceToGroup()
    -- Constante absente : IsInGroup(nil) vaudrait pour tout groupe et enverrait en INSTANCE_CHAT à tort.
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        Send("INSTANCE_CHAT")
    elseif IsInRaid() then
        Send("RAID")
    elseif IsInGroup() then
        Send("PARTY")
    end
end

local notified, answered = false, {}
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("GROUP_JOINED")
events:RegisterEvent("CHAT_MSG_ADDON")
events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        local isInitialLogin, isReloadingUi = ...
        if isInitialLogin or isReloadingUi then
            C_Timer.After(LOGIN_DELAY_SECONDS, function()
                if IsInGuild() then Send("GUILD") end
                AnnounceToGroup()
            end)
        end
    elseif event == "GROUP_JOINED" then
        AnnounceToGroup()
    elseif event == "CHAT_MSG_ADDON" then
        local prefix, text, _, sender = ...
        if prefix ~= PREFIX then return end
        -- Texte venu d'un autre joueur : seuls des chiffres et des points passent, rien d'autre n'est affiché.
        local theirs = Parse(text)
        if not theirs then return end
        if IsNewer(theirs, own) then
            if not notified then
                notified = true
                print(L.PREFIX .. L.MSG_NEWER_VERSION:format(text, ownText))
            end
        elseif IsNewer(own, theirs) and not answered[sender] then
            -- Marqué seulement si parti : un refus passager laisse la réponse au prochain message.
            answered[sender] = Send("WHISPER", sender)
        end
    end
end)
