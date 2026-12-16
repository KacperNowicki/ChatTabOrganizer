-- Kit window: the frame every addon window starts from. Header with the addon's name, a close
-- button and room for header buttons; a content area; an optional footer with a status line.
-- Built from Chat Tabs Organizer's and Quiet Ledger's Window.lua (known to work in game).
--
-- Scale: one window unit is one screen pixel on a 1080-pixel-tall screen at 100 %, whatever
-- the player's UI scale, so the 4 px grid lands on real pixels. Bigger screens scale it up in
-- proportion; the window always fits the screen.
--
-- API (details: design\components.md)
--   local win = Kit.Window({ name, width, height, title, subtitle, logo, db, footer, onShow, onHide })
--     db: a saved table; the window keeps left, top and scale in it.
--   win.content            the area inside the padding, below the header and above the footer
--   win.headerRight        anchor for header buttons: put them RIGHT of it, going left
--   win:SetUserScale(s)    0.75 to 1.5; win:Toggle()
--   win:SetStatus(text[, tone, seconds])   footer status line; tone "dangerText", "warning", ...
local addonName, ns = ...
local Kit = ns.Kit
local C = Kit.C
local S, W = Kit.SPACE, Kit.WINDOW

-- One window unit is one screen pixel on a 1080-pixel-tall screen at 100 %.
local BASE_SCALE = Kit.BASE_SCALE
local MIN_SCALE, MAX_SCALE = 0.75, 1.5

local function ComputeScale(window, userScale)
    local physW, physH = 1920, 1080
    if GetPhysicalScreenSize then
        physW, physH = GetPhysicalScreenSize()
    end
    local aspect = (physH and physH > 0) and (physW / physH) or (16 / 9)
    local effective = BASE_SCALE * userScale
    local fits = math.min(0.94 * 768 / window:GetHeight(), 0.94 * 768 * aspect / window:GetWidth())
    effective = math.min(effective, fits)
    return effective / UIParent:GetEffectiveScale()
end

function Kit.Window(opts)
    local name = opts.name or (addonName .. "KitWindow")
    local db = opts.db or {}
    local window = CreateFrame("Frame", name, UIParent)
    window:SetSize(opts.width or 920, opts.height or 640)
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:EnableMouseWheel(true) -- the wheel over empty space must not zoom the camera
    window:SetScript("OnMouseWheel", function() end)
    window:Hide()
    Kit.root = window

    Kit.Shadow(window, "window")
    Kit.Shape(window, "BACKGROUND", -2, 0, Kit.RADIUS.lg):SetColor(C.windowBorder)
    Kit.Shape(window, "BACKGROUND", -1, 1, Kit.RADIUS.lg - 1):SetColor(C.window)

    -- Position and scale ---------------------------------------------------

    local moving
    local function SavePosition()
        local scale = window:GetEffectiveScale()
        db.left = window:GetLeft() * scale
        db.top = window:GetTop() * scale
    end

    local function RestorePosition()
        window:ClearAllPoints()
        if db.left and db.top then
            local scale = window:GetEffectiveScale()
            window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.left / scale, db.top / scale)
        else
            window:SetPoint("CENTER", UIParent, "CENTER", 0, S.xl)
        end
    end

    function window:ApplyScale(keepPosition)
        local left, top = self:GetLeft(), self:GetTop()
        local oldScale = self:GetEffectiveScale()
        self:SetScale(ComputeScale(self, db.scale or 1))
        if keepPosition and left and top then
            local scale = self:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * oldScale / scale, top * oldScale / scale)
            SavePosition()
        else
            RestorePosition()
        end
        Kit.SizeDividers()
    end
    window:ApplyScale(false)

    function window:SetUserScale(value)
        db.scale = Kit.Clamp(value, MIN_SCALE, MAX_SCALE)
        self:ApplyScale(true)
    end

    function window:ResetPosition()
        db.left, db.top = nil, nil
        RestorePosition()
    end

    -- Header -----------------------------------------------------------------

    local hasSubtitle = opts.subtitle ~= nil
    local headerHeight = hasSubtitle and 72 or W.header
    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(headerHeight)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        moving = true
        window:StartMoving()
    end)
    local function StopMoving()
        if moving then
            moving = false
            window:StopMovingOrSizing()
            SavePosition()
        end
    end
    header:SetScript("OnDragStop", StopMoving)
    window.header = header

    local divider = Kit.Divider(header)
    divider:SetPoint("BOTTOMLEFT", W.pad, 0)
    divider:SetPoint("BOTTOMRIGHT", -W.pad, 0)

    local textLeft = W.pad
    if opts.logo then
        local logoSize = hasSubtitle and 40 or 32
        local logo = header:CreateTexture(nil, "ARTWORK")
        logo:SetTexture(opts.logo)
        logo:SetSize(logoSize, logoSize)
        logo:SetPoint("LEFT", W.pad, 0)
        window.logo = logo
        textLeft = W.pad + logoSize + S.md
    end

    window.title = Kit.Text(header, "wordmark", "text1")
    window.title:SetText(opts.title or addonName)
    if hasSubtitle then
        window.title:SetPoint("TOPLEFT", textLeft, -(S.lg + S.half))
        window.subtitle = Kit.Text(header, "small", "text3")
        window.subtitle:SetPoint("TOPLEFT", window.title, "BOTTOMLEFT", 0, -S.xs)
        window.subtitle:SetText(opts.subtitle)
    else
        window.title:SetPoint("LEFT", textLeft, 0)
    end

    local close = Kit.IconButton(header, "close", { onClick = function() window:Hide() end })
    close:SetPoint("RIGHT", -(W.pad - S.xs), 0)
    window.close = close
    -- Header buttons go to the left of this anchor, S.sm apart.
    window.headerRight = close

    -- Footer -----------------------------------------------------------------

    local footerHeight = 0
    if opts.footer then
        footerHeight = W.footer
        local footer = CreateFrame("Frame", nil, window)
        footer:SetPoint("BOTTOMLEFT")
        footer:SetPoint("BOTTOMRIGHT")
        footer:SetHeight(footerHeight)
        local line = Kit.Divider(footer)
        line:SetPoint("TOPLEFT", W.pad, 0)
        line:SetPoint("TOPRIGHT", -W.pad, 0)
        footer.status = Kit.Text(footer, "small", "text3")
        footer.status:SetPoint("LEFT", W.pad, 0)
        footer.status:SetPoint("RIGHT", -W.pad, 0)
        window.footer = footer
    end

    local statusToken = 0
    function window:SetStatus(text, tone, seconds)
        if not self.footer then
            return
        end
        statusToken = statusToken + 1
        local mine = statusToken
        Kit.SetTone(self.footer.status, tone or "text3")
        Kit.SetText(self.footer.status, text)
        if seconds and C_Timer then
            C_Timer.After(seconds, function()
                if mine == statusToken then
                    self.footer.status:SetText("")
                end
            end)
        end
    end

    -- Content ----------------------------------------------------------------

    local content = CreateFrame("Frame", nil, window)
    content:SetPoint("TOPLEFT", W.pad, -(headerHeight + W.pad))
    content:SetPoint("BOTTOMRIGHT", -W.pad, footerHeight + W.pad)
    window.content = content

    -- Show and hide ----------------------------------------------------------

    window:SetScript("OnShow", function(self)
        Kit.root = self
        self:ApplyScale(false)
        Kit.PushEscape(name)
        Kit.Tween(self, Kit.DUR.short, 0, 1, function(alpha) self:SetAlpha(alpha) end)
        if opts.onShow then
            opts.onShow(self)
        end
    end)
    window:SetScript("OnHide", function(self)
        StopMoving() -- closed while dragged: no OnDragStop comes
        Kit.StopTween(self)
        self:SetAlpha(1)
        Kit.HideMenu()
        Kit.HideDialog()
        Kit.HideTip()
        Kit.PopEscape(name)
        if opts.onHide then
            opts.onHide(self)
        end
    end)

    function window:Toggle()
        self:SetShown(not self:IsShown())
    end

    -- The player changed the UI scale or the resolution: the window keeps its size in pixels.
    window:RegisterEvent("UI_SCALE_CHANGED")
    window:RegisterEvent("DISPLAY_SIZE_CHANGED")
    window:SetScript("OnEvent", function(self)
        C_Timer.After(0, function() -- once the game has laid itself out again
            self:ApplyScale(false) -- also while hidden: menus and tips take its scale
        end)
    end)
    return window
end
