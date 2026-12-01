local _, addon = ...

-- Minimap button: click to open the settings, drag to move it around the minimap.

local button
local atan2 = math.atan2 or math.atan

local function Settings()
    return addon:GetUISettings().minimap
end

local function Place()
    local angle = math.rad(Settings().angle or 200)
    local radius = (Minimap:GetWidth() / 2) + 10
    local x, y = math.cos(angle) * radius, math.sin(angle) * radius
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        -- Push the button out to the square's edge.
        local limit = radius
        x = math.max(-limit, math.min(limit, x * 1.4142))
        y = math.max(-limit, math.min(limit, y * 1.4142))
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function OnDragUpdate()
    local centerX, centerY = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    cursorX, cursorY = cursorX / scale, cursorY / scale
    Settings().angle = math.deg(atan2(cursorY - centerY, cursorX - centerX)) % 360
    Place()
end

function addon:CreateMinimapButton()
    if button or not Minimap then
        return
    end

    button = CreateFrame("Button", "ChatTabsOrganizerMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(addon.MEDIA .. "Textures\\logo-minimap")
    icon:SetSize(18, 18)
    icon:SetPoint("TOPLEFT", 7, -6)
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function()
        addon:ToggleWindow()
    end)
    button:SetScript("OnMouseDown", function()
        icon:SetPoint("TOPLEFT", 8, -7)
    end)
    button:SetScript("OnMouseUp", function()
        icon:SetPoint("TOPLEFT", 7, -6)
    end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", OnDragUpdate)
        GameTooltip:Hide()
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        icon:SetPoint("TOPLEFT", 7, -6)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(addon.DISPLAY_NAME)
        GameTooltip:AddLine("Click to open settings. Drag to move this button.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self:RefreshMinimapButton()
end

function addon:RefreshMinimapButton()
    if not button then
        return
    end
    if Settings().hidden then
        button:Hide()
    else
        Place()
        button:Show()
    end
end

function addon:SetMinimapButtonShown(shown)
    Settings().hidden = not shown
    self:RefreshMinimapButton()
end
