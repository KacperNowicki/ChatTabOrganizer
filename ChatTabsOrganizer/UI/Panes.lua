local _, addon = ...
local UI = addon.UI
local Kit = addon.Kit
local C = Kit.C
local S, H = Kit.SPACE, Kit.HEIGHT

local PANE_WIDTH = 384
local PAD = S.lg
local CONTENT_WIDTH = PANE_WIDTH - PAD * 2
local LABEL_COLUMN = 84
local CHIP_MAX = 220 -- the kit's widest chip
local TAB_BAR = 36     -- Tab, Appearance, Behavior
local ACTION_BAR = 48  -- move, duplicate, delete
local TEXT_IN_ROW = S.xs -- puts a line of text in the middle of a chip row

local function DotColor(colorType)
    local info = ChatTypeInfo and ChatTypeInfo[colorType]
    if info and info.r then
        return { info.r, info.g, info.b }
    end
    return { 1, 1, 1 }
end

local function SuffixFor(names)
    if #names == 1 then
        return "in " .. names[1]
    elseif #names > 1 then
        return "in " .. #names .. " tabs"
    end
    return nil
end

-- A chip that also says which other tabs show the same thing. The chip's own label comes first:
-- a name too long for what is left becomes a count, then nothing. The tooltip has the names.
local function SetChip(chip, text, others, opts)
    chip:SetData(text, opts)
    for _, suffix in ipairs({ SuffixFor(others), #others == 1 and "in 1 tab" or nil }) do
        chip.count:SetText(suffix)
        if not Kit.NeedsGameFont(suffix) and chip:GetWidth() + chip.count:GetStringWidth() + S.sm <= CHIP_MAX then
            opts.count = suffix
            chip:SetData(text, opts)
            break
        end
    end
    chip.tip = #others > 0 and ("Also in " .. table.concat(others, ", ") .. ".") or nil
end

local function Badge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetHeight(H.xs)
    badge.bg = Kit.Shape(badge, "BACKGROUND", 1, 0, H.xs / 2)
    badge.text = Kit.Text(badge, "caption")
    badge.text:SetPoint("CENTER")
    function badge:Set(text, accent)
        self.text:SetText(string.upper(text))
        self:SetWidth(Kit.Snap(self.text:GetStringWidth() + S.lg))
        self.bg:SetColor(accent and C.accentWash or C.controlHover)
        Kit.SetTone(self.text, accent and "accentText" or "text2")
    end
    return badge
end

local function Place(region, parent, x, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

-- An error under a field: it repeats a name, so it can be two lines long.
local function ErrorText(parent)
    local text = Kit.Text(parent, "small", "dangerText")
    text:SetWidth(CONTENT_WIDTH)
    text:SetWordWrap(true)
    return text
end

-- From the field to what comes next. One line fits without a new layout.
local function ErrorRoom(text)
    return math.max(S.xxl, Kit.Snap(S.xs + text:GetStringHeight()))
end

-- Two-column setting row: label (and description) left, control right, a line under it.
local function Row(parent, label, description)
    local row = CreateFrame("Frame", nil, parent)
    row.label = Kit.Text(row, "small", "text1")
    row.label:SetText(label)
    row.description = Kit.Text(row, "small", "text2")
    row.description:SetWordWrap(true)
    row.description:SetText(description or "")
    if description then
        row.description:SetWidth(CONTENT_WIDTH - 52) -- clear of a switch at the right
        row.label:SetPoint("TOPLEFT", PAD, -S.sm)
        row.description:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -S.half)
        row:SetHeight(Kit.Snap(math.max(Kit.ROW.rich,
            row.label:GetStringHeight() + S.half + row.description:GetStringHeight() + S.sm * 2)))
    else
        row.label:SetPoint("LEFT", PAD, 0)
        row:SetHeight(Kit.ROW.comfy)
    end
    row.line = Kit.Divider(row)
    row.line:SetPoint("BOTTOMLEFT", PAD, 0)
    row.line:SetPoint("BOTTOMRIGHT", -PAD, 0)
    return row
end

local function StackRows(parent, rows, top)
    local y = top
    for _, row in ipairs(rows) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -y)
        y = y + row:GetHeight()
    end
    return y
end

---------------------------------------------------------------------------
-- Tab pane
---------------------------------------------------------------------------

local function BuildTabPane(pane)
    local scroll = Kit.Scroll(pane)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", 0, ACTION_BAR)
    local content = scroll.child

    local actionBar = CreateFrame("Frame", nil, pane)
    actionBar:SetPoint("BOTTOMLEFT")
    actionBar:SetPoint("BOTTOMRIGHT")
    actionBar:SetHeight(ACTION_BAR)
    local barLine = Kit.Divider(actionBar)
    barLine:SetPoint("TOPLEFT")
    barLine:SetPoint("TOPRIGHT")

    local moveLeft = Kit.IconButton(actionBar, "chevron-left", { iconSize = Kit.ICON.xs, tip = "Move Left" })
    moveLeft:SetPoint("LEFT", S.sm, 0)
    local moveRight = Kit.IconButton(actionBar, "chevron-right", { iconSize = Kit.ICON.xs, tip = "Move Right" })
    moveRight:SetPoint("LEFT", moveLeft, "RIGHT", S.xs, 0)
    local deleteButton = Kit.Button(actionBar, "Delete Tab", { variant = "danger", size = "md" })
    deleteButton:SetPoint("RIGHT", -PAD, 0)
    Kit.AttachTip(deleteButton, function(self)
        return not self:IsEnabled() and "Default tabs can be turned off but not deleted." or nil
    end)
    local duplicateButton = Kit.Button(actionBar, "Duplicate", { size = "md" })
    duplicateButton:SetPoint("RIGHT", deleteButton, "LEFT", -S.sm, 0)

    -- Header: name, on/off, kind
    local nameInput = Kit.Input(content, 236, { height = H.lg, placeholder = "Tab name" })
    local showLabel = Kit.Text(content, "small", "text1")
    showLabel:SetText("Show Tab")
    local showToggle = Kit.Switch(content, function(value)
        addon:SetTabEnabled(UI.state.sel, value)
        UI.Changed({ reorder = true })
    end)
    Kit.AttachTip(showToggle, "Off closes this tab and keeps its settings.")
    local nameError = ErrorText(content)
    local badge = Badge(content)
    local stateText = Kit.Text(content, "small", "text2")
    stateText:SetWordWrap(true)

    -- err: nil takes the error away. When it gets or loses a second line, the rest moves.
    local function ShowError(box, text, err)
        local room = ErrorRoom(text)
        Kit.SetText(text, err)
        box:SetError(err ~= nil)
        if ErrorRoom(text) ~= room then
            pane:Refresh(true)
        end
    end

    -- A right click elsewhere leaves the box focused, so it keeps the tab it was filled for.
    local function CommitName(self)
        local key = self.key
        if not key or addon:GetTab(key) ~= self.tab then
            return -- the tab is gone, or the profile changed
        end
        local current = addon:GetTabName(key)
        if self:GetText() == current then
            ShowError(self, nameError, nil)
            return
        end
        local ok, err = addon:RenameTab(key, self:GetText())
        ShowError(self, nameError, err)
        if ok then
            UI.Changed()
            UI.SetStatus("Renamed to " .. addon:GetTabName(key) .. ".")
        end
    end
    nameInput:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    nameInput:HookScript("OnEditFocusLost", CommitName)
    nameInput:SetScript("OnEscapePressed", function(self)
        if addon:GetTab(self.key) then
            self:SetText(addon:GetTabName(self.key))
        end
        self:ClearFocus()
    end)

    -- Messages
    local messagesSection = Kit.Section(content, "Messages")
    local clearLink = Kit.Link(content, "Clear")
    clearLink:SetScript("OnClick", function()
        addon:ClearTabMessages(UI.state.sel)
        UI.Changed()
    end)
    local groupLabels = {}
    for _, group in ipairs(addon.MESSAGE_GROUPS) do
        local label = Kit.Text(content, "small", "text3")
        label:SetText(group)
        groupLabels[group] = label
    end
    local typeChips = {}
    for index, messageType in ipairs(addon.MESSAGE_TYPES) do
        local chip = Kit.Chip(content)
        chip.messageType = messageType
        chip:SetScript("OnClick", function(self)
            local key = UI.state.sel
            addon:SetTabMessageType(key, self.messageType, not addon:TabHasMessageType(key, self.messageType))
            UI.Changed()
        end)
        Kit.AttachTip(chip, function(self) return self.tip end)
        typeChips[index] = chip
    end

    -- Channels
    local channelsSection = Kit.Section(content, "Channels")
    local joinedLabel = Kit.Text(content, "small", "text3")
    joinedLabel:SetText("Joined")
    local noChannels = Kit.Text(content, "small", "text3")
    noChannels:SetText("You're not in any channels.")
    local communitiesLabel = Kit.Text(content, "small", "text3")
    communitiesLabel:SetText("Communities")
    local notJoinedLabel = Kit.Text(content, "small", "text3")
    notJoinedLabel:SetText("Not Joined")
    local channelChips = {}
    local communityChip = Kit.Chip(content)
    communityChip:SetScript("OnClick", function()
        local key = UI.state.sel
        addon:SetTabCommunities(key, not addon:GetTab(key).communities)
        UI.Changed()
    end)
    Kit.AttachTip(communityChip, function(self) return self.tip end)

    local notJoinedRows = {}
    local function NotJoinedRow(index)
        local row = notJoinedRows[index]
        if row then
            return row
        end
        row = CreateFrame("Frame", nil, content)
        row:SetSize(CONTENT_WIDTH - LABEL_COLUMN, H.sm)
        row.remove = Kit.IconButton(row, "close", { size = H.sm, iconSize = Kit.ICON.xs, tip = "Remove from this tab" })
        row.remove:SetPoint("RIGHT")
        row.join = Kit.Button(row, "Join", { size = "sm" })
        row.join:SetPoint("RIGHT", row.remove, "LEFT", -S.xs, 0)
        row.name = Kit.Text(row, "small", "text1")
        row.name:SetPoint("LEFT")
        row.name:SetPoint("RIGHT", row.join, "LEFT", -S.sm, 0)
        Kit.AttachTip(row.join, "You're not in this channel yet.")
        row.join:SetScript("OnClick", function(self)
            addon:JoinChannel(row.channel)
            UI.SetStatus("Joining " .. row.channel .. "...")
        end)
        row.remove:SetScript("OnClick", function()
            addon:SetTabChannel(UI.state.sel, row.channel, false)
            UI.Changed()
        end)
        notJoinedRows[index] = row
        return row
    end

    local addInput = Kit.Input(content, CONTENT_WIDTH - 84, { placeholder = "Add a channel" })
    local addButton = Kit.Button(content, "Add", { size = "md", width = 76 })
    local addError = ErrorText(content)
    local hint = Kit.Text(content, "small", "text3")
    hint:SetText("Trade also matches Trade - City.")

    local function AddChannel()
        local key = UI.state.sel
        local name = addon.Trim(addInput:GetText())
        if name == "" then
            ShowError(addInput, addError, "Type a channel name first.")
            return
        end
        if addon:TabHasChannel(key, name) then
            ShowError(addInput, addError, name .. " is already on this tab.")
            return
        end
        addon:SetTabChannel(key, name, true)
        addInput:SetText("")
        addInput:ClearFocus()
        UI.Changed()
    end
    addInput:SetScript("OnEnterPressed", AddChannel)
    addInput:HookScript("OnTextChanged", function(self)
        if self.hasError then
            ShowError(self, addError, nil)
        end
    end)
    addButton:SetScript("OnClick", AddChannel)

    -- Combat Log view
    local combat = CreateFrame("Frame", nil, content)
    combat:SetPoint("TOPLEFT", PAD, -PAD)
    combat:SetSize(CONTENT_WIDTH, 220)
    local combatTitle = Kit.Text(combat, "title")
    combatTitle:SetPoint("TOPLEFT")
    Kit.SetText(combatTitle, COMBAT_LOG or "Combat Log")
    local combatBadge = Badge(combat)
    combatBadge:SetPoint("LEFT", combatTitle, "RIGHT", S.sm, 0)
    combatBadge:Set("Blizzard")
    local combatNote = Kit.Text(combat, "small", "text2")
    combatNote:SetWordWrap(true)
    combatNote:SetWidth(CONTENT_WIDTH)
    combatNote:SetPoint("TOPLEFT", combatTitle, "BOTTOMLEFT", 0, -S.md)
    combatNote:SetText("Blizzard's combat log tab. Hiding it doesn't affect Details, DBM or other addons.")
    local combatRow = Row(combat, "Hide Combat Log", "Turn off to get the tab back.")
    combatRow:SetPoint("TOPLEFT", combatNote, "BOTTOMLEFT", -PAD, -S.sm)
    combatRow:SetWidth(PANE_WIDTH)
    local combatToggle = Kit.Switch(combatRow, function(value)
        addon:GetProfile().hideCombatLog = value
        UI.Changed()
    end)
    combatToggle:SetPoint("RIGHT", -PAD, 0)
    local combatNote2 = Kit.Text(combat, "small", "text2")
    combatNote2:SetWordWrap(true)
    combatNote2:SetWidth(CONTENT_WIDTH)
    combatNote2:SetPoint("TOPLEFT", combatRow, "BOTTOMLEFT", PAD, -S.md)
    combatNote2:SetText("Its XP and reputation lines aren't moved anywhere. To see them, turn on XP & Reputation in any tab, like Loot.")

    local tabWidgets = { nameInput, showLabel, showToggle, nameError, badge, stateText, messagesSection, clearLink,
        channelsSection, joinedLabel, noChannels, communitiesLabel, notJoinedLabel, communityChip, addInput, addButton, addError, hint }

    moveLeft:SetScript("OnClick", function()
        addon:MoveTab(UI.state.sel, -1)
        UI.Changed({ reorder = true })
    end)
    moveRight:SetScript("OnClick", function()
        addon:MoveTab(UI.state.sel, 1)
        UI.Changed({ reorder = true })
    end)
    duplicateButton:SetScript("OnClick", function()
        local newKey, err = addon:CreateCustomTab(addon:GetTab(UI.state.sel))
        if newKey then
            UI.state.sel = newKey
            UI.Changed({ reorder = true })
        else
            UI.SetStatus(err, true)
        end
    end)
    deleteButton:SetScript("OnClick", function()
        UI.ConfirmDeleteTab(UI.state.sel)
    end)

    -- keepName: only the layout. The name box still shows what the player typed.
    function pane:Refresh(keepName)
        local key = UI.state.sel
        local isCombat = key == "combat"
        if nameInput:HasFocus() and nameInput.tab ~= addon:GetTab(key) then
            nameInput:ClearFocus() -- another tab now: the name typed so far goes to its own
        end
        combat:SetShown(isCombat)
        for _, widget in ipairs(tabWidgets) do
            widget:SetShown(not isCombat)
        end
        for _, chip in ipairs(typeChips) do
            chip:SetShown(false)
        end
        for _, chip in ipairs(channelChips) do
            chip:Hide()
        end
        for _, label in pairs(groupLabels) do
            label:SetShown(false)
        end
        for _, row in ipairs(notJoinedRows) do
            row:Hide()
        end

        if isCombat then
            actionBar:Hide()
            scroll:SetPoint("BOTTOMRIGHT", 0, 0)
            combatToggle:SetValue(addon:GetProfile().hideCombatLog)
            scroll:SetContentHeight(240)
            return
        end

        local tab = addon:GetTab(key)
        local kind = addon:TabKind(key)
        local isMain = kind == "main"
        local x = PAD
        local y = PAD

        Place(nameInput, content, x, y)
        if not nameInput:HasFocus() and not keepName then
            nameInput.key, nameInput.tab = key, tab
            nameInput:SetText(addon:GetTabName(key))
            nameInput:SetCursorPosition(0)
            nameInput:SetError(false)
            nameError:SetText("")
        end
        if isMain then
            nameInput:SetWidth(CONTENT_WIDTH)
            showLabel:Hide()
            showToggle:Hide()
        else
            nameInput:SetWidth(236)
            showToggle:ClearAllPoints()
            showToggle:SetPoint("RIGHT", content, "TOPLEFT", x + CONTENT_WIDTH, -(y + H.lg / 2))
            showLabel:ClearAllPoints()
            showLabel:SetPoint("RIGHT", showToggle, "LEFT", -S.sm, 0)
            showToggle:SetValue(tab.enabled)
        end
        y = y + H.lg
        Place(nameError, content, x, y + S.xs)
        y = y + ErrorRoom(nameError)

        Place(badge, content, x, y)
        if isMain then
            badge:Set("Main Tab")
            stateText:SetText("Always on")
        elseif kind == "custom" then
            badge:Set("Custom Tab", true)
            stateText:SetText(tab.enabled and "On" or "Off")
        else
            badge:Set("Default Tab")
            stateText:SetText(tab.enabled and "On" or "Off")
        end
        if not isMain and tab.enabled and not addon:GetTabFrame(key) and addon:GetProfile().active then
            stateText:SetText("On, but its chat window isn't open. WoW allows " .. addon.NumChatWindows() .. " chat windows.")
            Kit.SetTone(stateText, "dangerText")
        else
            Kit.SetTone(stateText, "text2")
        end
        stateText:ClearAllPoints()
        stateText:SetPoint("TOPLEFT", badge, "TOPRIGHT", S.sm, -S.half)
        stateText:SetWidth(CONTENT_WIDTH - badge:GetWidth() - S.sm)
        y = y + math.max(H.xs, Kit.Snap(stateText:GetStringHeight() + S.half)) + S.xxl

        -- Messages
        Place(messagesSection, content, x, y)
        messagesSection:SetWidth(CONTENT_WIDTH - clearLink:GetWidth() - S.sm)
        clearLink:ClearAllPoints()
        clearLink:SetPoint("LEFT", messagesSection, "RIGHT", S.sm, 0)
        y = y + S.lg + S.md

        local whispersPerPerson = addon:GetProfile().whispers == "person"
        for _, group in ipairs(addon.MESSAGE_GROUPS) do
            local chips = {}
            for index, messageType in ipairs(addon.MESSAGE_TYPES) do
                if messageType.group == group and addon.MessageTypeAvailable(messageType) then
                    local chip = typeChips[index]
                    local others = addon:TabsShowing("type", messageType, key)
                    SetChip(chip, messageType.label, others, {
                        on = addon:TabHasMessageType(key, messageType),
                        dot = DotColor(messageType.colorType),
                    })
                    if whispersPerPerson and messageType.group == "Whispers" then
                        chip.tip = "Whispers open a tab per person. Change it in Behavior."
                    end
                    chip:Show()
                    chips[#chips + 1] = chip
                end
            end
            if #chips > 0 then
                local label = groupLabels[group]
                label:Show()
                Place(label, content, x, y + TEXT_IN_ROW)
                local height = Kit.FlowLayout(chips, content, x + LABEL_COLUMN, y, CONTENT_WIDTH - LABEL_COLUMN)
                y = y + height + S.sm
            end
        end

        -- Channels
        y = y + S.lg
        Place(channelsSection, content, x, y)
        channelsSection:SetWidth(CONTENT_WIDTH)
        y = y + S.lg + S.md

        Place(joinedLabel, content, x, y + TEXT_IN_ROW)
        local joined = addon:GetJoinedChannels()
        local chips = {}
        for index, channel in ipairs(joined) do
            local chip = channelChips[index]
            if not chip then
                chip = Kit.Chip(content)
                chip:SetScript("OnClick", function(self)
                    local selected = UI.state.sel
                    local configured = addon:TabChannelFor(selected, self.channel)
                    if configured then
                        addon:SetTabChannel(selected, configured, false)
                    else
                        addon:SetTabChannel(selected, self.channel.name, true)
                    end
                    UI.Changed()
                end)
                Kit.AttachTip(chip, function(self) return self.tip end)
                channelChips[index] = chip
            end
            chip.channel = channel
            local others = addon:TabsShowing("channel", channel, key, joined)
            SetChip(chip, Kit.CODE.text3 .. channel.number .. ".|r " .. addon:GetChannelLabel(channel.name), others, {
                on = addon:TabChannelFor(key, channel, joined) ~= nil,
                dot = DotColor("CHANNEL" .. channel.number),
            })
            chip:Show()
            chips[#chips + 1] = chip
        end
        if #chips > 0 then
            noChannels:Hide()
            y = y + Kit.FlowLayout(chips, content, x + LABEL_COLUMN, y, CONTENT_WIDTH - LABEL_COLUMN) + S.sm
        else
            noChannels:Show()
            Place(noChannels, content, x + LABEL_COLUMN, y + TEXT_IN_ROW)
            y = y + H.sm + S.sm
        end

        Place(communitiesLabel, content, x, y + TEXT_IN_ROW)
        local communityOthers = addon:TabsShowing("communities", nil, key)
        SetChip(communityChip, "All Communities", communityOthers, {
            on = tab.communities,
            dot = { 1, 0.69, 0.5 },
        })
        communityChip.tip = "Every community you're in, including ones you join later."
        Place(communityChip, content, x + LABEL_COLUMN, y)
        y = y + H.sm + S.sm

        local missing = {}
        for _, configured in ipairs(tab.channels) do
            -- Join only works for channels, not for a community of another character.
            if not addon.IsCommunityChannel(configured) and not addon:ResolveChannel(configured, joined) then
                missing[#missing + 1] = configured
            end
        end
        notJoinedLabel:SetShown(#missing > 0)
        if #missing > 0 then
            Place(notJoinedLabel, content, x, y + TEXT_IN_ROW)
            for index, name in ipairs(missing) do
                local row = NotJoinedRow(index)
                row.channel = name
                Kit.SetText(row.name, name)
                Place(row, content, x + LABEL_COLUMN, y)
                row:Show()
                y = y + H.sm + S.sm
            end
        end

        y = y + S.sm
        Place(addInput, content, x, y)
        addButton:ClearAllPoints()
        addButton:SetPoint("LEFT", addInput, "RIGHT", S.sm, 0)
        y = y + H.md
        Place(addError, content, x, y + S.xs)
        y = y + ErrorRoom(addError)
        Place(hint, content, x, y)
        y = y + S.lg

        -- Action bar
        actionBar:SetShown(not isMain)
        scroll:SetPoint("BOTTOMRIGHT", 0, isMain and 0 or ACTION_BAR)
        if not isMain then
            local order = addon:GetTabOrder()
            local index = addon.IndexOf(order, key)
            moveLeft:SetEnabled(index > 1)
            moveRight:SetEnabled(index < #order)
            duplicateButton:SetEnabled(#order < addon.MAX_TABS)
            deleteButton:SetEnabled(kind == "custom")
        end

        scroll:SetContentHeight(y + PAD)
    end
end

---------------------------------------------------------------------------
-- Appearance pane
---------------------------------------------------------------------------

local function BuildLookPane(pane)
    local scroll = Kit.Scroll(pane)
    scroll:SetAllPoints()
    local content = scroll.child

    local note = Kit.Text(content, "small", "text2")
    note:SetPoint("TOPLEFT", PAD, -S.md)
    note:SetText("Applies to every chat window, whisper windows too.")

    local function appearance()
        return addon:GetProfile().appearance
    end

    local styleRow = Row(content, "Style Chat Windows", "Off leaves each chat window's color and font as they are now.")
    local styleToggle = Kit.Switch(styleRow, function(value)
        appearance().enabled = value
        UI.Changed({ visualsOnly = true })
        pane:Refresh()
    end)
    styleToggle:SetPoint("RIGHT", -PAD, 0)

    local colorRow = Row(content, "Background Color")
    local swatch = UI.Swatch(colorRow, function() return appearance().background end, function(r, g, b, alpha)
        local background = appearance().background
        background.r, background.g, background.b, background.alpha = r, g, b, alpha
        addon:ApplyVisuals()
    end)
    swatch:SetPoint("RIGHT", -PAD, 0)

    local opacityRow = Row(content, "Background Opacity")
    local opacity = Kit.Slider(opacityRow, 140, 0, 100, 1, function(value)
        return string.format("%d%%", value)
    end, function(value)
        appearance().background.alpha = value / 100
        addon:ApplyVisuals()
        swatch:Refresh()
    end)
    opacity:SetPoint("RIGHT", -PAD, 0)

    local fontRow = Row(content, "Font")
    local fontDropdown = Kit.Dropdown(fontRow, 180, function()
        return addon:GetFontOption(appearance().fontKey).label
    end, function()
        local items = { { header = true, text = "Built into WoW" } }
        local bundledHeader = false
        for _, option in ipairs(addon.FONT_OPTIONS) do
            if not option.builtin and not bundledHeader then
                items[#items + 1] = { header = true, text = "Bundled" }
                bundledHeader = true
            end
            items[#items + 1] = {
                text = option.label,
                font = option.file,
                checked = appearance().fontKey == option.key,
                func = function()
                    appearance().fontKey = option.key
                    addon:ApplyVisuals()
                    pane:Refresh()
                end,
            }
        end
        return items
    end)
    fontDropdown:SetPoint("RIGHT", -PAD, 0)

    local sizeRow = Row(content, "Font Size")
    local size = Kit.Slider(sizeRow, 140, 8, 24, 1, function(value)
        return string.format("%d", value)
    end, function(value)
        appearance().fontSize = value
        addon:ApplyVisuals()
    end)
    size:SetPoint("RIGHT", -PAD, 0)

    local rows = { styleRow, colorRow, opacityRow, fontRow, sizeRow }
    local bottom = StackRows(content, rows, S.page)

    -- Covers the rows below Style Chat Windows while it's off.
    local blocker = CreateFrame("Frame", nil, content)
    blocker:SetPoint("TOPLEFT", colorRow, "TOPLEFT")
    blocker:SetPoint("BOTTOMRIGHT", sizeRow, "BOTTOMRIGHT")
    blocker:SetFrameLevel(sizeRow:GetFrameLevel() + 10)
    blocker:EnableMouse(true)

    local reset = Kit.Link(content, "Reset Appearance")
    reset:SetPoint("TOPRIGHT", content, "TOPLEFT", PANE_WIDTH - PAD, -(bottom + S.lg))
    reset:SetScript("OnClick", function()
        addon:ResetAppearance()
        addon:ApplyVisuals()
        pane:Refresh()
    end)
    scroll:SetContentHeight(bottom + S.lg + H.xs + PAD)

    function pane:Refresh()
        local look = appearance()
        styleToggle:SetValue(look.enabled)
        swatch:Refresh()
        opacity:SetValue(math.floor(look.background.alpha * 100 + 0.5))
        fontDropdown:Refresh()
        size:SetValue(look.fontSize)
        blocker:SetShown(not look.enabled)
        for index = 2, #rows do
            rows[index]:SetAlpha(look.enabled and 1 or 0.4)
        end
    end
end

---------------------------------------------------------------------------
-- Behavior pane
---------------------------------------------------------------------------

local function BuildBehaviorPane(pane)
    local scroll = Kit.Scroll(pane)
    scroll:SetAllPoints()
    local content = scroll.child

    local whispersRow = Row(content, "Whispers", "")
    -- Room for two lines of description, so the choice stays put when the text changes.
    whispersRow:SetHeight(112)
    whispersRow.description:SetWidth(CONTENT_WIDTH)
    local whispers = Kit.Segmented(whispersRow, {
        { text = "In Tabs", value = "tabs" },
        { text = "Tab per Person", value = "person" },
    }, function(value)
        addon:GetProfile().whispers = value
        UI.Changed()
        pane:Refresh()
    end)
    whispers:SetPoint("BOTTOMLEFT", PAD, S.md)

    local combatRow = Row(content, "Hide Combat Log", "Hides the Combat Log tab. Turn off to get it back.")
    local combatToggle = Kit.Switch(combatRow, function(value)
        addon:GetProfile().hideCombatLog = value
        UI.Changed()
    end)
    combatToggle:SetPoint("RIGHT", -PAD, 0)

    local minimapRow = Row(content, "Minimap Button", "Click it to open these settings. Drag it to move it.")
    local minimapToggle = Kit.Switch(minimapRow, function(value)
        addon:SetMinimapButtonShown(value)
    end)
    minimapToggle:SetPoint("RIGHT", -PAD, 0)

    local bottom = StackRows(content, { whispersRow, combatRow, minimapRow }, 0)

    local actions = Kit.Section(content, "Actions")
    actions:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -(bottom + S.xxl))
    actions:SetWidth(CONTENT_WIDTH)
    local apply = Kit.Button(content, "Apply Now", { width = 168 })
    apply:SetPoint("TOPLEFT", actions, "BOTTOMLEFT", 0, -S.md)
    apply:SetScript("OnClick", function()
        addon:Apply(false, false, true)
        UI.Refresh()
        UI.SetStatus("Updated your tabs.")
    end)
    local applyNote = Kit.Text(content, "small", "text2")
    applyNote:SetWordWrap(true)
    applyNote:SetWidth(168)
    applyNote:SetPoint("TOPLEFT", apply, "TOPRIGHT", S.lg, 0)
    applyNote:SetText("Only needed after /resetchat or if another addon moved your tabs.")

    local reset = Kit.Section(content, "Reset")
    reset:SetPoint("TOPLEFT", apply, "BOTTOMLEFT", 0, -S.page)
    reset:SetWidth(CONTENT_WIDTH)
    local restore = Kit.Button(content, "Restore Default Tabs", { width = 168 })
    restore:SetPoint("TOPLEFT", reset, "BOTTOMLEFT", 0, -S.md)
    Kit.AttachTip(restore, "Puts back the default tabs and deletes custom tabs.")
    restore:SetScript("OnClick", function()
        Kit.Confirm("Restore Default Tabs", "Your tabs go back to the defaults. Custom tabs are deleted.", "Restore", false, function()
            addon:RestoreDefaultTabs()
            UI.state.sel = "main"
            UI.Changed({ reorder = true })
            UI.SetStatus("Default tabs restored.")
        end)
    end)
    local resetProfile = Kit.Button(content, "Reset Profile", { variant = "danger", width = 168 })
    resetProfile:SetPoint("LEFT", restore, "RIGHT", S.lg, 0)
    Kit.AttachTip(resetProfile, "Every setting in this profile goes back to default.")
    resetProfile:SetScript("OnClick", function()
        Kit.Confirm("Reset Profile", "Every setting in " .. addon:GetProfileName() .. " goes back to default. Custom tabs are deleted.", "Reset", true, function()
            addon:ResetProfile()
            UI.state.sel = "main"
            UI.Refresh()
            UI.SetStatus("Profile reset.")
        end)
    end)
    scroll:SetContentHeight(bottom + S.xxl + S.lg + S.md + H.lg + S.page + S.lg + S.md + H.lg + PAD)

    function pane:Refresh()
        local profile = addon:GetProfile()
        whispers:SetValue(profile.whispers)
        whispersRow.description:SetText(profile.whispers == "person"
            and "Each person you whisper with gets their own tab, like Blizzard's default."
            or "Whispers show in every tab that has Whisper turned on.")
        combatToggle:SetValue(profile.hideCombatLog)
        minimapToggle:SetValue(not addon:GetUISettings().minimap.hidden)
    end
end

---------------------------------------------------------------------------
-- Inspector: underline tabs + panes
---------------------------------------------------------------------------

function UI.BuildInspector(parent)
    local inspector = {}
    Kit.Surface(parent)

    local strip = CreateFrame("Frame", nil, parent)
    strip:SetPoint("TOPLEFT")
    strip:SetPoint("TOPRIGHT")
    strip:SetHeight(TAB_BAR)
    local line = Kit.Divider(strip)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    local underline = strip:CreateTexture(nil, "OVERLAY")
    underline:SetHeight(S.half)
    underline:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)

    local panes, buttons = {}, {}
    local PANES = { { key = "tab" }, { key = "look", text = "Appearance" }, { key = "behavior", text = "Behavior" } }

    for index, info in ipairs(PANES) do
        local pane = CreateFrame("Frame", nil, parent)
        pane:SetPoint("TOPLEFT", 0, -TAB_BAR)
        pane:SetPoint("BOTTOMRIGHT")
        pane:SetClipsChildren(true)
        panes[info.key] = pane

        local button = CreateFrame("Button", nil, strip)
        button:SetHeight(TAB_BAR)
        button.key = info.key
        button.label = Kit.Text(button, "button", "text2")
        button.label:SetPoint("CENTER")
        button:SetScript("OnClick", function(self)
            if UI.state.pane ~= self.key then
                UI.state.pane = self.key
                inspector:Refresh(true)
            end
        end)
        button:SetScript("OnEnter", function(self)
            if UI.state.pane ~= self.key then
                Kit.SetTone(self.label, "text1")
            end
        end)
        button:SetScript("OnLeave", function(self)
            Kit.SetTone(self.label, UI.state.pane == self.key and "text1" or "text2")
        end)
        buttons[index] = button
    end

    BuildTabPane(panes.tab)
    BuildLookPane(panes.look)
    BuildBehaviorPane(panes.behavior)

    local underlineX = 0

    function inspector:Refresh(animate)
        local state = UI.state
        local x = S.xs
        for index, info in ipairs(PANES) do
            local button = buttons[index]
            local text = info.text
            if info.key == "tab" then
                text = state.sel == "combat" and (COMBAT_LOG or "Combat Log") or addon:GetTabName(state.sel)
            end
            button.label:SetWidth(0) -- measured whole, not at the last name's width
            Kit.SetText(button.label, text)
            local width = math.min(140, Kit.Snap(button.label:GetStringWidth() + S.xxl))
            button.label:SetWidth(width - S.xxl)
            button:SetWidth(width)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, 0)
            Kit.SetTone(button.label, state.pane == info.key and "text1" or "text2")
            if state.pane == info.key then
                local targetX = x + S.md
                underline:SetWidth(width - S.xxl)
                if animate then
                    local fromX = underlineX
                    Kit.Tween(underline, Kit.DUR.short, 0, 1, function(progress)
                        underline:ClearAllPoints()
                        underline:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", fromX + (targetX - fromX) * progress, 0)
                    end, true)
                else
                    Kit.StopTween(underline)
                    underline:ClearAllPoints()
                    underline:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", targetX, 0)
                end
                underlineX = targetX
            end
            x = x + width
        end
        for key, pane in pairs(panes) do
            pane:SetShown(key == state.pane)
        end
        panes[state.pane]:Refresh()
    end

    return inspector
end
