local _, addon = ...
local UI = addon.UI
local Kit = addon.Kit
local C = Kit.C
local S = Kit.SPACE

UI.state = { sel = "main", pane = "tab" }

local window

---------------------------------------------------------------------------
-- Status line and refresh
---------------------------------------------------------------------------

-- An error stays; anything else clears after 4 seconds.
function UI.SetStatus(text, isError)
    if window then
        window:SetStatus(text, isError and "dangerText" or "text2", not isError and 4 or nil)
    end
end

local function RefreshMeter()
    local reserved, used, total = addon:GetWindowUsage()
    for index, pip in ipairs(window.pips) do
        if index <= reserved then
            pip:SetColorTexture(unpack(C.text3))
        elseif index <= reserved + used then
            pip:SetColorTexture(unpack(C.accent))
        else
            pip:SetColorTexture(unpack(C.trackOff))
        end
        pip:SetShown(index <= total)
    end
    local inUse = reserved + used
    window.meterText:SetText(inUse .. "/" .. total .. " chat windows")
    Kit.SetTone(window.meterText, inUse >= total and "warning" or "text2")
end

local function RefreshHeader()
    window.profile:Refresh()
    local profile = addon:GetProfile()
    window.active:SetValue(profile.active)
    window.banner:SetShown(not profile.active)
    window.scaleSlider:SetValue(math.floor((addon:GetUISettings().scale or 1) * 100 + 0.5))
end

function UI.Refresh()
    if not window or not window:IsShown() then
        return
    end
    local state = UI.state
    if state.sel ~= "main" and state.sel ~= "combat" and not addon:GetTab(state.sel) then
        state.sel = "main"
    end
    RefreshHeader()
    UI.preview:Refresh()
    UI.inspector:Refresh()
    RefreshMeter()
end

-- Saves and applies a change made in the window, then redraws it.
function UI.Changed(opts)
    opts = opts or {}
    if opts.visualsOnly then
        addon:ApplyVisuals()
    else
        addon:Apply(false, false, opts.reorder)
    end
    UI.Refresh()
end

function UI.Select(key)
    Kit.HideMenu()
    UI.state.sel = key
    UI.Refresh()
end

-- Called by Core after every apply.
function addon:OnApplied(result, deferred)
    if not window or not window:IsShown() then
        return
    end
    RefreshMeter()
    if deferred then
        UI.SetStatus("Changes apply after combat.")
    elseif result and result.missing > 0 then
        UI.SetStatus("Couldn't open " .. table.concat(result.missingNames, ", ") .. ". WoW allows "
            .. addon.NumChatWindows() .. " chat windows, so turn one off.", true)
    end
end

function addon:OnVisualsChanged()
    if window and window:IsShown() and UI.preview then
        UI.preview:RefreshLook()
    end
end

function addon:OnChannelsChanged()
    if window and window:IsShown() then
        UI.Refresh()
    end
end

---------------------------------------------------------------------------
-- Profiles (header menu and Manage Profiles dialog)
---------------------------------------------------------------------------

local function NewProfilePrompt(after)
    Kit.Prompt("New Profile", "Profile name", addon:GetCharacterKey(), "Create", function(text)
        return addon:ValidateProfileName(text)
    end, function(name)
        local current = addon:GetProfileName()
        local ok, result = addon:NewProfile(name, current)
        if ok then
            addon:UseProfile(result)
            UI.SetStatus("Created " .. result .. " from your current settings.")
            UI.Refresh()
        end
        if after and C_Timer then
            C_Timer.After(0, after)
        end
    end)
end

local manageContent
local ROW_HEIGHT = Kit.ROW.rich
local MAX_ROWS = 6 -- more profiles scroll

local function ShowManageProfiles()
    if not manageContent then
        manageContent = CreateFrame("Frame", nil, window)
        manageContent.rows = {}
        manageContent.list = Kit.Scroll(manageContent)
        manageContent.list:SetPoint("TOPLEFT")
    end
    local content = manageContent
    local names = addon:ListProfiles()
    local mine = addon:GetProfileName()
    local width = 480
    local listHeight = math.min(#names, MAX_ROWS) * ROW_HEIGHT
    content.list:SetSize(width, listHeight)

    for index, name in ipairs(names) do
        local row = content.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, content.list.child)
            row:SetHeight(ROW_HEIGHT)
            row.name = Kit.Text(row, "heading")
            row.name:SetPoint("TOPLEFT", 0, -S.xs)
            row.name:SetWidth(280)
            row.users = Kit.Text(row, "small", "text3")
            row.users:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -S.half)
            row.users:SetWidth(280)
            row.delete = Kit.IconButton(row, "trash", { tip = function(self) return self.tip end })
            row.delete:SetPoint("RIGHT")
            row.rename = Kit.IconButton(row, "pen", { tip = "Rename" })
            row.rename:SetPoint("RIGHT", row.delete, "LEFT")
            row.use = Kit.Button(row, "Use", { size = "sm" })
            row.use:SetPoint("RIGHT", row.rename, "LEFT", -S.sm, 0)
            row.current = Kit.Text(row, "caption", "accentText")
            row.current:SetPoint("RIGHT", row.rename, "LEFT", -S.sm, 0)
            row.line = Kit.Divider(row)
            row.line:SetPoint("BOTTOMLEFT")
            row.line:SetPoint("BOTTOMRIGHT")
            content.rows[index] = row
        end
        row:SetWidth(#names > MAX_ROWS and width - S.lg or width) -- room for the scrollbar
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content.list.child, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
        Kit.SetText(row.name, name)
        local users = addon:ProfileUsers(name)
        for userIndex, user in ipairs(users) do
            users[userIndex] = user:match("^(.-) %- ") or user
        end
        Kit.SetText(row.users, #users > 0 and ("Used by " .. table.concat(users, ", ")) or "Not used by any character")
        local isMine = name == mine
        row.use:SetShown(not isMine)
        row.current:SetShown(isMine)
        row.current:SetText("THIS CHARACTER")
        row.use:SetScript("OnClick", function()
            addon:UseProfile(name)
            UI.Refresh()
            UI.SetStatus(addon:GetCharacterKey() .. " now uses " .. name .. ".")
            ShowManageProfiles()
        end)
        row.rename:SetScript("OnClick", function()
            Kit.Prompt("Rename Profile", "Profile name", name, "Rename", function(text)
                return addon:ValidateProfileName(text, name)
            end, function(newName)
                addon:RenameProfile(name, newName)
                UI.Refresh()
                if C_Timer then
                    C_Timer.After(0, ShowManageProfiles)
                end
            end)
        end)
        row.delete:SetEnabled(#names > 1)
        row.delete.tip = #names > 1 and "Delete" or "You need at least one profile."
        row.delete:SetScript("OnClick", function()
            Kit.Confirm("Delete Profile", "Delete " .. name .. "? Characters using it switch to " .. addon:GetFallbackProfile(name) .. ".", "Delete", true, function()
                local ok, fallback = addon:DeleteProfile(name)
                if ok then
                    UI.SetStatus("Deleted " .. name .. ". Its characters use " .. fallback .. " now.")
                end
                UI.Refresh()
                if C_Timer then
                    C_Timer.After(0, ShowManageProfiles)
                end
            end)
        end)
        row:Show()
    end
    for index = #names + 1, #content.rows do
        content.rows[index]:Hide()
    end

    content.list:SetContentHeight(#names * ROW_HEIGHT)

    local y = listHeight + S.md
    if not content.newButton then
        content.newButton = Kit.Button(content, "New Profile", { size = "md" })
        content.copySection = Kit.Section(content, "Copy Settings")
        content.copyFrom = "Default"
        content.copyTo = mine
        content.copyLabel = Kit.Text(content, "small", "text2")
        content.copyLabel:SetText("Copy")
        content.toLabel = Kit.Text(content, "small", "text2")
        content.toLabel:SetText("to")
        local function items(field)
            local list = {}
            for _, profileName in ipairs(addon:ListProfiles()) do
                list[#list + 1] = {
                    text = profileName,
                    checked = content[field] == profileName,
                    func = function()
                        content[field] = profileName
                        content.fromDropdown:Refresh()
                        content.toDropdown:Refresh()
                    end,
                }
            end
            return list
        end
        content.fromDropdown = Kit.Dropdown(content, 152, function() return content.copyFrom end, function() return items("copyFrom") end)
        content.toDropdown = Kit.Dropdown(content, 152, function() return content.copyTo end, function() return items("copyTo") end)
        content.copyButton = Kit.Button(content, "Copy", { size = "md", width = 76 })
        content.copyError = Kit.Text(content, "small", "dangerText")
        content.copyButton:SetScript("OnClick", function()
            local from, to = content.copyFrom, content.copyTo
            if from == to then
                content.copyError:SetText("Pick two different profiles.")
                return
            end
            Kit.Confirm("Copy Settings", "Copy everything from " .. from .. " to " .. to .. "? This replaces the tabs and appearance in " .. to .. ".", "Copy", false, function()
                addon:CopyProfile(from, to)
                UI.SetStatus("Copied " .. from .. " to " .. to .. ".")
                UI.Refresh()
                if C_Timer then
                    C_Timer.After(0, ShowManageProfiles)
                end
            end)
        end)
        content.newButton:SetScript("OnClick", function()
            NewProfilePrompt(ShowManageProfiles)
        end)
    end
    if not addon:GetProfile() or not addon.IndexOf(names, content.copyFrom) then
        content.copyFrom = names[1]
    end
    if not addon.IndexOf(names, content.copyTo) then
        content.copyTo = mine
    end
    content.copyError:SetText("")
    content.fromDropdown:Refresh()
    content.toDropdown:Refresh()

    content.newButton:ClearAllPoints()
    content.newButton:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    y = y + Kit.HEIGHT.md + S.xxl
    content.copySection:ClearAllPoints()
    content.copySection:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    content.copySection:SetWidth(width)
    y = y + S.lg + S.md
    content.copyLabel:ClearAllPoints()
    content.copyLabel:SetPoint("LEFT", content, "TOPLEFT", 0, -(y + Kit.HEIGHT.md / 2))
    content.fromDropdown:ClearAllPoints()
    content.fromDropdown:SetPoint("TOPLEFT", content, "TOPLEFT", S.page, -y)
    content.toLabel:ClearAllPoints()
    content.toLabel:SetPoint("LEFT", content.fromDropdown, "RIGHT", S.sm, 0)
    content.toDropdown:ClearAllPoints()
    content.toDropdown:SetPoint("LEFT", content.toLabel, "RIGHT", S.sm, 0)
    content.copyButton:ClearAllPoints()
    content.copyButton:SetPoint("LEFT", content.toDropdown, "RIGHT", S.md, 0)
    y = y + Kit.HEIGHT.md
    content.copyError:ClearAllPoints()
    content.copyError:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + S.xs))
    y = y + S.xl

    Kit.ShowDialog({
        title = "Profiles",
        body = "Each character uses one profile. A profile holds your tabs, appearance and behavior.",
        width = 520,
        content = content,
        contentHeight = y,
        action = "Done",
        noCancel = true,
    })
end

UI.ShowManageProfiles = ShowManageProfiles

local function ProfileMenuItems()
    local items = { { header = true, text = "Profiles" } }
    local current = addon:GetProfileName()
    for _, name in ipairs(addon:ListProfiles()) do
        items[#items + 1] = {
            text = name,
            checked = name == current,
            func = function()
                if name ~= current then
                    addon:UseProfile(name)
                    UI.SetStatus(addon:GetCharacterKey() .. " now uses " .. name .. ".")
                    UI.Refresh()
                end
            end,
        }
    end
    items[#items + 1] = { separator = true }
    items[#items + 1] = { text = "New Profile", func = function() NewProfilePrompt() end }
    items[#items + 1] = { text = "Manage Profiles", func = ShowManageProfiles }
    return items
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------

local function BuildHeader()
    local header = window.header
    window.title:SetWidth(264) -- clear of the profile menu
    window.subtitle:SetWidth(264)

    local function Separator(anchor)
        local line = Kit.Divider(header, true, Kit.LINE_ALPHA.normal)
        line:SetHeight(S.xl)
        line:SetPoint("RIGHT", anchor, "LEFT", -S.md, 0)
        return line
    end

    local separator1 = Separator(window.headerRight)
    window.active = Kit.Switch(header, function(value)
        addon:GetProfile().active = value
        UI.Changed()
        UI.SetStatus(value and "Chat Tabs Organizer is on." or "Chat Tabs Organizer is off. Your chat windows are left alone.")
    end)
    window.active:SetPoint("RIGHT", separator1, "LEFT", -S.md, 0)
    local activeLabel = Kit.Text(header, "small", "text2")
    activeLabel:SetPoint("RIGHT", window.active, "LEFT", -S.sm, 0)
    activeLabel:SetText("Addon Active")

    local separator2 = Separator(activeLabel)
    -- Rescaling the window moves the slider under the cursor, so the new
    -- scale is applied only once the mouse button is released.
    local function applyScale()
        local wanted = addon:GetUISettings().scale
        if window.appliedScale ~= wanted then
            window.appliedScale = wanted
            window:SetUserScale(wanted)
        end
    end
    window.scaleSlider = Kit.Slider(header, 96, 75, 150, 5, function(value)
        return string.format("%d%%", value)
    end, function(value)
        addon:GetUISettings().scale = value / 100
        -- Typing in the box applies right away.
        if not IsMouseButtonDown("LeftButton") then
            applyScale()
        end
    end)
    window.scaleSlider:SetPoint("RIGHT", separator2, "LEFT", -S.md, 0)
    window.scaleSlider.slider:HookScript("OnMouseUp", applyScale)
    local scaleLabel = Kit.Text(header, "small", "text2")
    scaleLabel:SetPoint("RIGHT", window.scaleSlider, "LEFT", -S.sm, 0)
    scaleLabel:SetText("Window Scale")

    local separator3 = Separator(scaleLabel)
    window.profile = Kit.Dropdown(header, 192, function()
        return Kit.CODE.text3 .. "Profile|r  " .. addon:GetProfileName()
    end, ProfileMenuItems)
    window.profile:SetPoint("RIGHT", separator3, "LEFT", -S.md, 0)
end

local function BuildFooter()
    local footer = window.footer

    local reload = Kit.Button(footer, "Reload UI", { size = "md" })
    reload:SetPoint("LEFT", Kit.WINDOW.pad, 0)
    reload:SetScript("OnClick", function()
        Kit.Confirm("Reload UI", "Reloads your interface, like /reload.", "Reload UI", false, function()
            ReloadUI()
        end)
    end)

    window.pips = {}
    for index = 1, 10 do
        local pip = footer:CreateTexture(nil, "ARTWORK")
        pip:SetSize(S.xs, S.md)
        pip:SetPoint("LEFT", reload, "RIGHT", S.lg + (index - 1) * S.sm, 0)
        window.pips[index] = pip
    end
    window.meterText = Kit.Text(footer, "small", "text2")
    window.meterText:SetPoint("LEFT", window.pips[10], "RIGHT", S.sm, 0)
    local meterHit = CreateFrame("Frame", nil, footer)
    meterHit:SetPoint("TOPLEFT", window.pips[1], "TOPLEFT", -S.xs, S.sm)
    meterHit:SetPoint("BOTTOMRIGHT", window.meterText, "BOTTOMRIGHT", S.xs, -S.sm)
    meterHit:EnableMouse(true)
    Kit.AttachTip(meterHit, "WoW allows " .. addon.NumChatWindows() .. " chat windows. The main tab and the Combat Log always take one each, even when the Combat Log is hidden.")

    local closeButton = Kit.Button(footer, "Close", { size = "md" })
    closeButton:SetPoint("RIGHT", -Kit.WINDOW.pad, 0)
    closeButton:SetScript("OnClick", function() window:Hide() end)

    footer.status:ClearAllPoints()
    footer.status:SetPoint("LEFT", window.meterText, "RIGHT", S.xxl, 0)
    footer.status:SetPoint("RIGHT", closeButton, "LEFT", -S.lg, 0)
end

local function BuildBanner(content)
    local banner = CreateFrame("Frame", nil, content)
    banner:SetPoint("TOPLEFT", 0, 0)
    banner:SetPoint("TOPRIGHT", 0, 0)
    banner:SetHeight(Kit.HEIGHT.lg)
    banner:SetFrameLevel(content:GetFrameLevel() + 20)
    Kit.Shape(banner, "BACKGROUND", 1, 0, Kit.RADIUS.md):SetColor(C.warningWash)
    local icon = Kit.Icon(banner, "warning", Kit.ICON.sm, "warning")
    icon:SetPoint("LEFT", S.md, 0)
    local text = Kit.Text(banner, "small", "text1")
    text:SetPoint("LEFT", icon, "RIGHT", S.sm, 0)
    text:SetText("Chat Tabs Organizer is off. Your chat windows are left alone.")
    local turnOn = Kit.Button(banner, "Turn On", { size = "sm" })
    turnOn:SetPoint("RIGHT", -S.xs, 0)
    turnOn:SetScript("OnClick", function()
        addon:GetProfile().active = true
        UI.Changed()
    end)
    banner:Hide()
    window.banner = banner
end

local function Build()
    window = Kit.Window({
        name = "ChatTabsOrganizerWindow",
        width = 1040,
        height = 700,
        title = addon.DISPLAY_NAME,
        subtitle = "Click a tab to edit it.",
        logo = addon.MEDIA .. "Textures\\logo",
        db = addon:GetUISettings(),
        footer = true,
        onShow = function(self)
            self.appliedScale = addon:GetUISettings().scale
        end,
    })

    BuildHeader()
    BuildFooter()

    local content = window.content
    local left = CreateFrame("Frame", nil, content)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(600)
    local right = CreateFrame("Frame", nil, content)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(384)

    UI.preview = UI.BuildPreview(left)
    UI.inspector = UI.BuildInspector(right)
    BuildBanner(content)
end

function addon:OpenWindow()
    if not window then
        Build()
    end
    if window:IsShown() then
        window:Raise()
        return
    end
    window:Show()
    UI.Refresh()
end

function addon:ToggleWindow()
    if window and window:IsShown() then
        window:Hide()
    else
        self:OpenWindow()
    end
end
