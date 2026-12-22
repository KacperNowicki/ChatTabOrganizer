-- What the CurseForge screenshots show. design\tools\shots.py runs the addon and draws them:
--   python -B design\tools\shots.py ChatTabsOrganizer
-- Every name here is made up.

-- The game's own chat colours, which the fake API of the tests doesn't have.
local COLORS = {
    SAY = "FFFFFF", YELL = "FF4040", EMOTE = "FF8040", GUILD = "40FF40", OFFICER = "40C040", GUILD_ACHIEVEMENT = "40FF40",
    PARTY = "AAAAFF", PARTY_LEADER = "76C8FF", RAID = "FF7F00", RAID_LEADER = "FF4809", RAID_WARNING = "FF4800",
    INSTANCE_CHAT = "FF7F00", INSTANCE_CHAT_LEADER = "FF4809", WHISPER = "FF80FF", WHISPER_INFORM = "FF80FF",
    BN_WHISPER = "00FFF6", LOOT = "00AA00", MONEY = "FFFF00", CURRENCY = "00AA00", TRADESKILLS = "FFFFFF", SKILL = "5555FF",
    ACHIEVEMENT = "FFFF00", COMBAT_XP_GAIN = "6F6FFF", COMBAT_FACTION_CHANGE = "8080FF", COMBAT_HONOR_GAIN = "E0CA0A",
    MONSTER_SAY = "FFFF9F", MONSTER_YELL = "FF4040", MONSTER_EMOTE = "FF8040", MONSTER_WHISPER = "FFB5EB", SYSTEM = "FFFF00",
    CHANNEL = "FFC0C0", COMMUNITIES_CHANNEL = "FFC0C0", COLLECTED_APPEARANCE = "FFFF00",
}
for key, hex in pairs(COLORS) do
    local n = tonumber(hex, 16)
    ChatTypeInfo[key] = { r = math.floor(n / 65536) / 255, g = math.floor(n / 256) % 256 / 255, b = n % 256 / 255 }
end
for i = 1, 20 do ChatTypeInfo["CHANNEL" .. i] = ChatTypeInfo.CHANNEL end
for class, hex in pairs({ PRIEST = "ffffff", SHAMAN = "0070dd", ROGUE = "fff468", PALADIN = "f48cba", HUNTER = "aad372" }) do
    RAID_CLASS_COLORS[class] = { colorStr = "ff" .. hex }
end

CHANNELS = { { 1, "General - Stormwind City" }, { 2, "Trade - City" }, { 3, "LocalDefense - Stormwind City" } }

PLAYER = "Thornwick"

local ns

local function find(root, test, label)
    for _, frame in ipairs(Descendants(root)) do
        if frame:IsVisible() and test(frame) then return frame end
    end
    error("not found: " .. label, 2)
end
local function settle() SimFrames(60, 0.02) end

local function open(pane)
    ns = LoadAddon(ADDON_DIR)
    Fire("ADDON_LOADED", ADDON_NAME)
    Fire("PLAYER_ENTERING_WORLD", true, false)
    Advance(3)
    -- A main tab that shows nearly everything.
    local groups = {}
    for _, message in ipairs(ns.MESSAGE_TYPES) do
        if message.key ~= "guildAnnounce" and message.key ~= "xpRep" and message.key ~= "guildDiscord" then
            for _, group in ipairs(message.groups) do groups[#groups + 1] = group end
        end
    end
    ns:GetTab("main").groups = groups
    local appearance = ns:GetProfile().appearance
    appearance.enabled, appearance.fontKey, appearance.fontSize = true, "nunito", 14
    ns:Apply(false)
    SlashCmdList.CHATTABSORGANIZER("")
    ns.UI.state.pane = pane or "tab"
    ns.UI.Refresh()
    settle()
    return _G.ChatTabsOrganizerWindow
end
local function tabButton(window, key)
    return find(window, function(f) return f._kind == "Button" and f.key == key and f.kind end, "tab " .. key)
end

SHOTS = {
    { "01-tabs", function() return open() end },
    { "02-new-tab", function()
        local window = open()
        SimClick(tabButton(window, "trade"))
        SimClick(tabButton(window, "plus"))
        settle()
        SimHover(find(_G.ChatTabsOrganizerKitMenu, function(f) return f.item and f.item.text == "Raid" end, "the Raid row"))
        settle()
        return window
    end },
    { "03-appearance", function()
        local window = open("look")
        local appearance = ns:GetProfile().appearance
        appearance.fontKey, appearance.fontSize = "alegreya", 16
        appearance.background.r, appearance.background.g, appearance.background.b = 0.05, 0.07, 0.16
        appearance.background.alpha = 0.6
        ns:ApplyVisuals()
        ns.UI.Refresh()
        settle()
        return window
    end },
    { "04-profiles", function()
        local window = open()
        ns:RenameProfile("Default", "Main")
        ns:NewProfile("Healer", "Main")
        ns:NewProfile("Bank Alts", "Main")
        ns:UseProfile("Main")
        for name, profile in pairs({ Elarisse = "Main", Sunniva = "Healer", Grumbletoe = "Bank Alts", Brannoc = "Bank Alts" }) do
            ChatTabsOrganizerDB.chars[name .. " - " .. GetRealmName()] = profile
        end
        ns.UI.Refresh()
        ns.UI.ShowManageProfiles()
        settle()
        return window
    end },
}
