-- Chat windows, channels and saved settings, without the settings window: logins, a second
-- character, channels that come and go, fights.
--   python -B tests\run.py test_core.lua

local function check(cond, label, detail) return Check(label, cond and true or false, detail) end
local function eq(got, want, label)
    return check(got == want, label, ("got %s, wanted %s"):format(tostring(got), tostring(want)))
end
local function section(name, fn)
    local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
    check(ok, "section: " .. name, err)
end
local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

---------------------------------------------------------------------------
-- Characters. The game keeps chat windows and channels per character.
---------------------------------------------------------------------------

local ns
local characters, current = {}, nil

local function saveWindows()
    local out = { dock = {} }
    for id = 1, 10 do
        if CHAT_WINDOWS[id].docked then out.dock[#out.dock + 1] = id end
    end
    table.sort(out.dock, function(a, b) return CHAT_WINDOWS[a].docked < CHAT_WINDOWS[b].docked end)
    for id = 1, 10 do
        local frame = _G["ChatFrame" .. id]
        out[id] = { window = copy(CHAT_WINDOWS[id]), groups = copy(frame.messageTypeList), channels = copy(frame.channelList), place = copy(frame.place) }
    end
    return out
end
local function loadWindows(saved)
    GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES = {}
    for id = 1, 10 do
        local frame, w = _G["ChatFrame" .. id], saved[id]
        CHAT_WINDOWS[id] = copy(w.window)
        frame.messageTypeList, frame.channelList, frame.place = copy(w.groups), copy(w.channels), copy(w.place)
        frame.events, frame.isDocked, frame.hiddenLines = { CHAT_MSG_COMMUNITIES_CHANNEL = true }, nil, nil
        for _, group in ipairs(frame.messageTypeList) do
            for _, event in ipairs(ChatTypeGroup[group]) do frame.events[event] = true end
        end
    end
    for i, id in ipairs(saved.dock) do
        GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES[i] = _G["ChatFrame" .. id]
        _G["ChatFrame" .. id].isDocked = i
    end
    GENERAL_CHAT_DOCK.selected = nil -- the main window comes up first
end
local fresh = saveWindows()
fresh[1].channels = { "General", "Trade", "LocalDefense" }

local function joined(names)
    CHANNELS = {}
    for i, name in ipairs(names) do CHANNELS[i] = { i, name } end
end
-- Changes a new character's windows before it logs in for the first time.
local function newCharacter(name, change, channels)
    local windows = copy(fresh)
    if change then change(windows) end
    characters[name] = { windows = windows, channels = channels or { "General", "Trade", "LocalDefense" } }
end
local function logout()
    if current then
        Advance(5)
        characters[current].windows, characters[current].db = saveWindows(), ChatTabsOrganizerCharDB
        current = nil
    end
end
local function login(name, wait)
    logout()
    UnhookAll()
    ResetUI()
    local who = characters[name]
    current, PLAYER, ChatTabsOrganizerCharDB = name, name, who.db
    loadWindows(who.windows)
    joined(who.channels)
    ns = LoadAddon(ADDON_DIR)
    Fire("ADDON_LOADED", ADDON_NAME)
    Fire("PLAYER_ENTERING_WORLD", true, false)
    Advance(wait or 3)
end
-- Forgets everything the addon saved, for every character.
local function wipeSettings()
    logout()
    ChatTabsOrganizerDB, ChatTabsOrganizerCharDB, characters = nil, nil, {}
end

local function windowNamed(name)
    for id = 1, 10 do
        if CHAT_WINDOWS[id].name == name and FCF_IsChatWindowIndexActive(id) then return _G["ChatFrame" .. id] end
    end
end
local function openWindows()
    local out = {}
    for id = 1, 10 do
        if FCF_IsChatWindowIndexActive(id) then out[#out + 1] = CHAT_WINDOWS[id].name end
    end
    return table.concat(out, ", ")
end
-- /join: the game shows a new channel in the main window right away.
local function slashJoin(name)
    CHANNELS[#CHANNELS + 1] = { #CHANNELS + 1, name }
    ChatFrame1:AddChannel(name)
    Fire("CHANNEL_UI_UPDATE")
    Advance(3)
end

---------------------------------------------------------------------------

section("a login that changes nothing", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    local windows = openWindows()
    logout()
    DOCK_CHANGES = 0
    login("Aa")
    Advance(5)
    eq(openWindows(), windows, "the same windows are open")
    eq(DOCK_CHANGES, 0, "and the dock is left alone")
end)

section("a window the player took out of the dock", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    local guild = windowNamed("Guild")
    SimUndock(guild, 900, 120)
    ns:SetTabPosition("trade", 1)
    ns:Apply(false, false, true)
    eq(guild.place and guild.place[1], 900, "stays where it is when tabs are reordered")
    eq(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES[2], windowNamed("Trade"), "the other tabs are in the new order")
    ns:SetTabEnabled("loot", true)
    ns:Apply(false)
    check(windowNamed("Loot"), "a tab is turned on")
    eq(guild.place and guild.place[1], 900, "and the window is still where it was")
    logout()
    login("Aa")
    eq(guild.place and guild.place[1], 900, "also after the next login")
end)

section("communities the player had in chat before", function()
    wipeSettings()
    newCharacter("Aa", function(windows)
        windows[1].channels = { "General", "Community:7:1" }
        windows[4].window.name, windows[4].window.shown, windows[4].channels = "Friends", true, { "Community:7:1" }
        windows[4].groups = { "GUILD" }
        windows[4].place = { 700, 300 }
    end, { "General", "Community:7:1" })
    login("Aa")
    check(ChatFrame1:ContainsChannel("Community:7:1"), "stay in the main window")
    check(windowNamed("Friends"):ContainsChannel("Community:7:1"), "and in a window of the player's own")
    eq(windowNamed("Friends").place and windowNamed("Friends").place[1], 700, "which stays where it was")
    check(ns:GetTab("main").communities, "the chip is on")
end)

section("one community after All Communities", function()
    wipeSettings()
    newCharacter("Aa", nil, { "General", "Community:7:1" })
    login("Aa")
    ns:SetTabCommunities("guild", true)
    ns:Apply(false)
    ns:SetTabCommunities("guild", false)
    ns:Apply(false)
    ns:SetTabChannel("guild", "Community:7:1", true)
    ns:Apply(false)
    local guild = windowNamed("Guild")
    check(guild:ContainsChannel("Community:7:1"), "it is in the window")
    check(guild.events.CHAT_MSG_COMMUNITIES_CHANNEL, "and the window still listens to communities")
end)

section("channel notices while the channels are still coming", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    logout()
    characters.Aa.channels = {} -- the game joins them a few seconds after the login
    login("Aa")
    check(ChatFrame1:ContainsMessageGroup("CHANNEL"), "the main window keeps them")
    check(windowNamed("Trade"):ContainsMessageGroup("CHANNEL"), "and so does a tab with channels")
    check(not windowNamed("Guild"):ContainsMessageGroup("CHANNEL"), "a tab without channels has none")
end)

section("channels whose names start the same", function()
    wipeSettings()
    newCharacter("Aa", nil, { "General", "Raid-Heals", "Raid", "\208\156\208\184\209\128\208\176", "\208\156\208\184\209\128" })
    login("Aa")
    ns:SetTabChannel("guild", "Raid", true)
    ns:SetTabChannel("guild", "\208\156\208\184\209\128", true)
    ns:Apply(false)
    local guild = windowNamed("Guild")
    check(guild:ContainsChannel("Raid"), "a tab gets the channel it names")
    check(not guild:ContainsChannel("Raid-Heals"), "not one that starts the same")
    check(guild:ContainsChannel("\208\156\208\184\209\128"), "also in Cyrillic")
    check(not guild:ContainsChannel("\208\156\208\184\209\128\208\176"), "where a longer word is another channel")
    local on = {}
    for _, channel in ipairs(ns:GetJoinedChannels()) do
        if ns:TabChannelFor("guild", channel) then on[#on + 1] = channel.number end
    end
    eq(table.concat(on, " "), "3 5", "and only their chips are on")
    CHANNELS = { { 1, "General" }, { 2, "Trade - City" }, { 3, "Services" } }
    check(ns:ResolveChannel("Trade"), "Trade still matches Trade - City")
    CHANNELS = { { 1, "Tradesmen" }, { 2, "\208\156\208\184\209\128\208\176" } }
    check(not ns:ResolveChannel("Trade"), "but not Tradesmen")
    check(not ns:ResolveChannel("\208\156\208\184\209\128"), "nor a longer word in Cyrillic")
end)

section("a channel the player joins in the game", function()
    wipeSettings()
    newCharacter("Aa")
    newCharacter("Bb", function(windows) windows[1].channels = { "General", "Trade", "raidnight" } end, { "General", "Trade", "raidnight" })
    login("Aa")
    slashJoin("friends")
    check(ChatFrame1:ContainsChannel("friends"), "stays in the window the game put it in")
    check(ns:TabHasChannel("main", "friends"), "and its chip is on")
    ns:Apply(false, false, true)
    check(ChatFrame1:ContainsChannel("friends"), "also after a change in the settings")
    characters.Aa.channels = { "General", "Trade", "LocalDefense", "friends" }
    logout()
    login("Aa")
    check(ChatFrame1:ContainsChannel("friends"), "and after the next login")
    ns:SetTabChannel("main", "friends", false)
    ns:Apply(false)
    check(not ChatFrame1:ContainsChannel("friends"), "until its chip is turned off")
    Fire("CHANNEL_UI_UPDATE")
    Advance(3)
    logout()
    login("Aa")
    check(not ns:TabHasChannel("main", "friends") and not ChatFrame1:ContainsChannel("friends"), "it stays off")

    table.remove(CHANNELS) -- /leave
    ChatFrame1:RemoveChannel("friends")
    Fire("CHANNEL_UI_UPDATE")
    Advance(3)
    slashJoin("friends")
    check(ChatFrame1:ContainsChannel("friends"), "joining it again shows it again")

    -- A channel that comes back late after a login is not a new one.
    ns:SetTabChannel("main", "friends", false)
    ns:Apply(false)
    logout()
    characters.Aa.windows[1].channels[#characters.Aa.windows[1].channels + 1] = "friends"
    characters.Aa.channels = { "General", "Trade", "LocalDefense" }
    login("Aa")
    CHANNELS[#CHANNELS + 1] = { 4, "friends" }
    Fire("CHANNEL_UI_UPDATE")
    Advance(3)
    check(not ns:TabHasChannel("main", "friends"), "a channel that is late after a login doesn't turn its chip on")

    login("Bb")
    check(ChatFrame1:ContainsChannel("raidnight"), "another character on the same profile keeps the channels it had")
    check(ns:TabHasChannel("main", "raidnight"), "with the chip on")

    -- A channel a tab already shows goes there only.
    ns:SetTabChannel("guild", "officers", true)
    ns:Apply(false)
    slashJoin("officers")
    check(windowNamed("Guild"):ContainsChannel("officers"), "a channel one of the tabs asks for goes to that tab")
    check(not ChatFrame1:ContainsChannel("officers"), "and leaves the main window")
end)

section("a private channel in a window of the player's own that a tab takes over", function()
    local function own(name)
        return function(windows)
            windows[4].window.name, windows[4].window.shown = name, true
            windows[4].groups, windows[4].channels = { "GUILD" }, { "raidnight" }
        end, { "General", "raidnight" }
    end
    wipeSettings()
    newCharacter("Aa", own("guild"))
    login("Aa")
    check(windowNamed("Guild"):ContainsChannel("raidnight"), "stays in the Guild tab")
    check(not ChatFrame1:ContainsChannel("raidnight"), "only there")
    wipeSettings()
    newCharacter("Aa", own("Loot"))
    login("Aa")
    check(windowNamed("Loot"):ContainsChannel("raidnight"), "a tab that is off leaves the window alone")
    ns:SetTabEnabled("loot", true)
    ns:Apply(false)
    check(windowNamed("Loot"):ContainsChannel("raidnight"), "and keeps the channel once it is on")
end)

section("a joined channel whose name starts like one of the game's", function()
    wipeSettings()
    newCharacter("Aa", nil, { "General", "LocalDefense" })
    login("Aa")
    slashJoin("Trade-EU") -- outside a city, where Trade itself is not there
    check(ChatFrame1:ContainsChannel("Trade-EU"), "stays where the game put it")
    eq(ns:TabChannelFor("main", ns:GetJoinedChannels()[3]), "Trade-EU", "its chip is its own, not the one of Trade")
    table.insert(CHANNELS, 2, { 2, "Trade" })
    Fire("CHANNEL_UI_UPDATE")
    Advance(3)
    check(ChatFrame1:ContainsChannel("Trade-EU"), "also in a city")
    check(not windowNamed("Trade"):ContainsChannel("Trade-EU"), "where the Trade tab shows Trade only")
    slashJoin("Raid")
    table.remove(CHANNELS)
    ChatFrame1:RemoveChannel("Raid")
    Fire("CHANNEL_UI_UPDATE")
    Advance(3)
    slashJoin("Raid-Heals")
    slashJoin("Raid")
    check(ChatFrame1:ContainsChannel("Raid-Heals"), "nor does a channel of the player's own with a shorter name hide it")
end)

section("the player's own channels after a reset", function()
    local resets = {
        ["Reset Profile"] = function() ns:ResetProfile() end,
        ["Restore Default Tabs"] = function() ns:RestoreDefaultTabs(); ns:Apply(false, false, true) end,
    }
    for name, reset in pairs(resets) do
        local function start()
            wipeSettings()
            newCharacter("Aa")
            login("Aa")
            for _, channel in ipairs({ "friends", "officers", "raidnight", "quiet" }) do slashJoin(channel) end
            ns:SetTabChannel("main", "quiet", false)
            ns:SetTabChannel("main", "officers", false)
            ns:SetTabChannel("guild", "officers", true)
            local custom = ns:CreateCustomTab(nil, { name = "Mine", channels = { "raidnight" } })
            ns:SetTabChannel("main", "raidnight", false)
            ns:Apply(false)
            check(not ChatFrame1:ContainsChannel("raidnight") and windowNamed("Mine"):ContainsChannel("raidnight"), name .. ": before")
            characters.Aa.channels = { "General", "Trade", "LocalDefense", "friends", "officers", "raidnight", "quiet" }
        end
        local function after(moment)
            eq(openWindows(), "General, Guild, Party, Communities, Trade", name .. moment .. ": the default tabs")
            for _, channel in ipairs({ "friends", "officers", "raidnight" }) do
                check(ChatFrame1:ContainsChannel(channel), name .. moment .. ": " .. channel .. " shows in the main tab")
                check(ns:TabHasChannel("main", channel), "with its chip on")
            end
            check(not windowNamed("Guild"):ContainsChannel("officers"), "the Guild tab is as it was at first")
            check(not ChatFrame1:ContainsChannel("quiet"), "a channel that showed nowhere stays off")
            check(ChatFrame1:ContainsChannel("General") and not ChatFrame1:ContainsChannel("Trade"), "the game's channels are the default ones")
        end
        start()
        reset()
        after("")
        logout()
        login("Aa")
        after(" and a login")

        start()
        COMBAT = true
        reset()
        COMBAT = false
        Fire("PLAYER_REGEN_ENABLED")
        after(" in a fight")

        -- The second one finds the old windows still open, though their tabs are gone.
        start()
        COMBAT = true
        ns:RestoreDefaultTabs()
        ns:Apply(false, false, true)
        reset()
        COMBAT = false
        Fire("PLAYER_REGEN_ENABLED")
        after(" after another reset in the same fight")

        -- In an encounter the names of the player's channels can't be read.
        start()
        local list = GetChannelList
        function GetChannelList() return 1, "General", false, 4, SECRET, false end
        reset()
        GetChannelList = list
        Fire("CHANNEL_UI_UPDATE")
        Advance(3)
        check(ChatFrame1:ContainsChannel("friends"), name .. " in an encounter: what the main window showed stays")
    end
end)

section("a community the player adds to a window in the game", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    for _, key in ipairs({ "main", "communities" }) do ns:SetTabCommunities(key, false) end
    ns:Apply(false)
    local guild = windowNamed("Guild")
    CHANNELS[#CHANNELS + 1] = { 4, "Community:7:1" }
    guild:AddChannel("Community:7:1")
    Fire("CHANNEL_UI_UPDATE")
    Advance(3)
    check(guild:ContainsChannel("Community:7:1"), "stays there")
    check(guild.events.CHAT_MSG_COMMUNITIES_CHANNEL, "and its messages arrive")
    check(not ChatFrame1:ContainsChannel("Community:7:1"), "only there")
end)

section("changes during a fight", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    local key = ns:CreateCustomTab(nil, ns.TAB_TEMPLATES[1])
    ns:Apply(false)
    local name = ns:GetTabName(key)
    check(windowNamed(name), "a tab of the player's own is open")
    ns:GetProfile().hideCombatLog = true
    ns:Apply(false)
    COMBAT = true
    local before = DOCK_CHANGES
    ns:DeleteTab(key)
    ns:Apply(false)
    eq(DOCK_CHANGES, before, "deleting it leaves the dock alone")
    ns:GetProfile().active = false
    ns:Apply(true)
    eq(DOCK_CHANGES, before, "turning the addon off too")
    ns:GetProfile().active = true
    ns:Apply(true)
    ns:CreateCustomTab(nil, ns.TAB_TEMPLATES[2])
    ns:RestoreDefaultTabs()
    ns:Apply(false, false, true)
    eq(DOCK_CHANGES, before, "and restoring the default tabs")
    COMBAT = false
    Fire("PLAYER_REGEN_ENABLED")
    check(not windowNamed(name), "the window closes after the fight")
    COMBAT = true
    ns:GetProfile().active = false
    ns:Apply(false)
    check(not ns.IsCombatLogShown(), "the Combat Log waits as well")
    COMBAT = false
    Fire("PLAYER_REGEN_ENABLED")
    check(ns.IsCombatLogShown(), "and is back after the fight")
end)

section("renaming the Default profile", function()
    wipeSettings()
    newCharacter("Aa")
    newCharacter("Bb")
    login("Aa")
    ns:NewProfile("Alts")
    ns:NewProfile("Raiding")
    ns:NewProfile("Zoo")
    ns:SetTabMessageType("guild", ns.MESSAGE_TYPES[1], true)
    check(ns:RenameProfile("Default", "Mine"), "it can be renamed")
    eq(ns:GetProfileName(), "Mine", "the character stays on it")
    eq(table.concat(ns:ProfileUsers("Mine"), " "), ns:GetCharacterKey(), "and is listed as its user")
    login("Bb")
    eq(ns:GetProfileName(), "Mine", "so does a character that never picked a profile")
    login("Aa")
    eq(ns:GetProfileName(), "Mine", "also after the next login")
    local ok, fallback = ns:DeleteProfile("Mine")
    check(ok, "it can be deleted")
    eq(ns:GetProfileName(), fallback, "and the character is on the profile it was told")
    login("Bb")
    eq(ns:GetProfileName(), fallback, "every other character too")
end)

section("settings from 0.3.7, where the Default profile was renamed", function()
    -- What 0.3.7 left behind: nothing says which profile was the Default one, and it used the first it found.
    local function upgrade(names)
        wipeSettings()
        newCharacter("Aa")
        newCharacter("Bb")
        login("Aa")
        logout()
        local db = ChatTabsOrganizerDB
        local profile = db.profiles.Default
        db.profiles, db.chars, db.defaultProfile = {}, {}, nil
        for _, name in ipairs(names) do db.profiles[name] = copy(profile) end
        characters.Aa.db.channels, characters.Aa.db.mainName = nil, nil
        return next(db.profiles)
    end
    for _, names in ipairs({ { "Mine" }, { "Mine", "Raiding", "Zoo" }, { "Zoo", "Mine" } }) do
        local old = upgrade(names)
        login("Bb")
        eq(ns:GetProfileName(), old, "a character that never picked one stays on the profile it had")
        login("Aa")
        for _, name in ipairs({ "Alts", "Beta" }) do
            ns:NewProfile(name, ns:GetProfileName())
            ns:UseProfile(name)
        end
        login("Bb")
        eq(ns:GetProfileName(), old, "also after another character made new ones")
        login("Aa")
        eq(ns:GetProfileName(), "Beta", "which stays on its own")
        ns:RenameProfile(old, "Main")
        login("Bb")
        eq(ns:GetProfileName(), "Main", "and it follows a new name")
    end
    upgrade({ "Default", "Mine" })
    login("Bb")
    eq(ns:GetProfileName(), "Default", "with a Default profile that one is used, as before")
end)

section("room for a tab when every chat window is in use", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    for _, key in ipairs({ "whispers", "localChannels", "loot" }) do ns:SetTabEnabled(key, true) end
    ns:Apply(false)
    ns:SetTabPosition(ns:CreateCustomTab(nil, { name = "Mine" }), 1)
    local result = ns:Apply(false, false, true)
    eq(table.concat(result.missingNames), "Mine", "one tab too many finds no window")
    ns:SetTabEnabled("loot", false)
    result = ns:Apply(false, false, true)
    eq(#result.missingNames, 0, "turning off a tab after it in the list makes room at once")
    check(windowNamed("Mine") and not windowNamed("Loot"), "for that tab", openWindows())
    eq(result.closed, 1, "one window was closed")
end)

section("the main tab's name with another profile", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    local _, plain = ns:NewProfile("Plain")
    ns:RenameTab("main", "Chat")
    ns:Apply(false)
    eq(CHAT_WINDOWS[1].name, "Chat", "it is renamed")
    ns:UseProfile(plain)
    eq(CHAT_WINDOWS[1].name, "General", "a profile without a name of its own puts the game's name back")
    ns:UseProfile("Default")
    eq(CHAT_WINDOWS[1].name, "Chat", "and back again")
    ns:UseProfile(plain)
    FCF_SetWindowName(ChatFrame1, "Main") -- the player, in the game's own menu
    ns:Apply(false)
    eq(CHAT_WINDOWS[1].name, "Main", "a name given in the game's menu is left alone")

    for _, name in ipairs({ "Everything", "", ("x"):rep(31), "Guild" }) do -- the last three are refused
        ns:UseProfile("Default")
        FCF_SetWindowName(ChatFrame1, name)
        ns:UseProfile(plain)
        eq(CHAT_WINDOWS[1].name, "General", ("'%s' in the game's menu doesn't follow to a profile without a name"):format(name))
    end
    ns:UseProfile("Default")
    eq(CHAT_WINDOWS[1].name, "Everything", "the profile keeps the one it could take")
end)

section("a tab renamed in the game's own menu", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    local guild = windowNamed("Guild")
    FCF_SetWindowName(guild, "Guildies")
    ns:Apply(false)
    eq(ns:GetTabName("guild"), "Guildies", "has that name in the settings")
    check(not windowNamed("Guild"), "no second window opens", openWindows())
    logout()
    login("Aa")
    check(windowNamed("Guildies") and not windowNamed("Guild"), "nor after the next login", openWindows())
    -- Closed by the player, and the game gives the slot to a window of their own.
    FCF_Close(guild)
    eq(FCF_OpenNewWindow("Mine"), guild, "a new window in the slot of a closed one")
    eq(ns:GetTabName("guild"), "Guildies", "doesn't rename the tab")
    ns:Apply(false)
    check(windowNamed("Mine") and windowNamed("Guildies"), "both are open after that", openWindows())

    ns:RenameTab("main", "Chat")
    ns:Apply(false)
    FCF_SetWindowName(ChatFrame1, "Everything")
    ns:Apply(false)
    eq(ns:GetTabName("main"), "Everything", "the main tab follows as well")
    FCF_SetWindowName(ChatFrame1, GENERAL) -- what Reset Chat Windows does
    ns:Apply(false)
    eq(CHAT_WINDOWS[1].name, "Everything", "but a reset doesn't take its name")
end)

section("a name from the game's own menu that a tab can't have", function()
    local LONG = ("x"):rep(31) -- the game takes 31 letters
    for _, case in ipairs({ { "guild", "" }, { "guild", LONG }, { "guild", "Party" }, { "trade", "Guild" }, { "guild", "Loot" } }) do
        wipeSettings()
        newCharacter("Aa")
        login("Aa")
        local windows, name = openWindows(), ns:GetTabName(case[1])
        FCF_SetWindowName(windowNamed(name), case[2])
        logout()
        login("Aa")
        eq(ns:GetTabName(case[1]), name, ("%s called '%s' keeps its name in the settings"):format(name, case[2]))
        eq(openWindows(), windows, "and gets it back at the next login, without another window")
    end
end)

section("a tab can't take the name of a window of the player's own", function()
    for _, way in ipairs({ "the game's own menu", "the settings" }) do
        wipeSettings()
        newCharacter("Aa")
        login("Aa")
        slashJoin("friends")
        ns:SetTabChannel("main", "friends", false)
        ns:Apply(false)
        local mine = FCF_OpenNewWindow("Mine")
        mine:AddChannel("friends")
        local windows = openWindows()
        if way == "the settings" then
            local ok, err = ns:RenameTab("party", "mine")
            check(not ok and err == "Another chat window is called mine.", way .. " say why", err)
        else
            FCF_SetWindowName(windowNamed("Party"), "Mine")
        end
        ns:Apply(false)
        eq(ns:GetTabName("party"), "Party", way .. ": the tab keeps its name")
        eq(openWindows(), windows, "both windows stay")
        check(windowNamed("Mine"):ContainsChannel("friends"), "with the player's channel")
        check(ns:RenameTab("party", "Group") and ns:RenameTab("party", "Party"), "other names are fine")
    end
end)

section("reordering after a fight with hidden chat lines", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    local party = windowNamed("Party")
    party.hiddenLines = true
    ns:SetTabPosition("party", #ns:GetTabOrder())
    ns:Apply(false, false, true)
    eq(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES[#GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES], party, "the tab moves")
    logout()
    local saved = {}
    for i, id in ipairs(characters.Aa.windows.dock) do saved[i] = characters.Aa.windows[id].window.name end
    eq(table.concat(saved, ", "), "General, Guild, Communities, Trade, Party", "and the game remembers it for the next login")
end)

section("which tab is in front", function()
    wipeSettings()
    newCharacter("Aa")
    login("Aa")
    local function front() return CHAT_WINDOWS[FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK).id].name end
    eq(front(), "General", "after the first login the main window")
    ns:SetTabEnabled("loot", true)
    ns:Apply(false)
    eq(front(), "Loot", "a tab you turn on comes to the front")
    FCFDock_SelectWindow(GENERAL_CHAT_DOCK, windowNamed("Guild"))
    local _, name = ns:NewProfile("Other", "Default")
    ns:GetProfile().tabs.party.enabled, ns:GetProfile().tabs.trade.enabled = false, false
    ns:Apply(false)
    ns:UseProfile(name)
    eq(front(), "Guild", "another profile leaves the tab you were on in front")
end)
