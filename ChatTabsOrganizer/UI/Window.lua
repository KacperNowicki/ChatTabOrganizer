local _, addon = ...
local UI = addon.UI
local C = UI.C

local WIDTH, HEIGHT = 1040, 700
-- One window unit is one screen pixel on a 1080-pixel-tall screen at 100%.
local BASE_SCALE = 768 / 1080

UI.state = { sel = "main", pane = "tab" }

local window

---------------------------------------------------------------------------
-- Scale and position
---------------------------------------------------------------------------

local function ComputeScale(userScale)
    local physW, physH = 1920, 1080
    if GetPhysicalScreenSize then
        physW, physH = GetPhysicalScreenSize()
    end
    local aspect = (physH and physH > 0) and (physW / physH) or (16 / 9)
    local effective = BASE_SCALE * userScale
    local fits = math.min(0.94 * 768 / HEIGHT, 0.94 * 768 * aspect / WIDTH)
    effective = math.min(effective, fits)
    return effective / UIParent:GetEffectiveScale()
end

local function SavePosition()
    local ui = addon:GetUISettings()
    local scale = window:GetEffectiveScale()
    ui.left = window:GetLeft() * scale
    ui.top = window:GetTop() * scale
end

local function RestorePosition()
    local ui = addon:GetUISettings()
    window:ClearAllPoints()
    if ui.left and ui.top then
        local scale = window:GetEffectiveScale()
        window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", ui.left / scale, ui.top / scale)
    else
        window:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
end

function UI.ApplyScale(keepPosition)
    local ui = addon:GetUISettings()
    local left, top = window:GetLeft(), window:GetTop()
    local oldScale = window:GetEffectiveScale()
    window:SetScale(ComputeScale(ui.scale or 1))
    if keepPosition and left and top then
        local scale = window:GetEffectiveScale()
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * oldScale / scale, top * oldScale / scale)
        SavePosition()
    else
        RestorePosition()
    end
end

---------------------------------------------------------------------------
-- Status line and refresh
---------------------------------------------------------------------------

local statusToken = 0

function UI.SetStatus(text, isError)
    if not window then
        return
    end
    local status = window.status
    status:SetText(text or "")
    if isError then
        local color = C.dangerText
        status:SetTextColor(color[1], color[2], color[3], 1)
    else
        status:SetTextColor(1, 1, 1, 0.7)
    end
    status:SetAlpha(1)
    statusToken = statusToken + 1
    local token = statusToken
    if not isError and C_Timer then
        C_Timer.After(4, function()
            if token == statusToken then
                UI.Tween(status, 0.4, 1, 0, function(value) status:SetAlpha(value) end)
            end
        end)
    end
end

local function RefreshMeter()
    local reserved, used, total = addon:GetWindowUsage()
    for index, pip in ipairs(window.pips) do
        if index <= reserved then
            pip:SetColorTexture(1, 1, 1, 0.55)
        elseif index <= reserved + used then
            pip:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.9)
        else
            pip:SetColorTexture(1, 1, 1, 0.10)
        end
        pip:SetShown(index <= total)
    end
    local inUse = reserved + used
    window.meterText:SetText(inUse .. "/" .. total .. " chat windows")
    if inUse >= total then
        local color = C.warning
        window.meterText:SetTextColor(color[1], color[2], color[3], 1)
    else
        window.meterText:SetTextColor(1, 1, 1, 0.55)
    end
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
    UI.HideMenu()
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
    UI.Prompt("New Profile", "Profile name", addon:GetCharacterKey(), "Create", function(text)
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

local function ShowManageProfiles()
    if not manageContent then
        manageContent = CreateFrame("Frame", nil, UI.root)
        manageContent.rows = {}
    end
    local content = manageContent
    local names = addon:ListProfiles()
    local mine = addon:GetProfileName()
    local width = 480

    for index, name in ipairs(names) do
        local row = content.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, content)
            row:SetHeight(44)
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints()
            row.name = UI.Text(row, 13, "semibold", 0.92)
            row.name:SetPoint("TOPLEFT", 12, -8)
            row.users = UI.Text(row, 11, "regular", 0.45)
            row.users:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
            row.users:SetWidth(280)
            row.delete = UI.IconButton(row, "trash", 24, 13)
            row.delete:SetPoint("RIGHT", -8, 0)
            row.rename = UI.IconButton(row, "pen", 24, 13)
            row.rename:SetPoint("RIGHT", row.delete, "LEFT", -2, 0)
            row.use = UI.Button(row, "Use", "secondary", 56, 22)
            row.use:SetPoint("RIGHT", row.rename, "LEFT", -8, 0)
            row.current = UI.Text(row, 10, "semibold", 1)
            row.current:SetPoint("RIGHT", row.rename, "LEFT", -10, 0)
            UI.AttachTip(row.rename, "Rename")
            UI.AttachTip(row.delete, function(self) return self.tip end)
            content.rows[index] = row
        end
        row:SetWidth(width)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(index - 1) * 44)
        row.bg:SetColorTexture(0, 0, 0, index % 2 == 1 and 0.12 or 0.22)
        row.name:SetText(name)
        local users = addon:ProfileUsers(name)
        for userIndex, user in ipairs(users) do
            users[userIndex] = user:match("^(.-) %- ") or user
        end
        row.users:SetText(#users > 0 and ("Used by " .. table.concat(users, ", ")) or "Not used by any character")
        local isMine = name == mine
        row.use:SetShown(not isMine)
        row.current:SetShown(isMine)
        row.current:SetText("THIS CHARACTER")
        row.current:SetTextColor(C.accentText[1], C.accentText[2], C.accentText[3], 1)
        row.use:SetScript("OnClick", function()
            addon:UseProfile(name)
            UI.Refresh()
            UI.SetStatus(addon:GetCharacterKey() .. " now uses " .. name .. ".")
            ShowManageProfiles()
        end)
        row.rename:SetScript("OnClick", function()
            UI.Prompt("Rename Profile", "Profile name", name, "Rename", function(text)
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
            UI.Confirm("Delete Profile", "Delete " .. name .. "? Characters using it switch to Default.", "Delete", true, function()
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

    local y = #names * 44 + 10
    if not content.newButton then
        content.newButton = UI.Button(content, "New Profile", "secondary", 120, 28)
        content.copySection = UI.Section(content, "Copy Settings")
        content.copyFrom = "Default"
        content.copyTo = mine
        content.copyLabel = UI.Text(content, 12, "regular", 0.55)
        content.copyLabel:SetText("Copy")
        content.toLabel = UI.Text(content, 12, "regular", 0.55)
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
        content.fromDropdown = UI.Dropdown(content, 150, function() return content.copyFrom end, function() return items("copyFrom") end)
        content.toDropdown = UI.Dropdown(content, 150, function() return content.copyTo end, function() return items("copyTo") end)
        content.copyButton = UI.Button(content, "Copy", "primary", 76, 28)
        content.copyError = UI.Text(content, 11, "regular", 1)
        content.copyError:SetTextColor(C.dangerText[1], C.dangerText[2], C.dangerText[3], 1)
        content.copyButton:SetScript("OnClick", function()
            local from, to = content.copyFrom, content.copyTo
            if from == to then
                content.copyError:SetText("Pick two different profiles.")
                return
            end
            UI.Confirm("Copy Settings", "Copy everything from " .. from .. " to " .. to .. "? This replaces the tabs and appearance in " .. to .. ".", "Copy", false, function()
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
    y = y + 28 + 20
    content.copySection:ClearAllPoints()
    content.copySection:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    content.copySection:SetWidth(width)
    y = y + 16 + 10
    content.copyLabel:ClearAllPoints()
    content.copyLabel:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + 7))
    content.fromDropdown:ClearAllPoints()
    content.fromDropdown:SetPoint("TOPLEFT", content, "TOPLEFT", 36, -y)
    content.toLabel:ClearAllPoints()
    content.toLabel:SetPoint("LEFT", content.fromDropdown, "RIGHT", 10, 0)
    content.toDropdown:ClearAllPoints()
    content.toDropdown:SetPoint("LEFT", content.toLabel, "RIGHT", 10, 0)
    content.copyButton:ClearAllPoints()
    content.copyButton:SetPoint("LEFT", content.toDropdown, "RIGHT", 12, 0)
    y = y + 28
    content.copyError:ClearAllPoints()
    content.copyError:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + 4))
    y = y + 18

    UI.ShowDialog({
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
    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(72)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() window:StartMoving() end)
    header:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
        SavePosition()
    end)

    local fill = UI.Shape(header, "BACKGROUND", 1, 1, 7, true)
    fill:SetColor(C.headerTop)
    local gradient = header:CreateTexture(nil, "BACKGROUND", nil, 2)
    gradient:SetPoint("TOPLEFT", 1, -8)
    gradient:SetPoint("BOTTOMRIGHT", -1, 0)
    gradient:SetColorTexture(1, 1, 1, 1)
    if gradient.SetGradient and CreateColor then
        gradient:SetGradient("VERTICAL", CreateColor(C.headerBottom[1], C.headerBottom[2], C.headerBottom[3], 1), CreateColor(C.headerTop[1], C.headerTop[2], C.headerTop[3], 1))
    else
        gradient:SetVertexColor(C.headerBottom[1], C.headerBottom[2], C.headerBottom[3], 1)
    end

    local glowClip = CreateFrame("Frame", nil, header)
    glowClip:SetPoint("TOPLEFT", 8, -1)
    glowClip:SetPoint("BOTTOMRIGHT", -8, 0)
    glowClip:SetClipsChildren(true)
    local glow = glowClip:CreateTexture(nil, "BACKGROUND", nil, 3)
    glow:SetTexture(UI.TEX.glow)
    glow:SetSize(560, 220)
    glow:SetPoint("CENTER", glowClip, "TOPLEFT", 180, 0)
    glow:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.16)

    local divider = UI.Line(header, 0.06)
    divider:SetHeight(1)
    divider:SetPoint("BOTTOMLEFT", 1, 0)
    divider:SetPoint("BOTTOMRIGHT", -1, 0)

    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(addon.MEDIA .. "Textures\\logo")
    logo:SetSize(36, 36)
    logo:SetPoint("LEFT", 20, 0)

    local title = UI.Text(header, 19, "title", 0.95)
    title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, 1)
    title:SetText("Chat Tabs Organizer")
    local subtitle = UI.Text(header, 12, "regular", 0.55)
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("Click a tab to edit it. Changes apply right away.")

    local close = UI.IconButton(header, "close", 28, 14)
    close:SetPoint("RIGHT", -16, 0)
    close:SetScript("OnClick", function() window:Hide() end)

    local function Divider(anchor)
        local line = UI.Line(header, 0.08)
        line:SetSize(1, 20)
        line:SetPoint("RIGHT", anchor, "LEFT", -14, 0)
        return line
    end

    local divider1 = Divider(close)
    window.active = UI.Toggle(header, function(value)
        addon:GetProfile().active = value
        UI.Changed()
        UI.SetStatus(value and "Chat Tabs Organizer is on." or "Chat Tabs Organizer is off. Your chat windows are left alone.")
    end)
    window.active:SetPoint("RIGHT", divider1, "LEFT", -14, 0)
    local activeLabel = UI.Text(header, 12, "regular", 0.7)
    activeLabel:SetPoint("RIGHT", window.active, "LEFT", -8, 0)
    activeLabel:SetText("Addon Active")

    local divider2 = Divider(activeLabel)
    -- Rescaling the window moves the slider under the cursor, so the new
    -- scale is applied only once the mouse button is released.
    local function applyScale()
        local wanted = addon:GetUISettings().scale
        if window.appliedScale ~= wanted then
            window.appliedScale = wanted
            UI.ApplyScale(true)
        end
    end
    window.scaleSlider = UI.Slider(header, 96, 75, 150, 5, function(value)
        return string.format("%d%%", value)
    end, function(value)
        addon:GetUISettings().scale = value / 100
        -- Mouse wheel and typing in the box apply right away.
        if not IsMouseButtonDown("LeftButton") then
            applyScale()
        end
    end)
    window.scaleSlider:SetPoint("RIGHT", divider2, "LEFT", -14, 0)
    window.scaleSlider.slider:HookScript("OnMouseUp", applyScale)
    local scaleLabel = UI.Text(header, 12, "regular", 0.55)
    scaleLabel:SetPoint("RIGHT", window.scaleSlider, "LEFT", -8, 0)
    scaleLabel:SetText("Window Scale")

    local divider3 = Divider(scaleLabel)
    window.profile = UI.Dropdown(header, 190, function()
        return "|cff8c8c94Profile|r  " .. addon:GetProfileName()
    end, ProfileMenuItems)
    window.profile:SetPoint("RIGHT", divider3, "LEFT", -14, 0)

    -- Keep the title block clear of the controls on the right.
    title:SetPoint("RIGHT", window.profile, "LEFT", -20, 0)
    subtitle:SetPoint("RIGHT", window.profile, "LEFT", -20, 0)
    subtitle:SetText("Click a tab to edit it.")
end

local function BuildFooter()
    local footer = CreateFrame("Frame", nil, window)
    footer:SetPoint("BOTTOMLEFT")
    footer:SetPoint("BOTTOMRIGHT")
    footer:SetHeight(56)
    local line = UI.Line(footer, 0.06)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 1, 0)
    line:SetPoint("TOPRIGHT", -1, 0)

    local reload = UI.Button(footer, "Reload UI", "secondary", 112, 30)
    reload:SetPoint("LEFT", 20, 0)
    reload:SetScript("OnClick", function()
        UI.Confirm("Reload UI", "Reloads your interface, like /reload.", "Reload UI", false, function()
            ReloadUI()
        end)
    end)

    window.pips = {}
    for index = 1, 10 do
        local pip = footer:CreateTexture(nil, "ARTWORK")
        pip:SetSize(6, 12)
        pip:SetPoint("LEFT", reload, "RIGHT", 16 + (index - 1) * 9, 0)
        window.pips[index] = pip
    end
    window.meterText = UI.Text(footer, 11, "regular", 0.55)
    window.meterText:SetPoint("LEFT", window.pips[10], "RIGHT", 8, 0)
    local meterHit = CreateFrame("Frame", nil, footer)
    meterHit:SetPoint("TOPLEFT", window.pips[1], "TOPLEFT", -4, 6)
    meterHit:SetPoint("BOTTOMRIGHT", window.meterText, "BOTTOMRIGHT", 4, -6)
    meterHit:EnableMouse(true)
    UI.AttachTip(meterHit, "WoW allows " .. addon.NumChatWindows() .. " chat windows. The main tab and the Combat Log always take one each, even when the Combat Log is hidden.")

    local closeButton = UI.Button(footer, "Close", "outline", 112, 30)
    closeButton:SetPoint("RIGHT", -20, 0)
    closeButton:SetScript("OnClick", function() window:Hide() end)

    window.status = UI.Text(footer, 12, "regular", 0.7)
    window.status:SetPoint("LEFT", window.meterText, "RIGHT", 24, 0)
    window.status:SetPoint("RIGHT", closeButton, "LEFT", -16, 0)
end

local function BuildBanner(content)
    local banner = CreateFrame("Frame", nil, content)
    banner:SetPoint("TOPLEFT", 0, 0)
    banner:SetPoint("TOPRIGHT", 0, 0)
    banner:SetHeight(32)
    banner:SetFrameLevel(content:GetFrameLevel() + 20)
    local bg = UI.Shape(banner, "BACKGROUND", 1, 0, 6)
    bg:SetColor(UI.Blend(C.warning, 0.22, C.window))
    local text = UI.Text(banner, 12, "regular", 0.92)
    text:SetPoint("LEFT", 12, 0)
    text:SetText("Chat Tabs Organizer is off. Your chat windows are left alone.")
    local turnOn = UI.Button(banner, "Turn On", "secondary", 80, 22)
    turnOn:SetPoint("RIGHT", -6, 0)
    turnOn:SetScript("OnClick", function()
        addon:GetProfile().active = true
        UI.Changed()
    end)
    banner:Hide()
    window.banner = banner
end

local function Build()
    window = CreateFrame("Frame", "ChatTabsOrganizerWindow", UIParent)
    UI.root = window
    window:SetSize(WIDTH, HEIGHT)
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:Hide()

    local shadow = window:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetTexture(UI.TEX.shadow)
    shadow:SetPoint("TOPLEFT", -24, 24)
    shadow:SetPoint("BOTTOMRIGHT", 24, -24)
    shadow:SetVertexColor(0, 0, 0, 0.6)
    if shadow.SetTextureSliceMargins then
        shadow:SetTextureSliceMargins(24, 24, 24, 24)
        if Enum and Enum.UITextureSliceMode then
            shadow:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
        end
    end

    UI.Shape(window, "BACKGROUND", -2, 0, 8):SetColor(1, 1, 1, 0.08)
    UI.Shape(window, "BACKGROUND", -1, 1, 7):SetColor(C.window)

    BuildHeader()
    BuildFooter()

    local content = CreateFrame("Frame", nil, window)
    content:SetPoint("TOPLEFT", 20, -92)
    content:SetPoint("BOTTOMRIGHT", -20, 76)
    window.content = content

    local left = CreateFrame("Frame", nil, content)
    left:SetPoint("TOPLEFT")
    left:SetSize(600, 532)
    local right = CreateFrame("Frame", nil, content)
    right:SetPoint("TOPRIGHT")
    right:SetSize(384, 532)

    UI.preview = UI.BuildPreview(left)
    UI.inspector = UI.BuildInspector(right)
    BuildBanner(content)

    window:SetScript("OnShow", function()
        window.appliedScale = addon:GetUISettings().scale
        UI.ApplyScale(false)
        UI.PushEscape("ChatTabsOrganizerWindow")
    end)
    window:SetScript("OnHide", function()
        UI.HideMenu()
        UI.HideTip()
        if _G.ChatTabsOrganizerDialog then
            _G.ChatTabsOrganizerDialog:Hide()
        end
        UI.PopEscape("ChatTabsOrganizerWindow")
    end)
    window:RegisterEvent("UI_SCALE_CHANGED")
    window:RegisterEvent("DISPLAY_SIZE_CHANGED")
    window:SetScript("OnEvent", function(self)
        if self:IsShown() then
            UI.ApplyScale(true)
        end
    end)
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
