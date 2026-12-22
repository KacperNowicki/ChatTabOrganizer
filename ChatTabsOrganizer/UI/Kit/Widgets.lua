-- Kit widgets. Built from Chat Tabs Organizer's Widgets.lua (known to work in game), sized to
-- the tokens: every height, gap and inset is a multiple of 4, or of 2 for side adjustments.
--
-- API (details, states and do/don't: design\components.md)
--   Kit.ShowTip(owner, text[, title])  Kit.HideTip()  Kit.AttachTip(frame, text or function)
--   Kit.Button(parent, text[, opts])        opts = { variant = "primary"|"secondary"|"danger"|"ghost",
--                                                    size = "sm"|"md"|"lg"|"xl", width, minWidth, icon, onClick }
--   Kit.IconButton(parent, icon[, opts])    opts = { size, iconSize, tip, onClick }
--   Kit.Link(parent, text[, onClick])
--   Kit.Switch(parent[, onChange])          :SetValue(v[, animate]) :GetValue()
--   Kit.Checkbox(parent, text[, onChange])  :SetValue(v) :GetValue()
--   Kit.Slider(parent, width, min, max, step, format[, onChange])   :SetValue(v) :SetEnabled(on)
--   Kit.Input(parent, width[, opts])        opts = { placeholder, height, search, onChange, onEnter }  :SetError(on)
--   Kit.ShowMenu(anchor, items[, minWidth, onClose, maxRows])  Kit.HideMenu()
--   Kit.Dropdown(parent, width, getText, getItems[, maxRows])  :Refresh()
--   Kit.Segmented(parent, options[, onChange])        :SetValue(v)
--   Kit.Chip(parent)  :SetData(text, opts)   Kit.FlowLayout(chips, parent, left, top, width[, gap])
--   Kit.Badge(parent) :SetCount(n[, tone])
--   Kit.Section(parent, text)
--   Kit.ShowDialog(opts)  Kit.Confirm(title, body, action, danger, onAccept)  Kit.Prompt(...)  Kit.HideDialog()
--   Kit.Scroll(parent)    :SetContentHeight(h), .child
--   Kit.EmptyState(parent)  :Set(title[, body, actionText, onAction])
--   Kit.PushEscape(name)  Kit.PopEscape(name)
local addonName, ns = ...
local Kit = ns.Kit
local C = Kit.C
local H, R, S = Kit.HEIGHT, Kit.RADIUS, Kit.SPACE

-- Menus, dialogs and tooltips live on the open window, or on the screen when there is none (a
-- minimap button, a slash command). There they get the window's scale themselves.
local function Attach(frame)
    local root = Kit.root
    local parent = root and root:IsVisible() and root or UIParent
    frame:SetParent(parent)
    if parent == UIParent then
        frame:SetScale((root and root:GetEffectiveScale() or Kit.BASE_SCALE) / UIParent:GetEffectiveScale())
    else
        frame:SetScale(1)
    end
    Kit.SizeDividers() -- each time: the resolution can change while the scale stays the same
    return parent
end

-- A box of ours that has the keyboard would get the typing and the first Esc under a menu or dialog.
local function ReleaseKeyboard()
    local get = rawget(_G, "GetCurrentKeyBoardFocus")
    local box = get and get()
    local frame = box
    while frame and frame ~= Kit.root do
        frame = frame:GetParent()
    end
    if frame then
        box:ClearFocus()
    end
end

-- A disabled control still shows its tooltip (it says why), and OnLeave still comes.
local function KeepMotion(button)
    if button.SetMotionScriptsWhileDisabled then
        button:SetMotionScriptsWhileDisabled(true)
    end
end

-- For a repaint in between. Not IsMouseOver: that is also true when a dialog or menu covers the
-- button, and then no OnLeave comes to paint it back.
local function Hovered(button)
    return button:IsEnabled() and button:IsMouseMotionFocus()
end

-- Sets a text and returns its width, at most max. A longer text is cut off with dots.
local function FitText(text, value, max)
    text:SetWidth(0)
    Kit.SetText(text, value)
    local width = text:GetStringWidth()
    if Kit.IsSecret(width) then
        width = max or 120 -- it can't be measured; a fixed room holds it
        text:SetWidth(width)
    elseif max and width > max then
        width = max
        text:SetWidth(max)
    end
    return width
end

---------------------------------------------------------------------------
-- Tooltip: one line or a title and a line. Max 240 wide.
---------------------------------------------------------------------------

local tip
local TIP_WIDTH = 240

local function EnsureTip()
    if tip then
        return tip
    end
    tip = CreateFrame("Frame", nil, UIParent)
    tip:SetFrameStrata("TOOLTIP")
    tip:Hide()
    Kit.Surface(tip, R.sm, Kit.WithAlpha(C.pop, 0.97), C.popBorder)
    Kit.Shadow(tip, "tip")
    tip.title = Kit.Text(tip, "heading", "text1")
    tip.title:SetPoint("TOPLEFT", S.md, -S.sm)
    tip.title:SetWordWrap(true)
    tip.text = Kit.Text(tip, "small", "text2")
    tip.text:SetWordWrap(true)
    return tip
end

function Kit.ShowTip(owner, text, title)
    -- A secret text can't even be tested, so that question comes first.
    local hasTitle = Kit.IsSecret(title) or title ~= nil
    if not Kit.IsSecret(text) then
        text = text or ""
        if text == "" and not hasTitle then
            return
        end
    end
    local frame = EnsureTip()
    Attach(frame)
    frame:SetFrameStrata("TOOLTIP")
    frame.title:SetShown(hasTitle)
    frame.title:SetWidth(TIP_WIDTH)
    Kit.SetText(frame.title, title)
    frame.text:ClearAllPoints()
    if hasTitle then
        frame.text:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -S.xs)
    else
        frame.text:SetPoint("TOPLEFT", S.md, -S.sm)
    end
    frame.text:SetWidth(TIP_WIDTH)
    Kit.SetText(frame.text, text)
    local textWidth, titleWidth = frame.text:GetStringWidth(), hasTitle and frame.title:GetStringWidth() or 0
    local width = TIP_WIDTH
    if not Kit.IsSecret(textWidth) and not Kit.IsSecret(titleWidth) then
        width = math.min(TIP_WIDTH, math.max(textWidth, titleWidth) + 2)
    end
    frame.text:SetWidth(width)
    frame.title:SetWidth(width)
    local textHeight, titleHeight = frame.text:GetStringHeight(), hasTitle and frame.title:GetStringHeight() or 0
    if Kit.IsSecret(textHeight) then textHeight = S.lg end
    if Kit.IsSecret(titleHeight) then titleHeight = S.xl end
    local height = textHeight + (hasTitle and (titleHeight + S.xs) or 0)
    frame:SetSize(Kit.Snap(width + S.md * 2), Kit.Snap(height + S.sm * 2))
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOM", owner, "TOP", 0, S.sm)
    frame:SetClampedToScreen(true)
    frame:Show()
end

function Kit.HideTip()
    if tip then
        tip:Hide()
    end
end

-- text may be a string or a function returning text[, title].
function Kit.AttachTip(frame, text)
    frame.kitTip = text
    KeepMotion(frame)
    frame:HookScript("OnEnter", function(self)
        local value, title = self.kitTip, nil
        if type(value) == "function" then
            value, title = value(self)
        end
        Kit.ShowTip(self, value, title)
    end)
    frame:HookScript("OnLeave", Kit.HideTip)
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

-- fill, border, text per state.
local VARIANTS = {
    secondary = {
        rest = { "control", "border", "text1" }, hover = { "controlHover", "borderStrong", "text1" },
        press = { "controlPress", "borderStrong", "text1" },
    },
    primary = {
        rest = { "accent", "accent", "onAccent" }, hover = { "accentHover", "accentHover", "onAccent" },
        press = { "accent", "accent", "onAccent" },
    },
    -- Destructive actions are quiet: muted red text, no border, no fill until hovered.
    danger = {
        rest = { "clear", "clear", "dangerQuiet" }, hover = { "dangerHover", "clear", "dangerText" },
        press = { "dangerWash", "clear", "dangerText" },
    },
    ghost = {
        rest = { "clear", "clear", "text2" }, hover = { "controlHover", "clear", "text1" },
        press = { "controlPress", "clear", "text1" },
    },
}
local CLEAR = { 0, 0, 0, 0 }
local PAD_X = { sm = S.md, md = S.md, lg = S.lg, xl = S.xl }

local function PaintButton(button, state)
    local spec = VARIANTS[button.variant][state]
    button.fill:SetColor(spec[1] == "clear" and CLEAR or C[spec[1]])
    button.border:SetColor(spec[2] == "clear" and CLEAR or C[spec[2]])
    Kit.SetTone(button.label, spec[3])
    if button.icon then
        local c = C[spec[3]]
        button.icon:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    end
end

local function LayoutButton(button)
    local pad = PAD_X[button.size]
    local iconWidth = button.icon and (button.icon:GetWidth() + S.sm) or 0
    local room = button.fixedWidth and math.max(1, button:GetWidth() - iconWidth - pad * 2) or nil
    local textWidth = FitText(button.label, button.text, room)
    if not button.fixedWidth then
        button:SetWidth(math.max(button.minWidth, Kit.Snap(textWidth + iconWidth + pad * 2)))
    end
    button.label:ClearAllPoints()
    if button.icon then
        button.icon:ClearAllPoints()
        button.icon:SetPoint("CENTER", button, "CENTER", -(textWidth + S.sm) / 2, button.pressed and -1 or 0)
        button.label:SetPoint("LEFT", button.icon, "RIGHT", S.sm, 0)
    else
        button.label:SetPoint("CENTER", 0, button.pressed and -1 or 0)
    end
end

function Kit.Button(parent, text, opts)
    opts = opts or {}
    local button = CreateFrame("Button", nil, parent)
    button.variant = VARIANTS[opts.variant or ""] and opts.variant or "secondary"
    button.size = PAD_X[opts.size or ""] and opts.size or "lg"
    local height = H[button.size]
    local radius = height <= H.sm and R.sm + S.half or R.md
    button:SetHeight(height)
    button.minWidth = opts.minWidth or 64
    button.text = text
    if opts.width then
        button.fixedWidth = true
        button:SetWidth(opts.width)
    end
    button.border = Kit.Shape(button, "BACKGROUND", 1, 0, radius)
    button.fill = Kit.Shape(button, "BACKGROUND", 2, 1, radius - 1)
    button.label = Kit.Text(button, "button")
    if opts.icon then
        button.icon = Kit.Icon(button, opts.icon, Kit.ICON.sm, 1)
    end
    PaintButton(button, "rest")
    LayoutButton(button)
    KeepMotion(button)

    button:SetScript("OnEnter", function(self) PaintButton(self, self:IsEnabled() and "hover" or "rest") end)
    button:SetScript("OnLeave", function(self) PaintButton(self, "rest") end)
    button:SetScript("OnMouseDown", function(self)
        if not self:IsEnabled() then return end
        self.pressed = true
        PaintButton(self, "press")
        LayoutButton(self)
    end)
    button:SetScript("OnMouseUp", function(self)
        self.pressed = false
        PaintButton(self, Hovered(self) and "hover" or "rest")
        LayoutButton(self)
    end)
    button:SetScript("OnHide", function(self)
        if self.pressed then -- hidden while held down: no OnMouseUp comes
            self.pressed = false
            PaintButton(self, "rest")
            LayoutButton(self)
        end
    end)
    button:SetScript("OnDisable", function(self)
        self.pressed = false
        self:SetAlpha(0.4)
        PaintButton(self, "rest")
        LayoutButton(self)
    end)
    button:SetScript("OnEnable", function(self)
        self:SetAlpha(1)
        PaintButton(self, Hovered(self) and "hover" or "rest")
    end)
    if opts.onClick then
        button:SetScript("OnClick", opts.onClick)
    end

    function button:SetLabel(value)
        self.text = value
        LayoutButton(self)
    end
    function button:SetVariant(value)
        self.variant = VARIANTS[value] and value or "secondary"
        PaintButton(self, Hovered(self) and "hover" or "rest")
    end
    return button
end

function Kit.IconButton(parent, iconName, opts)
    opts = opts or {}
    local button = CreateFrame("Button", nil, parent)
    local size = opts.size or H.md
    button:SetSize(size, size)
    button.hover = Kit.Shape(button, "BACKGROUND", 1, 0, R.md)
    button.hover:SetColor(1, 1, 1, 0.08)
    button.hover:SetShown(false)
    button.icon = Kit.Icon(button, iconName, opts.iconSize or Kit.ICON.sm, "text2")
    button.icon:SetPoint("CENTER")
    KeepMotion(button)
    local function paint(self, hover)
        self.hover:SetShown(hover)
        Kit.Tint(self.icon, (hover or self.on) and "text1" or "text2")
    end
    button:SetScript("OnEnter", function(self) paint(self, self:IsEnabled()) end)
    button:SetScript("OnLeave", function(self) paint(self, false) end)
    button:SetScript("OnDisable", function(self) self:SetAlpha(0.4); paint(self, false) end)
    button:SetScript("OnEnable", function(self) self:SetAlpha(1); paint(self, Hovered(self)) end)
    if opts.onClick then
        button:SetScript("OnClick", opts.onClick)
    end
    if opts.tip then
        Kit.AttachTip(button, opts.tip)
    end
    return button
end

-- A text-only button: "Clear filters", "Undo".
function Kit.Link(parent, text, onClick)
    local button = CreateFrame("Button", nil, parent)
    button.label = Kit.Text(button, "control", "accentText")
    button.label:SetPoint("LEFT")
    button.label:SetText(text)
    button:SetSize(Kit.Snap(button.label:GetStringWidth() + 2), H.xs)
    button:SetScript("OnEnter", function(self) Kit.SetTone(self.label, "accentHover") end)
    button:SetScript("OnLeave", function(self) Kit.SetTone(self.label, "accentText") end)
    if onClick then
        button:SetScript("OnClick", onClick)
    end
    return button
end

---------------------------------------------------------------------------
-- Switch (on or off, takes effect at once) and checkbox (a choice in a list)
---------------------------------------------------------------------------

local SWITCH_W, KNOB = 36, 16

function Kit.Switch(parent, onChange)
    local toggle = CreateFrame("Button", nil, parent)
    toggle:SetSize(SWITCH_W, H.xs)
    toggle.track = Kit.Shape(toggle, "BACKGROUND", 1, 0, H.xs / 2)
    toggle.knob = toggle:CreateTexture(nil, "ARTWORK")
    toggle.knob:SetTexture(Kit.TEX.circle)
    toggle.knob:SetSize(KNOB, KNOB)
    toggle.value = false
    local off, on = S.half, SWITCH_W - KNOB - S.half

    local function place(x)
        toggle.x = x
        toggle.knob:ClearAllPoints()
        toggle.knob:SetPoint("LEFT", toggle, "LEFT", x, 0)
    end

    KeepMotion(toggle)
    local function paint(hover)
        if toggle.value then
            toggle.track:SetColor(hover and C.accentHover or C.trackOn)
            toggle.knob:SetVertexColor(1, 1, 1, 1)
        else
            toggle.track:SetColor(hover and C.trackOffHover or C.trackOff)
            toggle.knob:SetVertexColor(1, 1, 1, 0.56)
        end
    end

    function toggle:SetValue(value, animate)
        value = value and true or false
        local same = value == self.value and self.x ~= nil
        self.value = value
        paint(Hovered(self))
        if animate then
            Kit.Tween(self, Kit.DUR.base, self.x, value and on or off, place, true, true)
        elseif not same then -- a refresh to the same value lets a running move finish
            Kit.StopTween(self)
            place(value and on or off)
        end
    end
    function toggle:GetValue()
        return self.value
    end

    toggle:SetScript("OnClick", function(self)
        self:SetValue(not self.value, true)
        if onChange then
            onChange(self.value)
        end
    end)
    toggle:SetScript("OnEnter", function(self) paint(self:IsEnabled()) end)
    toggle:SetScript("OnLeave", function() paint(false) end)
    toggle:SetScript("OnDisable", function(self) self:SetAlpha(0.4); paint(false) end)
    toggle:SetScript("OnEnable", function(self) self:SetAlpha(1); paint(Hovered(self)) end)
    toggle:SetValue(false)
    return toggle
end

local BOX = 16

function Kit.Checkbox(parent, text, onChange)
    local check = CreateFrame("Button", nil, parent)
    check:SetHeight(H.sm)
    -- The square is its own frame so its shapes take its size, not the whole row's.
    local box = CreateFrame("Frame", nil, check)
    box:SetSize(BOX, BOX)
    box:SetPoint("LEFT")
    check.border = Kit.Shape(box, "BACKGROUND", 1, 0, R.sm)
    check.fill = Kit.Shape(box, "BACKGROUND", 2, 1, R.sm - 1)
    check.mark = Kit.Icon(box, "check", Kit.ICON.xs, 1)
    check.label = Kit.Text(check, "small", "text1")
    Kit.SetText(check.label, text)
    check.value = false
    check.mark:SetPoint("CENTER", box, "CENTER")
    check.label:SetPoint("LEFT", box, "RIGHT", S.sm, 0)
    check:SetWidth(Kit.Snap(BOX + S.sm + check.label:GetStringWidth()))

    KeepMotion(check)
    local function paint(hover)
        if check.value then
            check.border:SetColor(hover and C.accentHover or C.accent)
            check.fill:SetColor(hover and C.accentHover or C.accent)
            local c = C.onAccent
            check.mark:SetVertexColor(c[1], c[2], c[3], 1)
            check.mark:Show()
        else
            check.border:SetColor(hover and C.borderStrong or C.border)
            check.fill:SetColor(C.input)
            check.mark:Hide()
        end
    end

    function check:SetValue(value)
        self.value = value and true or false
        paint(Hovered(self))
    end
    function check:GetValue()
        return self.value
    end
    function check:SetLabel(value)
        Kit.SetText(self.label, value)
        self:SetWidth(Kit.Snap(BOX + S.sm + self.label:GetStringWidth()))
    end

    check:SetScript("OnClick", function(self)
        self:SetValue(not self.value)
        if onChange then
            onChange(self.value)
        end
    end)
    check:SetScript("OnEnter", function(self) paint(self:IsEnabled()) end)
    check:SetScript("OnLeave", function() paint(false) end)
    check:SetScript("OnDisable", function(self) self:SetAlpha(0.4); paint(false) end)
    check:SetScript("OnEnable", function(self) self:SetAlpha(1); paint(Hovered(self)) end)
    paint(false)
    return check
end

---------------------------------------------------------------------------
-- Input (and search box)
---------------------------------------------------------------------------

function Kit.Input(parent, width, opts)
    opts = opts or {}
    local box = CreateFrame("EditBox", nil, parent)
    local height = opts.height or H.md
    box:SetSize(width, height)
    box:SetAutoFocus(false)
    box:SetFontObject(Kit.Font("body"))
    Kit.SetTone(box, "text1")
    local left = S.sm
    if opts.search then
        box.searchIcon = Kit.Icon(box, "search", Kit.ICON.sm, "text3")
        box.searchIcon:SetPoint("LEFT", S.sm, 0)
        left = S.sm + Kit.ICON.sm + S.xs
    end
    box:SetTextInsets(left, S.sm, 0, 0)
    box.border = Kit.Shape(box, "BACKGROUND", 1, 0, R.md)
    box.fill = Kit.Shape(box, "BACKGROUND", 2, 1, R.md - 1)
    box.fill:SetColor(C.input)
    box.placeholder = Kit.Text(box, "body", "text3")
    box.placeholder:SetPoint("LEFT", left, 0)
    box.placeholder:SetText(opts.placeholder or "")

    local hover = false
    local function paint()
        if box.hasError then
            box.border:SetColor(C.danger)
        elseif box:HasFocus() then
            box.border:SetColor(C.accent)
        elseif hover then
            box.border:SetColor(C.borderHover)
        else
            box.border:SetColor(C.border)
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
    box:SetScript("OnTextChanged", function(self, user)
        paint()
        if opts.onChange and user then
            opts.onChange(self:GetText())
        end
    end)
    box:SetScript("OnEnter", function() hover = true; paint() end)
    box:SetScript("OnLeave", function() hover = false; paint() end)
    box:SetScript("OnHide", function() hover = false; paint() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if opts.onEnter then
            opts.onEnter(self:GetText())
        end
    end)
    paint()
    return box
end

---------------------------------------------------------------------------
-- Slider with a value box
---------------------------------------------------------------------------

function Kit.Slider(parent, width, minValue, maxValue, step, format, onChange)
    local holder = CreateFrame("Frame", nil, parent)
    local boxWidth = 48
    holder:SetSize(width + S.md + boxWidth, H.sm)

    local slider = CreateFrame("Slider", nil, holder)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(width, H.xs)
    slider:SetPoint("LEFT")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:EnableMouse(true)

    local track = CreateFrame("Frame", nil, slider)
    track:SetHeight(S.xs)
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    Kit.Shape(track, "BACKGROUND", 1, 0, S.half):SetColor(C.trackOff)

    local fill = CreateFrame("Frame", nil, slider)
    fill:SetHeight(S.xs)
    fill:SetPoint("LEFT", 0, 0)
    Kit.Shape(fill, "BACKGROUND", 2, 0, S.half):SetColor(C.trackOn)

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(Kit.TEX.circle)
    thumb:SetSize(KNOB, KNOB)
    thumb:SetAlpha(0)
    slider:SetThumbTexture(thumb)
    -- The track is drawn over the slider's own thumb, so the knob you see is a frame above both.
    local knob = CreateFrame("Frame", nil, slider)
    knob:SetSize(KNOB, KNOB)
    knob:SetPoint("CENTER", thumb, "CENTER")
    knob:SetFrameLevel(slider:GetFrameLevel() + 3)
    Kit.Dot(knob, KNOB):SetAllPoints()

    local box = Kit.Input(holder, boxWidth, { height = H.sm })
    box:SetPoint("LEFT", slider, "RIGHT", S.md, 0)
    box:SetJustifyH("CENTER")
    box:SetTextInsets(S.half, S.half, 0, 0)

    -- The nearest step, counted from the minimum.
    local function normal(value)
        return Kit.Clamp(minValue + math.floor((value - minValue) / step + 0.5) * step, minValue, maxValue)
    end

    local function show(value)
        local ratio = (value - minValue) / (maxValue - minValue)
        fill:SetWidth(math.max(S.xs, width * ratio))
        if not box:HasFocus() then
            box:SetText(format(value))
        end
    end

    slider:SetScript("OnValueChanged", function(self, value)
        value = normal(value)
        show(value)
        if not holder.silent and onChange then
            onChange(value)
        end
    end)

    box:SetScript("OnEnterPressed", function(self)
        local number = tonumber((self:GetText():gsub("[^%d%.%-]", "")))
        self:ClearFocus()
        if number then
            if format(1) == "100%" then
                number = number / 100
            end
            slider:SetValue(normal(number))
        end
        show(normal(slider:GetValue()))
    end)
    box:HookScript("OnEditFocusLost", function() show(normal(slider:GetValue())) end)

    function holder:SetValue(value)
        self.silent = true
        value = normal(value)
        slider:SetValue(value)
        show(value)
        self.silent = false
    end

    function holder:SetEnabled(enabled)
        slider:EnableMouse(enabled)
        box:EnableMouse(enabled)
        if not enabled then
            box:ClearFocus()
        end
        self:SetAlpha(enabled and 1 or 0.4)
    end

    holder.slider = slider
    holder.box = box
    return holder
end

---------------------------------------------------------------------------
-- Escape: one Esc closes only the top layer (menu, then dialog, then window).
---------------------------------------------------------------------------

local escapeStack, escapeNames = {}, {}
local MENU_NAME, DIALOG_NAME = addonName .. "KitMenu", addonName .. "KitDialog"

-- The game walks this list on Esc while our OnHide changes it. So each addon keeps one place in
-- it and only swaps the name there: the next layer is never reached by the same Esc. The last
-- name stays when nothing is open (its frame is hidden, so Esc passes it by).
local function SyncSpecialFrames()
    local top = escapeStack[#escapeStack]
    if not top or type(UISpecialFrames) ~= "table" then
        return
    end
    for index, name in ipairs(UISpecialFrames) do
        if escapeNames[name] then
            UISpecialFrames[index] = top
            return
        end
    end
    table.insert(UISpecialFrames, top)
end

function Kit.PopEscape(name)
    for index = #escapeStack, 1, -1 do
        if escapeStack[index] == name then
            table.remove(escapeStack, index)
        end
    end
    SyncSpecialFrames()
end

-- name: the global name of a frame that Esc should hide. A window that opens while a menu or dialog
-- is on the screen goes under it.
function Kit.PushEscape(name)
    escapeNames[name] = true
    Kit.PopEscape(name)
    local at = #escapeStack + 1
    if name ~= MENU_NAME and name ~= DIALOG_NAME then
        while at > 1 and (escapeStack[at - 1] == MENU_NAME or escapeStack[at - 1] == DIALOG_NAME) do
            at = at - 1
        end
    end
    table.insert(escapeStack, at, name)
    SyncSpecialFrames()
end

---------------------------------------------------------------------------
-- Menu: dropdown lists and right-click menus
---------------------------------------------------------------------------

local menu
local MENU_PAD = S.xs
local MENU_MAX_WIDTH = 320
local MENU_SLIDE = S.md -- it opens by dropping this far into place

-- Runs once per opening. onClose comes last: it may open another menu.
local function MenuClosed()
    if not menu.isOpen then
        return
    end
    menu.isOpen = false
    menu:Hide() -- also when only its parent was hidden
    Kit.StopTween(menu)
    Kit.StopTween(MENU_NAME)
    menu:SetAlpha(1)
    Kit.PopEscape(MENU_NAME)
    local onClose = menu.onClose
    menu.onClose = nil
    if onClose then
        onClose()
    end
end

local function EnsureMenu()
    if menu then
        return menu
    end
    menu = CreateFrame("Frame", MENU_NAME, UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetToplevel(true)
    menu:EnableMouse(true)
    menu:Hide()
    Kit.Surface(menu, R.md, C.pop, C.popBorder)
    Kit.Shadow(menu, "menu")
    menu.rows = {}
    menu.scroll = Kit.Scroll(menu) -- for a list taller than the screen
    menu.scroll.wheelStep = H.md * 2 -- whole rows
    menu.scroll:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD)
    menu.scroll:SetPoint("BOTTOMRIGHT", -MENU_PAD, MENU_PAD)
    menu:EnableMouseWheel(true)
    menu:SetScript("OnMouseWheel", function() end)
    -- Closes on any click outside. Guarded in case a client lacks the event.
    pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_DOWN")
    menu:SetScript("OnEvent", function(self)
        if self:IsShown() and not self:IsMouseOver() and not (self.anchor and self.anchor:IsMouseOver()) then
            self.clickedAway = GetTime()
            self:Hide()
        end
    end)
    menu:SetScript("OnHide", MenuClosed)
    return menu
end

local function MenuRow(index)
    local row = menu.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, menu.scroll.child)
    row:SetHeight(H.md)
    row.highlight = Kit.Shape(row, "BACKGROUND", 2, 0, R.md - MENU_PAD) -- follows the menu's corner
    row.highlight:SetColor(1, 1, 1, 0.08)
    row.highlight:SetShown(false)
    row.label = Kit.Text(row, "control", "text1")
    row.note = Kit.Text(row, "small", "text3")
    row.note:SetPoint("RIGHT", -S.md, 0)
    row.check = Kit.Icon(row, "check", Kit.ICON.xs, 1)
    row.check:SetPoint("RIGHT", -S.md, 0)
    row.line = Kit.Divider(row, false, Kit.LINE_ALPHA.normal)
    row.line:SetPoint("LEFT", S.sm, 0)
    row.line:SetPoint("RIGHT", -S.sm, 0)
    row:SetScript("OnEnter", function(self)
        if self.item and not self.item.header and not self.item.separator and not self.item.disabled then
            self.highlight:SetShown(true)
        end
        if self.item and self.item.tooltip then
            Kit.ShowTip(self, self.item.tooltip)
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.highlight:SetShown(false)
        Kit.HideTip()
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

-- Texts are never secret values: a menu has to measure them.
-- items: { text, note, checked, disabled, danger, header, separator, tooltip, func,
--          font = a font file to draw this item's text in (a list of fonts) }
-- anchor: a region to open under, or nil to open at the cursor.
-- maxRows: a longer list scrolls. A list that scrolls opens with the ticked item in view.
function Kit.ShowMenu(anchor, items, minWidth, onClose, maxRows)
    EnsureMenu()
    Kit.HideMenu()
    if #items == 0 then
        return
    end
    ReleaseKeyboard()
    Attach(menu)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu.anchor = anchor
    menu.onClose = onClose

    local width = minWidth or 160
    local y, ticked = 0, nil
    for index, item in ipairs(items) do
        local row = MenuRow(index)
        row.item = item
        row:Show()
        row.highlight:SetShown(false)
        row.line:SetShown(item.separator and true or false)
        row.check:SetShown(item.checked and true or false)
        Kit.SetText(row.note, item.note)
        row.note:SetShown(item.note ~= nil)
        row.note:ClearAllPoints()
        row.note:SetPoint("RIGHT", item.checked and -(S.md + Kit.ICON.xs + S.sm) or -S.md, 0)
        row.label:SetShown(not item.separator)
        local role = item.header and "caption" or "control"
        if row.ownFont then
            -- The same font object again may not undo a SetFont.
            row.label:SetFont(Kit.Font(role):GetFont())
            row.ownFont = nil
        end
        Kit.SetRole(row.label, role)
        if item.font then
            row.ownFont = true
            pcall(row.label.SetFont, row.label, item.font, Kit.TYPE.body[2], "")
            if not row.label:GetFont() then
                Kit.SetRole(row.label, role) -- the file could not be read
            end
        end
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", S.md, 0)
        Kit.SetText(row.label, item.header and string.upper(item.text) or (item.text or ""))
        Kit.SetTone(row.label, item.header and "text3" or (item.danger and "dangerQuiet" or "text1"))
        row:SetAlpha(item.disabled and 0.4 or 1)

        local height = item.separator and S.sm or (item.header and H.sm or H.md)
        row:SetHeight(height)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", menu.scroll.child, "TOPLEFT", 0, y)
        row:SetPoint("TOPRIGHT", menu.scroll.child, "TOPRIGHT", 0, y)
        if item.checked and not ticked then
            ticked = -y + height / 2
        end
        y = y - height

        local needed = MENU_PAD * 2 + row.label:GetStringWidth() + S.md * 2 + Kit.ICON.xs + S.md
            + (item.note and (row.note:GetStringWidth() + S.lg) or 0)
        width = math.max(width, needed)
        -- Measured first, then held in: a long label ends before the note, the tick or the edge.
        if row.note:IsShown() then
            row.label:SetPoint("RIGHT", row.note, "LEFT", -S.sm, 0)
        elseif row.check:IsShown() then
            row.label:SetPoint("RIGHT", row.check, "LEFT", -S.sm, 0)
        else
            row.label:SetPoint("RIGHT", -S.md, 0)
        end
    end
    for index = #items + 1, #menu.rows do
        menu.rows[index]:Hide()
        menu.rows[index].item = nil
    end

    width = Kit.Snap(math.min(width, math.max(MENU_MAX_WIDTH, minWidth or 0)))
    local screen = UIParent:GetHeight() * UIParent:GetEffectiveScale() / menu:GetEffectiveScale()
    local height = math.min(-y, math.floor((screen - S.page) / S.xs) * S.xs - MENU_PAD * 2, (maxRows or #items) * H.md)
    menu:SetSize(width, height + MENU_PAD * 2)
    menu.scroll.child:SetWidth(width - MENU_PAD * 2)
    menu.scroll:SetContentHeight(-y)
    Kit.SizeDividers()
    local relative, left, top = anchor, 0, -S.xs
    if not anchor then
        local scale = menu:GetEffectiveScale()
        local x, cursorY = GetCursorPosition()
        relative, left, top = UIParent, x / scale, cursorY / scale
    end
    menu:SetClampedToScreen(true)
    menu.isOpen = true
    menu:Show()
    Kit.Tween(menu, Kit.DUR.micro, 0, 1, function(alpha) menu:SetAlpha(alpha) end)
    Kit.Tween(MENU_NAME, Kit.DUR.base, top + MENU_SLIDE, top, function(value)
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", relative, "BOTTOMLEFT", left, value)
    end, true, true)
    -- Opens on a whole row: the last one that starts at or above where the ticked item is centred.
    local target, start, offset = (ticked or 0) - height / 2, 0, 0
    for index = 1, #items do
        if offset <= target then
            start = offset
        end
        offset = offset + menu.rows[index]:GetHeight()
    end
    menu.scroll:SetVerticalScroll(Kit.Clamp(start, 0, -y - height))
    menu.scroll.UpdateBar()
    Kit.PushEscape(MENU_NAME)
end

function Kit.HideMenu()
    if menu then
        menu:Hide()
        MenuClosed()
    end
end

function Kit.IsMenuOpenFor(anchor)
    return menu ~= nil and menu:IsVisible() and menu.anchor == anchor
end

---------------------------------------------------------------------------
-- Dropdown
---------------------------------------------------------------------------

function Kit.Dropdown(parent, width, getText, getItems, maxRows)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, H.md)
    button.border = Kit.Shape(button, "BACKGROUND", 1, 0, R.md)
    button.fill = Kit.Shape(button, "BACKGROUND", 2, 1, R.md - 1)
    button.fill:SetColor(C.control)
    button.label = Kit.Text(button, "control", "text1")
    button.label:SetPoint("LEFT", S.md, 0)
    button.label:SetPoint("RIGHT", -(S.md + Kit.ICON.xs + S.sm), 0)
    button.chevron = Kit.Icon(button, "chevron-down", Kit.ICON.xs, "text2")
    button.chevron:SetPoint("RIGHT", -S.md, 0)

    local function turn(angle)
        button.angle = angle
        button.chevron:SetRotation(angle)
    end

    KeepMotion(button)
    local hover = false
    local function paint()
        if button.open then
            button.border:SetColor(C.accent)
        elseif hover and button:IsEnabled() then
            button.border:SetColor(C.borderStrong)
        else
            button.border:SetColor(C.border)
        end
    end

    function button:Refresh()
        Kit.SetText(self.label, getText())
        paint()
    end

    button:SetScript("OnEnter", function() hover = true; paint() end)
    button:SetScript("OnLeave", function() hover = false; paint() end)
    local function closeMenu()
        if button.open then
            Kit.HideMenu()
        end
    end
    button:SetScript("OnHide", function() hover = false; closeMenu(); paint() end)
    button:SetScript("OnClick", function(self)
        if Kit.IsMenuOpenFor(self) then
            Kit.HideMenu()
            return
        end
        local items = getItems()
        if not items or #items == 0 then
            return
        end
        self.open = true
        Kit.Tween(self, Kit.DUR.base, self.angle or 0, math.pi, turn, true, true)
        paint()
        Kit.ShowMenu(self, items, width, function()
            button.open = false
            Kit.Tween(button, Kit.DUR.short, button.angle, 0, turn, true)
            paint()
        end, maxRows)
    end)
    button:SetScript("OnDisable", function(self) self:SetAlpha(0.4); closeMenu(); paint() end)
    button:SetScript("OnEnable", function(self) self:SetAlpha(1); paint() end)
    button:Refresh()
    return button
end

---------------------------------------------------------------------------
-- Segmented control: two to four choices that all fit on one line.
---------------------------------------------------------------------------

function Kit.Segmented(parent, options, onChange)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(H.md)
    holder.border = Kit.Shape(holder, "BACKGROUND", 1, 0, R.md)
    holder.border:SetColor(C.border)
    holder.fill = Kit.Shape(holder, "BACKGROUND", 2, 1, R.md - 1)
    holder.fill:SetColor(C.input)
    holder.buttons = {}
    local x = S.half
    for index, option in ipairs(options) do
        local button = CreateFrame("Button", nil, holder)
        button.value = option.value
        button.bg = Kit.Shape(button, "BACKGROUND", 3, 0, R.sm + S.half)
        button.bg:SetColor(C.segSelected)
        button.bg:SetShown(false)
        button.label = Kit.Text(button, "control", "text2")
        button.label:SetPoint("CENTER")
        Kit.SetText(button.label, option.text)
        local width = Kit.Snap(button.label:GetStringWidth() + S.lg * 2)
        button:SetSize(width, H.sm)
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
                Kit.SetTone(self.label, "text1")
            end
        end)
        button:SetScript("OnLeave", function(self)
            if holder.value ~= self.value then
                Kit.SetTone(self.label, "text2")
            end
        end)
        if option.tip then
            Kit.AttachTip(button, option.tip)
        end
        holder.buttons[index] = button
    end
    holder:SetWidth(x + S.half)

    function holder:SetValue(value)
        self.value = value
        for _, button in ipairs(self.buttons) do
            local selected = button.value == value
            button.bg:SetShown(selected)
            Kit.SetTone(button.label, selected and "onAccent" or (Hovered(button) and "text1" or "text2"))
        end
    end
    return holder
end

---------------------------------------------------------------------------
-- Chip: a filter that is on or off. Badge: a small count.
---------------------------------------------------------------------------

local CHIP_MAX = 220

local function PaintChip(chip, hover)
    hover = hover and not chip.readOnly
    if chip.on then
        chip.border:SetColor(chip.readOnly and C.border or C.accentLine)
        chip.fill:SetColor(hover and C.accentWashHover or C.accentWash)
        Kit.SetTone(chip.label, "text1")
        chip.dot:SetAlpha(1)
    else
        chip.border:SetColor(hover and C.borderHover or C.border)
        chip.fill:SetColor(hover and C.controlHover or C.control)
        Kit.SetTone(chip.label, hover and "text1" or "text2")
        chip.dot:SetAlpha(0.6)
    end
end

function Kit.Chip(parent)
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(H.sm)
    chip.border = Kit.Shape(chip, "BACKGROUND", 1, 0, H.sm / 2)
    chip.fill = Kit.Shape(chip, "BACKGROUND", 2, 1, H.sm / 2 - 1)
    chip.dot = Kit.Dot(chip, 6)
    chip.label = Kit.Text(chip, "control", "text2")
    chip.count = Kit.Text(chip, "small", "text3")

    -- opts: { on, dot = {r,g,b}, count, readOnly }
    function chip:SetData(text, opts)
        opts = opts or {}
        self.on = opts.on and true or false
        self.readOnly = opts.readOnly
        local x = S.md
        if opts.dot then
            self.dot:Show()
            self.dot:SetVertexColor(opts.dot[1], opts.dot[2], opts.dot[3])
            self.dot:ClearAllPoints()
            self.dot:SetPoint("LEFT", x, 0)
            x = x + 6 + S.sm - S.half
        else
            self.dot:Hide()
        end
        local countWidth = 0
        if opts.count ~= nil then
            self.count:SetText(tostring(opts.count))
            countWidth = S.xs + S.half + self.count:GetStringWidth()
        end
        self.label:ClearAllPoints()
        self.label:SetPoint("LEFT", x, 0)
        x = x + FitText(self.label, text, CHIP_MAX - S.md - countWidth - x)
        if opts.count ~= nil then
            self.count:Show()
            self.count:ClearAllPoints()
            self.count:SetPoint("LEFT", x + S.xs + S.half, 0)
            x = x + S.xs + S.half + self.count:GetStringWidth()
        else
            self.count:Hide()
        end
        PaintChip(self, Hovered(self))
        self:SetWidth(math.min(CHIP_MAX, Kit.Snap(x + S.md)))
    end

    chip:SetScript("OnEnter", function(self) PaintChip(self, true) end)
    chip:SetScript("OnLeave", function(self) PaintChip(self, false) end)
    return chip
end

-- Lays chips out left to right, wrapping at width. Returns the height used.
function Kit.FlowLayout(chips, parent, left, top, width, gap)
    gap = gap or S.sm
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

function Kit.Badge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetHeight(S.lg)
    badge.shape = Kit.Shape(badge, "BACKGROUND", 1, 0, S.sm)
    badge.text = Kit.Text(badge, "caption", "text1")
    badge.text:SetPoint("CENTER")

    -- tone: "accent" (default), "danger", "warning" or "quiet".
    function badge:SetCount(count, tone)
        if Kit.IsSecret(count) or not count or count == 0 then
            self:Hide()
            return
        end
        self:Show()
        self.text:SetText(count > 99 and "99+" or tostring(count))
        if tone == "quiet" then
            self.shape:SetColor(C.controlPress)
            Kit.SetTone(self.text, "text1")
        else
            self.shape:SetColor(C[tone or "accent"] or C.accent)
            Kit.SetTone(self.text, (tone == nil or tone == "accent") and "onAccent" or "bg0")
        end
        self:SetWidth(math.max(S.lg, Kit.Snap(self.text:GetStringWidth() + S.sm + S.half)))
    end
    return badge
end

---------------------------------------------------------------------------
-- Section header: "MESSAGES ----------"
---------------------------------------------------------------------------

function Kit.Section(parent, text)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(S.lg)
    holder.label = Kit.Text(holder, "caption", "text3")
    holder.label:SetPoint("LEFT")
    holder.label:SetText(string.upper(text))
    holder.line = Kit.Divider(holder)
    holder.line:SetPoint("LEFT", holder.label, "RIGHT", S.sm, 0)
    holder.line:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
    return holder
end

---------------------------------------------------------------------------
-- Dialogs: modal over the window (or the screen when there is no window).
---------------------------------------------------------------------------

local dialog
local DIALOG_PAD = Kit.WINDOW.pad

local function DialogClosed()
    dialog.opts = nil
    dialog:Hide() -- also when only its parent was hidden
    if dialog.content then
        dialog.content:Hide()
    end
    Kit.PopEscape(DIALOG_NAME)
end

local function EnsureDialog()
    if dialog then
        return dialog
    end
    dialog = CreateFrame("Frame", DIALOG_NAME, UIParent)
    dialog:SetFrameStrata("DIALOG")
    dialog:EnableMouse(true)
    dialog:EnableMouseWheel(true) -- or the wheel scrolls what is under it
    dialog:SetScript("OnMouseWheel", function() end)
    dialog:Hide()
    dialog.dim = Kit.Shape(dialog, "BACKGROUND")
    dialog.dim:SetColor(C.scrim)

    local box = CreateFrame("Frame", nil, dialog)
    box:SetPoint("CENTER")
    Kit.Surface(box, R.lg, C.pop, C.popBorder)
    Kit.Shadow(box, "window")
    dialog.box = box

    box.title = Kit.Text(box, "title", "text1")
    box.title:SetPoint("TOPLEFT", DIALOG_PAD, -DIALOG_PAD)
    box.title:SetWordWrap(true)
    box.body = Kit.Text(box, "body", "text2")
    box.body:SetWordWrap(true)
    box.body:SetPoint("TOPLEFT", box.title, "BOTTOMLEFT", 0, -S.sm)

    box.action = Kit.Button(box, "OK", { variant = "primary", minWidth = 96 })
    box.cancel = Kit.Button(box, "Cancel", { minWidth = 96 })
    box.action:SetPoint("BOTTOMRIGHT", -DIALOG_PAD, DIALOG_PAD)
    box.cancel:SetPoint("RIGHT", box.action, "LEFT", -S.sm, 0)
    box.cancel:SetScript("OnClick", function() dialog:Hide() end)

    dialog:SetScript("OnMouseDown", function(self)
        if self.box:IsMouseOver() then
            return
        end
        -- A click that closes a menu closes only the menu, whether its event came before this or not.
        if menu and (menu.isOpen or menu.clickedAway == GetTime()) then
            Kit.HideMenu()
            return
        end
        self:Hide()
    end)
    dialog:SetScript("OnHide", DialogClosed)
    return dialog
end

-- opts: { title, body, action, danger, width, content = frame, contentHeight, onAccept, cancelText, noCancel }
-- onAccept returning false keeps the dialog open (for a prompt with a mistake in it).
function Kit.ShowDialog(opts)
    EnsureDialog()
    Kit.HideMenu()
    ReleaseKeyboard()
    local parent = Attach(dialog) -- a new parent hides an open dialog first, which clears its opts
    dialog.opts = opts
    dialog:ClearAllPoints()
    dialog:SetAllPoints(parent)
    dialog.dim:SetRadius(parent == UIParent and 0 or R.lg) -- follows the window's round corners
    local box = dialog.box
    local width = opts.width or 384
    box:SetWidth(width)
    box.title:SetWidth(width - DIALOG_PAD * 2)
    Kit.SetText(box.title, opts.title)
    box.body:SetWidth(width - DIALOG_PAD * 2)
    Kit.SetText(box.body, opts.body)
    box.body:SetShown(opts.body ~= nil)

    local titleHeight = math.max(Kit.TYPE.title[2] + S.xs, box.title:GetStringHeight())
    local bodyHeight = opts.body and (box.body:GetStringHeight() + S.sm) or 0
    local contentHeight = opts.contentHeight or 0
    if dialog.content and dialog.content ~= opts.content then
        dialog.content:Hide()
    end
    dialog.content = opts.content
    if opts.content then
        opts.content:SetParent(box)
        opts.content:ClearAllPoints()
        opts.content:SetPoint("TOPLEFT", box, "TOPLEFT", DIALOG_PAD, -(DIALOG_PAD + titleHeight + bodyHeight + S.md))
        opts.content:SetSize(width - DIALOG_PAD * 2, contentHeight)
        opts.content:Show()
    end

    -- A destructive confirm has no primary button: Cancel stays secondary, the action is quiet red text.
    box.action:SetVariant(opts.danger and "danger" or "primary")
    box.action:SetLabel(opts.action or "OK")
    box.action:SetScript("OnClick", function()
        if opts.onAccept and opts.onAccept() == false then
            return
        end
        if dialog.opts == opts then -- unless onAccept opened the next dialog
            dialog:Hide()
        end
    end)
    box.cancel:SetLabel(opts.cancelText or "Cancel")
    box.cancel:SetShown(not opts.noCancel)

    box:SetHeight(Kit.Snap(DIALOG_PAD + titleHeight + bodyHeight + (opts.content and (contentHeight + S.md) or 0)
        + S.lg + H.lg + DIALOG_PAD))
    dialog:SetFrameStrata("DIALOG")
    dialog:Show()
    Kit.PushEscape(DIALOG_NAME)
end

function Kit.HideDialog()
    if dialog and dialog.opts then
        dialog:Hide()
        DialogClosed()
    end
end

function Kit.Confirm(title, body, action, danger, onAccept)
    Kit.ShowDialog({ title = title, body = body, action = action, danger = danger, onAccept = onAccept })
end

local promptContent

-- Asks for a name. validate(text) returns the cleaned value, or nil and the reason.
function Kit.Prompt(title, placeholder, default, action, validate, onAccept)
    EnsureDialog()
    if not promptContent then
        promptContent = CreateFrame("Frame", nil, dialog.box)
        promptContent.input = Kit.Input(promptContent, 344, { height = H.lg, placeholder = placeholder })
        promptContent.input:SetPoint("TOPLEFT")
        promptContent.input:SetPoint("TOPRIGHT")
        promptContent.error = Kit.Text(promptContent, "small", "dangerText")
        promptContent.error:SetPoint("TOPLEFT", promptContent.input, "BOTTOMLEFT", 0, -S.xs)
        promptContent.error:SetPoint("TOPRIGHT", promptContent.input, "BOTTOMRIGHT", 0, -S.xs)
        promptContent.error:SetWordWrap(true) -- two lines fit above the buttons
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
            Kit.SetText(promptContent.error, err) -- it may repeat the name that was typed
            return false
        end
        onAccept(value)
        return true
    end

    local opts = { title = title, action = action, content = promptContent, contentHeight = H.lg + S.xs + S.lg,
        onAccept = accept }
    input:SetScript("OnEnterPressed", function()
        if accept() and dialog.opts == opts then
            dialog:Hide()
        end
    end)
    input:SetScript("OnEscapePressed", function() dialog:Hide() end)

    Kit.ShowDialog(opts)
    input:SetFocus()
    input:HighlightText()
end

---------------------------------------------------------------------------
-- Scroll area with a thin scrollbar
---------------------------------------------------------------------------

local WHEEL_STEP = 48

function Kit.Scroll(parent)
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
    track:SetWidth(S.md)
    track:SetFrameLevel(scroll:GetFrameLevel() + 20)
    local trackLine = track:CreateTexture(nil, "BACKGROUND")
    trackLine:SetColorTexture(1, 1, 1, 0.05)
    trackLine:SetWidth(S.xs)
    trackLine:SetPoint("TOP", 0, -S.half)
    trackLine:SetPoint("BOTTOM", 0, S.half)

    local thumb = CreateFrame("Button", nil, track)
    thumb:SetWidth(S.md)
    thumb:SetFrameLevel(track:GetFrameLevel() + 1)
    local thumbLine = thumb:CreateTexture(nil, "ARTWORK")
    thumbLine:SetWidth(S.xs)
    thumbLine:SetPoint("TOP")
    thumbLine:SetPoint("BOTTOM")
    thumbLine:SetColorTexture(1, 1, 1, 0.22)

    local thumbHeight = 32
    local dragging, hover

    local function paintThumb()
        if dragging then
            thumbLine:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.9)
        elseif hover then
            thumbLine:SetColorTexture(1, 1, 1, 0.44)
        else
            thumbLine:SetColorTexture(1, 1, 1, 0.22)
        end
    end

    local function update()
        local range = scroll:GetVerticalScrollRange()
        local height = scroll:GetHeight()
        if not scroll:IsShown() or range <= 0.5 or height <= 0 then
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
        scroll:SetVerticalScroll(Kit.Clamp(y / travel * range, 0, range))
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
    thumb:SetScript("OnEnter", function() hover = true; paintThumb() end)
    thumb:SetScript("OnLeave", function() hover = false; paintThumb() end)

    -- Clicking the track centres the thumb on the click.
    track:SetScript("OnMouseDown", function()
        scrollToThumb(track:GetTop() - cursorY() - thumbHeight / 2)
    end)
    track:SetScript("OnMouseWheel", function(_, delta)
        scroll:GetScript("OnMouseWheel")(scroll, delta)
    end)

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange()
        self:SetVerticalScroll(Kit.Clamp(self:GetVerticalScroll() - delta * (self.wheelStep or WHEEL_STEP), 0, range))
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

    -- The bar is the parent's child, so it has to follow the scroll frame itself.
    scroll:SetScript("OnHide", function()
        dragging = nil
        thumb:SetScript("OnUpdate", nil)
        paintThumb()
        track:Hide()
    end)
    scroll:SetScript("OnShow", update)

    function scroll:SetContentHeight(height)
        child:SetHeight(math.max(1, height))
        scroll:UpdateScrollChildRect() -- or the range is the old one until the next frame
        -- A list that got shorter must not stay scrolled past its end.
        local range = math.max(0, height - scroll:GetHeight())
        if scroll:GetVerticalScroll() > range then
            scroll:SetVerticalScroll(range)
        end
        update()
    end

    scroll.child = child
    return scroll
end

---------------------------------------------------------------------------
-- Empty state: what is missing, and the one thing that fixes it.
---------------------------------------------------------------------------

function Kit.EmptyState(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(320, 96)
    holder.title = Kit.Text(holder, "heading", "text1")
    holder.title:SetPoint("TOP", 0, 0)
    holder.title:SetJustifyH("CENTER")
    holder.body = Kit.Text(holder, "small", "text2")
    holder.body:SetWordWrap(true)
    holder.body:SetJustifyH("CENTER")
    holder.body:SetWidth(320)
    holder.body:SetPoint("TOP", holder.title, "BOTTOM", 0, -S.sm)
    holder.action = Kit.Button(holder, "", { size = "md" })

    function holder:Set(title, body, actionText, onAction)
        Kit.SetText(self.title, title)
        Kit.SetText(self.body, body)
        self.body:SetShown(body ~= nil)
        self.action:SetShown(actionText ~= nil)
        self.action:ClearAllPoints()
        if actionText then
            self.action:SetLabel(actionText)
            self.action:SetScript("OnClick", onAction)
            self.action:SetPoint("TOP", body and self.body or self.title, "BOTTOM", 0, -S.lg)
        end
    end
    return holder
end
