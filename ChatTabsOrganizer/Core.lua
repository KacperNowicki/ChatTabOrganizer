local ADDON_NAME, addon = ...

local DISPLAY_NAME = "Chat Tabs Organizer"
local COMMAND = "/ctabs"
local DB_VERSION = 8
local MAX_TABS = 10
local LOGIN_APPLY_DELAY = 2
local CHANNEL_REFRESH_DELAY = 1.5
local MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"

addon.DISPLAY_NAME = DISPLAY_NAME
addon.COMMAND = COMMAND
addon.MAX_TABS = MAX_TABS
addon.MEDIA = MEDIA

---------------------------------------------------------------------------
-- Catalogue
---------------------------------------------------------------------------

addon.FONT_OPTIONS = {
    { key = "default", label = "Friz Quadrata", file = "Fonts\\FRIZQT__.TTF", builtin = true },
    { key = "arialn", label = "Arial Narrow", file = "Fonts\\ARIALN.TTF", builtin = true },
    { key = "morpheus", label = "Morpheus", file = "Fonts\\MORPHEUS.TTF", builtin = true },
    { key = "skurri", label = "Skurri", file = "Fonts\\SKURRI.TTF", builtin = true },
    { key = "inter", label = "Inter", file = MEDIA .. "Fonts\\Inter-Regular.ttf" },
    { key = "nunito", label = "Nunito", file = MEDIA .. "Fonts\\Nunito-Regular.ttf" },
    { key = "exo2", label = "Exo 2", file = MEDIA .. "Fonts\\Exo2-Regular.ttf" },
    { key = "alegreya", label = "Alegreya", file = MEDIA .. "Fonts\\Alegreya-Regular.ttf" },
    { key = "cinzel", label = "Cinzel", file = MEDIA .. "Fonts\\Cinzel-Regular.ttf" },
    { key = "jetbrains", label = "JetBrains Mono", file = MEDIA .. "Fonts\\JetBrainsMono-Regular.ttf" },
    { key = "dancing", label = "Dancing Script", file = MEDIA .. "Fonts\\DancingScript-Regular.ttf" },
}

addon.MESSAGE_GROUPS = { "Nearby", "Guild", "Group", "Whispers", "Loot", "Other" }

-- Each entry maps one chip in the tab editor to ChatTypeGroup keys.
-- colorType is the ChatTypeInfo key used for the chip's dot.
addon.MESSAGE_TYPES = {
    { key = "say", group = "Nearby", label = "Say", groups = { "SAY" }, colorType = "SAY" },
    { key = "yell", group = "Nearby", label = "Yell", groups = { "YELL" }, colorType = "YELL" },
    { key = "emote", group = "Nearby", label = "Emote", groups = { "EMOTE" }, colorType = "EMOTE" },
    { key = "guild", group = "Guild", label = "Guild Chat", groups = { "GUILD" }, colorType = "GUILD" },
    { key = "officer", group = "Guild", label = "Officer Chat", groups = { "OFFICER" }, colorType = "OFFICER" },
    { key = "guildAnnounce", group = "Guild", label = "Guild Announce", groups = { "GUILD_ACHIEVEMENT" }, colorType = "GUILD_ACHIEVEMENT" },
    { key = "guildDiscord", group = "Guild", label = "Guild Discord", groups = { "GUILD_DISCORD" }, colorType = "GUILD_DISCORD" },
    { key = "party", group = "Group", label = "Party", groups = { "PARTY", "PARTY_LEADER" }, colorType = "PARTY" },
    { key = "raid", group = "Group", label = "Raid", groups = { "RAID", "RAID_LEADER" }, colorType = "RAID" },
    { key = "raidWarning", group = "Group", label = "Raid Warning", groups = { "RAID_WARNING" }, colorType = "RAID_WARNING" },
    { key = "instance", group = "Group", label = "Instance", groups = { "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" }, colorType = "INSTANCE_CHAT" },
    { key = "whisper", group = "Whispers", label = "Whisper", groups = { "WHISPER" }, colorType = "WHISPER" },
    { key = "bnWhisper", group = "Whispers", label = "Battle.net Whisper", groups = { "BN_WHISPER" }, colorType = "BN_WHISPER" },
    { key = "itemLoot", group = "Loot", label = "Item Loot", groups = { "LOOT" }, colorType = "LOOT" },
    { key = "moneyLoot", group = "Loot", label = "Money Loot", groups = { "MONEY" }, colorType = "MONEY" },
    { key = "currency", group = "Loot", label = "Currency", groups = { "CURRENCY" }, colorType = "CURRENCY" },
    { key = "tradeSkills", group = "Loot", label = "Trade Skills", groups = { "TRADESKILLS", "SKILL" }, colorType = "TRADESKILLS" },
    { key = "achievements", group = "Other", label = "Achievements", groups = { "ACHIEVEMENT" }, colorType = "ACHIEVEMENT" },
    { key = "xpRep", group = "Other", label = "XP & Reputation", groups = { "COMBAT_XP_GAIN", "COMBAT_FACTION_CHANGE", "COMBAT_HONOR_GAIN" }, colorType = "COMBAT_XP_GAIN" },
    { key = "npc", group = "Other", label = "NPC Chat", groups = { "MONSTER_SAY", "MONSTER_YELL", "MONSTER_EMOTE", "MONSTER_WHISPER", "MONSTER_BOSS_EMOTE", "MONSTER_BOSS_WHISPER" }, colorType = "MONSTER_SAY" },
    { key = "system", group = "Other", label = "System Messages", groups = { "SYSTEM" }, colorType = "SYSTEM" },
    { key = "appearances", group = "Other", label = "Appearances", groups = { "COLLECTED_APPEARANCE" }, colorType = "COLLECTED_APPEARANCE" },
}

-- Every group the addon is allowed to add to or remove from a chat window.
-- Anything else (errors, AFK/DND notices, battleground messages...) is left alone.
-- Not COMMUNITIES_CHANNEL: every window listens to it from the start, and taking the group
-- away stops that until the next reload. Which communities show depends on the channels.
local MANAGED_GROUPS = { "CHANNEL" }

for _, messageType in ipairs(addon.MESSAGE_TYPES) do
    for _, group in ipairs(messageType.groups) do
        MANAGED_GROUPS[#MANAGED_GROUPS + 1] = group
    end
end

local DEFAULT_TAB_ORDER = { "guild", "party", "communities", "trade", "whispers", "localChannels", "loot" }

local DEFAULT_MAIN_GROUPS = {
    "SAY", "YELL", "EMOTE", "GUILD", "OFFICER", "GUILD_ACHIEVEMENT", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER",
    "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "WHISPER", "BN_WHISPER", "LOOT", "MONEY", "CURRENCY",
    "TRADESKILLS", "SKILL", "ACHIEVEMENT", "MONSTER_SAY", "MONSTER_YELL", "MONSTER_EMOTE", "MONSTER_WHISPER",
    "MONSTER_BOSS_EMOTE", "MONSTER_BOSS_WHISPER", "SYSTEM", "COLLECTED_APPEARANCE",
}

local DEFAULT_TABS = {
    guild = { enabled = true, name = "Guild", groups = { "GUILD", "OFFICER", "GUILD_ACHIEVEMENT" } },
    party = { enabled = true, name = "Party", groups = { "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" } },
    communities = { enabled = true, name = "Communities", groups = {}, communities = true },
    trade = { enabled = true, name = "Trade", groups = {}, channels = { "Trade", "Services" } },
    whispers = { enabled = false, name = "Whispers", groups = { "WHISPER", "BN_WHISPER" } },
    localChannels = { enabled = false, name = "Local", groups = {}, channels = { "General", "LocalDefense", "LookingForGroup" } },
    loot = { enabled = false, name = "Loot", groups = { "LOOT", "MONEY", "CURRENCY", "TRADESKILLS", "SKILL", "COMBAT_XP_GAIN", "COMBAT_FACTION_CHANGE", "COMBAT_HONOR_GAIN" } },
}

-- Ready-made tabs offered by the "+" button.
addon.TAB_TEMPLATES = {
    { name = "Trade", note = "Trade and Services", channels = { "Trade", "Services" } },
    { name = "LFG", note = "LookingForGroup channel", channels = { "LookingForGroup" } },
    { name = "Guild", note = "Guild, Officer, Guild Announce", groups = { "GUILD", "OFFICER", "GUILD_ACHIEVEMENT" } },
    { name = "Group", note = "Party, Raid, Instance", groups = { "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" } },
    { name = "Raid", note = "Raid and Raid Warning", groups = { "RAID", "RAID_LEADER", "RAID_WARNING" } },
    { name = "Whispers", note = "Whispers and Battle.net", groups = { "WHISPER", "BN_WHISPER" } },
    { name = "Loot", note = "Loot, money, currency, XP", groups = { "LOOT", "MONEY", "CURRENCY", "TRADESKILLS", "SKILL", "COMBAT_XP_GAIN", "COMBAT_FACTION_CHANGE", "COMBAT_HONOR_GAIN" } },
    { name = "Local", note = "General and LocalDefense", channels = { "General", "LocalDefense" } },
    { name = "Communities", note = "Every community", communities = true },
}

-- Zone channel IDs of the world channels, so the English default names also
-- match on other languages. Unverified IDs only fail to match.
local WORLD_CHANNEL_IDS = { general = 1, trade = 2, localdefense = 22, lookingforgroup = 26, services = 42 }

local db
local charDB
local eventFrame = CreateFrame("Frame")
local pendingApply
local channelRefreshQueued = false
local loginApplied = false

---------------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------------

local function Clamp(value, minValue, maxValue)
    value = tonumber(value) or minValue
    if value < minValue then
        return minValue
    elseif value > maxValue then
        return maxValue
    end
    return value
end

local function Trim(value)
    return (tostring(value or "")):match("^%s*(.-)%s*$")
end

local function Lower(value)
    return string.lower(Trim(value))
end

local function DeepCopy(value)
    if type(value) ~= "table" then
        return value
    end
    local copy = {}
    for key, inner in pairs(value) do
        copy[key] = DeepCopy(inner)
    end
    return copy
end

local function IndexOf(list, value)
    for index, item in ipairs(list) do
        if item == value then
            return index
        end
    end
    return nil
end

local function IndexOfInsensitive(list, value)
    local wanted = Lower(value)
    for index, item in ipairs(list) do
        if Lower(item) == wanted then
            return index
        end
    end
    return nil
end

local function AddUnique(list, value)
    value = Trim(value)
    if value ~= "" and not IndexOfInsensitive(list, value) then
        list[#list + 1] = value
    end
end

local function SafeCall(func, ...)
    if type(func) ~= "function" then
        return false
    end
    return pcall(func, ...)
end

local function FrameCall(frame, method, ...)
    local func = frame and frame[method]
    if type(func) ~= "function" then
        return false
    end
    return pcall(func, frame, ...)
end

local function FrameHas(frame, method, value)
    local ok, result = FrameCall(frame, method, value)
    return ok and result and true or false
end

local function Print(message)
    addon.Kit.Print(message)
end

addon.Print = Print
addon.Trim = Trim
addon.Clamp = Clamp
addon.Lower = Lower
addon.IndexOf = IndexOf
addon.DeepCopy = DeepCopy

local function GroupExists(group)
    return type(ChatTypeGroup) ~= "table" or ChatTypeGroup[group] ~= nil
end

addon.GroupExists = GroupExists

local function MessageTypeAvailable(messageType)
    for _, group in ipairs(messageType.groups) do
        if GroupExists(group) then
            return true
        end
    end
    return false
end

addon.MessageTypeAvailable = MessageTypeAvailable

---------------------------------------------------------------------------
-- Saved variables and profiles
---------------------------------------------------------------------------

local function NewTab(source)
    return {
        enabled = source.enabled and true or false,
        name = source.name,
        groups = DeepCopy(source.groups or {}),
        channels = DeepCopy(source.channels or {}),
        communities = source.communities and true or false,
    }
end

local function DefaultMain()
    return { enabled = true, groups = DeepCopy(DEFAULT_MAIN_GROUPS), channels = { "General", "LocalDefense" }, communities = true }
end

local function DefaultTabs()
    local tabs = { main = DefaultMain() }
    for key, defaults in pairs(DEFAULT_TABS) do
        tabs[key] = NewTab(defaults)
    end
    return tabs
end

local function DefaultAppearance()
    return { enabled = true, fontKey = "default", fontSize = 14, background = { r = 0.02, g = 0.02, b = 0.02, alpha = 0.35 } }
end

local function DefaultProfile()
    return {
        active = true,
        hideCombatLog = true,
        whispers = "tabs",
        appearance = DefaultAppearance(),
        tabs = DefaultTabs(),
        tabOrder = DeepCopy(DEFAULT_TAB_ORDER),
        nextCustomId = 1,
    }
end

local function CharacterKey()
    local name = UnitName and UnitName("player") or "Player"
    local realm = GetRealmName and GetRealmName() or ""
    return Trim(name) .. " - " .. Trim(realm)
end

local function FixTab(key, tab)
    tab.name = Trim(tab.name)
    if tab.name == "" and key ~= "main" then
        tab.name = (DEFAULT_TABS[key] and DEFAULT_TABS[key].name) or key
    end
    tab.enabled = key == "main" or (tab.enabled and true or false)
    tab.groups = type(tab.groups) == "table" and tab.groups or {}
    tab.channels = type(tab.channels) == "table" and tab.channels or {}
    tab.communities = tab.communities and true or false

    -- Communities used to be stored as a message group.
    local index = IndexOf(tab.groups, "COMMUNITIES_CHANNEL")
    if index then
        table.remove(tab.groups, index)
        tab.communities = true
    end
    index = IndexOf(tab.groups, "CHANNEL")
    if index then
        table.remove(tab.groups, index)
    end
end

local function FixProfile(profile)
    if type(profile.appearance) ~= "table" then
        profile.appearance = DefaultAppearance()
    end
    local appearance = profile.appearance
    if type(appearance.background) ~= "table" then
        appearance.background = DefaultAppearance().background
    end
    if appearance.fontKey == "arial" then
        appearance.fontKey = "arialn"
    end
    appearance.enabled = appearance.enabled ~= false
    appearance.fontSize = Clamp(appearance.fontSize or 14, 8, 24)

    profile.active = profile.active ~= false
    profile.hideCombatLog = profile.hideCombatLog and true or false
    profile.whispers = profile.whispers == "person" and "person" or "tabs"
    profile.nextCustomId = tonumber(profile.nextCustomId) or 1

    if type(profile.tabs) ~= "table" then
        profile.tabs = DefaultTabs()
    end
    if type(profile.tabs.main) ~= "table" then
        profile.tabs.main = DefaultMain()
        profile.tabs.main.adopt = true
    end
    for key, tab in pairs(profile.tabs) do
        if type(tab) ~= "table" then
            profile.tabs[key] = nil
        else
            FixTab(key, tab)
        end
    end

    -- Retail 12.1.7 added the Appearances message group. The main tab shows it
    -- by default, so main tabs set up before then get it once.
    if not profile.appearancesChecked and GroupExists("COLLECTED_APPEARANCE") then
        local interface = GetBuildInfo and select(4, GetBuildInfo()) or 0
        if interface >= 120107 then
            AddUnique(profile.tabs.main.groups, "COLLECTED_APPEARANCE")
        end
        profile.appearancesChecked = true
    end

    local order, seen = {}, { main = true }
    if type(profile.tabOrder) == "table" then
        for _, key in ipairs(profile.tabOrder) do
            if profile.tabs[key] and not seen[key] then
                order[#order + 1] = key
                seen[key] = true
            end
        end
    end
    local extras = {}
    for key in pairs(profile.tabs) do
        if not seen[key] then
            extras[#extras + 1] = key
        end
    end
    table.sort(extras)
    for _, key in ipairs(extras) do
        order[#order + 1] = key
    end
    profile.tabOrder = order
end

-- 0.1.x and 0.2.x stored one account-wide layout. It becomes the "Default" profile.
local function MigrateDatabase()
    local oldVersion = tonumber(db.version) or 0
    if oldVersion >= DB_VERSION or db.profiles then
        return
    end

    local profile = DefaultProfile()

    if oldVersion > 0 and type(db.tabs) == "table" then
        if db.tabs.raid then
            db.legacyRaidTabName = db.tabs.raid.name or "Raid"
            db.tabs.raid = nil
        end

        profile.tabs = { }
        for key, old in pairs(db.tabs) do
            if type(old) == "table" then
                local groups = {}
                for _, group in ipairs(old.groups or {}) do
                    if group == "COMMUNITIES" then
                        group = "COMMUNITIES_CHANNEL"
                    end
                    AddUnique(groups, group)
                end
                local channels = {}
                for _, channel in ipairs(old.channels or {}) do
                    if type(channel) == "string" then
                        AddUnique(channels, channel)
                    end
                end
                for _, channel in ipairs(old.channelPatterns or {}) do
                    AddUnique(channels, channel)
                end
                profile.tabs[key] = { enabled = old.enabled, name = old.name, groups = groups, channels = channels }
            end
        end
        if not profile.tabs.loot then
            profile.tabs.loot = NewTab(DEFAULT_TABS.loot)
        end
        profile.tabOrder = type(db.tabOrder) == "table" and DeepCopy(db.tabOrder) or DeepCopy(DEFAULT_TAB_ORDER)
        profile.nextCustomId = tonumber(db.nextCustomId) or 1
        profile.active = db.enabled ~= false
        -- Upgrades keep the Combat Log until the player hides it.
        profile.hideCombatLog = false

        -- The main tab keeps whatever it shows now (taken over at the next apply).
        profile.tabs.main = DefaultMain()
        profile.tabs.main.adopt = true

        local whispersTab = profile.tabs.whispers
        local mode = GetCVar and GetCVar("whisperMode")
        if (whispersTab and whispersTab.enabled) or mode ~= "popout" then
            profile.whispers = "tabs"
        else
            profile.whispers = "person"
        end

        if type(db.appearance) == "table" then
            profile.appearance = {
                enabled = db.appearance.enabled ~= false,
                fontKey = db.appearance.fontKey,
                fontSize = db.appearance.fontSize,
                background = DeepCopy(db.appearance.background),
            }
        end
    else
        profile.tabs.main.adopt = true
    end

    local legacyRaid = db.legacyRaidTabName
    for key in pairs(db) do
        db[key] = nil
    end

    db.version = DB_VERSION
    db.profiles = { Default = profile }
    db.chars = {}
    db.ui = { scale = 1 }
    db.legacyRaidTabName = legacyRaid
end

local function EnsureStructure()
    db.version = DB_VERSION
    if type(db.profiles) ~= "table" or not next(db.profiles) then
        db.profiles = { Default = DefaultProfile() }
        db.profiles.Default.tabs.main.adopt = true
    end
    -- Up to 0.3.7 nothing said what "Default" was renamed to. Those versions then used the first
    -- profile they found, so the characters that never picked one are on that one now.
    if not db.profiles[db.defaultProfile] then
        db.defaultProfile = db.profiles.Default and "Default" or next(db.profiles)
    end
    if type(db.chars) ~= "table" then
        db.chars = {}
    end
    if type(db.ui) ~= "table" then
        db.ui = { scale = 1 }
    end
    db.ui.scale = Clamp(db.ui.scale or 1, 0.75, 1.5)
    if type(db.ui.minimap) ~= "table" then
        db.ui.minimap = { angle = 200, hidden = false }
    end
    for _, profile in pairs(db.profiles) do
        FixProfile(profile)
    end
end

local function EnsureCharStructure()
    if type(charDB.owned) ~= "table" then
        charDB.owned = {}
    end
    if type(charDB.combatLog) ~= "table" then
        charDB.combatLog = { hidden = false, groups = {}, channels = {} }
    end
    -- The player's own channels and communities this character has been seen in.
    if type(charDB.channels) ~= "table" then
        charDB.channels = {}
    end
    -- 0.2.x bookkeeping. The main tab is now managed directly, so it's dropped
    -- without putting anything back (the main tab is taken over as it is now).
    charDB.mainRemoved = nil
end

-- The profile of characters that never picked one: "Default", or what the player renamed it
-- to. without: a profile that is about to go.
function addon:GetFallbackProfile(without)
    local renamed = db.defaultProfile
    if renamed and renamed ~= without and db.profiles[renamed] then
        return renamed
    elseif without ~= "Default" and db.profiles.Default then
        return "Default"
    end
    for _, name in ipairs(self:ListProfiles()) do
        if name ~= without then
            return name
        end
    end
end

function addon:GetProfileName()
    local name = db.chars[CharacterKey()]
    if not name or not db.profiles[name] then
        name = self:GetFallbackProfile()
    end
    return name
end

function addon:GetProfile()
    return db.profiles[self:GetProfileName()]
end

local function P()
    return addon:GetProfile()
end

function addon:GetCharacterKey()
    return CharacterKey()
end

function addon:ListProfiles()
    local names = {}
    for name in pairs(db.profiles) do
        names[#names + 1] = name
    end
    table.sort(names, function(a, b)
        if a == "Default" then
            return true
        elseif b == "Default" then
            return false
        end
        return Lower(a) < Lower(b)
    end)
    return names
end

function addon:ProfileUsers(name)
    local users = {}
    local me = CharacterKey()
    for charKey, profileName in pairs(db.chars) do
        if profileName == name then
            users[#users + 1] = charKey
        end
    end
    if name == self:GetProfileName() and not IndexOf(users, me) then
        users[#users + 1] = me
    end
    table.sort(users)
    return users
end

function addon:ValidateProfileName(name, except)
    name = Trim(name)
    if name == "" then
        return nil, "Give the profile a name."
    end
    if #name > 40 then
        return nil, "Names can be up to 40 characters."
    end
    for existing in pairs(db.profiles) do
        if existing ~= except and Lower(existing) == Lower(name) then
            return nil, "You already have a profile called " .. name .. "."
        end
    end
    return name
end

function addon:UseProfile(name)
    if not db.profiles[name] then
        return
    end
    db.chars[CharacterKey()] = name
    self:Apply(false, false, true)
end

function addon:NewProfile(name, copyFrom)
    local validName, err = self:ValidateProfileName(name)
    if not validName then
        return false, err
    end
    local source = copyFrom and db.profiles[copyFrom]
    db.profiles[validName] = source and DeepCopy(source) or DefaultProfile()
    FixProfile(db.profiles[validName])
    return true, validName
end

function addon:CopyProfile(from, to)
    if not db.profiles[from] or not db.profiles[to] or from == to then
        return false
    end
    db.profiles[to] = DeepCopy(db.profiles[from])
    FixProfile(db.profiles[to])
    if self:GetProfileName() == to then
        self:Apply(false, false, true)
    end
    return true
end

function addon:RenameProfile(old, new)
    local validName, err = self:ValidateProfileName(new, old)
    if not validName then
        return false, err
    end
    if validName == old or not db.profiles[old] then
        return true
    end
    if old == self:GetFallbackProfile() then
        db.defaultProfile = validName
    end
    db.profiles[validName] = db.profiles[old]
    db.profiles[old] = nil
    for charKey, profileName in pairs(db.chars) do
        if profileName == old then
            db.chars[charKey] = validName
        end
    end
    return true
end

function addon:DeleteProfile(name)
    if not db.profiles[name] then
        return false
    end
    local count = 0
    for _ in pairs(db.profiles) do
        count = count + 1
    end
    if count <= 1 then
        return false, "You need at least one profile."
    end
    local wasMine = self:GetProfileName() == name
    local fallback = self:GetFallbackProfile(name)
    if name == self:GetFallbackProfile() then
        db.defaultProfile = fallback
    end
    db.profiles[name] = nil
    for charKey, profileName in pairs(db.chars) do
        if profileName == name then
            db.chars[charKey] = fallback
        end
    end
    if wasMine then
        self:Apply(false, false, true)
    end
    return true, fallback
end

function addon:ResetProfile()
    local name = self:GetProfileName()
    local profile = DefaultProfile()
    self:KeepOwnChannels(profile.tabs)
    db.profiles[name] = profile
    FixProfile(profile)
    self:Apply(false, false, true)
end

function addon:GetUISettings()
    return db.ui
end

---------------------------------------------------------------------------
-- Chat windows
---------------------------------------------------------------------------

-- NUM_CHAT_WINDOWS only exists while Blizzard's deprecated fallbacks are loaded.
local function NumChatWindows()
    if Constants and Constants.ChatFrameConstants and Constants.ChatFrameConstants.MaxChatWindows then
        return Constants.ChatFrameConstants.MaxChatWindows
    end
    if NUM_CHAT_WINDOWS then
        return NUM_CHAT_WINDOWS
    end
    return 10
end

addon.NumChatWindows = NumChatWindows

local function NumReservedWindows()
    if C_ChatInfo and C_ChatInfo.GetNumReservedChatWindows then
        local ok, count = pcall(C_ChatInfo.GetNumReservedChatWindows)
        if ok and type(count) == "number" then
            return count
        end
    end
    return 2
end

addon.NumReservedWindows = NumReservedWindows

local function GetWindowName(id)
    return Trim((GetChatWindowInfo(id)))
end

addon.GetWindowName = GetWindowName

local function MainFrame()
    return DEFAULT_CHAT_FRAME or ChatFrame1
end

local function CombatLogFrame()
    return COMBATLOG or ChatFrame2
end

local function IsReservedFrame(frame)
    if not frame or not frame.GetID then
        return true
    end
    return frame == MainFrame() or frame == CombatLogFrame() or frame:GetID() <= NumReservedWindows()
end

-- FCF_Close only hides a window and keeps its name, so a name match alone
-- doesn't mean the window is open.
local function IsWindowActive(id)
    if FCF_IsChatWindowIndexActive then
        local ok, active = pcall(FCF_IsChatWindowIndexActive, id)
        if ok then
            return active and true or false
        end
    end
    if select(7, GetChatWindowInfo(id)) then
        return true
    end
    local frame = _G["ChatFrame" .. id]
    return frame and frame.isDocked and true or false
end

addon.IsWindowActive = IsWindowActive

local function GetActiveFrames()
    local frames = {}
    for id = 1, NumChatWindows() do
        local frame = _G["ChatFrame" .. id]
        if frame and GetWindowName(id) ~= "" and IsWindowActive(id) then
            frames[#frames + 1] = frame
        end
    end
    return frames
end

local function GetStylableFrames()
    local frames = GetActiveFrames()
    if type(CHAT_FRAMES) == "table" then
        for _, frameName in ipairs(CHAT_FRAMES) do
            local frame = _G[frameName]
            if frame and frame.isTemporary and frame.inUse ~= false and not IndexOf(frames, frame) then
                frames[#frames + 1] = frame
            end
        end
    end
    return frames
end

local function FindFramesByName(name)
    local frames = {}
    local wanted = Lower(name)
    if wanted == "" then
        return frames
    end
    for _, frame in ipairs(GetActiveFrames()) do
        if not IsReservedFrame(frame) and Lower(GetWindowName(frame:GetID())) == wanted then
            frames[#frames + 1] = frame
        end
    end
    return frames
end

local function ClearFrameFilters(frame)
    FrameCall(frame, "RemoveAllMessageGroups")
    FrameCall(frame, "RemoveAllChannels")
end

local function CloseChatFrame(frame)
    if not frame or IsReservedFrame(frame) then
        return false
    end
    if FCF_Close and SafeCall(FCF_Close, frame) then
        return true
    end
    ClearFrameFilters(frame)
    if SetChatWindowShown then
        SafeCall(SetChatWindowShown, frame:GetID(), false)
    end
    FrameCall(frame, "Hide")
    FrameCall(_G["ChatFrame" .. frame:GetID() .. "Tab"], "Hide")
    return true
end

local function GetOwnedFrame(key)
    local owned = charDB.owned[key]
    if type(owned) ~= "table" or type(owned.id) ~= "number" then
        charDB.owned[key] = nil
        return nil
    end
    local frame = _G["ChatFrame" .. owned.id]
    if frame and not IsReservedFrame(frame) and IsWindowActive(owned.id) and Lower(GetWindowName(owned.id)) == Lower(owned.name) then
        return frame
    end
    charDB.owned[key] = nil
    return nil
end

local function SetOwnedFrame(key, frame, name)
    charDB.owned[key] = { id = frame:GetID(), name = name }
end

local function IsOwnedByOtherTab(frame, key)
    for otherKey, owned in pairs(charDB.owned) do
        if otherKey ~= key and type(owned) == "table" and owned.id == frame:GetID() then
            return true
        end
    end
    return false
end

local function CloseOwnedFrame(key)
    if InCombatLockdown and InCombatLockdown() then
        return 0 -- still owned, so the update after combat closes it
    end
    local frame = GetOwnedFrame(key)
    charDB.owned[key] = nil
    if frame and CloseChatFrame(frame) then
        return 1
    end
    return 0
end

-- The chat window a tab lives in, or nil. "main" is always the main chat window.
function addon:GetTabFrame(key)
    if key == "main" then
        return MainFrame()
    end
    return GetOwnedFrame(key)
end

local function EnsureChatFrame(key, tab, findOnly)
    local frame = GetOwnedFrame(key)
    local sameName = FindFramesByName(tab.name)

    if not frame then
        for _, candidate in ipairs(sameName) do
            if not IsOwnedByOtherTab(candidate, key) then
                frame = candidate
                break
            end
        end
    end

    if findOnly then
        return frame, false, 0
    end

    local created = false
    if not frame and FCF_OpenNewWindow then
        local ok, newFrame = pcall(FCF_OpenNewWindow, tab.name, true)
        if ok and type(newFrame) == "table" and newFrame.GetID then
            frame = newFrame
        else
            frame = FindFramesByName(tab.name)[1]
        end
        created = frame ~= nil
    end

    if not frame then
        return nil, false, 0
    end

    if GetWindowName(frame:GetID()) ~= tab.name then
        if FCF_SetWindowName then
            SafeCall(FCF_SetWindowName, frame, tab.name)
        elseif SetChatWindowName then
            SafeCall(SetChatWindowName, frame:GetID(), tab.name)
        end
    end

    SetOwnedFrame(key, frame, tab.name)

    local duplicatesClosed = 0
    for _, other in ipairs(sameName) do
        if other ~= frame and not IsOwnedByOtherTab(other, key) and CloseChatFrame(other) then
            duplicatesClosed = duplicatesClosed + 1
        end
    end

    return frame, created, duplicatesClosed
end

local function SelectedWindow()
    if FCFDock_GetSelectedWindow and GENERAL_CHAT_DOCK then
        local ok, window = pcall(FCFDock_GetSelectedWindow, GENERAL_CHAT_DOCK)
        return ok and window or nil
    end
end

-- Keeps the docked tabs in the configured order, after the reserved windows.
-- A window the player took out of the dock stays out: docking it loses its place and size.
local function OrderDock(managedFrames)
    if not FCF_DockFrame or not GENERAL_CHAT_DOCK then
        return
    end
    local frames = {}
    for _, frame in ipairs(managedFrames) do
        if frame.isDocked then
            frames[#frames + 1] = frame
        end
    end
    if #frames == 0 then
        return
    end

    local docked = GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES
    if type(docked) == "table" then
        local inOrder, lastPosition = true, 0
        for _, frame in ipairs(frames) do
            local position = IndexOf(docked, frame)
            if not position or position < lastPosition then
                inOrder = false
                break
            end
            lastPosition = position
        end
        if inOrder then
            return
        end
    end

    local selected = SelectedWindow()

    -- FCF_DockFrame ignores frames that are already docked, so undock first.
    for _, frame in ipairs(frames) do
        if FCF_UnDockFrame then
            SafeCall(FCF_UnDockFrame, frame)
        end
        SafeCall(FCF_DockFrame, frame)
    end
    -- Docking rebuilds the window's chat lines (12.1.7). Lines from a boss fight can make that
    -- fail before the game has saved the dock, and the window would be closed at the next login.
    SafeCall(FCF_SaveDock)

    if selected and FCFDock_SelectWindow then
        SafeCall(FCFDock_SelectWindow, GENERAL_CHAT_DOCK, selected)
    end
end

local function IsCommunityChannel(name)
    return name:find("^Community:") ~= nil
end

-- Lists the message groups and channels a chat window has right now.
local function ReadFrameFilters(frame)
    local groups, channels = {}, {}
    if frame and type(frame.messageTypeList) == "table" then
        for _, group in pairs(frame.messageTypeList) do
            if type(group) == "string" then
                AddUnique(groups, group)
            end
        end
    end
    if frame and type(frame.channelList) == "table" then
        for _, channel in pairs(frame.channelList) do
            if type(channel) == "string" then
                AddUnique(channels, channel)
            end
        end
    end
    return groups, channels
end

-- Makes a tab show what a chat window shows now.
local function AdoptFilters(tab, frame)
    local groups, channels = ReadFrameFilters(frame)
    tab.groups, tab.channels, tab.communities = {}, {}, false
    for _, group in ipairs(groups) do
        if group == "COMMUNITIES_CHANNEL" then
            tab.communities = true
        elseif group ~= "CHANNEL" and IndexOf(MANAGED_GROUPS, group) then
            tab.groups[#tab.groups + 1] = group
        end
    end
    for _, channel in ipairs(channels) do
        -- The game keeps communities as channels, without the message group.
        if IsCommunityChannel(channel) then
            tab.communities = true
        else
            AddUnique(tab.channels, channel)
        end
    end
end

---------------------------------------------------------------------------
-- Channels
---------------------------------------------------------------------------

local function NormalizeChannelName(channelName)
    channelName = Trim(channelName)
    channelName = channelName:gsub("^%d+%.%s*", "")
    return string.lower(channelName)
end

-- Joined channels in number order: { { number = 2, name = "Trade", zoneID = 2 }, ... }
-- The second result is true when some couldn't be read.
function addon:GetJoinedChannels()
    local channels, hidden = {}, false
    if not GetChannelList then
        return channels, hidden
    end
    local values = { GetChannelList() }
    local index = 1
    while index <= #values do
        local number, name = values[index], values[index + 1]
        if issecretvalue and (issecretvalue(number) or issecretvalue(name)) then
            index = index + 3 -- can't be read in restricted moments, so it is left alone
            hidden = true
        elseif type(number) == "number" and type(name) == "string" then
            local entry = { number = number, name = name }
            if C_ChatInfo and C_ChatInfo.GetChannelInfoFromIdentifier then
                local ok, info = pcall(C_ChatInfo.GetChannelInfoFromIdentifier, name)
                if ok and type(info) == "table" then
                    entry.zoneID = info.zoneChannelID
                end
            end
            channels[#channels + 1] = entry
            index = index + 3
        else
            index = index + 1
        end
    end
    return channels, hidden
end

-- "Trade" matches "Trade", "Trade - City" and "Trade (Services)", not "Tradesmen".
-- Bytes from 128 up are letters in other alphabets.
local function ChannelMatches(configuredName, joined)
    local configured = NormalizeChannelName(configuredName)
    local actual = NormalizeChannelName(joined.name)
    if configured == "" then
        return false
    end
    if actual:sub(1, #configured) == configured then
        local nextChar = actual:sub(#configured + 1, #configured + 1)
        if nextChar == "" or not nextChar:match("[%w\128-\255]") then
            return true
        end
    end
    local zoneID = WORLD_CHANNEL_IDS[configured]
    return zoneID ~= nil and joined.zoneID == zoneID
end

-- The joined channel a configured name refers to, if any. A channel the player joined goes by its
-- exact name: "Raid" is not "Raid-Heals", and "Trade" outside a city is not "Trade-EU".
function addon:ResolveChannel(configuredName, joinedList)
    joinedList = joinedList or self:GetJoinedChannels()
    local wanted = NormalizeChannelName(configuredName)
    for _, joined in ipairs(joinedList) do
        if NormalizeChannelName(joined.name) == wanted then
            return joined
        end
    end
    for _, joined in ipairs(joinedList) do
        if joined.zoneID ~= 0 and ChannelMatches(configuredName, joined) then
            return joined
        end
    end
    return nil
end

-- What the settings call a channel. The game's name for a community is "Community:123:1";
-- its own name can be hidden (in restricted moments) or unknown (another character's).
function addon:GetChannelLabel(name)
    if not IsCommunityChannel(name) then
        return name
    end
    local ok, label = SafeCall(ChatFrameUtil and ChatFrameUtil.ResolveChannelName, name)
    if ok and not (issecretvalue and issecretvalue(label)) and type(label) == "string" and label:find("[%w\128-\255]") then
        return label
    end
    return "Community"
end

addon.IsCommunityChannel = IsCommunityChannel

function addon:JoinChannel(name)
    if not JoinChannelByName then
        return false
    end
    return SafeCall(JoinChannelByName, name)
end

local function GetCommunityChannels()
    local channels = {}
    if not (C_Club and C_Club.GetSubscribedClubs and C_Club.GetStreams and GetChannelName) then
        return channels
    end
    local okClubs, clubs = pcall(C_Club.GetSubscribedClubs)
    if not okClubs or type(clubs) ~= "table" then
        return channels
    end
    for _, club in ipairs(clubs) do
        local okStreams, streams = pcall(C_Club.GetStreams, club.clubId)
        if okStreams and type(streams) == "table" then
            for _, stream in ipairs(streams) do
                local channelName
                if ChatFrameUtil and ChatFrameUtil.GetCommunitiesChannelName then
                    channelName = ChatFrameUtil.GetCommunitiesChannelName(club.clubId, stream.streamId)
                else
                    channelName = ("Community:%s:%s"):format(tostring(club.clubId), tostring(stream.streamId))
                end
                -- In restricted moments (encounters, Mythic+, PvP matches) the stream, and with
                -- it the name, comes back secret and can't be read. SyncFrame leaves it alone then.
                if not (issecretvalue and issecretvalue(channelName)) then
                    local channelID = GetChannelName(channelName)
                    if issecretvalue and issecretvalue(channelID) then
                        AddUnique(channels, channelName)
                    elseif type(channelID) == "number" and channelID > 0 then
                        AddUnique(channels, channelName)
                    end
                end
            end
        end
    end
    return channels
end

addon.GetCommunityChannels = GetCommunityChannels

---------------------------------------------------------------------------
-- Syncing a window with its tab
---------------------------------------------------------------------------

-- Adds and removes only the groups and channels the addon manages, so other
-- settings on the window (errors, AFK notices...) stay as they are.
local function SyncFrame(frame, tab, joinedList, communityList, knownChannels)
    local wantGroups = {}
    for _, group in ipairs(tab.groups) do
        wantGroups[group] = true
    end

    local wantChannels = {}
    for _, configured in ipairs(tab.channels) do
        local joined = addon:ResolveChannel(configured, joinedList)
        if joined then
            wantChannels[Lower(joined.name)] = joined.name
        end
    end
    -- Also while they are not joined yet: the game joins them a few seconds after the login.
    if #tab.channels > 0 then
        wantGroups.CHANNEL = true
    end
    if tab.communities then
        for _, channelName in ipairs(communityList) do
            wantChannels[Lower(channelName)] = channelName
        end
    end

    for _, group in ipairs(MANAGED_GROUPS) do
        if GroupExists(group) then
            local has = FrameHas(frame, "ContainsMessageGroup", group)
            if wantGroups[group] and not has then
                FrameCall(frame, "AddMessageGroup", group)
            elseif not wantGroups[group] and has then
                FrameCall(frame, "RemoveMessageGroup", group)
            end
        end
    end

    for lowered, channelName in pairs(knownChannels) do
        local has = FrameHas(frame, "ContainsChannel", channelName)
        if wantChannels[lowered] and not has then
            FrameCall(frame, "AddChannel", channelName)
        elseif not wantChannels[lowered] and has and not (tab.communities and IsCommunityChannel(channelName)) then
            -- A community may be missing from communityList in restricted moments.
            FrameCall(frame, "RemoveChannel", channelName)
        end
    end
end

local function SyncMainName(main)
    local shown = GetWindowName(MainFrame():GetID())
    if main.name and main.name ~= "" then
        if shown ~= main.name then
            SafeCall(FCF_SetWindowName, MainFrame(), main.name)
        end
        charDB.mainName = main.name
    elseif charDB.mainName then
        -- Another profile named it. No name puts the game's own name back.
        if shown == charDB.mainName then
            SafeCall(FCF_SetWindowName, MainFrame(), "")
        end
        charDB.mainName = nil
    end
end

-- Takes over the main tab exactly as it is now.
local function AdoptMain(profile)
    local main = profile.tabs.main
    if not main.adopt then
        return
    end
    AdoptFilters(main, MainFrame())
    main.adopt = nil
end

-- Turns chat windows the player made before into custom tabs, once per character.
local function AdoptExistingWindows(profile)
    if charDB.adopted then
        return 0
    end
    local adopted = 0
    for id = NumReservedWindows() + 1, NumChatWindows() do
        local frame = _G["ChatFrame" .. id]
        local name = GetWindowName(id)
        if frame and name ~= "" and IsWindowActive(id) and not IsReservedFrame(frame) and not IsOwnedByOtherTab(frame, nil) then
            local taken = false
            for _, tab in pairs(profile.tabs) do
                if Lower(tab.name) == Lower(name) then
                    taken = true
                    break
                end
            end
            if not taken and #profile.tabOrder < MAX_TABS then
                local key
                repeat
                    key = "custom" .. profile.nextCustomId
                    profile.nextCustomId = profile.nextCustomId + 1
                until not profile.tabs[key]
                local tab = { enabled = true, name = name }
                AdoptFilters(tab, frame)
                FixTab(key, tab)
                profile.tabs[key] = tab
                profile.tabOrder[#profile.tabOrder + 1] = key
                SetOwnedFrame(key, frame, name)
                adopted = adopted + 1
            end
        end
    end
    charDB.adopted = true
    return adopted
end

-- A channel the player joins, or a community they add to a window, is shown by the game in a
-- window no tab knows about. That tab takes it over, or the next sync would take it out again
-- and it would show nowhere. Once per channel: after that only the settings decide.
local channelsThisSession = {}

local function AdoptNewChannels(profile, joinedList, someHidden)
    local known, now, adopted = charDB.channels, {}, false
    for _, joined in ipairs(joinedList) do
        local lowered = Lower(joined.name)
        now[lowered] = true
        if (joined.zoneID or 0) == 0 and not known[lowered] then
            local shown = #addon:TabsShowing("channel", joined, nil, joinedList) > 0
                or (IsCommunityChannel(joined.name) and #addon:TabsShowing("communities") > 0)
            for key, tab in pairs(shown and {} or profile.tabs) do
                -- Also a window of the player's own that this tab is about to take over.
                local frame = key == "main" and MainFrame() or tab.enabled and EnsureChatFrame(key, tab, true)
                if FrameHas(frame, "ContainsChannel", joined.name) then
                    AddUnique(tab.channels, joined.name)
                    shown, adopted = true, true
                end
            end
            known[lowered] = shown or nil
        end
    end
    if someHidden then
        return adopted
    end
    -- Left since the last look, so joining it again counts as new. A channel that was not
    -- there yet this session may only be late: the game joins them after the login.
    for lowered in pairs(channelsThisSession) do
        if not now[lowered] then
            known[lowered] = nil
        end
    end
    channelsThisSession = now
    return adopted
end

-- Before the tabs are reset: the player's own channels that show now go to the new main tab, or
-- they would show nowhere. Communities have a tab among the defaults.
function addon:KeepOwnChannels(newTabs)
    for _, joined in ipairs(self:GetJoinedChannels()) do
        if (joined.zoneID or 0) == 0 and not IsCommunityChannel(joined.name) then
            -- The windows, not the tabs: in combat those of an earlier reset are still open.
            local shown = FrameHas(MainFrame(), "ContainsChannel", joined.name)
            for key in pairs(charDB.owned) do
                shown = shown or FrameHas(self:GetTabFrame(key), "ContainsChannel", joined.name)
            end
            if shown then
                AddUnique(newTabs.main.channels, joined.name)
            end
        end
    end
    -- In an encounter some names can't be read. Afterwards those channels count as new, and the tab
    -- of the window they are in takes them over.
    charDB.channels = {}
end

---------------------------------------------------------------------------
-- Combat Log and whispers
---------------------------------------------------------------------------

local function IsCombatLogShown()
    local frame = CombatLogFrame()
    return frame and IsWindowActive(frame:GetID()) or false
end

addon.IsCombatLogShown = IsCombatLogShown

local function SyncCombatLog(profile)
    local frame = CombatLogFrame()
    if not frame or not FCF_Close then
        return
    end
    local state = charDB.combatLog

    if profile.active and profile.hideCombatLog then
        if IsCombatLogShown() then
            -- Remember what it showed so showing it again restores it.
            state.groups, state.channels = ReadFrameFilters(frame)
            if SelectedWindow() == frame then
                SafeCall(FCFDock_SelectWindow, GENERAL_CHAT_DOCK, MainFrame())
            end
            SafeCall(FCF_Close, frame)
        end
        state.hidden = true
    elseif state.hidden then
        if not IsCombatLogShown() and FCF_DockFrame then
            SafeCall(FCF_DockFrame, frame, 2)
            for _, group in ipairs(state.groups or {}) do
                FrameCall(frame, "AddMessageGroup", group)
            end
            for _, channel in ipairs(state.channels or {}) do
                FrameCall(frame, "AddChannel", channel)
            end
        end
        state.hidden = false
    end
end

local function SyncWhisperMode(profile)
    if not SetCVar or not GetCVar then
        return
    end
    local wanted = profile.whispers == "person" and "popout" or "inline"
    if GetCVar("whisperMode") ~= wanted then
        SafeCall(SetCVar, "whisperMode", wanted)
    end
end

---------------------------------------------------------------------------
-- Appearance
---------------------------------------------------------------------------

function addon:GetFontOption(key)
    for _, option in ipairs(self.FONT_OPTIONS) do
        if option.key == key then
            return option
        end
    end
    return self.FONT_OPTIONS[1]
end

local function ApplyFrameAppearance(frame, appearance)
    local background = appearance.background
    local r, g, b = Clamp(background.r, 0, 1), Clamp(background.g, 0, 1), Clamp(background.b, 0, 1)
    local alpha = Clamp(background.alpha, 0, 1)
    local fontSize = Clamp(appearance.fontSize, 8, 24)
    local fontFile = addon:GetFontOption(appearance.fontKey).file
    local frameID = frame:GetID()

    if FCF_SetWindowColor then
        SafeCall(FCF_SetWindowColor, frame, r, g, b)
    elseif SetChatWindowColor then
        SafeCall(SetChatWindowColor, frameID, r, g, b)
    end
    if FCF_SetWindowAlpha then
        SafeCall(FCF_SetWindowAlpha, frame, alpha)
    elseif SetChatWindowAlpha then
        SafeCall(SetChatWindowAlpha, frameID, alpha)
    end
    if FCF_SetChatWindowFontSize then
        SafeCall(FCF_SetChatWindowFontSize, nil, frame, fontSize)
    elseif SetChatWindowSize then
        SafeCall(SetChatWindowSize, frameID, fontSize)
    end

    -- WoW saves the font size but not the face, so the face is set again at
    -- every login and whenever a chat window opens.
    local ok, _, _, fontFlags = FrameCall(frame, "GetFont")
    FrameCall(frame, "SetFont", fontFile, fontSize, (ok and fontFlags) or "")
end

local function ApplyAppearance()
    local profile = db and P()
    if not profile or not profile.active or not profile.appearance.enabled then
        return 0
    end
    local styled = 0
    for _, frame in ipairs(GetStylableFrames()) do
        ApplyFrameAppearance(frame, profile.appearance)
        styled = styled + 1
    end
    return styled
end

function addon:ApplyVisuals()
    local styled = ApplyAppearance()
    if self.OnVisualsChanged then
        self:OnVisualsChanged()
    end
    return styled
end

---------------------------------------------------------------------------
-- Apply
---------------------------------------------------------------------------

local function QueueAfterCombat(verbose, light, reorder)
    if not pendingApply then
        pendingApply = { verbose = false, light = true, reorder = false }
    end
    pendingApply.verbose = pendingApply.verbose or verbose
    pendingApply.light = pendingApply.light and light
    pendingApply.reorder = pendingApply.reorder or reorder
    eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- verbose: print a summary.
-- light: only add newly available channels; don't create, close or restyle.
-- reorder: put the docked tabs back in the configured order.
function addon:Apply(verbose, light, reorder)
    if not db then
        return nil
    end
    local profile = P()

    -- The main window is protected in combat, and every change to the dock shows or hides it.
    if InCombatLockdown and InCombatLockdown() then
        QueueAfterCombat(verbose, light, reorder)
        if self.OnApplied then
            self:OnApplied(nil, true)
        end
        return nil
    end

    if not profile.active then
        SyncCombatLog(profile)
        if verbose then
            Print("Off. Type " .. COMMAND .. " to turn it back on in the settings.")
        end
        if self.OnApplied then
            self:OnApplied(nil)
        end
        return nil
    end

    local result = { configured = 0, missing = 0, closed = 0, missingNames = {}, adopted = 0 }
    local managedFrames = {}
    local created, selected = 0, SelectedWindow()

    if not light then
        AdoptMain(profile)
        result.adopted = AdoptExistingWindows(profile)

        if db.legacyRaidTabName then
            for _, frame in ipairs(FindFramesByName(db.legacyRaidTabName)) do
                if CloseChatFrame(frame) then
                    result.closed = result.closed + 1
                end
            end
            db.legacyRaidTabName = nil
        end

        -- First of all, so a tab that opens now can have the window.
        for key in pairs(charDB.owned) do
            if not (profile.tabs[key] and profile.tabs[key].enabled) then
                result.closed = result.closed + CloseOwnedFrame(key)
            end
        end

        SyncWhisperMode(profile)
        SyncCombatLog(profile)
    end

    local joinedList, someHidden = self:GetJoinedChannels()
    local communityList = GetCommunityChannels()
    local channelsAdopted = AdoptNewChannels(profile, joinedList, someHidden)

    -- Channels any window may need touching: everything joined, plus every
    -- channel a tab names, plus community streams.
    local knownChannels = {}
    for _, joined in ipairs(joinedList) do
        knownChannels[Lower(joined.name)] = joined.name
    end
    for _, channelName in ipairs(communityList) do
        knownChannels[Lower(channelName)] = channelName
    end

    local main = profile.tabs.main
    SyncMainName(main)
    SyncFrame(MainFrame(), main, joinedList, communityList, knownChannels)

    for _, key in ipairs(profile.tabOrder) do
        local tab = profile.tabs[key]
        if tab.enabled then
            local frame, isNew, duplicatesClosed = EnsureChatFrame(key, tab, light)
            result.closed = result.closed + duplicatesClosed
            if frame then
                if isNew then
                    ClearFrameFilters(frame)
                    created = created + 1
                end
                SyncFrame(frame, tab, joinedList, communityList, knownChannels)
                managedFrames[#managedFrames + 1] = frame
                result.configured = result.configured + 1
            elseif not light then
                result.missing = result.missing + 1
                result.missingNames[#result.missingNames + 1] = tab.name
            end
        end
    end

    -- The game puts a new window in front. That suits one tab the player adds, not the last of
    -- several that open at the first login or with another profile.
    if created > 1 and selected and selected.isDocked then
        SafeCall(FCFDock_SelectWindow, GENERAL_CHAT_DOCK, selected)
    end
    if not light and (reorder or created > 0) then
        OrderDock(managedFrames)
    end

    if not light then
        result.styled = ApplyAppearance()
        self.lastResult = result
    end

    if verbose then
        local message = "Updated " .. (result.configured + 1) .. " tabs"
        if result.closed > 0 then
            message = message .. ", closed " .. result.closed
        end
        if result.missing > 0 then
            message = message .. ". Couldn't open " .. table.concat(result.missingNames, ", ")
                .. ": WoW allows " .. NumChatWindows() .. " chat windows"
        end
        Print(message .. ".")
    end

    if channelsAdopted and self.OnChannelsChanged then
        self:OnChannelsChanged()
    end
    if self.OnApplied then
        self:OnApplied(result)
    end
    return result
end

---------------------------------------------------------------------------
-- Tab editing (used by the settings window and slash commands)
---------------------------------------------------------------------------

function addon:GetTabOrder()
    return P().tabOrder
end

function addon:GetTab(key)
    return P().tabs[key]
end

function addon:IsDefaultTab(key)
    return DEFAULT_TABS[key] ~= nil
end

function addon:TabKind(key)
    if key == "main" then
        return "main"
    elseif DEFAULT_TABS[key] then
        return "default"
    end
    return "custom"
end

-- The name the tab shows in the game. The main tab keeps Blizzard's name
-- unless the player renamed it here.
function addon:GetTabName(key)
    local tab = self:GetTab(key)
    if key == "main" and (not tab.name or tab.name == "") then
        local name = GetWindowName(1)
        return name ~= "" and name or (GENERAL or "General")
    end
    return tab.name
end

function addon:FindTabKey(query)
    local wanted = Lower(query)
    if wanted == "local" then
        wanted = "localchannels"
    end
    if wanted == "main" or Lower(self:GetTabName("main")) == wanted then
        return "main"
    end
    for _, key in ipairs(P().tabOrder) do
        if Lower(key) == wanted or Lower(P().tabs[key].name) == wanted then
            return key
        end
    end
    return nil
end

function addon:SetTabEnabled(key, enabled)
    local tab = self:GetTab(key)
    if tab and key ~= "main" then
        tab.enabled = enabled and true or false
    end
end

function addon:ValidateTabName(key, name)
    name = Trim(name)
    if name == "" then
        return nil, "Give the tab a name."
    end
    if #name > 30 then
        return nil, "Names can be up to 30 characters."
    end
    for otherKey in pairs(P().tabs) do
        if otherKey ~= key and Lower(self:GetTabName(otherKey)) == Lower(name) then
            return nil, "You already have a tab called " .. name .. "."
        end
    end
    -- A window of the player's own with that name would be closed as a leftover of the tab.
    local owned = key and key ~= "main" and GetOwnedFrame(key)
    for _, frame in ipairs(owned and FindFramesByName(name) or {}) do
        if frame ~= owned and not IsOwnedByOtherTab(frame, key) then
            return nil, "Another chat window is called " .. name .. "."
        end
    end
    local combatLogName = GetWindowName(2)
    if Lower(name) == Lower(combatLogName ~= "" and combatLogName or (COMBAT_LOG or "Combat Log")) then
        return nil, "The Combat Log already uses that name."
    end
    return name
end

function addon:RenameTab(key, name)
    local tab = self:GetTab(key)
    if not tab then
        return false, "That tab doesn't exist anymore."
    end
    local validName, err = self:ValidateTabName(key, name)
    if not validName then
        return false, err
    end
    tab.name = validName
    return true
end

function addon:TabHasMessageType(key, messageType)
    local tab = self:GetTab(key)
    local any = false
    for _, group in ipairs(messageType.groups) do
        if GroupExists(group) then
            any = true
            if not IndexOf(tab.groups, group) then
                return false
            end
        end
    end
    return any
end

function addon:SetTabMessageType(key, messageType, enabled)
    local tab = self:GetTab(key)
    if not tab then
        return
    end
    for _, group in ipairs(messageType.groups) do
        local index = IndexOf(tab.groups, group)
        if enabled and not index and GroupExists(group) then
            tab.groups[#tab.groups + 1] = group
        elseif not enabled and index then
            table.remove(tab.groups, index)
        end
    end
end

function addon:ClearTabMessages(key)
    local tab = self:GetTab(key)
    if tab then
        tab.groups = {}
    end
end

function addon:TabHasChannel(key, name)
    local tab = self:GetTab(key)
    return tab and IndexOfInsensitive(tab.channels, name) ~= nil
end

-- The tab's configured channel that refers to this joined channel, if any.
function addon:TabChannelFor(key, joined, joinedList)
    local tab = self:GetTab(key)
    joinedList = joinedList or self:GetJoinedChannels()
    for _, configured in ipairs(tab.channels) do
        local match = self:ResolveChannel(configured, joinedList)
        if match and match.name == joined.name then
            return configured
        end
    end
    return nil
end

function addon:SetTabChannel(key, name, enabled)
    local tab = self:GetTab(key)
    if not tab then
        return
    end
    local index = IndexOfInsensitive(tab.channels, name)
    if enabled and not index then
        tab.channels[#tab.channels + 1] = Trim(name)
    elseif not enabled and index then
        table.remove(tab.channels, index)
    end
end

function addon:SetTabCommunities(key, enabled)
    local tab = self:GetTab(key)
    if tab then
        tab.communities = enabled and true or false
    end
end

-- Names of other enabled tabs that also show a message type / channel / communities.
function addon:TabsShowing(kind, value, exceptKey, joinedList)
    local names = {}
    local function check(key)
        local tab = P().tabs[key]
        if key == exceptKey or not tab.enabled then
            return
        end
        local hit = false
        if kind == "type" then
            hit = self:TabHasMessageType(key, value)
        elseif kind == "channel" then
            hit = self:TabChannelFor(key, value, joinedList) ~= nil
        elseif kind == "communities" then
            hit = tab.communities
        end
        if hit then
            names[#names + 1] = self:GetTabName(key)
        end
    end
    check("main")
    for _, key in ipairs(P().tabOrder) do
        check(key)
    end
    return names
end

function addon:MoveTab(key, delta)
    local order = P().tabOrder
    local index = IndexOf(order, key)
    local target = index and (index + delta)
    if not index or target < 1 or target > #order then
        return false
    end
    order[index], order[target] = order[target], order[index]
    return true
end

function addon:SetTabPosition(key, position)
    local order = P().tabOrder
    local index = IndexOf(order, key)
    if not index then
        return false
    end
    table.remove(order, index)
    position = Clamp(position, 1, #order + 1)
    table.insert(order, position, key)
    return true
end

local function UniqueName(base)
    local name, suffix = base, 1
    while not addon:ValidateTabName(nil, name) do
        suffix = suffix + 1
        name = base .. " " .. suffix
    end
    return name
end

-- source: an existing tab to duplicate. template: an entry of TAB_TEMPLATES.
function addon:CreateCustomTab(source, template)
    local profile = P()
    if #profile.tabOrder >= MAX_TABS then
        return nil, "You have " .. MAX_TABS .. " tabs, the most allowed. Delete one first."
    end
    local key
    repeat
        key = "custom" .. profile.nextCustomId
        profile.nextCustomId = profile.nextCustomId + 1
    until not profile.tabs[key]

    local tab
    if source then
        tab = DeepCopy(source)
        tab.name = UniqueName(Trim(source.name or "Tab") .. " Copy")
        tab.adopt = nil
        tab.enabled = true
    elseif template then
        tab = {
            enabled = true,
            name = UniqueName(template.name),
            groups = DeepCopy(template.groups or {}),
            channels = DeepCopy(template.channels or {}),
            communities = template.communities,
        }
    else
        tab = { enabled = true, name = UniqueName("New Tab"), groups = {}, channels = {} }
    end
    FixTab(key, tab)
    profile.tabs[key] = tab

    local position = #profile.tabOrder + 1
    if source then
        for index, otherKey in ipairs(profile.tabOrder) do
            if profile.tabs[otherKey] == source then
                position = index + 1
            end
        end
    end
    table.insert(profile.tabOrder, position, key)
    return key
end

function addon:DeleteTab(key)
    if self:TabKind(key) ~= "custom" or not P().tabs[key] then
        return false
    end
    CloseOwnedFrame(key)
    P().tabs[key] = nil
    local index = IndexOf(P().tabOrder, key)
    if index then
        table.remove(P().tabOrder, index)
    end
    return true
end

function addon:RestoreDefaultTabs()
    local profile, tabs = P(), DefaultTabs()
    self:KeepOwnChannels(tabs)
    for key in pairs(profile.tabs) do
        if self:TabKind(key) == "custom" then
            CloseOwnedFrame(key)
        end
    end
    profile.tabs = tabs
    profile.tabOrder = DeepCopy(DEFAULT_TAB_ORDER)
end

function addon:ResetAppearance()
    P().appearance = DefaultAppearance()
end

-- How many of the chat window slots are in use, split into reserved
-- (main tab, Combat Log...) and the rest.
function addon:GetWindowUsage()
    local reserved, used = 0, 0
    for id = 1, NumChatWindows() do
        if id <= NumReservedWindows() then
            reserved = reserved + 1
        elseif IsWindowActive(id) then
            used = used + 1
        end
    end
    return reserved, used, NumChatWindows()
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function PrintHelp()
    Print(COMMAND .. " - open settings")
    Print(COMMAND .. " apply - update your chat tabs now")
    Print(COMMAND .. " tab <name> on|off - turn a tab on or off")
    Print(COMMAND .. " minimap - show or hide the minimap button")
    Print(COMMAND .. " reset - reset this character's profile")
end

local function HandleSlashCommand(message)
    local command = Lower(message)

    if command == "" or command == "options" or command == "settings" or command == "config" then
        addon:OpenWindow()
    elseif command == "help" then
        PrintHelp()
    elseif command == "apply" then
        addon:Apply(true, false, true)
    elseif command == "list" then
        Print("Main tab: " .. addon:GetTabName("main"))
        for index, key in ipairs(P().tabOrder) do
            local tab = P().tabs[key]
            Print(index .. ". " .. tab.name .. (tab.enabled and "" or " (off)"))
        end
    elseif command == "enable" or command == "disable" then
        P().active = command == "enable"
        addon:Apply(true)
    elseif command == "reset" then
        addon:ResetProfile()
        Print("Profile reset.")
    elseif command == "minimap" then
        local shown = db.ui.minimap.hidden
        addon:SetMinimapButtonShown(shown)
        Print(shown and "Minimap button shown." or "Minimap button hidden. Type " .. COMMAND .. " minimap to show it again.")
    else
        local query, state = command:match("^tab%s+(.-)%s+(%a+)$")
        if query and (state == "on" or state == "off") then
            local key = addon:FindTabKey(query)
            if key and key ~= "main" then
                addon:SetTabEnabled(key, state == "on")
                addon:Apply(false)
                Print(P().tabs[key].name .. " " .. state .. ".")
            else
                Print("No tab called " .. query .. ". Type " .. COMMAND .. " list.")
            end
            return
        end
        Print("Unknown command. Type " .. COMMAND .. " help.")
    end
end

---------------------------------------------------------------------------
-- Startup and events
---------------------------------------------------------------------------

local function OnLoginApply()
    loginApplied = true
    addon:Apply(false)
end

local function ScheduleChannelRefresh()
    if channelRefreshQueued or not loginApplied or not C_Timer then
        return
    end
    channelRefreshQueued = true
    C_Timer.After(CHANNEL_REFRESH_DELAY, function()
        channelRefreshQueued = false
        if P().active then
            addon:Apply(false, true)
        end
    end)
end

-- The player renamed a window in the game's own menu, so its tab takes the name. Otherwise
-- the next update wouldn't know the window and would open a second one.
local function OnWindowRenamed(frame, name, doNotSave)
    if doNotSave then
        return
    end
    local id = frame:GetID()
    local function rename(key)
        local tab = P().tabs[key]
        local validName = tab and addon:ValidateTabName(key, name)
        if validName and validName ~= tab.name then
            tab.name = validName
            if addon.OnChannelsChanged then
                addon:OnChannelsChanged() -- redraws the settings window
            end
        end
    end
    if frame == MainFrame() then
        -- "General" also comes from Reset Chat Windows.
        if P().tabs.main.name ~= "" and name ~= GENERAL then
            charDB.mainName = GetWindowName(id) -- so another profile can take it away again
            rename("main")
        elseif addon.OnChannelsChanged then
            addon:OnChannelsChanged() -- the name box shows the window's name
        end
        return
    end
    for key, owned in pairs(charDB.owned) do
        if type(owned) == "table" and owned.id == id then
            if IsWindowActive(id) then
                -- Before the redraw, which looks for the window by its name. The next update takes a
                -- name away that the tab can't have.
                owned.name = GetWindowName(id)
                rename(key)
            else
                charDB.owned[key] = nil -- closed, and the game now opens another window in its place
            end
        end
    end
end

local function RestyleSoon()
    if C_Timer then
        C_Timer.After(0, ApplyAppearance)
    else
        ApplyAppearance()
    end
end

function addon:OnAddonLoaded()
    if type(ChatTabsOrganizerDB) ~= "table" then
        ChatTabsOrganizerDB = {}
    end
    if type(ChatTabsOrganizerCharDB) ~= "table" then
        ChatTabsOrganizerCharDB = {}
    end
    db = ChatTabsOrganizerDB
    charDB = ChatTabsOrganizerCharDB
    self.db = db

    MigrateDatabase()
    EnsureStructure()
    EnsureCharStructure()

    if self.RegisterSettingsEntry then
        local ok, err = pcall(self.RegisterSettingsEntry, self)
        if not ok then
            Print("Couldn't add the settings entry (" .. tostring(err) .. "). Type " .. COMMAND .. " to open settings.")
        end
    end

    if self.CreateMinimapButton then
        local ok, err = pcall(self.CreateMinimapButton, self)
        if not ok then
            Print("Couldn't add the minimap button (" .. tostring(err) .. ").")
        end
    end

    if hooksecurefunc then
        if FCF_OpenTemporaryWindow then
            hooksecurefunc("FCF_OpenTemporaryWindow", RestyleSoon)
        end
        if FCF_OpenNewWindow then
            hooksecurefunc("FCF_OpenNewWindow", RestyleSoon)
        end
        if FCF_SetWindowName then
            hooksecurefunc("FCF_SetWindowName", OnWindowRenamed)
        end
        -- "Reset Chat Windows" and /resetchat bring the Combat Log back.
        if FCF_ResetChatWindows then
            hooksecurefunc("FCF_ResetChatWindows", function()
                charDB.combatLog.hidden = false
                charDB.owned = {}
                if C_Timer then
                    C_Timer.After(0.5, function()
                        addon:Apply(false, false, true)
                    end)
                end
            end)
        end
    end

    SLASH_CHATTABSORGANIZER1 = COMMAND
    SLASH_CHATTABSORGANIZER2 = "/chattabs"
    SlashCmdList.CHATTABSORGANIZER = HandleSlashCommand
end

-- Addon Compartment (the addons button by the minimap).
function ChatTabsOrganizer_OnCompartmentClick()
    addon:OpenWindow()
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON_NAME then
            self:UnregisterEvent("ADDON_LOADED")
            addon:OnAddonLoaded()
            self:RegisterEvent("PLAYER_ENTERING_WORLD")
            self:RegisterEvent("CHANNEL_UI_UPDATE")
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        local isInitialLogin, isReloadingUi = ...
        if isInitialLogin or isReloadingUi then
            if C_Timer then
                C_Timer.After(LOGIN_APPLY_DELAY, OnLoginApply)
            else
                OnLoginApply()
            end
        end
    elseif event == "CHANNEL_UI_UPDATE" then
        ScheduleChannelRefresh()
        if addon.OnChannelsChanged then
            addon:OnChannelsChanged()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        local pending = pendingApply
        pendingApply = nil
        if pending then
            addon:Apply(pending.verbose, pending.light, pending.reorder)
        end
    end
end)
