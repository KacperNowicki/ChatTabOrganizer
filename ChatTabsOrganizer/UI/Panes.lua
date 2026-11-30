local _, addon = ...
local UI = addon.UI
local C = UI.C

local PANE_WIDTH = 384
local CONTENT_WIDTH = PANE_WIDTH - 32
local LABEL_COLUMN = 84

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

local function Badge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetHeight(18)
    badge.bg = UI.Shape(badge, "BACKGROUND", 1, 0, 9)
    badge.text = UI.Text(badge, 10, "semibold", 0.6)
    badge.text:SetPoint("CENTER")
    function badge:Set(text, accent)
        self.text:SetText(string.upper(text))
        self:SetWidth(self.text:GetStringWidth() + 16)
        if accent then
            self.bg:SetColor(UI.Blend(C.accent, 0.16, C.panel))
            self.text:SetTextColor(C.accentHover[1], C.accentHover[2], C.accentHover[3], 1)
        else
            self.bg:SetColor(UI.Blend({ 1, 1, 1, 1 }, 0.06, C.panel))
            self.text:SetTextColor(1, 1, 1, 0.6)
        end
    end
    return badge
end

local function Place(region, parent, x, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

-- Two-column setting row like the reference: label (and description) left, control right.
local function Row(parent, label, description)
    local row = CreateFrame("Frame", nil, parent)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.label = UI.Text(row, 13, "regular", 0.92)
    row.description = UI.Text(row, 11, "regular", 0.5)
    row.description:SetWordWrap(true)
    row.label:SetText(label)
    row.description:SetText(description or "")
    row:SetHeight(description and 54 or 40)
    row.label:SetPoint("TOPLEFT", 16, description and -10 or -13)
    row.description:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -3)
    row.description:SetWidth(PANE_WIDTH - 32 - 120)
    function row:SetIndex(index)
        self.bg:SetColorTexture(0, 0, 0, index % 2 == 1 and 0.10 or 0.20)
    end
    return row
end

local function StackRows(parent, rows, top)
    local y = top
    for index, row in ipairs(rows) do
        row:SetIndex(index)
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
    local scroll = UI.Scroll(pane)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", 0, 48)
    local content = scroll.child

    local actionBar = CreateFrame("Frame", nil, pane)
    actionBar:SetPoint("BOTTOMLEFT")
    actionBar:SetPoint("BOTTOMRIGHT")
    actionBar:SetHeight(48)
    local barBg = actionBar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(C.panel[1], C.panel[2], C.panel[3], 1)
    local barLine = UI.Line(actionBar, 0.06)
    barLine:SetHeight(1)
    barLine:SetPoint("TOPLEFT")
    barLine:SetPoint("TOPRIGHT")

    local moveLeft = UI.IconButton(actionBar, "chevron-left", 28, 14)
    moveLeft:SetPoint("LEFT", 12, 0)
    local moveRight = UI.IconButton(actionBar, "chevron-right", 28, 14)
    moveRight:SetPoint("LEFT", moveLeft, "RIGHT", 4, 0)
    UI.AttachTip(moveLeft, "Move Left")
    UI.AttachTip(moveRight, "Move Right")
    local deleteButton = UI.Button(actionBar, "Delete Tab", "danger", 104, 28)
    deleteButton:SetPoint("RIGHT", -16, 0)
    local duplicateButton = UI.Button(actionBar, "Duplicate", "secondary", 96, 28)
    duplicateButton:SetPoint("RIGHT", deleteButton, "LEFT", -8, 0)
    local deleteHit = CreateFrame("Frame", nil, actionBar)
    deleteHit:SetAllPoints(deleteButton)
    deleteHit:SetFrameLevel(deleteButton:GetFrameLevel() + 2)
    UI.AttachTip(deleteHit, "Default tabs can be turned off but not deleted.")

    -- Header: name, on/off, kind
    local nameInput = UI.Input(content, 236, 32, "Tab name", 14)
    local showLabel = UI.Text(content, 12, "regular", 0.7)
    showLabel:SetText("Show Tab")
    local showToggle = UI.Toggle(content, function(value)
        addon:SetTabEnabled(UI.state.sel, value)
        UI.Changed({ reorder = true })
    end)
    UI.AttachTip(showToggle, "Off closes this tab and keeps its settings.")
    local nameError = UI.Text(content, 11, "regular", 1)
    nameError:SetTextColor(C.dangerText[1], C.dangerText[2], C.dangerText[3], 1)
    local badge = Badge(content)
    local stateText = UI.Text(content, 11, "regular", 0.5)

    local function CommitName(self)
        local key = UI.state.sel
        local current = addon:GetTabName(key)
        if self:GetText() == current then
            nameError:SetText("")
            self:SetError(false)
            return
        end
        local ok, err = addon:RenameTab(key, self:GetText())
        if ok then
            nameError:SetText("")
            self:SetError(false)
            UI.Changed()
            UI.SetStatus("Renamed to " .. addon:GetTabName(key) .. ".")
        else
            nameError:SetText(err)
            self:SetError(true)
        end
    end
    nameInput:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    nameInput:HookScript("OnEditFocusLost", CommitName)
    nameInput:SetScript("OnEscapePressed", function(self)
        self:SetText(addon:GetTabName(UI.state.sel))
        self:ClearFocus()
    end)

    -- Messages
    local messagesSection = UI.Section(content, "Messages")
    local clearLink = UI.Link(content, "Clear")
    clearLink:SetScript("OnClick", function()
        addon:ClearTabMessages(UI.state.sel)
        UI.Changed()
    end)
    local groupLabels = {}
    for _, group in ipairs(addon.MESSAGE_GROUPS) do
        local label = UI.Text(content, 11, "regular", 0.45)
        label:SetText(group)
        groupLabels[group] = label
    end
    local typeChips = {}
    for index, messageType in ipairs(addon.MESSAGE_TYPES) do
        local chip = UI.Chip(content)
        chip.messageType = messageType
        chip:SetScript("OnClick", function(self)
            local key = UI.state.sel
            addon:SetTabMessageType(key, self.messageType, not addon:TabHasMessageType(key, self.messageType))
            UI.Changed()
        end)
        UI.AttachTip(chip, function(self) return self.tip end)
        typeChips[index] = chip
    end

    -- Channels
    local channelsSection = UI.Section(content, "Channels")
    local joinedLabel = UI.Text(content, 11, "regular", 0.45)
    joinedLabel:SetText("Joined")
    local noChannels = UI.Text(content, 12, "regular", 0.45)
    noChannels:SetText("You're not in any channels.")
    local communitiesLabel = UI.Text(content, 11, "regular", 0.45)
    communitiesLabel:SetText("Communities")
    local notJoinedLabel = UI.Text(content, 11, "regular", 0.45)
    notJoinedLabel:SetText("Not Joined")
    local channelChips = {}
    local communityChip = UI.Chip(content)
    communityChip:SetScript("OnClick", function()
        local key = UI.state.sel
        addon:SetTabCommunities(key, not addon:GetTab(key).communities)
        UI.Changed()
    end)
    UI.AttachTip(communityChip, function(self) return self.tip end)

    local notJoinedRows = {}
    local function NotJoinedRow(index)
        local row = notJoinedRows[index]
        if row then
            return row
        end
        row = CreateFrame("Frame", nil, content)
        row:SetSize(CONTENT_WIDTH - LABEL_COLUMN, 28)
        row.name = UI.Text(row, 13, "regular", 0.8)
        row.name:SetPoint("LEFT")
        row.remove = UI.IconButton(row, "close", 22, 10)
        row.remove:SetPoint("RIGHT")
        UI.AttachTip(row.remove, "Remove from this tab")
        row.join = UI.Button(row, "Join", "secondary", 56, 22)
        row.join:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
        UI.AttachTip(row.join, "You're not in this channel yet.")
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

    local addInput = UI.Input(content, CONTENT_WIDTH - 84, 28, "Add a channel")
    local addButton = UI.Button(content, "Add", "secondary", 76, 28)
    local addError = UI.Text(content, 11, "regular", 1)
    addError:SetTextColor(C.dangerText[1], C.dangerText[2], C.dangerText[3], 1)
    local hint = UI.Text(content, 11, "regular", 0.45)
    hint:SetText("Trade also matches Trade - City.")

    local function AddChannel()
        local key = UI.state.sel
        local name = addon.Trim(addInput:GetText())
        if name == "" then
            addError:SetText("Type a channel name first.")
            addInput:SetError(true)
            return
        end
        if addon:TabHasChannel(key, name) then
            addError:SetText(name .. " is already on this tab.")
            addInput:SetError(true)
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
            addError:SetText("")
            self:SetError(false)
        end
    end)
    addButton:SetScript("OnClick", AddChannel)

    -- Combat Log view
    local combat = CreateFrame("Frame", nil, content)
    combat:SetPoint("TOPLEFT")
    combat:SetSize(CONTENT_WIDTH, 220)
    local combatTitle = UI.Text(combat, 16, "semibold", 0.95)
    combatTitle:SetPoint("TOPLEFT", 0, -6)
    combatTitle:SetText(COMBAT_LOG or "Combat Log")
    local combatBadge = Badge(combat)
    combatBadge:SetPoint("LEFT", combatTitle, "RIGHT", 10, 0)
    combatBadge:Set("Blizzard")
    local combatNote = UI.Text(combat, 12, "regular", 0.55)
    combatNote:SetWordWrap(true)
    combatNote:SetWidth(CONTENT_WIDTH)
    combatNote:SetPoint("TOPLEFT", combatTitle, "BOTTOMLEFT", 0, -10)
    combatNote:SetText("Blizzard's combat log tab. Hiding it doesn't affect Details, DBM or other addons.")
    local combatRow = Row(combat, "Hide Combat Log", "Turn off to get the tab back.")
    combatRow:SetIndex(1)
    combatRow:SetPoint("TOPLEFT", combatNote, "BOTTOMLEFT", -16, -14)
    combatRow:SetWidth(PANE_WIDTH)
    local combatToggle = UI.Toggle(combatRow, function(value)
        addon:GetProfile().hideCombatLog = value
        UI.Changed()
    end)
    combatToggle:SetPoint("RIGHT", -16, 0)
    local combatNote2 = UI.Text(combat, 12, "regular", 0.55)
    combatNote2:SetWordWrap(true)
    combatNote2:SetWidth(CONTENT_WIDTH)
    combatNote2:SetPoint("TOPLEFT", combatRow, "BOTTOMLEFT", 16, -12)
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

    function pane:Refresh()
        local key = UI.state.sel
        local isCombat = key == "combat"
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
        local x = 16
        local y = 12

        Place(nameInput, content, x, y)
        if not nameInput:HasFocus() then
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
            showToggle:SetPoint("RIGHT", content, "TOPLEFT", x + CONTENT_WIDTH, -(y + 16))
            showLabel:ClearAllPoints()
            showLabel:SetPoint("RIGHT", showToggle, "LEFT", -8, 0)
            showToggle:SetValue(tab.enabled)
        end
        y = y + 32
        Place(nameError, content, x, y + 3)
        y = y + (nameError:GetText() ~= "" and 18 or 8)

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
            stateText:SetTextColor(C.dangerText[1], C.dangerText[2], C.dangerText[3], 1)
        else
            stateText:SetTextColor(1, 1, 1, 0.5)
        end
        stateText:ClearAllPoints()
        stateText:SetPoint("LEFT", badge, "RIGHT", 8, 0)
        stateText:SetWidth(CONTENT_WIDTH - badge:GetWidth() - 8)
        y = y + 18 + 20

        -- Messages
        Place(messagesSection, content, x, y)
        messagesSection:SetWidth(CONTENT_WIDTH - clearLink:GetWidth() - 8)
        clearLink:ClearAllPoints()
        clearLink:SetPoint("LEFT", messagesSection, "RIGHT", 6, 0)
        y = y + 16 + 10

        local whispersPerPerson = addon:GetProfile().whispers == "person"
        for _, group in ipairs(addon.MESSAGE_GROUPS) do
            local chips = {}
            for index, messageType in ipairs(addon.MESSAGE_TYPES) do
                if messageType.group == group and addon.MessageTypeAvailable(messageType) then
                    local chip = typeChips[index]
                    local others = addon:TabsShowing("type", messageType, key)
                    chip:SetData(messageType.label, {
                        on = addon:TabHasMessageType(key, messageType),
                        dot = DotColor(messageType.colorType),
                        suffix = SuffixFor(others),
                    })
                    chip.tip = #others > 0 and ("Also in " .. table.concat(others, ", ") .. ".") or nil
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
                Place(label, content, x, y + 6)
                local height = UI.FlowLayout(chips, content, x + LABEL_COLUMN, y, CONTENT_WIDTH - LABEL_COLUMN)
                y = y + height + 8
            end
        end

        -- Channels
        y = y + 12
        Place(channelsSection, content, x, y)
        channelsSection:SetWidth(CONTENT_WIDTH)
        y = y + 16 + 10

        Place(joinedLabel, content, x, y + 6)
        local joined = addon:GetJoinedChannels()
        local chips = {}
        for index, channel in ipairs(joined) do
            local chip = channelChips[index]
            if not chip then
                chip = UI.Chip(content)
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
                UI.AttachTip(chip, function(self) return self.tip end)
                channelChips[index] = chip
            end
            chip.channel = channel
            local others = addon:TabsShowing("channel", channel, key)
            chip:SetData(channel.name, {
                on = addon:TabChannelFor(key, channel) ~= nil,
                num = channel.number,
                dot = DotColor("CHANNEL" .. channel.number),
                suffix = SuffixFor(others),
            })
            chip.tip = #others > 0 and ("Also in " .. table.concat(others, ", ") .. ".") or nil
            chip:Show()
            chips[#chips + 1] = chip
        end
        if #chips > 0 then
            noChannels:Hide()
            y = y + UI.FlowLayout(chips, content, x + LABEL_COLUMN, y, CONTENT_WIDTH - LABEL_COLUMN) + 8
        else
            noChannels:Show()
            Place(noChannels, content, x + LABEL_COLUMN, y + 5)
            y = y + 24 + 8
        end

        Place(communitiesLabel, content, x, y + 6)
        local communityOthers = addon:TabsShowing("communities", nil, key)
        communityChip:SetData("All Communities", {
            on = tab.communities,
            dot = { 1, 0.69, 0.5 },
            suffix = SuffixFor(communityOthers),
        })
        communityChip.tip = "Every community you're in, including ones you join later."
        Place(communityChip, content, x + LABEL_COLUMN, y)
        y = y + 24 + 8

        local missing = {}
        for _, configured in ipairs(tab.channels) do
            if not addon:ResolveChannel(configured, joined) then
                missing[#missing + 1] = configured
            end
        end
        notJoinedLabel:SetShown(#missing > 0)
        if #missing > 0 then
            Place(notJoinedLabel, content, x, y + 8)
            for index, name in ipairs(missing) do
                local row = NotJoinedRow(index)
                row.channel = name
                row.name:SetText(name)
                Place(row, content, x + LABEL_COLUMN, y)
                row:Show()
                y = y + 30
            end
            y = y + 4
        end

        y = y + 6
        Place(addInput, content, x, y)
        addButton:ClearAllPoints()
        addButton:SetPoint("LEFT", addInput, "RIGHT", 8, 0)
        y = y + 28
        Place(addError, content, x, y + 4)
        y = y + (addError:GetText() ~= "" and 20 or 6)
        Place(hint, content, x, y)
        y = y + 24

        -- Action bar
        actionBar:SetShown(not isMain)
        scroll:SetPoint("BOTTOMRIGHT", 0, isMain and 0 or 48)
        if not isMain then
            local order = addon:GetTabOrder()
            local index = addon.IndexOf(order, key)
            moveLeft:SetEnabled(index > 1)
            moveRight:SetEnabled(index < #order)
            duplicateButton:SetEnabled(#order < addon.MAX_TABS)
            deleteButton:SetEnabled(kind == "custom")
            deleteHit:SetShown(kind ~= "custom")
        end

        scroll:SetContentHeight(y + 8)
    end
end

---------------------------------------------------------------------------
-- Appearance pane
---------------------------------------------------------------------------

local function BuildLookPane(pane)
    local scroll = UI.Scroll(pane)
    scroll:SetAllPoints()
    local content = scroll.child

    local note = UI.Text(content, 12, "regular", 0.55)
    note:SetPoint("TOPLEFT", 16, -14)
    note:SetText("Applies to every chat window, whisper windows too.")

    local function appearance()
        return addon:GetProfile().appearance
    end

    local styleRow = Row(content, "Style Chat Windows", "Off leaves each chat window's color and font as they are now.")
    local styleToggle = UI.Toggle(styleRow, function(value)
        appearance().enabled = value
        UI.Changed({ visualsOnly = true })
        pane:Refresh()
    end)
    styleToggle:SetPoint("RIGHT", -16, 0)

    local colorRow = Row(content, "Background Color")
    local swatch = UI.Swatch(colorRow, function() return appearance().background end, function(r, g, b, alpha)
        local background = appearance().background
        background.r, background.g, background.b, background.alpha = r, g, b, alpha
        addon:ApplyVisuals()
    end)
    swatch:SetPoint("RIGHT", -16, 0)

    local opacityRow = Row(content, "Background Opacity")
    local opacity = UI.Slider(opacityRow, 140, 0, 100, 1, function(value)
        return string.format("%d%%", value)
    end, function(value)
        appearance().background.alpha = value / 100
        addon:ApplyVisuals()
        swatch:Refresh()
    end)
    opacity:SetPoint("RIGHT", -16, 0)

    local fontRow = Row(content, "Font")
    local fontDropdown = UI.Dropdown(fontRow, 180, function()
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
    fontDropdown:SetPoint("RIGHT", -16, 0)

    local sizeRow = Row(content, "Font Size")
    local size = UI.Slider(sizeRow, 140, 8, 24, 1, function(value)
        return string.format("%d", value)
    end, function(value)
        appearance().fontSize = value
        addon:ApplyVisuals()
    end)
    size:SetPoint("RIGHT", -16, 0)

    local rows = { styleRow, colorRow, opacityRow, fontRow, sizeRow }
    local bottom = StackRows(content, rows, 40)

    -- Covers the rows below Style Chat Windows while it's off.
    local blocker = CreateFrame("Frame", nil, content)
    blocker:SetPoint("TOPLEFT", colorRow, "TOPLEFT")
    blocker:SetPoint("BOTTOMRIGHT", sizeRow, "BOTTOMRIGHT")
    blocker:SetFrameLevel(sizeRow:GetFrameLevel() + 10)
    blocker:EnableMouse(true)

    local reset = UI.Link(content, "Reset Appearance", 11)
    reset:SetPoint("TOPRIGHT", content, "TOPLEFT", PANE_WIDTH - 16, -(bottom + 16))
    reset:SetScript("OnClick", function()
        addon:ResetAppearance()
        addon:ApplyVisuals()
        pane:Refresh()
    end)
    scroll:SetContentHeight(bottom + 48)

    function pane:Refresh()
        local look = appearance()
        styleToggle:SetValue(look.enabled)
        swatch:Refresh()
        opacity:SetValue(math.floor(look.background.alpha * 100 + 0.5))
        fontDropdown:Refresh()
        size:SetValue(look.fontSize)
        blocker:SetShown(not look.enabled)
        for index = 2, #rows do
            rows[index]:SetAlpha(look.enabled and 1 or 0.35)
        end
    end
end

---------------------------------------------------------------------------
-- Behavior pane
---------------------------------------------------------------------------

local function BuildBehaviorPane(pane)
    local scroll = UI.Scroll(pane)
    scroll:SetAllPoints()
    local content = scroll.child

    local whispersRow = Row(content, "Whispers", "")
    whispersRow:SetHeight(92)
    local whispers = UI.Segmented(whispersRow, {
        { text = "In Tabs", value = "tabs" },
        { text = "Tab per Person", value = "person" },
    }, function(value)
        addon:GetProfile().whispers = value
        UI.Changed()
        pane:Refresh()
    end)
    whispers:SetPoint("TOPLEFT", whispersRow.description, "BOTTOMLEFT", 0, -10)

    local combatRow = Row(content, "Hide Combat Log", "Hides the Combat Log tab. Turn off to get it back.")
    local combatToggle = UI.Toggle(combatRow, function(value)
        addon:GetProfile().hideCombatLog = value
        UI.Changed()
    end)
    combatToggle:SetPoint("RIGHT", -16, 0)

    local minimapRow = Row(content, "Minimap Button", "Click it to open these settings. Drag it to move it.")
    local minimapToggle = UI.Toggle(minimapRow, function(value)
        addon:SetMinimapButtonShown(value)
    end)
    minimapToggle:SetPoint("RIGHT", -16, 0)

    local bottom = StackRows(content, { whispersRow, combatRow, minimapRow }, 0)

    local actions = UI.Section(content, "Actions")
    actions:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -(bottom + 22))
    actions:SetWidth(CONTENT_WIDTH)
    local apply = UI.Button(content, "Apply Now", "secondary", 166, 30)
    apply:SetPoint("TOPLEFT", actions, "BOTTOMLEFT", 0, -12)
    apply:SetScript("OnClick", function()
        addon:Apply(false, false, true)
        UI.Refresh()
        UI.SetStatus("Updated your tabs.")
    end)
    local applyNote = UI.Text(content, 11, "regular", 0.5)
    applyNote:SetWordWrap(true)
    applyNote:SetWidth(CONTENT_WIDTH - 180)
    applyNote:SetPoint("LEFT", apply, "RIGHT", 14, 0)
    applyNote:SetText("Only needed after /resetchat or if another addon moved your tabs.")

    local reset = UI.Section(content, "Reset")
    reset:SetPoint("TOPLEFT", apply, "BOTTOMLEFT", 0, -24)
    reset:SetWidth(CONTENT_WIDTH)
    local restore = UI.Button(content, "Restore Default Tabs", "secondary", 166, 30)
    restore:SetPoint("TOPLEFT", reset, "BOTTOMLEFT", 0, -12)
    UI.AttachTip(restore, "Puts back the default tabs and deletes custom tabs.")
    restore:SetScript("OnClick", function()
        UI.Confirm("Restore Default Tabs", "Your tabs go back to the defaults. Custom tabs are deleted.", "Restore", false, function()
            addon:RestoreDefaultTabs()
            UI.state.sel = "main"
            UI.Changed({ reorder = true })
            UI.SetStatus("Default tabs restored.")
        end)
    end)
    local resetProfile = UI.Button(content, "Reset Profile", "danger", 166, 30)
    resetProfile:SetPoint("LEFT", restore, "RIGHT", 20, 0)
    UI.AttachTip(resetProfile, "Every setting in this profile goes back to default.")
    resetProfile:SetScript("OnClick", function()
        UI.Confirm("Reset Profile", "Every setting in " .. addon:GetProfileName() .. " goes back to default. Custom tabs are deleted.", "Reset", true, function()
            addon:ResetProfile()
            UI.state.sel = "main"
            UI.Refresh()
            UI.SetStatus("Profile reset.")
        end)
    end)
    scroll:SetContentHeight(bottom + 200)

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
    UI.Shape(parent, "BACKGROUND", 0, 0, 6):SetColor(UI.Blend({ 1, 1, 1, 1 }, 0.06, C.window))
    UI.Shape(parent, "BACKGROUND", 1, 1, 5):SetColor(C.panel)

    local strip = CreateFrame("Frame", nil, parent)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", -1, -1)
    strip:SetHeight(36)
    local line = UI.Line(strip, 0.06)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    local underline = strip:CreateTexture(nil, "OVERLAY")
    underline:SetHeight(2)
    underline:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)

    local panes, buttons = {}, {}
    local PANES = { { key = "tab" }, { key = "look", text = "Appearance" }, { key = "behavior", text = "Behavior" } }

    for index, info in ipairs(PANES) do
        local pane = CreateFrame("Frame", nil, parent)
        pane:SetPoint("TOPLEFT", 1, -37)
        pane:SetPoint("BOTTOMRIGHT", -1, 1)
        pane:SetClipsChildren(true)
        panes[info.key] = pane

        local button = CreateFrame("Button", nil, strip)
        button:SetHeight(36)
        button.key = info.key
        button.label = UI.Text(button, 13, "semibold", 0.55)
        button.label:SetPoint("CENTER")
        button:SetScript("OnClick", function(self)
            if UI.state.pane ~= self.key then
                UI.state.pane = self.key
                inspector:Refresh(true)
            end
        end)
        button:SetScript("OnEnter", function(self)
            if UI.state.pane ~= self.key then
                self.label:SetTextColor(1, 1, 1, 0.86)
            end
        end)
        button:SetScript("OnLeave", function(self)
            self.label:SetTextColor(1, 1, 1, UI.state.pane == self.key and 1 or 0.55)
        end)
        buttons[index] = button
    end

    BuildTabPane(panes.tab)
    BuildLookPane(panes.look)
    BuildBehaviorPane(panes.behavior)

    local underlineX, underlineWidth = 0, 0

    function inspector:Refresh(animate)
        local state = UI.state
        local x = 10
        for index, info in ipairs(PANES) do
            local button = buttons[index]
            local text = info.text
            if info.key == "tab" then
                text = state.sel == "combat" and (COMBAT_LOG or "Combat Log") or addon:GetTabName(state.sel)
            end
            button.label:SetText(text)
            local width = math.min(140, button.label:GetStringWidth() + 20)
            button.label:SetWidth(width - 20)
            button:SetWidth(width)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, 0)
            button.label:SetTextColor(1, 1, 1, state.pane == info.key and 1 or 0.55)
            if state.pane == info.key then
                local targetX, targetWidth = x + 6, width - 12
                underline:SetWidth(targetWidth)
                if animate then
                    local fromX = underlineX
                    UI.Tween(underline, 0.18, 0, 1, function(progress)
                        underline:ClearAllPoints()
                        underline:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", fromX + (targetX - fromX) * progress, 0)
                    end)
                else
                    underline:ClearAllPoints()
                    underline:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", targetX, 0)
                end
                underlineX, underlineWidth = targetX, targetWidth
            end
            x = x + width + 2
        end
        for key, pane in pairs(panes) do
            pane:SetShown(key == state.pane)
        end
        panes[state.pane]:Refresh()
    end

    return inspector
end
