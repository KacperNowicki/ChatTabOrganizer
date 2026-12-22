-- Opens the settings window, every pane, menu and dialog with the fake WoW API.
--   python -B tests\run.py

local function check(cond, label, detail) return Check(label, cond and true or false, detail) end
local function eq(got, want, label)
    return check(got == want, label, ("got %s, wanted %s"):format(tostring(got), tostring(want)))
end
local function section(name, fn)
    local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
    check(ok, "section: " .. name, err)
end

local ns = LoadAddon(ADDON_DIR)
Fire("ADDON_LOADED", ADDON_NAME)
Fire("PLAYER_ENTERING_WORLD", true, false)
Advance(3)

local Kit, UI = ns.Kit, ns.UI
local C = Kit.C
local window
local ui = ns:GetUISettings()

local function menu() return _G.ChatTabsOrganizerKitMenu end
local function dialog() return _G.ChatTabsOrganizerKitDialog end
local function settle() SimFrames(30, 0.02) end
local function slash(text) SlashCmdList.CHATTABSORGANIZER(text) end

local function find(root, test, label)
    for _, frame in ipairs(Descendants(root)) do
        if frame:IsVisible() and test(frame) then return frame end
    end
    error("not found: " .. tostring(label), 2)
end
local function plain(text) return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function button(text, root)
    return find(root or window, function(f)
        return f._kind == "Button" and f.label and plain(f.label:GetText()) == text
    end, "button " .. text)
end
local function row(text)
    return find(menu(), function(f) return f.item and f.item.text == text end, "menu row " .. text)
end
local function tabButton(key)
    return find(window, function(f) return f._kind == "Button" and f.key == key and f.kind end, "tab " .. key)
end
-- Scrolls a pane until the frame is in view, as the player would.
local function reveal(frame)
    local child = frame
    while child and not rawget(child, "_scrollOwner") do child = child:GetParent() end
    local scroll = child._scrollOwner
    for _ = 1, 40 do
        if frame:GetBottom() >= scroll:GetBottom() then return frame end
        SimWheel(scroll, -1)
    end
    error("could not scroll to it", 2)
end
local function textRegion(text)
    for _, frame in ipairs(Descendants(window)) do
        if frame:IsVisible() then
            for _, region in ipairs(frame._regions or {}) do
                if region._kind == "FontString" and region:IsVisible() and plain(region:GetText()) == text then return region end
            end
        end
    end
    error("no text: " .. text, 2)
end
-- The first text ends above the second, without a new layout in between.
local function apart(upper, lower)
    check(textRegion(upper):GetBottom() >= textRegion(lower):GetTop(), "not drawn over each other: " .. upper)
end
local function pane(key)
    UI.state.pane = key
    UI.Refresh()
    settle()
end

section("loading", function()
    eq(Kit.TITLE, "Chat Tabs Organizer", "the chat prefix carries the name players see")
    eq(Kit.accentName, "violet", "the accent is violet")
    eq(CHAT_WINDOWS[4].name, "Guild", "the tabs were applied at login")
    check(ns:GetTab("main") ~= nil, "there is a main tab")
    check(ns.MessageTypeAvailable(ns.MESSAGE_TYPES[#ns.MESSAGE_TYPES]), "Appearances is offered in both games")
    eq(#SETTINGS_CATEGORIES, 1, "the Settings page is there")
    check(_G.ChatTabsOrganizerMinimapButton:IsShown(), "so is the minimap button")
end)

section("chat messages", function()
    local prefix = "|cffaca9feChat Tabs Organizer|r: "
    local function said(command, text)
        slash(command)
        eq(CHAT_LOG[#CHAT_LOG], prefix .. text, "/ctabs " .. command)
    end
    said("minimap", "Minimap button hidden. Type /ctabs minimap to show it again.")
    said("minimap", "Minimap button shown.")
    said("apply", "Updated 5 tabs.")
    said("tab loot on", "Loot on.")
    said("tab loot off", "Loot off.")
    said("nonsense", "Unknown command. Type /ctabs help.")
    said("tab nope on", "No tab called nope. Type /ctabs list.")
    slash("list")
    slash("help")
    for _, line in ipairs(CHAT_LOG) do
        check(line:sub(1, #prefix) == prefix, "every line has the prefix", line)
    end
end)

section("the window opens", function()
    slash("")
    window = _G.ChatTabsOrganizerWindow
    check(window and window:IsShown(), "/ctabs opens the window")
    eq(Kit.root, window, "menus and dialogs live on it")
    settle()
    eq(window:GetAlpha(), 1, "it fades in to full")
    eq(window.title:GetText(), "Chat Tabs Organizer", "its title")
    eq(window:GetWidth(), 1040, "its width")
    check(window.title:GetRight() < window.profile:GetLeft(), "the title ends before the profile menu")
    check(window.title:GetStringWidth() < 264, "and is not cut off")
    eq(UISpecialFrames[#UISpecialFrames], "ChatTabsOrganizerWindow", "Esc closes it")
end)

-- What every screen must keep: type sizes, the grid, and text that fits.
local PLAYERS_OWN = { ["5. MyGuildFriendsAndTheirFriendsToo"] = true } -- names the player typed may be cut off
local function audit(where)
    UI.Refresh()
    settle()
    local small, offGrid, cut, outside, controls = {}, {}, {}, {}, 0
    local left, right = window:GetLeft(), window:GetRight()
    for _, frame in ipairs(Descendants(window)) do
        if frame:IsVisible() then
            for _, region in ipairs(frame._regions) do
                if region._kind == "FontString" and region:IsVisible() and (region:GetText() or "") ~= "" then
                    local text = plain(region:GetText())
                    local _, size = region:GetFont()
                    if size < 12 then small[#small + 1] = text .. " " .. size end
                    -- With the Combat Log shown and every default tab there, the strip shortens the names.
                    local crowded = frame.kind and ns.IsCombatLogShown()
                    if region:IsTruncated() and not PLAYERS_OWN[text] and not crowded then cut[#cut + 1] = text end
                    local l = region:GetLeft()
                    if l and (l < left or l + (region:GetNumPoints() > 0 and region._wrap and region:GetWidth() or region:GetStringWidth()) > right) then outside[#outside + 1] = text end
                end
            end
            if frame._kind == "Button" or frame._kind == "EditBox" then
                if frame.label or frame.border or frame.icon or frame.knob then
                    controls = controls + 1
                    for _, value in ipairs({ frame:GetWidth(), frame:GetHeight() }) do
                        value = math.floor(value * 1000 + 0.5) / 1000
                        if value % 4 ~= 0 then offGrid[#offGrid + 1] = (frame.label and plain(frame.label:GetText()) or frame._kind) .. " " .. value end
                    end
                end
            end
        end
    end
    check(#small == 0, where .. ": no text under 12", table.concat(small, " / "))
    check(#offGrid == 0, where .. ": controls on the grid", table.concat(offGrid, " / "))
    check(#cut == 0, where .. ": no text is cut off", table.concat(cut, " / "))
    check(#outside == 0, where .. ": no text leaves the window", table.concat(outside, " / "))
    check(controls > 10, where .. ": found the controls", controls)
end

section("every pane", function()
    for _, kind in ipairs({ "main", "combat", unpack(ns:GetTabOrder()) }) do
        UI.Select(kind)
        pane("tab")
        audit("tab " .. kind)
    end
    UI.Select("guild")
    for _, key in ipairs({ "look", "behavior" }) do
        pane(key)
        audit(key)
    end
    ns:GetProfile().whispers = "person"
    audit("behavior, a tab per person")
    ns:GetProfile().whispers = "tabs"
    ns:GetProfile().appearance.enabled = false
    pane("look")
    audit("look, styling off")
    ns:GetProfile().appearance.enabled = true
    pane("tab")
    for _, text in ipairs({ "Appearance", "Behavior", "Guild" }) do
        SimClick(find(window, function(f) return f.key and not f.kind and f.label and f.label:GetText() == text end, text))
        settle()
    end
    eq(UI.state.pane, "tab", "the pane tabs switch panes")
end)

section("the parts of a pane don't overlap", function()
    for _, key in ipairs({ "look", "behavior" }) do
        pane(key)
        for _, frame in ipairs(Descendants(window)) do
            if frame:IsVisible() and frame.description and frame.line then
                local text = frame.description
                if (text:GetText() or "") ~= "" then
                    check(text:GetBottom() >= frame:GetBottom() + 4, "the description fits its row: " .. frame.label:GetText(), text:GetBottom() - frame:GetBottom())
                end
            end
        end
    end
    pane("behavior")
    local whispers = find(window, function(f) return f.buttons and rawget(f, "SetValue") end, "whispers choice")
    local parent = whispers:GetParent()
    check(whispers:GetTop() <= parent.description:GetBottom(), "the whispers choice sits under its text")
    SimClick(whispers.buttons[2])
    eq(ns:GetProfile().whispers, "person", "picking a tab per person saves it")
    eq(CVARS.whisperMode, "popout", "and tells the game")
    check(whispers:GetTop() <= parent.description:GetBottom(), "also under the longer text")
    SimClick(whispers.buttons[1])
    eq(CVARS.whisperMode, "inline", "and back")
end)

section("chips", function()
    UI.Select("guild")
    pane("tab")
    local guild = button("Guild Chat")
    eq(guild.on, true, "Guild Chat is on")
    eq(guild.count:GetText(), "in General", "and names the other tab that shows it")
    eq(guild.tip, "Also in General.", "so does its tooltip")
    SimClick(guild)
    eq(button("Guild Chat").on, false, "a click turns it off")
    check(not ChatFrame4:ContainsMessageGroup("GUILD"), "in the chat window too")
    SimClick(button("Guild Chat"))
    local trade = button("2. Trade - City")
    eq(trade.on, false, "a channel chip keeps its number")
    ns:RenameTab("trade", "A tab name of thirty letters!!")
    UI.Refresh()
    trade = button("2. Trade - City")
    check(trade.count:GetText():find("^in ") ~= nil and trade:GetWidth() <= 220, "a long tab name stays inside the chip", trade.count:GetText())
    check(not trade.label:IsTruncated(), "and leaves the channel's name whole")
    eq(trade.count:GetText(), "in 2 tabs", "two tabs are counted")
    ns:SetTabChannel("main", "Trade", false)
    ns:SetTabChannel("main", "Trade - City", false)
    UI.Refresh()
    trade = button("2. Trade - City")
    eq(trade.count:GetText(), "in 1 tab", "one long name becomes a count")
    eq(trade.tip, "Also in A tab name of thirty letters!!.", "with the name in the tooltip")
    check(not trade.label:IsTruncated(), "and the label still whole")
    ns:SetTabChannel("main", "Trade", true)
    ns:RenameTab("trade", "Trade")
    UI.Changed()
end)

section("a channel joined while the window is open", function()
    UI.Select("main")
    pane("tab")
    CHANNELS[#CHANNELS + 1] = { 6, "friends" }
    ChatFrame1:AddChannel("friends") -- as /join does
    Fire("CHANNEL_UI_UPDATE")
    Advance(3)
    eq(button("6. friends").on, true, "its chip is on")
    SimClick(reveal(button("6. friends")))
    eq(button("6. friends").on, false, "and a click turns it off")
    check(not ChatFrame1:ContainsChannel("friends"), "in the chat window too")
    table.remove(CHANNELS)
    UI.Changed()
end)

section("channels not joined", function()
    UI.Select("trade")
    pane("tab")
    ns:SetTabChannel("trade", "World", true)
    audit("a channel that isn't joined")
    SimClick(reveal(button("Join")))
    check(JOINED[#JOINED] ~= nil, "Join joins it", JOINED[#JOINED])
    local input = find(window, function(f) return f.placeholder and f.placeholder:GetText() == "Add a channel" end, "channel box")
    SimClick(reveal(button("Add")))
    check(input.hasError, "an empty channel name marks the box")
    apart("Type a channel name first.", "Trade also matches Trade - City.")
    audit("an error under a box")
    SimType(input, "Lfg")
    check(not input.hasError, "typing clears the mistake")
    SimEnter(input)
    check(ns:TabHasChannel("trade", "Lfg"), "Enter adds the channel")
    ns:SetTabChannel("trade", "World", false)
    ns:SetTabChannel("trade", "Lfg", false)
end)

section("a name typed without Enter", function()
    local party, combat = ns:GetTabName("party"), CHAT_WINDOWS[2].name
    pane("tab")
    SimClick(tabButton("guild"))
    local box = find(window, function(f) return f.placeholder and f.placeholder:GetText() == "Tab name" end, "name box")
    SimType(box, "Guildies")
    SimClick(tabButton("party"), "RightButton") -- the box keeps the keyboard: only a left click takes it
    eq(ns:GetTabName("party"), party, "a right click on another tab doesn't rename that one")
    eq(ns:GetTabName("guild"), "Guildies", "the name goes to the tab it was typed for")
    eq(box:GetText(), party, "and the box shows the tab you clicked")
    SimClick(row("Turn Off"))
    eq(ns:GetTabName("party"), party, "also after a click in the menu")
    ns:SetTabEnabled("party", true)
    UI.Changed()
    SimClick(tabButton("guild"))
    SimType(box, party)
    SimClick(tabButton("party"))
    eq(ns:GetTabName("guild"), "Guildies", "a name that is taken is dropped")
    check(not box.hasError and box:GetText() == party, "without a mark on the other tab")
    SimClick(tabButton("guild"))
    SimType(box, "Guild")
    SimClick(tabButton("combat"))
    box:ClearFocus() -- the game takes it when the box is hidden
    eq(ns:GetTabName("guild"), "Guild", "the Combat Log tab too")
    eq(CHAT_WINDOWS[2].name, combat, "which keeps its name")
end)

section("a tab renamed in the game while its settings are open", function()
    pane("tab")
    SimClick(tabButton("party"))
    local frame, party = ns:GetTabFrame("party"), ns:GetTabName("party")
    FCF_SetWindowName(frame, "Groupies")
    eq(tabButton("party").label:GetText(), "Groupies", "the strip shows the new name")
    eq(ns:GetTabFrame("party"), frame, "and the window is still this tab's")
    FCF_SetWindowName(frame, party)
    eq(ns:GetTabFrame("party"), frame, "also after another name")

    SimClick(tabButton("main"))
    local box = find(window, function(f) return f.placeholder and f.placeholder:GetText() == "Tab name" end, "name box")
    local main, saved = CHAT_WINDOWS[1].name, ns:GetTab("main").name
    ns:GetTab("main").name = ""
    FCF_SetWindowName(ChatFrame1, "Chatter")
    eq(box:GetText(), "Chatter", "the main tab's name box follows too")
    ns:GetTab("main").name = saved
    FCF_SetWindowName(ChatFrame1, main)
end)

section("a long name that is taken", function()
    pane("tab")
    SimClick(tabButton("guild"))
    local box = find(window, function(f) return f.placeholder and f.placeholder:GetText() == "Tab name" end, "name box")
    local top = textRegion("DEFAULT TAB"):GetTop()
    local party, right = ns:GetTabName("party"), box:GetLeft() + 352
    -- As long as a name can be, and Korean, which the kit's own font doesn't have.
    for _, name in ipairs({ ("W"):rep(30), ("\234\184\184"):rep(10) }) do
        ns:RenameTab("party", name)
        UI.Changed()
        SimType(box, name)
        SimEnter(box)
        local text = "You already have a tab called " .. name .. "."
        local err = textRegion(text)
        check(box.hasError and box:GetText() == name, "the box keeps what was typed")
        check(err:GetLeft() + err:GetWidth() <= right and err:GetWidth() > 0, "the error fits the pane", err:GetWidth())
        apart(text, "DEFAULT TAB")
        eq((err:GetFont()):find("Kit") ~= nil, not Kit.NeedsGameFont(name), "in a font that has the letters")
        SimType(box, ns:GetTabName("guild"))
        SimEnter(box)
        check(not box.hasError, "its own name again takes the error away")
        eq(textRegion("DEFAULT TAB"):GetTop(), top, "and the room it took")
    end
    SimType(box, party)
    SimEnter(box)
    eq(ns:GetTabName("guild"), party, "a free name is taken")
    ns:RenameTab("guild", "Guild")
    ns:RenameTab("party", party)

    local channel = "MyGuildFriendsAndTheirFriendsToo"
    ns:SetTabChannel("guild", channel, true)
    UI.Changed()
    local add = find(window, function(f) return f.placeholder and f.placeholder:GetText() == "Add a channel" end, "channel box")
    reveal(add)
    SimType(add, channel)
    SimEnter(add)
    local text = channel .. " is already on this tab."
    check(textRegion(text):GetWidth() <= 352, "the error for a channel fits as well", textRegion(text):GetWidth())
    apart(text, "Trade also matches Trade - City.")
    SimType(add, "")
    check(add:HasFocus() and not add.hasError, "typing takes it away")
    add:ClearFocus()
    ns:SetTabChannel("guild", channel, false)
    UI.Changed()
end)

section("the strip", function()
    UI.Select("main")
    for _, button in ipairs({ tabButton("main"), tabButton("combat"), tabButton("plus"), tabButton("guild") }) do
        eq(button:GetHeight(), 28, "tab height " .. button.key)
        SimHover(button)
    end
    SimClick(tabButton("guild"))
    eq(UI.state.sel, "guild", "a click selects a tab")
    local order = table.concat(ns:GetTabOrder(), " ")
    SimDrag(tabButton("guild"), tabButton("party"):GetWidth() * window:GetEffectiveScale() * 1.2, 0)
    check(order ~= table.concat(ns:GetTabOrder(), " "), "dragging a tab reorders", table.concat(ns:GetTabOrder(), " "))
    UI.Select("main")
    SimClick(tabButton(ns:GetTabOrder()[1]))
    eq(UI.state.sel, ns:GetTabOrder()[1], "one click selects the tab that took its place")
    ns:SetTabPosition("guild", 1)
    UI.Refresh()
    tabButton("guild"):GetScript("OnDoubleClick")(tabButton("guild"))
    local box = find(window, function(f) return f._kind == "EditBox" and f.key == "guild" end, "rename box")
    eq(box:GetHeight(), 24, "the rename box")
    SimType(box, "My Guild")
    SimEnter(box)
    eq(ns:GetTabName("guild"), "My Guild", "a double-click renames")
    check(not tabButton("guild").label:IsTruncated(), "the tab grows with its name")
    ns:RenameTab("guild", "Guild")
    UI.Changed()
    for i = 1, 3 do
        ns:CreateCustomTab(nil, ns.TAB_TEMPLATES[i])
    end
    UI.Refresh()
    local plus = tabButton("plus")
    check(plus:GetRight() <= plus:GetParent():GetRight(), "ten tabs still fit", plus:GetRight() - plus:GetParent():GetRight())
    for _, key in ipairs({ "custom1", "custom2", "custom3" }) do
        if ns:GetTab(key) then ns:DeleteTab(key) end
    end
    UI.Changed()
end)

section("the + menu", function()
    SimClick(tabButton("plus"))
    check(menu():IsShown() and row("Empty Tab"), "+ opens it")
    settle()
    SimClick(tabButton("plus"))
    settle()
    check(not menu():IsShown(), "+ again closes it")
    SimClick(tabButton("plus"))
    check(menu():IsShown(), "and a third time opens it")
    Kit.HideMenu()
    settle()
end)

section("Esc while a tab is being dragged", function()
    UI.Refresh()
    local tab, order = tabButton("guild"), table.concat(ns:GetTabOrder(), " ")
    SimHover(tab)
    Mouse.down.LeftButton = true
    tab:GetScript("OnMouseDown")(tab, "LeftButton")
    SimMoveTo(Mouse.x + 200, Mouse.y)
    SimFrames(2)
    check(tab:GetAlpha() < 1, "the tab is faded while it is dragged")
    SimEscape()
    check(not window:IsShown(), "Esc closes the window")
    Mouse.down.LeftButton = nil -- let go somewhere else
    slash("")
    settle()
    eq(tab:GetAlpha(), 1, "opened again, the tab is no longer dragged")
    eq(tab:GetParent():GetScript("OnUpdate"), nil, "and nothing follows the mouse")
    SimClick(tabButton("party"))
    eq(UI.state.sel, "party", "the next click selects a tab")
    eq(table.concat(ns:GetTabOrder(), " "), order, "and the order is as it was")
end)

section("a strip that is slightly too full", function()
    ns:CreateCustomTab(nil, ns.TAB_TEMPLATES[1])
    ns:RenameTab("custom1", "Raid")
    UI.Refresh()
    local used, cut, plus = 0, 0, tabButton("plus")
    for _, frame in ipairs(Descendants(window)) do
        if frame:IsVisible() and frame._kind == "Button" and frame.kind and frame.key then
            used = used + 1
            if frame.kind ~= "plus" and frame.label:IsTruncated() then cut = cut + 1 end
        end
    end
    check(plus:GetRight() <= plus:GetParent():GetRight(), "it fits", used .. " tabs")
    check(cut <= 3, "only the widest names are cut", cut)
    ns:DeleteTab("custom1")
    UI.Changed()
end)

section("a secret community number", function()
    local names, number = ns.GetCommunityChannels, GetChannelName
    ns.GetCommunityChannels = function() return { "Community:1:1" } end
    -- Joining it to text gives a secret text, and looking that up is an error.
    local secret = setmetatable({}, { __tostring = function() error("a secret was used as text", 0) end })
    local isSecret = issecretvalue
    issecretvalue = function(v) return rawequal(v, secret) or isSecret(v) end
    GetChannelName = function(name) if name == "Community:1:1" then return secret end return number(name) end
    local tab = ns:GetTab("communities") or ns:GetTab("main")
    local before = tab.communities
    tab.communities = true
    UI.Select(ns:GetTab("communities") and "communities" or "main")
    local ok, err = pcall(UI.Refresh)
    check(ok, "the preview is still drawn", err)
    tab.communities = before
    ns.GetCommunityChannels, GetChannelName, issecretvalue = names, number, isSecret
    UI.Refresh()
end)

section("communities in a restricted moment", function()
    local clubs, streams, number, isSecret = C_Club.GetSubscribedClubs, C_Club.GetStreams, GetChannelName, issecretvalue
    local util = ChatFrameUtil
    local secretName = setmetatable({}, { __tostring = function() error("a secret was used as text", 0) end })
    local restricted = false
    C_Club.GetSubscribedClubs = function() return { { clubId = 7 } } end
    C_Club.GetStreams = function() return { { streamId = 1 } } end
    ChatFrameUtil = setmetatable({ GetCommunitiesChannelName = function() return restricted and secretName or "Community:7:1" end }, { __index = util })
    issecretvalue = function(v) return rawequal(v, secretName) or isSecret(v) end
    GetChannelName = function(name)
        if rawequal(name, secretName) then return SECRET end
        if name == "Community:7:1" then return 4 end
        return number(name)
    end
    CHANNELS[#CHANNELS + 1] = { 4, "Community:7:1" }   -- the game lists communities as channels too
    local main = ns:GetTab("main")
    local before = main.communities
    main.communities = true
    UI.Changed()
    check(ChatFrame1:ContainsChannel("Community:7:1"), "a community is added to its window")
    restricted = true
    local ok, err = pcall(function() ns:Apply(); UI.Refresh() end)
    check(ok, "syncing in a boss fight raises no error", err)
    check(ChatFrame1:ContainsChannel("Community:7:1"), "and the window keeps the community")
    CHANNELS[#CHANNELS][2] = secretName
    local realType = type
    type = function(v) return rawequal(v, secretName) and "string" or realType(v) end   -- as in the game
    ok, err = pcall(function() ns:Apply(); UI.Refresh() end)
    type = realType
    check(ok and ChatFrame1:ContainsChannel("Community:7:1"), "also when the channel list hides the name", err)
    CHANNELS[#CHANNELS][2] = "Community:7:1"
    restricted = false
    UI.Changed()
    check(ChatFrame1:ContainsChannel("Community:7:1"), "also after it")
    main.communities = false
    UI.Changed()
    check(not ChatFrame1:ContainsChannel("Community:7:1"), "a tab without communities still lets go of it")
    main.communities = before
    table.remove(CHANNELS)
    UI.Changed()
    C_Club.GetSubscribedClubs, C_Club.GetStreams, GetChannelName, issecretvalue, ChatFrameUtil = clubs, streams, number, isSecret, util
    UI.Refresh()
end)

section("the name of a community", function()
    local util, isSecret = ChatFrameUtil, issecretvalue
    local answer = function() return "Knitters" end
    ChatFrameUtil = { ResolveChannelName = function(name) return answer(name) end }
    CHANNELS[#CHANNELS + 1] = { 7, "Community:9:1" }
    ns:SetTabChannel("trade", "Community:9:1", true)
    ns:SetTabChannel("trade", "Community:9:2", true) -- another character's
    UI.Select("trade")
    pane("tab")
    eq(button("7. Knitters").on, true, "is on its chip, not its number")
    for _, frame in ipairs(Descendants(window)) do
        if frame:IsVisible() and frame.name and frame.join then
            check(plain(frame.name:GetText()):find("Community:") == nil, "a community has no Join button, that only joins channels")
        end
    end
    answer = function() return "\208\156\208\184\209\128" end
    UI.Refresh()
    check(button("7. \208\156\208\184\209\128"), "in any alphabet")
    answer = function() error("attempt to compare a secret number value") end -- in a boss fight
    UI.Refresh()
    check(button("7. Community"), "a plain word when the name is hidden")
    answer = function() return SECRET end
    UI.Refresh()
    check(button("7. Community"), "in either way")
    answer = function() return "" end -- not a member any more
    UI.Refresh()
    check(button("7. Community"), "or gone")
    ns:SetTabChannel("trade", "Community:9:1", false)
    ns:SetTabChannel("trade", "Community:9:2", false)
    table.remove(CHANNELS)
    ChatFrameUtil, issecretvalue = util, isSecret
    UI.Changed()
end)

section("menus", function()
    SimClick(window.profile)
    check(menu():IsShown(), "the profile menu opens")
    settle()
    SimEscape()
    check(not menu():IsShown() and window:IsShown(), "one Esc closes only the menu")

    SimClick(tabButton("plus"))
    settle()
    for _, r in ipairs(menu().rows) do
        if r:IsShown() then check(not r.label:IsTruncated(), "menu text fits: " .. tostring(r.label:GetText())) end
    end
    SimClick(row("Raid"))
    check(not menu():IsShown(), "picking closes it")
    eq(ns:GetTabName(UI.state.sel), "Raid", "and adds the tab")

    SimClick(tabButton(UI.state.sel), "RightButton")
    settle()
    eq(row("Delete").label:GetTextColor(), C.dangerQuiet[1], "Delete is the quiet red")
    SimClick(row("Delete"))
    check(dialog():IsShown(), "and asks first")
    eq(dialog().box.action.variant, "danger", "with a quiet red button")
    SimEscape()
    check(not dialog():IsShown() and window:IsShown(), "one Esc closes only the dialog")
    SimClick(button("Delete Tab"))
    SimClick(dialog().box.action)
    check(ns:FindTabKey("raid") == nil, "Delete deletes the tab")

    UI.Select("guild")
    pane("tab")
    local delete = button("Delete Tab")
    check(not delete:IsEnabled(), "a default tab can't be deleted")
    SimHover(delete)
    local tip = find(window, function(f) return f.title and f.text and f:GetFrameStrata() == "TOOLTIP" end, "tooltip")
    eq(tip.text:GetText(), "Default tabs can be turned off but not deleted.", "and its tooltip says why")
end)

section("appearance", function()
    pane("look")
    local fonts = button("Friz Quadrata")
    SimClick(fonts)
    settle()
    local nunito = row("Nunito")
    check(nunito.label:GetFont():find("Nunito%-Regular") ~= nil, "each font in the list is drawn in itself", nunito.label:GetFont())
    check(not row("JetBrains Mono").label:IsTruncated(), "and fits")
    SimClick(nunito)
    eq(ns:GetProfile().appearance.fontKey, "nunito", "picking one saves it")
    check(ChatFrame1:GetFont():find("Nunito%-Regular") ~= nil, "and styles the chat window")
    SimClick(window.profile)
    for _, r in ipairs(menu().rows) do
        if r:IsShown() and r.item then
            check(not r.label:GetFont():find("Nunito%-Regular") and r.label:GetFontObject() ~= nil and not r.label._fontSize,
                "the next menu is back in the kit's font: " .. tostring(r.item.text))
        end
    end
    Kit.HideMenu()
    for _, option in ipairs(ns.FONT_OPTIONS) do
        ns:GetProfile().appearance.fontKey = option.key
        ns:ApplyVisuals()
        eq(ChatFrame1:GetFont(), option.file, "a saved font still works: " .. option.key)
    end
    local swatch = find(window, function(f) return f._kind == "Button" and rawget(f, "Refresh") and f.fill and not f.label end, "swatch")
    eq(swatch:GetHeight(), 24, "the swatch")
    SimClick(swatch)
    ColorPickerFrame.color = { 0.5, 0.25, 0, 0.75 }
    ColorPickerFrame.info.swatchFunc()
    eq(ns:GetProfile().appearance.background.g, 0.25, "the color picker sets the color")
    eq(ns:GetProfile().appearance.background.alpha, 0.75, "and the opacity")
    ColorPickerFrame.info.cancelFunc()
    eq(ns:GetProfile().appearance.background.g, 0.02, "cancel puts it back")
    local slider = find(window, function(f) return f._kind == "Slider" and f:GetWidth() > 130 end, "opacity slider")
    SimSlide(slider, 60)
    eq(ns:GetProfile().appearance.background.alpha, 0.6, "the opacity slider")
    SimClick(button("Reset Appearance"))
    eq(ns:GetProfile().appearance.fontKey, "default", "Reset Appearance")

    -- Without the addon's look the preview takes the window's own. The game saves size 0 for
    -- a window whose size was never changed.
    local messages = find(window, function(f) return f._kind == "ScrollingMessageFrame" end, "the preview's chat")
    local function previewSize() UI.Refresh(); return (select(2, messages:GetFont())) end
    ns:GetProfile().appearance.enabled = false
    CHAT_WINDOWS[1].size = CHAT_FRAME_DEFAULT_FONT_SIZE
    local wanted = previewSize()
    CHAT_WINDOWS[1].size = 0
    eq(previewSize(), wanted, "an untouched font size is the game's default in the preview")
    ns:GetProfile().appearance.enabled = true
    UI.Changed()
end)

section("the count of chat windows", function()
    local reserved, used, total = ns:GetWindowUsage()
    eq(plain(window.meterText:GetText()), ("%d/%d chat windows"):format(reserved + used, total), "in the footer")
    eq(reserved, 3, "three are always taken")
    SimMoveTo(window.pips[1]:GetLeft() * window:GetEffectiveScale() + 1, window.pips[1]:GetBottom() * window:GetEffectiveScale() + 1)
    settle()
    local tip = find(window, function(f) return f.title and f.text and f:GetFrameStrata() == "TOOLTIP" end, "tooltip").text:GetText()
    for _, name in ipairs({ "main tab", "Combat Log", "voice" }) do
        check(tip:find(name, 1, true), "the tooltip names it: " .. name, tip)
    end
end)

section("behavior", function()
    pane("behavior")
    SimClick(button("Apply Now"))
    eq(window.footer.status:GetText(), "Updated your tabs.", "Apply Now")
    check(not window.footer.status:IsTruncated(), "the status fits")
    Advance(5)
    eq(window.footer.status:GetText() or "", "", "and clears")
    UI.SetStatus("Couldn't open Whispers, Local, Loot. WoW allows 10 chat windows, so turn one off.", true)
    check(not window.footer.status:IsTruncated(), "a long error fits")
    eq(window.footer.status:GetTextColor(), C.dangerText[1], "in the error color")
    Advance(5)
    check((window.footer.status:GetText() or "") ~= "", "and stays")
    for _, case in ipairs({ { "Restore Default Tabs", "primary" }, { "Reset Profile", "danger" } }) do
        check(not button(case[1]).label:IsTruncated(), case[1] .. " fits")
        SimClick(button(case[1]))
        check(dialog():IsShown(), case[1] .. " asks first")
        eq(dialog().box.action.variant, case[2], "with the right button")
        SimClick(dialog().box.action)
        check(not dialog():IsShown(), "and runs")
    end
    SimClick(button("Reload UI"))
    SimClick(dialog().box.action)
    eq(RELOADED, 1, "Reload UI")
end)

section("profiles", function()
    SimClick(window.profile)
    SimClick(row("New Profile"))
    local input = dialog().content.input
    eq(input:GetText(), "Tester - Silvermoon", "a new profile is named after the character")
    SimType(input, "")
    SimEnter(input)
    check(dialog():IsShown() and input.hasError, "an empty name keeps the dialog open")
    SimType(input, "Raid setup with a very long name of 40!!")
    SimEnter(input)
    check(not dialog():IsShown(), "a good name closes it")
    eq(ns:GetProfileName(), "Raid setup with a very long name of 40!!", "and the profile is used")
    PLAYERS_OWN[plain(window.profile.label:GetText())] = true
    PLAYERS_OWN["Raid setup with a very long name of 40!!"] = true
    SimClick(window.profile)
    SimClick(row("Manage Profiles"))
    check(dialog():IsShown(), "Manage Profiles opens")
    audit("profiles")
    SimClick(button("Use", dialog()))
    eq(ns:GetProfileName(), "Default", "Use switches")
    check(dialog():IsShown(), "and the list stays open")
    SimClick(dialog().content.toDropdown)
    settle()
    SimClick(row("Default"))
    SimClick(button("Copy", dialog()))
    eq(dialog().content.copyError:GetText(), "Pick two different profiles.", "copying a profile to itself says why not")
    SimClick(dialog().content.toDropdown)
    settle()
    SimClick(row("Raid setup with a very long name of 40!!"))
    SimClick(button("Copy", dialog()))
    check(dialog().box.title:GetText() == "Copy Settings" and dialog().content == nil, "Copy asks first")
    SimClick(dialog().box.action)
    Advance(0.1)
    check(dialog():IsShown() and dialog().content ~= nil, "then the list is back")
    local rows = dialog().content.rows
    eq(rows[2].delete.tip, "Delete", "a profile can be deleted")
    SimClick(rows[2].delete)
    eq(dialog().box.action.variant, "danger", "after a question")
    SimClick(dialog().box.action)
    Advance(0.1)
    eq(#ns:ListProfiles(), 1, "then it is gone")
    check(dialog():IsShown() and dialog().content.rows ~= nil, "and the list is back")
    SimEscape()
    for i = 1, 12 do ns:NewProfile("Extra " .. i, "Default") end
    UI.ShowManageProfiles()
    settle()
    local box = dialog().box
    check(box:GetHeight() <= window:GetHeight(), "thirteen profiles stay inside the window", box:GetHeight())
    local list = dialog().content.list
    for _ = 1, 20 do SimWheel(list, -1) end
    local last = dialog().content.rows[13]
    check(last:GetBottom() >= list:GetBottom() - 0.5 and last:GetTop() <= list:GetTop(), "the last one is in reach")
    for i = 1, 12 do ns:DeleteProfile("Extra " .. i) end
    UI.ShowManageProfiles()
    settle()
    SimHover(dialog().content.rows[1].delete)
    local tip = find(window, function(f) return f.title and f.text and f:GetFrameStrata() == "TOOLTIP" end, "tooltip")
    eq(tip.text:GetText(), "You need at least one profile.", "the last one can't be, and says so")
    SimEscape()
    check(not dialog():IsShown() and window:IsShown(), "one Esc closes only the dialog")
end)

section("on and off", function()
    SimClick(window.active)
    eq(ns:GetProfile().active, false, "Addon Active turns the addon off")
    check(window.banner:IsShown(), "and the window says so")
    audit("addon off")
    SimClick(button("Turn On", window.banner))
    check(ns:GetProfile().active and not window.banner:IsShown(), "Turn On turns it on")
    COMBAT = true
    UI.Changed()
    eq(window.footer.status:GetText(), "Changes apply after combat.", "in combat it waits")
    COMBAT = false
    Fire("PLAYER_REGEN_ENABLED")
    UI.Select("loot")
    pane("tab")
    audit("a tab that is off")
    SimClick(button("Turn On", UI.preview.strip:GetParent()))
    eq(ns:GetTab("loot").enabled, true, "Turn On on the preview turns the tab on")
end)

section("scale and position", function()
    local before = window:GetWidth() * window:GetEffectiveScale()
    SimSlide(window.scaleSlider.slider, 80)
    eq(ui.scale, 0.8, "the scale is saved")
    check(math.abs(window:GetWidth() * window:GetEffectiveScale() / before - 0.8) < 0.001, "and used once the knob is let go")
    local box = window.scaleSlider.box
    SimType(box, "100%")
    SimEnter(box)
    eq(ui.scale, 1, "typing a number works too")
    check(math.abs(window:GetWidth() * window:GetEffectiveScale() - before) < 0.01, "at once")
    ui.left, ui.top = nil, nil
    SimDrag(window.header, 30, -10, 4, 0.2)
    check(type(ui.left) == "number" and type(ui.top) == "number", "dragging saves the place under the same names")
    local at = window:GetLeft()
    window:Hide()
    slash("")
    settle()
    check(math.abs(window:GetLeft() - at) < 0.01, "and it opens there again")
end)

section("closing", function()
    SimClick(window.profile)
    SimEscape()
    check(window:IsShown(), "the first Esc closes the menu")
    SimEscape()
    check(not window:IsShown(), "the next one closes the window")
    _G.ChatTabsOrganizer_OnCompartmentClick()
    check(window:IsShown(), "the addons menu opens it")
    SimClick(button("Close"))
    check(not window:IsShown(), "Close closes it")
    SimClick(_G.ChatTabsOrganizerMinimapButton)
    check(window:IsShown(), "the minimap button opens it")
    window:Hide()
    local page = SETTINGS_CATEGORIES[1].frame
    page:SetParent(UIParent)
    page:SetAllPoints(UIParent)
    page:Show()
    SimClick(button("Open Settings", page))
    check(window:IsShown(), "so does the Settings page")
end)

section("other clients", function()
    for _, locale in ipairs({ "ruRU", "koKR", "deDE" }) do
        LOCALE = locale
        Kit.BuildFonts()
        for _, key in ipairs({ "tab", "look", "behavior" }) do
            pane(key)
            check(true, locale .. ": " .. key .. " opens")
        end
    end
    LOCALE = "enUS"
    Kit.BuildFonts()
end)
