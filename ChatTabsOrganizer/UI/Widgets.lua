local _, addon = ...
local UI = addon.UI
local C = UI.C

-- Every widget is parented under the settings window so it scales with it.

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------

local tip

local function EnsureTip()
    if tip then
        return tip
    end
    tip = CreateFrame("Frame", nil, UI.root or UIParent)
    tip:SetFrameStrata("TOOLTIP")
    tip:Hide()
    tip.border = UI.Shape(tip, "BACKGROUND", 0, 0, 4)
    tip.border:SetColor(C.border)
    tip.fill = UI.Shape(tip, "BACKGROUND", 1, 1, 3)
    tip.fill:SetColor(0.047, 0.051, 0.07, 0.97)
    tip.text = UI.Text(tip, 12, "regular", 0.8)
    tip.text:SetWordWrap(true)
    tip.text:SetPoint("TOPLEFT", 10, -8)
    tip.text:SetWidth(240)
    return tip
end

function UI.ShowTip(owner, text)
    if not text or text == "" then
        return
    end
    local frame = EnsureTip()
    frame:SetParent(UI.root or UIParent)
    frame:SetFrameStrata("TOOLTIP")
    frame.text:SetWidth(240)
    frame.text:SetText(text)
    local width = math.min(240, frame.text:GetStringWidth() + 2)
    frame.text:SetWidth(width)
    frame:SetSize(width + 20, frame.text:GetStringHeight() + 16)
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOM", owner, "TOP", 0, 6)
    frame:SetClampedToScreen(true)
    frame:Show()
end

function UI.HideTip()
    if tip then
        tip:Hide()
    end
end

-- text may be a string or a function returning one.
function UI.AttachTip(frame, text)
    frame.tipText = text
    frame:HookScript("OnEnter", function(self)
        local value = self.tipText
        if type(value) == "function" then
            value = value(self)
        end
        UI.ShowTip(self, value)
    end)
    frame:HookScript("OnLeave", UI.HideTip)
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

local VARIANTS = {
    secondary = {
        rest = { "btn", "btnBorder", 0.8 }, hover = { "btnHover", "btnBorderHover", 1 }, press = { "btnPress", "btnBorderHover", 1 },
    },
    primary = {
        rest = { "accent", "accent", 1 }, hover = { "accentHover", "accentHover", 1 }, press = { "accent", "accent", 1 },
    },
    danger = {
        rest = { "panel", "dangerBorder", "dangerText" }, hover = { "dangerHover", "danger", "dangerText" }, press = { "dangerHover", "danger", "dangerText" },
    },
    outline = {
        rest = { "outlineFill", "outlineBorder", "accentText" }, hover = { "outlineFill", "accent", 1 }, press = { "outlineFill", "accent", 1 },
    },
}

local function PaintButton(button, state)
    local spec = VARIANTS[button.variant][state]
    button.fill:SetColor(C[spec[1]])
    button.border:SetColor(C[spec[2]])
    local textColor = spec[3]
    if type(textColor) == "number" then
        button.label:SetTextColor(1, 1, 1, textColor)
    else
        local color = C[textColor]
        button.label:SetTextColor(color[1], color[2], color[3], 1)
    end
end

function UI.Button(parent, text, variant, width, height)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width or 110, height or 30)
    button.variant = variant or "secondary"
    button.border = UI.Shape(button, "BACKGROUND", 1, 0, 6)
    button.fill = UI.Shape(button, "BACKGROUND", 2, 1, 5)
    button.label = UI.Text(button, (height or 30) <= 24 and 12 or 13, "semibold")
    button.label:SetPoint("CENTER")
    button.label:SetText(text)
    PaintButton(button, "rest")

    button:SetScript("OnEnter", function(self) PaintButton(self, "hover") end)
    button:SetScript("OnLeave", function(self) PaintButton(self, "rest") end)
    button:SetScript("OnMouseDown", function(self)
        PaintButton(self, "press")
        self.label:SetPoint("CENTER", 0, -1)
    end)
    button:SetScript("OnMouseUp", function(self)
        PaintButton(self, self:IsMouseOver() and "hover" or "rest")
        self.label:SetPoint("CENTER", 0, 0)
    end)
    button:SetScript("OnDisable", function(self) self:SetAlpha(0.35) end)
    button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)

    function button:SetLabel(value)
        self.label:SetText(value)
    end
    return button
end

function UI.IconButton(parent, iconName, size, iconSize)
    local button = CreateFrame("Button", nil, parent)
    size = size or 28
    button:SetSize(size, size)
    button.hover = UI.Shape(button, "BACKGROUND", 1, 0, 6)
    button.hover:SetColor(1, 1, 1, 0.08)
    button.hover:SetShown(false)
    button.icon = UI.Icon(button, iconName, iconSize or 14, 0.6)
    button.icon:SetPoint("CENTER")
    button:SetScript("OnEnter", function(self)
        self.hover:SetShown(true)
        self.icon:SetVertexColor(1, 1, 1, 1)
    end)
    button:SetScript("OnLeave", function(self)
        self.hover:SetShown(false)
        self.icon:SetVertexColor(1, 1, 1, 0.6)
    end)
    button:SetScript("OnDisable", function(self) self:SetAlpha(0.3) end)
    button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    return button
end

-- A text-only button, used for "Clear" and similar.
function UI.Link(parent, text, size)
    local button = CreateFrame("Button", nil, parent)
    button.label = UI.Text(button, size or 11, "regular")
    button.label:SetPoint("LEFT")
    button.label:SetText(text)
    local accent = C.accentText
    button.label:SetTextColor(accent[1], accent[2], accent[3], 0.85)
    button:SetSize(button.label:GetStringWidth() + 2, 16)
    button:SetScript("OnEnter", function(self) self.label:SetTextColor(accent[1], accent[2], accent[3], 1) end)
    button:SetScript("OnLeave", function(self) self.label:SetTextColor(accent[1], accent[2], accent[3], 0.85) end)
    return button
end

---------------------------------------------------------------------------
-- Toggle
---------------------------------------------------------------------------

function UI.Toggle(parent, onChange)
    local toggle = CreateFrame("Button", nil, parent)
    toggle:SetSize(36, 20)
    toggle.track = UI.Shape(toggle, "BACKGROUND", 1, 0, 10)
    toggle.knob = toggle:CreateTexture(nil, "ARTWORK")
    toggle.knob:SetTexture(UI.TEX.circle)
    toggle.knob:SetSize(16, 16)
    toggle.value = false

    local function place(x)
        toggle.knob:ClearAllPoints()
        toggle.knob:SetPoint("LEFT", toggle, "LEFT", x, 0)
    end

    local function paint(hover)
        if toggle.value then
            toggle.track:SetColor(hover and C.accentHover or C.toggleOn)
            toggle.knob:SetVertexColor(1, 1, 1, 1)
        else
            toggle.track:SetColor(hover and C.toggleOffHover or C.toggleOff)
            toggle.knob:SetVertexColor(1, 1, 1, 0.55)
        end
    end

    function toggle:SetValue(value, animate)
        value = value and true or false
        local from = self.value and 18 or 2
        self.value = value
        paint(self:IsMouseOver())
        if animate then
            UI.Tween(self, 0.12, from, value and 18 or 2, place)
        else
            place(value and 18 or 2)
        end
    end

    toggle:SetScript("OnClick", function(self)
        self:SetValue(not self.value, true)
        if onChange then
            onChange(self.value)
        end
    end)
    toggle:SetScript("OnEnter", function() paint(true) end)
    toggle:SetScript("OnLeave", function() paint(false) end)
    toggle:SetValue(false)
    return toggle
end

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------

function UI.Input(parent, width, height, placeholder, fontSize)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width, height or 28)
    box:SetAutoFocus(false)
    box:SetFontObject(UI.Font(fontSize or 13))
    box:SetTextColor(1, 1, 1, 0.92)
    box:SetTextInsets(8, 8, 0, 0)
    box.border = UI.Shape(box, "BACKGROUND", 1, 0, 4)
    box.fill = UI.Shape(box, "BACKGROUND", 2, 1, 3)
    box.fill:SetColor(C.input)
    box.placeholder = UI.Text(box, fontSize or 13, "regular", 0.35)
    box.placeholder:SetPoint("LEFT", 8, 0)
    box.placeholder:SetText(placeholder or "")

    local function paint()
        if box.hasError then
            box.border:SetColor(C.danger)
        elseif box:HasFocus() then
            box.border:SetColor(C.accent)
        elseif box:IsMouseOver() then
            box.border:SetColor(C.inputBorderHover)
        else
            box.border:SetColor(C.inputBorder)
        end
        box.placeholder:SetShown(box:GetText() == "" and not box:HasFocus())
    end
    box.Paint = paint

    function box:SetError(value)
        self.hasError = value and true or false
        paint()
    end

    box:SetScript("OnEditFocusGained", paint)
    box:SetScript("OnEditFocusLost", paint)
    box:SetScript("OnTextChanged", paint)
    box:SetScript("OnEnter", paint)
    box:SetScript("OnLeave", paint)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    paint()
    return box
end

---------------------------------------------------------------------------
-- Slider with value box
---------------------------------------------------------------------------

function UI.Slider(parent, width, minValue, maxValue, step, format, onChange)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width + 54, 24)

    local slider = CreateFrame("Slider", nil, holder)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(width, 20)
    slider:SetPoint("LEFT")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:EnableMouseWheel(true)

    local track = CreateFrame("Frame", nil, slider)
    track:SetHeight(4)
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    UI.Shape(track, "BACKGROUND", 1, 0, 2):SetColor(C.trackOff)

    local fill = CreateFrame("Frame", nil, slider)
    fill:SetHeight(4)
    fill:SetPoint("LEFT", 0, 0)
    local fillShape = UI.Shape(fill, "BACKGROUND", 2, 0, 2)
    fillShape:SetColor(C.trackOn)

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(UI.TEX.circle)
    thumb:SetSize(14, 14)
    slider:SetThumbTexture(thumb)

    local box = UI.Input(holder, 44, 24, "", 12)
    box:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    box:SetJustifyH("CENTER")
    box:SetTextInsets(2, 2, 0, 0)

    local function show(value)
        local ratio = (value - minValue) / (maxValue - minValue)
        fill:SetWidth(math.max(4, width * ratio))
        if not box:HasFocus() then
            box:SetText(format(value))
        end
    end

    slider:SetScript("OnValueChanged", function(self, value)
        value = math.floor(value / step + 0.5) * step
        show(value)
        if not holder.silent and onChange then
            onChange(value)
        end
    end)
    slider:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(self:GetValue() + delta * step)
    end)

    box:SetScript("OnEnterPressed", function(self)
        local number = tonumber((self:GetText():gsub("[^%d%.%-]", "")))
        self:ClearFocus()
        if number then
            if format(1) == "100%" then
                number = number / 100
            end
            slider:SetValue(addon.Clamp(number, minValue, maxValue))
        end
        show(slider:GetValue())
    end)
    box:HookScript("OnEditFocusLost", function() show(slider:GetValue()) end)

    function holder:SetValue(value)
        self.silent = true
        slider:SetValue(value)
        show(value)
        self.silent = false
    end

    function holder:SetEnabled(enabled)
        slider:EnableMouse(enabled)
        box:EnableMouse(enabled)
        self:SetAlpha(enabled and 1 or 0.35)
    end

    holder.slider = slider
    return holder
end

---------------------------------------------------------------------------
-- Menu (dropdown lists and right-click menus)
---------------------------------------------------------------------------

local menu
local MENU_ITEM_HEIGHT = 26

local function EnsureMenu()
    if menu then
        return menu
    end
    menu = CreateFrame("Frame", "ChatTabsOrganizerMenu", UI.root or UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetToplevel(true)
    menu:EnableMouse(true)
    menu:Hide()
    menu.border = UI.Shape(menu, "BACKGROUND", 0, 0, 6)
    menu.border:SetColor(C.menuBorder)
    menu.fill = UI.Shape(menu, "BACKGROUND", 1, 1, 5)
    menu.fill:SetColor(C.menu)
    menu.rows = {}
    -- Closes on any click outside. Guarded in case a client lacks the event.
    pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_DOWN")
    menu:SetScript("OnEvent", function(self)
        if self:IsShown() and not self:IsMouseOver() and not (self.anchor and self.anchor:IsMouseOver()) then
            self:Hide()
        end
    end)
    menu:SetScript("OnHide", function(self)
        if self.onClose then
            local onClose = self.onClose
            self.onClose = nil
            onClose()
        end
        UI.PopEscape("ChatTabsOrganizerMenu")
    end)
    return menu
end

local function MenuRow(index)
    local row = menu.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, menu)
    row:SetHeight(MENU_ITEM_HEIGHT)
    row.highlight = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.08)
    row.highlight:Hide()
    row.label = UI.Text(row, 13, "regular", 0.85)
    row.label:SetPoint("LEFT", 12, 0)
    row.note = UI.Text(row, 11, "regular", 0.4)
    row.note:SetPoint("RIGHT", -12, 0)
    row.check = UI.Icon(row, "check", 12, 1)
    row.check:SetPoint("RIGHT", -10, 0)
    row.line = UI.Line(row, 0.06)
    row.line:SetHeight(1)
    row.line:SetPoint("LEFT", 8, 0)
    row.line:SetPoint("RIGHT", -8, 0)
    row:SetScript("OnEnter", function(self)
        if self.item and not self.item.header and not self.item.separator and not self.item.disabled then
            self.highlight:Show()
        end
        if self.item and self.item.tooltip then
            UI.ShowTip(self, self.item.tooltip)
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.highlight:Hide()
        UI.HideTip()
    end)
    row:SetScript("OnClick", function(self)
        local item = self.item
        if not item or item.header or item.separator or item.disabled then
            return
        end
        menu:Hide()
        if item.func then
            item.func()
        end
    end)
    menu.rows[index] = row
    return row
end

-- items: { text, note, checked, disabled, danger, header, separator, font, tooltip, func }
-- anchor: a region to open under, or nil to open at the cursor.
function UI.ShowMenu(anchor, items, minWidth, onClose)
    EnsureMenu()
    menu:Hide()
    menu:SetParent(UI.root or UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu.anchor = anchor
    menu.onClose = onClose

    local width = minWidth or 180
    local y = -4
    for index, item in ipairs(items) do
        local row = MenuRow(index)
        row.item = item
        row:Show()
        row.highlight:Hide()
        row.line:SetShown(item.separator and true or false)
        row.check:SetShown(item.checked and true or false)
        row.note:SetText(item.note or "")
        row.note:SetShown(item.note ~= nil and not item.checked)
        row.label:SetShown(not item.separator)
        row.label:SetFontObject(UI.Font(item.header and 10 or 13, item.header and "semibold" or "regular"))
        if item.font then
            row.label:SetFont(item.font, 14, "")
        end
        row.label:SetText(item.header and string.upper(item.text) or (item.text or ""))
        if item.header then
            row.label:SetTextColor(1, 1, 1, 0.41)
        elseif item.danger then
            local color = C.dangerText
            row.label:SetTextColor(color[1], color[2], color[3], 1)
        else
            row.label:SetTextColor(1, 1, 1, 0.85)
        end
        row:SetAlpha(item.disabled and 0.35 or 1)

        local height = item.separator and 9 or (item.header and 22 or MENU_ITEM_HEIGHT)
        row:SetHeight(height)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 1, y)
        row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -1, y)
        y = y - height

        local needed = row.label:GetStringWidth() + 44 + (item.note and (row.note:GetStringWidth() + 16) or 0)
        width = math.max(width, needed)
    end
    for index = #items + 1, #menu.rows do
        menu.rows[index]:Hide()
        menu.rows[index].item = nil
    end

    menu:SetSize(math.min(width, 320), -y + 4)
    menu:ClearAllPoints()
    if anchor then
        menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    else
        local scale = menu:GetEffectiveScale()
        local x, cursorY = GetCursorPosition()
        menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, cursorY / scale)
    end
    menu:SetClampedToScreen(true)
    menu:Show()
    UI.PushEscape("ChatTabsOrganizerMenu")
end

function UI.HideMenu()
    if menu then
        menu:Hide()
    end
end

---------------------------------------------------------------------------
-- Dropdown button
---------------------------------------------------------------------------

function UI.Dropdown(parent, width, getText, getItems)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 28)
    button.border = UI.Shape(button, "BACKGROUND", 1, 0, 4)
    button.fill = UI.Shape(button, "BACKGROUND", 2, 1, 3)
    button.fill:SetColor(C.raised)
    button.label = UI.Text(button, 13, "regular", 0.8)
    button.label:SetPoint("LEFT", 10, 0)
    button.label:SetPoint("RIGHT", -26, 0)
    button.chevron = UI.Icon(button, "chevron-down", 12, 0.6)
    button.chevron:SetPoint("RIGHT", -9, 0)

    local function paint()
        if button.open then
            button.border:SetColor(C.accent)
        elseif button:IsMouseOver() then
            button.border:SetColor(C.borderStrong)
        else
            button.border:SetColor(C.btnBorder)
        end
    end

    function button:Refresh()
        self.label:SetText(getText())
        paint()
    end

    button:SetScript("OnEnter", paint)
    button:SetScript("OnLeave", paint)
    button:SetScript("OnClick", function(self)
        if menu and menu:IsShown() and menu.anchor == self then
            menu:Hide()
            return
        end
        self.open = true
        self.chevron:SetRotation(math.pi)
        paint()
        UI.ShowMenu(self, getItems(), width, function()
            button.open = false
            button.chevron:SetRotation(0)
            paint()
        end)
    end)
    button:Refresh()
    return button
end

---------------------------------------------------------------------------
-- Chip
---------------------------------------------------------------------------

local function PaintChip(chip)
    local hover = chip:IsMouseOver() and not chip.readOnly
    if chip.on then
        chip.border:SetColor(chip.readOnly and C.chipOffBorder or C.chipOnBorder)
        chip.fill:SetColor(hover and C.chipOnHover or C.chipOn)
        chip.label:SetFontObject(UI.Font(12, "semibold"))
        chip.label:SetTextColor(1, 1, 1, 1)
        chip.dot:SetAlpha(1)
    else
        chip.border:SetColor(hover and C.chipOffBorderHover or C.chipOffBorder)
        chip.fill:SetColor(hover and C.chipOffHover or C.chipOff)
        chip.label:SetFontObject(UI.Font(12, "regular"))
        chip.label:SetTextColor(1, 1, 1, hover and 0.9 or 0.7)
        chip.dot:SetAlpha(0.6)
    end
end

function UI.Chip(parent)
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(24)
    chip.border = UI.Shape(chip, "BACKGROUND", 1, 0, 12)
    chip.fill = UI.Shape(chip, "BACKGROUND", 2, 1, 11)
    chip.dot = chip:CreateTexture(nil, "ARTWORK")
    chip.dot:SetTexture(UI.TEX.circle)
    chip.dot:SetSize(6, 6)
    chip.num = UI.Text(chip, 12, "regular", 0.45)
    chip.label = UI.Text(chip, 12, "regular", 0.7)
    chip.suffix = UI.Text(chip, 11, "regular", 0.45)

    -- opts: { on, dot = {r,g,b}, num, suffix, readOnly }
    function chip:SetData(text, opts)
        opts = opts or {}
        self.on = opts.on and true or false
        self.readOnly = opts.readOnly
        local x = 10
        if opts.dot then
            self.dot:Show()
            self.dot:SetVertexColor(opts.dot[1], opts.dot[2], opts.dot[3])
            self.dot:ClearAllPoints()
            self.dot:SetPoint("LEFT", x, 0)
            x = x + 12
        else
            self.dot:Hide()
        end
        if opts.num then
            self.num:Show()
            self.num:SetText(opts.num .. ".")
            self.num:ClearAllPoints()
            self.num:SetPoint("LEFT", x, 0)
            x = x + self.num:GetStringWidth() + 3
        else
            self.num:Hide()
        end
        self.label:SetText(text)
        PaintChip(self)
        self.label:ClearAllPoints()
        self.label:SetPoint("LEFT", x, 0)
        x = x + self.label:GetStringWidth()
        if opts.suffix and opts.suffix ~= "" then
            self.suffix:Show()
            self.suffix:SetText(opts.suffix)
            self.suffix:ClearAllPoints()
            self.suffix:SetPoint("LEFT", x + 6, 0)
            x = x + 6 + self.suffix:GetStringWidth()
        else
            self.suffix:Hide()
        end
        self:SetWidth(math.min(220, math.floor(x + 12.5)))
    end

    chip:SetScript("OnEnter", PaintChip)
    chip:SetScript("OnLeave", PaintChip)
    return chip
end

-- Lays chips out left to right, wrapping at width. Returns the height used.
function UI.FlowLayout(chips, parent, left, top, width, gap)
    gap = gap or 6
    local x, y, rowHeight = 0, 0, 0
    for _, chip in ipairs(chips) do
        local chipWidth, chipHeight = chip:GetWidth(), chip:GetHeight()
        if x > 0 and x + chipWidth > width then
            x = 0
            y = y + rowHeight + gap
            rowHeight = 0
        end
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", parent, "TOPLEFT", left + x, -(top + y))
        x = x + chipWidth + gap
        rowHeight = math.max(rowHeight, chipHeight)
    end
    return #chips > 0 and (y + rowHeight) or 0
end

---------------------------------------------------------------------------
-- Segmented control
---------------------------------------------------------------------------

function UI.Segmented(parent, options, onChange)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(28)
    holder.border = UI.Shape(holder, "BACKGROUND", 1, 0, 6)
    holder.border:SetColor(C.inputBorder)
    holder.fill = UI.Shape(holder, "BACKGROUND", 2, 1, 5)
    holder.fill:SetColor(C.input)
    holder.buttons = {}
    local x = 2
    for index, option in ipairs(options) do
        local button = CreateFrame("Button", nil, holder)
        button.value = option.value
        button.bg = UI.Shape(button, "BACKGROUND", 3, 0, 4)
        button.label = UI.Text(button, 12, "semibold", 0.65)
        button.label:SetPoint("CENTER")
        button.label:SetText(option.text)
        local width = button.label:GetStringWidth() + 24
        button:SetSize(width, 24)
        button:SetPoint("LEFT", holder, "LEFT", x, 0)
        x = x + width
        button:SetScript("OnClick", function(self)
            holder:SetValue(self.value)
            if onChange then
                onChange(self.value)
            end
        end)
        button:SetScript("OnEnter", function(self)
            if holder.value ~= self.value then
                self.label:SetTextColor(1, 1, 1, 1)
            end
        end)
        button:SetScript("OnLeave", function(self)
            if holder.value ~= self.value then
                self.label:SetTextColor(1, 1, 1, 0.65)
            end
        end)
        holder.buttons[index] = button
    end
    holder:SetWidth(x + 2)

    function holder:SetValue(value)
        self.value = value
        for _, button in ipairs(self.buttons) do
            local selected = button.value == value
            button.bg:SetShown(selected)
            button.bg:SetColor(C.segSelected)
            button.label:SetTextColor(1, 1, 1, selected and 1 or 0.65)
        end
    end
    return holder
end

---------------------------------------------------------------------------
-- Color swatch
---------------------------------------------------------------------------

function UI.Swatch(parent, getColor, setColor)
    local swatch = CreateFrame("Button", nil, parent)
    swatch:SetSize(22, 22)
    swatch.border = UI.Shape(swatch, "BACKGROUND", 1, 0, 4)
    swatch.border:SetColor(C.borderStrong)
    swatch.fill = UI.Shape(swatch, "BACKGROUND", 2, 1, 3)

    function swatch:Refresh()
        local color = getColor()
        self.fill:SetColor(color.r, color.g, color.b, math.max(0.25, color.alpha))
    end

    swatch:SetScript("OnEnter", function(self) self.border:SetColor(1, 1, 1, 0.6) end)
    swatch:SetScript("OnLeave", function(self) self.border:SetColor(C.borderStrong) end)
    swatch:SetScript("OnClick", function(self)
        if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then
            return
        end
        local color = getColor()
        local original = { r = color.r, g = color.g, b = color.b, alpha = color.alpha }
        local function changed()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            local alpha = ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha() or original.alpha
            setColor(r, g, b, alpha)
            swatch:Refresh()
        end
        ColorPickerFrame:SetupColorPickerAndShow({
            r = original.r, g = original.g, b = original.b,
            opacity = original.alpha, hasOpacity = true,
            swatchFunc = changed, opacityFunc = changed,
            cancelFunc = function()
                setColor(original.r, original.g, original.b, original.alpha)
                swatch:Refresh()
            end,
        })
    end)
    return swatch
end

---------------------------------------------------------------------------
-- Section header: "MESSAGES -------- link"
---------------------------------------------------------------------------

function UI.Section(parent, text)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(16)
    holder.label = UI.Text(holder, 11, "semibold", 0.41)
    holder.label:SetPoint("LEFT")
    holder.label:SetText(string.upper(text))
    holder.line = UI.Line(holder, 0.06)
    holder.line:SetHeight(1)
    holder.line:SetPoint("LEFT", holder.label, "RIGHT", 8, 0)
    holder.line:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
    return holder
end

---------------------------------------------------------------------------
-- Escape handling: one Esc closes only the top layer.
---------------------------------------------------------------------------

local escapeStack = {}

local function SyncSpecialFrames()
    if type(UISpecialFrames) ~= "table" then
        return
    end
    for index = #UISpecialFrames, 1, -1 do
        local name = UISpecialFrames[index]
        if name == "ChatTabsOrganizerWindow" or name == "ChatTabsOrganizerMenu" or name == "ChatTabsOrganizerDialog" then
            table.remove(UISpecialFrames, index)
        end
    end
    local top = escapeStack[#escapeStack]
    if top then
        table.insert(UISpecialFrames, top)
    end
end

function UI.PushEscape(name)
    UI.PopEscape(name)
    escapeStack[#escapeStack + 1] = name
    SyncSpecialFrames()
end

function UI.PopEscape(name)
    for index = #escapeStack, 1, -1 do
        if escapeStack[index] == name then
            table.remove(escapeStack, index)
        end
    end
    SyncSpecialFrames()
end

---------------------------------------------------------------------------
-- Dialogs (modal inside the settings window)
---------------------------------------------------------------------------

local dialog

local function EnsureDialog()
    if dialog then
        return dialog
    end
    dialog = CreateFrame("Frame", "ChatTabsOrganizerDialog", UI.root)
    dialog:SetAllPoints(UI.root)
    dialog:SetFrameStrata("DIALOG")
    dialog:EnableMouse(true)
    dialog:Hide()
    local dim = dialog:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.55)

    local box = CreateFrame("Frame", nil, dialog)
    box:SetPoint("CENTER")
    box.border = UI.Shape(box, "BACKGROUND", 1, 0, 8)
    box.border:SetColor(UI.Blend({ 1, 1, 1, 1 }, 0.10, C.panel))
    box.fill = UI.Shape(box, "BACKGROUND", 2, 1, 7)
    box.fill:SetColor(C.panel)
    dialog.box = box

    box.title = UI.Text(box, 15, "semibold", 0.95)
    box.title:SetPoint("TOPLEFT", 20, -20)
    box.body = UI.Text(box, 13, "regular", 0.7)
    box.body:SetWordWrap(true)
    box.body:SetPoint("TOPLEFT", box.title, "BOTTOMLEFT", 0, -8)
    box.content = CreateFrame("Frame", nil, box)

    box.cancel = UI.Button(box, "Cancel", "secondary", 100, 30)
    box.action = UI.Button(box, "OK", "primary", 100, 30)
    box.action:SetPoint("BOTTOMRIGHT", -20, 20)
    box.cancel:SetPoint("RIGHT", box.action, "LEFT", -8, 0)
    box.cancel:SetScript("OnClick", function() dialog:Hide() end)

    dialog:SetScript("OnMouseDown", function(self)
        if not self.box:IsMouseOver() then
            self:Hide()
        end
    end)
    dialog:SetScript("OnHide", function(self)
        if self.content then
            self.content:Hide()
        end
        UI.PopEscape("ChatTabsOrganizerDialog")
    end)
    return dialog
end

-- opts: { title, body, action, danger, width, content = frame, contentHeight, onAccept, cancelText, noCancel }
function UI.ShowDialog(opts)
    EnsureDialog()
    UI.HideMenu()
    local box = dialog.box
    local width = opts.width or 380
    box:SetWidth(width)
    box.title:SetText(opts.title)
    box.body:SetWidth(width - 40)
    box.body:SetText(opts.body or "")
    box.body:SetShown(opts.body ~= nil)

    local bodyHeight = opts.body and (box.body:GetStringHeight() + 8) or 0
    local contentHeight = opts.contentHeight or 0
    if dialog.content and dialog.content ~= opts.content then
        dialog.content:Hide()
    end
    dialog.content = opts.content
    if opts.content then
        opts.content:SetParent(box)
        opts.content:ClearAllPoints()
        opts.content:SetPoint("TOPLEFT", box, "TOPLEFT", 20, -(20 + 22 + bodyHeight + 4))
        opts.content:SetSize(width - 40, contentHeight)
        opts.content:Show()
    end

    box.action.variant = opts.danger and "danger" or "primary"
    box.action:SetLabel(opts.action or "OK")
    box.action:GetScript("OnLeave")(box.action)
    box.action:SetScript("OnClick", function()
        if opts.onAccept and opts.onAccept() == false then
            return
        end
        dialog:Hide()
    end)
    box.cancel:SetLabel(opts.cancelText or "Cancel")
    box.cancel:SetShown(not opts.noCancel)

    box:SetHeight(20 + 22 + bodyHeight + (opts.content and (contentHeight + 12) or 0) + 20 + 30 + 20)
    dialog:SetFrameStrata("DIALOG")
    dialog:Show()
    UI.PushEscape("ChatTabsOrganizerDialog")
end

function UI.Confirm(title, body, action, danger, onAccept)
    UI.ShowDialog({ title = title, body = body, action = action, danger = danger, onAccept = onAccept })
end

local promptContent

-- Asks for a name. validate(text) returns the cleaned value or nil, error.
function UI.Prompt(title, placeholder, default, action, validate, onAccept)
    EnsureDialog()
    if not promptContent then
        promptContent = CreateFrame("Frame", nil, dialog.box)
        promptContent.input = UI.Input(promptContent, 340, 32, placeholder, 14)
        promptContent.input:SetPoint("TOPLEFT")
        promptContent.input:SetPoint("TOPRIGHT")
        promptContent.error = UI.Text(promptContent, 11, "regular", 1)
        local color = C.dangerText
        promptContent.error:SetTextColor(color[1], color[2], color[3], 1)
        promptContent.error:SetPoint("TOPLEFT", promptContent.input, "BOTTOMLEFT", 0, -4)
    end
    local input = promptContent.input
    input.placeholder:SetText(placeholder or "")
    input:SetText(default or "")
    input:SetError(false)
    promptContent.error:SetText("")

    local function accept()
        local value, err = validate(input:GetText())
        if not value then
            input:SetError(true)
            promptContent.error:SetText(err or "")
            return false
        end
        onAccept(value)
        return true
    end

    input:SetScript("OnEnterPressed", function()
        if accept() then
            dialog:Hide()
        end
    end)
    input:SetScript("OnEscapePressed", function() dialog:Hide() end)

    UI.ShowDialog({ title = title, action = action, content = promptContent, contentHeight = 50, onAccept = accept })
    input:SetFocus()
    input:HighlightText()
end

---------------------------------------------------------------------------
-- Scroll area with a thin scrollbar
---------------------------------------------------------------------------

function UI.Scroll(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)
    scroll:EnableMouseWheel(true)

    -- Scrollbar: a track you can click to jump, and a thumb you can drag.
    -- Both live on the parent so they aren't clipped or scrolled.
    local track = CreateFrame("Button", nil, parent)
    track:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, 0)
    track:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 0, 0)
    track:SetWidth(12)
    track:SetFrameLevel(scroll:GetFrameLevel() + 20)
    local trackLine = track:CreateTexture(nil, "BACKGROUND")
    trackLine:SetColorTexture(1, 1, 1, 0.05)
    trackLine:SetWidth(4)
    trackLine:SetPoint("TOP", 0, -2)
    trackLine:SetPoint("BOTTOM", 0, 2)

    local thumb = CreateFrame("Button", nil, track)
    thumb:SetWidth(12)
    thumb:SetFrameLevel(track:GetFrameLevel() + 1)
    local thumbLine = thumb:CreateTexture(nil, "ARTWORK")
    thumbLine:SetWidth(4)
    thumbLine:SetPoint("TOP")
    thumbLine:SetPoint("BOTTOM")
    thumbLine:SetColorTexture(1, 1, 1, 0.22)

    local thumbHeight = 32
    local dragging

    local function paintThumb()
        if dragging then
            thumbLine:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.9)
        elseif thumb:IsMouseOver() then
            thumbLine:SetColorTexture(1, 1, 1, 0.45)
        else
            thumbLine:SetColorTexture(1, 1, 1, 0.22)
        end
    end

    local function update()
        local range = scroll:GetVerticalScrollRange()
        local height = scroll:GetHeight()
        if range <= 0.5 or height <= 0 then
            track:Hide()
            return
        end
        track:Show()
        thumbHeight = math.max(32, height * height / (height + range))
        local offset = (height - thumbHeight) * (scroll:GetVerticalScroll() / range)
        thumb:SetHeight(thumbHeight)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, -offset)
    end
    scroll.UpdateBar = update

    -- Scrolls so the thumb's top sits at y (0 = top of the track).
    local function scrollToThumb(y)
        local range = scroll:GetVerticalScrollRange()
        local travel = scroll:GetHeight() - thumbHeight
        if travel <= 0 then
            return
        end
        scroll:SetVerticalScroll(addon.Clamp(y / travel * range, 0, range))
        update()
    end

    local function cursorY()
        local _, y = GetCursorPosition()
        return y / track:GetEffectiveScale()
    end

    thumb:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then
            return
        end
        dragging = { startY = cursorY(), startTop = track:GetTop() - self:GetTop() }
        paintThumb()
        self:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then
                dragging = nil
                self:SetScript("OnUpdate", nil)
                paintThumb()
                return
            end
            scrollToThumb(dragging.startTop + (dragging.startY - cursorY()))
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self)
        dragging = nil
        self:SetScript("OnUpdate", nil)
        paintThumb()
    end)
    thumb:SetScript("OnEnter", paintThumb)
    thumb:SetScript("OnLeave", paintThumb)

    -- Clicking the track centers the thumb on the click.
    track:SetScript("OnMouseDown", function()
        scrollToThumb(track:GetTop() - cursorY() - thumbHeight / 2)
    end)
    track:SetScript("OnMouseWheel", function(_, delta)
        scroll:GetScript("OnMouseWheel")(scroll, delta)
    end)

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange()
        self:SetVerticalScroll(addon.Clamp(self:GetVerticalScroll() - delta * 48, 0, range))
        update()
    end)
    scroll:SetScript("OnSizeChanged", function(self, width)
        child:SetWidth(width)
        update()
    end)
    scroll:SetScript("OnScrollRangeChanged", function(self)
        if self:GetVerticalScroll() > self:GetVerticalScrollRange() then
            self:SetVerticalScroll(self:GetVerticalScrollRange())
        end
        update()
    end)

    function scroll:SetContentHeight(height)
        child:SetHeight(math.max(1, height))
        update()
    end

    scroll.child = child
    return scroll
end
