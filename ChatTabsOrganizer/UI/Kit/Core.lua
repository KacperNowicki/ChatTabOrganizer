-- Kit core: colours, fonts, rounded shapes, icons, lines and tweens.
-- Built from Chat Tabs Organizer's Theme.lua (known to work in game), with the font fallback
-- and reduce-motion rule from Coveted. Nothing here is global except the font objects, whose
-- names start with the addon's name, so several addons can carry the kit side by side.
--
-- API (details: design\components.md)
--   Kit.Build(accent)                 accent = a name from Kit.ACCENTS or a hex string
--   Kit.C[token]                      { r, g, b, a }; Kit.Hex(hex), Kit.Blend(fg, alpha, bg), Kit.WithAlpha(c, a)
--   Kit.CODE[token]                   "|cffRRGGBB" for colouring words inside a line of text
--   Kit.Font(role)  Kit.Text(parent, role[, tone, layer])  Kit.SetText(fontString, text)  Kit.SetTone(fs, tone)
--   Kit.Shape(owner, layer, sublevel, inset, radius[, squareBottom])  -> :SetColor, :SetRadius, :SetShown
--   Kit.Surface(frame, radius, fill[, border])   a 1 px border plus a fill
--   Kit.Shadow(frame, level)      a soft shadow under what floats: "tip", "menu" or "window"
--   Kit.Icon(parent, name, size[, tone, layer])  Kit.Tint(texture, tone)  Kit.Divider(parent[, vertical, alpha])  Kit.Dot(parent, size)
--   Kit.Tween(key, duration, from, to, set[, spatial, spring])  Kit.StopTween(key)  Kit.reduceMotion
--   Kit.Clamp(v, lo, hi)  Kit.Snap(v)   (Snap rounds up to the 4 px grid)
local addonName, ns = ...
local Kit = ns.Kit

Kit.MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Media\\Kit\\"
Kit.TEX = {
    circle = Kit.MEDIA .. "circle",
    shadow = Kit.MEDIA .. "shadow",
}

-- One unit is one screen pixel on a 1080-pixel-tall screen at 100 %.
Kit.BASE_SCALE = 768 / 1080

function Kit.IconPath(name)
    return Kit.MEDIA .. "icon-" .. name
end

function Kit.Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

-- Rounds a size up to the 4 px grid (text widths, mostly).
function Kit.Snap(value)
    return math.ceil(value / 4 - 0.001) * 4
end

---------------------------------------------------------------------------
-- Colours. Fills that sit under a 1 px border are opaque (pre-blended), so
-- the border shape drawn underneath doesn't show through.
---------------------------------------------------------------------------

local function Hex(hex)
    return {
        tonumber(hex:sub(1, 2), 16) / 255,
        tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255,
        1,
    }
end

-- fg at alpha over bg, as an opaque colour.
local function Blend(fg, alpha, bg)
    return {
        fg[1] * alpha + bg[1] * (1 - alpha),
        fg[2] * alpha + bg[2] * (1 - alpha),
        fg[3] * alpha + bg[3] * (1 - alpha),
        1,
    }
end

local function Luminance(c)
    local function channel(v)
        if v <= 0.03928 then return v / 12.92 end
        return ((v + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * channel(c[1]) + 0.7152 * channel(c[2]) + 0.0722 * channel(c[3])
end

function Kit.Contrast(a, b)
    local la, lb = Luminance(a), Luminance(b)
    if la < lb then la, lb = lb, la end
    return (la + 0.05) / (lb + 0.05)
end

local function Code(c)
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5))
end

Kit.Hex = Hex
Kit.Blend = Blend
function Kit.WithAlpha(c, a)
    return { c[1], c[2], c[3], a }
end

local WHITE = { 1, 1, 1, 1 }
local C = {}
Kit.C = C
Kit.CODE = {}

-- Builds every colour from the tokens and one accent. Call again to change the accent.
function Kit.Build(accent)
    accent = accent or Kit.DEFAULT_ACCENT
    local accentHex = Kit.ACCENTS[accent] or accent
    local A = Hex(accentHex)
    for token, hex in pairs(Kit.HEX) do
        C[token] = Hex(hex)
    end
    C.white = { 1, 1, 1, 1 }
    C.black = { 0, 0, 0, 1 }
    C.window = Kit.WithAlpha(C.bg0, 0.97)
    C.scrim = { 0, 0, 0, 0.55 }

    local LA = Kit.LINE_ALPHA
    C.line = Blend(WHITE, LA.subtle, C.bg1)      -- dividers, panel borders
    C.border = Blend(WHITE, LA.normal, C.bg1)    -- control borders at rest
    C.borderHover = Blend(WHITE, 0.18, C.bg1)
    C.borderStrong = Blend(WHITE, LA.strong, C.bg1)
    C.popBorder = Blend(WHITE, LA.normal, C.pop)
    C.windowBorder = { 1, 1, 1, 0.08 }

    C.accent = A
    C.accentHover = Blend(WHITE, 0.18, A)
    C.accentText = Blend(WHITE, 0.40, A)        -- accent as text: links, active labels
    C.accentWash = Blend(A, 0.16, C.bg1)        -- selected rows, chips that are on
    C.accentWashHover = Blend(A, 0.24, C.bg1)
    C.accentLine = Blend(A, 0.70, C.bg1)        -- border of a chip that is on
    -- Text on an accent fill: dark ink unless white reads better.
    if Kit.Contrast(C.bg0, A) >= Kit.Contrast(WHITE, A) then
        C.onAccent = Kit.WithAlpha(C.bg0, 1)
    else
        C.onAccent = { 1, 1, 1, 1 }
    end

    C.control = Blend(WHITE, 0.04, C.bg1)       -- button and chip fill at rest
    C.controlHover = Blend(WHITE, 0.08, C.bg1)
    C.controlPress = Blend(WHITE, 0.12, C.bg1)
    C.input = Blend(C.black, 0.30, C.bg0)       -- input fields sit a step below the window
    C.dangerHover = Blend(C.danger, 0.10, C.bg1) -- fill of a destructive button on hover
    C.dangerWash = Blend(C.danger, 0.14, C.bg1)  -- and pressed
    C.warningWash = Blend(C.warning, 0.14, C.bg1)
    C.trackOff = Blend(WHITE, 0.14, C.bg1)
    C.trackOffHover = Blend(WHITE, 0.20, C.bg1)
    C.trackOn = Blend(A, 0.85, C.bg1)
    C.segSelected = Blend(A, 0.85, C.input)

    for _, token in ipairs({ "accent", "accentText", "danger", "dangerText", "dangerQuiet", "warning", "success", "loss" }) do
        Kit.CODE[token] = Code(C[token])
    end
    Kit.CODE.text2 = Code(C.text2)
    Kit.CODE.text3 = Code(C.text3)
    Kit.accentName = accent
    return C
end

Kit.Build()

---------------------------------------------------------------------------
-- Fonts. One font object per role. Korean and Chinese clients use the game's
-- own font (sizes +1); Russian uses Manrope for Cinzel's role (no Cyrillic).
---------------------------------------------------------------------------

local fonts = {}
Kit.FONTS = fonts
local foreign -- on Korean and Chinese clients: the letters of the other script

local function Locale()
    return GetLocale and GetLocale() or "enUS"
end

function Kit.BuildFonts()
    local locale = Locale()
    local cjk = locale == "koKR" or locale == "zhCN" or locale == "zhTW"
    -- There the kit already uses the client's own font. In UTF-8, Chinese letters start with a byte
    -- from 228 to 233 and Korean ones with 234 to 237.
    foreign = cjk and (locale == "koKR" and "[\228-\233]" or "[\234-\237]") or nil
    local standard = rawget(_G, "STANDARD_TEXT_FONT") or "Fonts\\FRIZQT__.TTF"
    for role, spec in pairs(Kit.TYPE) do
        local face, size, tone = spec[1], spec[2], spec[3]
        local path
        if cjk then
            path, size = standard, size + 1
        else
            if locale == "ruRU" and face:find("^Cinzel") then face = "Manrope-SemiBold" end
            path = Kit.MEDIA .. "Fonts\\" .. face .. ".ttf"
        end
        local name = addonName .. "Kit_" .. role
        local object = fonts[role] or rawget(_G, name) or CreateFont(name)
        pcall(object.SetFont, object, path, size, "")
        if not object:GetFont() then
            object:SetFont(standard, size, "") -- a font file the game has not loaded yet
        end
        local c = C[tone] or C.text1
        object:SetTextColor(c[1], c[2], c[3], c[4] or 1)
        object:SetJustifyH("LEFT")
        fonts[role] = object
    end
end

Kit.BuildFonts()

function Kit.Font(role)
    return fonts[role] or fonts.body
end

-- tone: a colour token ("text1", "text2", "text3", "off", "accentText", "dangerText", ...)
-- or a colour table.
function Kit.SetTone(fontString, tone)
    local c = type(tone) == "table" and tone or C[tone] or C.text1
    fontString:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

function Kit.Text(parent, role, tone, layer)
    role = role or "body"
    local text = parent:CreateFontString(nil, layer or "OVERLAY")
    text.kitFont = Kit.Font(role)
    text.kitShown = text.kitFont
    text.kitSize = (Kit.TYPE[role] or Kit.TYPE.body)[2]
    text:SetFontObject(text.kitFont)
    Kit.SetTone(text, tone or (Kit.TYPE[role] or Kit.TYPE.body)[3])
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

-- Names of characters, items and players come from the game and can be in any script. The
-- bundled fonts cover Latin, Greek and Cyrillic; text with other letters (Korean, Chinese, ...)
-- is drawn with the game's font instead. In UTF-8 those letters start with a byte of 212 or more.
-- Byte 226 is left out: it starts dashes, curly quotes, "..." and the euro sign, which Manrope has.
local BEYOND_BUNDLED = "[" .. string.char(212) .. "-" .. string.char(225) .. string.char(227) .. "-" .. string.char(244) .. "]"

function Kit.NeedsGameFont(text)
    return type(text) == "string" and string.find(text, foreign or BEYOND_BUNDLED) ~= nil
end

-- In encounters the game hands out secret values: they can be shown, but not compared or searched.
function Kit.IsSecret(value)
    local check = rawget(_G, "issecretvalue")
    return check ~= nil and check(value) or false
end

local function GameFont(size)
    if size <= 11 then return rawget(_G, "GameFontHighlightSmall") end
    if size <= 14 then return rawget(_G, "GameFontHighlight") end
    return rawget(_G, "GameFontHighlightLarge") or rawget(_G, "GameFontHighlight")
end

-- Gives a text made by Kit.Text another role (a reused row that becomes a header).
function Kit.SetRole(fontString, role)
    fontString.kitFont = Kit.Font(role)
    fontString.kitShown = fontString.kitFont
    fontString.kitSize = (Kit.TYPE[role] or Kit.TYPE.body)[2]
    fontString:SetFontObject(fontString.kitFont)
end

-- Sets text made by Kit.Text, picking a font that can draw it. Use it for anything that is
-- not written in the addon's own code.
function Kit.SetText(fontString, text)
    if Kit.IsSecret(text) then
        fontString:SetText(text)
        return
    end
    if text ~= nil and type(text) ~= "string" then text = tostring(text) end
    local font = fontString.kitFont
    if font and Kit.NeedsGameFont(text) then font = GameFont(fontString.kitSize or 12) or font end
    if font and fontString.kitShown ~= font then
        -- A font object brings its own colour and alignment, so put ours back.
        local r, g, b, a = fontString:GetTextColor()
        local justify = fontString:GetJustifyH()
        fontString.kitShown = font
        fontString:SetFontObject(font)
        fontString:SetTextColor(r, g, b, a)
        fontString:SetJustifyH(justify)
    end
    fontString:SetText(text or "")
end

---------------------------------------------------------------------------
-- Rounded shapes: four quarter circles from one circle texture plus three
-- solid rects. Tinted with vertex colours.
---------------------------------------------------------------------------

local Shape = {}
Shape.__index = Shape
local insetShapes = {}

-- One physical pixel in the units of a frame.
local function Pixel(frame)
    local height
    if GetPhysicalScreenSize then
        height = select(2, GetPhysicalScreenSize())
    end
    return 768 / ((height and height > 0) and height or 1080) / frame:GetEffectiveScale()
end

-- The game draws edges on whole pixels. So a border is a whole number of them (at least one), or
-- some sides come out thicker than others, or not at all.
local function WholePixels(size, frame)
    local pixel = Pixel(frame)
    return math.max(1, math.floor(size / pixel + 0.501)) * pixel
end

local CORNER_COORDS = {
    { 0, 0.5, 0, 0.5 },
    { 0.5, 1, 0, 0.5 },
    { 0, 0.5, 0.5, 1 },
    { 0.5, 1, 0.5, 1 },
}

function Kit.Shape(owner, layer, sublevel, inset, radius, squareBottom)
    local shape = setmetatable({ owner = owner, inset = 0, squareBottom = squareBottom, textures = {} }, Shape)
    if inset and inset > 0 then
        shape.border = inset
        shape.inset = WholePixels(inset, owner)
        insetShapes[#insetShapes + 1] = shape
    end
    shape.corners = {}
    for index = 1, 4 do
        local corner = owner:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
        corner:SetTexture(Kit.TEX.circle)
        corner:SetTexCoord(unpack(CORNER_COORDS[index]))
        shape.corners[index] = corner
        shape.textures[#shape.textures + 1] = corner
    end
    shape.rects = {}
    for index = 1, 3 do
        local rect = owner:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
        rect:SetColorTexture(1, 1, 1, 1)
        shape.rects[index] = rect
        shape.textures[#shape.textures + 1] = rect
    end
    shape:SetRadius(radius or 0)
    return shape
end

function Shape:SetRadius(radius)
    local owner, inset, r = self.owner, self.inset, radius
    self.radius = r
    if self.shown == false then
        return -- SetShown lays it out
    end
    local tl, tr, bl, br = unpack(self.corners)
    local top, middle, bottom = unpack(self.rects)
    for _, texture in ipairs(self.textures) do
        texture:ClearAllPoints()
    end

    if r <= 0 then
        for _, corner in ipairs(self.corners) do
            corner:Hide()
        end
        top:Hide()
        bottom:Hide()
        middle:SetPoint("TOPLEFT", owner, "TOPLEFT", inset, -inset)
        middle:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -inset, inset)
        middle:Show()
        return
    end

    tl:SetSize(r, r)
    tr:SetSize(r, r)
    tl:SetPoint("TOPLEFT", owner, "TOPLEFT", inset, -inset)
    tr:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -inset, -inset)
    tl:Show()
    tr:Show()
    top:SetPoint("TOPLEFT", tl, "TOPRIGHT")
    top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
    top:Show()
    middle:Show()

    if self.squareBottom then
        bl:Hide()
        br:Hide()
        bottom:Hide()
        middle:SetPoint("TOPLEFT", owner, "TOPLEFT", inset, -inset - r)
        middle:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -inset, inset)
    else
        bl:SetSize(r, r)
        br:SetSize(r, r)
        bl:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", inset, inset)
        br:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -inset, inset)
        bl:Show()
        br:Show()
        bottom:SetPoint("TOPLEFT", bl, "TOPRIGHT")
        bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
        bottom:Show()
        middle:SetPoint("TOPLEFT", owner, "TOPLEFT", inset, -inset - r)
        middle:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -inset, inset + r)
    end
end

-- SetColor(colorTable[, alpha]) or SetColor(r, g, b[, a])
function Shape:SetColor(r, g, b, a)
    if type(r) == "table" then
        r, g, b, a = r[1], r[2], r[3], g or r[4]
    end
    for _, texture in ipairs(self.textures) do
        texture:SetVertexColor(r, g, b, a or 1)
    end
end

function Shape:SetShown(shown)
    self.shown = shown and true or false
    for _, texture in ipairs(self.textures) do
        if not shown then
            texture:Hide()
        end
    end
    if shown then
        self:SetRadius(self.radius)
    end
end

-- A 1 px border with a fill inside it: the look of every card, control and window.
function Kit.Surface(frame, radius, fill, border)
    radius = radius or Kit.RADIUS.md
    frame.border = Kit.Shape(frame, "BACKGROUND", 0, 0, radius)
    frame.border:SetColor(border or C.line)
    frame.fill = Kit.Shape(frame, "BACKGROUND", 1, 1, radius - 1)
    frame.fill:SetColor(fill or C.bg1)
    return frame
end

-- A soft shadow: the corners and edges of one blurred texture, behind everything else on the
-- frame. The middle is left out: the frame covers it.
function Kit.Shadow(frame, level)
    local spec = Kit.SHADOW[level]
    local size, out, drop = spec.spread + spec.inner, spec.spread, spec.drop
    local a, b = 63.5 / 128, 64.5 / 128 -- the middle of the texture, where corners meet edges
    local shadow = { textures = {} }
    local function Piece(left, right, top, bottom)
        local piece = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
        piece:SetTexture(Kit.TEX.shadow)
        piece:SetTexCoord(left, right, top, bottom)
        piece:SetVertexColor(1, 1, 1, spec.alpha)
        shadow.textures[#shadow.textures + 1] = piece
        return piece
    end
    local tl, tr = Piece(0, 0.5, 0, 0.5), Piece(0.5, 1, 0, 0.5)
    local bl, br = Piece(0, 0.5, 0.5, 1), Piece(0.5, 1, 0.5, 1)
    for _, corner in ipairs({ tl, tr, bl, br }) do
        corner:SetSize(size, size)
    end
    tl:SetPoint("TOPLEFT", frame, "TOPLEFT", -out, out - drop)
    tr:SetPoint("TOPRIGHT", frame, "TOPRIGHT", out, out - drop)
    bl:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -out, -out - drop)
    br:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", out, -out - drop)
    local top, bottom = Piece(a, b, 0, 0.5), Piece(a, b, 0.5, 1)
    top:SetPoint("TOPLEFT", tl, "TOPRIGHT")
    top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
    bottom:SetPoint("TOPLEFT", bl, "TOPRIGHT")
    bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    local left, right = Piece(0, 0.5, a, b), Piece(0.5, 1, a, b)
    left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT")
    left:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
    right:SetPoint("TOPLEFT", tr, "BOTTOMLEFT")
    right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    frame.shadow = shadow
    return shadow
end

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

-- Colours a white texture: tone is a colour token ("text2") or a number (white at that alpha).
function Kit.Tint(texture, tone)
    if type(tone) == "number" then
        texture:SetVertexColor(1, 1, 1, tone)
    else
        local c = C[tone] or C.text2
        texture:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    end
end

function Kit.Icon(parent, name, size, tone, layer)
    local icon = parent:CreateTexture(nil, layer or "OVERLAY")
    icon:SetTexture(Kit.IconPath(name))
    icon:SetSize(size or Kit.ICON.sm, size or Kit.ICON.sm)
    Kit.Tint(icon, tone or "text2")
    return icon
end

-- A line one physical pixel thick. Kit.SizeDividers() puts these and the borders right after a scale change.
local dividers = setmetatable({}, { __mode = "k" })

local function SizeDivider(line)
    local thickness = Pixel(line:GetParent())
    if line.vertical then line:SetWidth(thickness) else line:SetHeight(thickness) end
end

function Kit.SizeDividers()
    for line in pairs(dividers) do
        SizeDivider(line)
    end
    for _, shape in ipairs(insetShapes) do
        local inset = WholePixels(shape.border, shape.owner)
        if math.abs(inset - shape.inset) > 0.0001 then
            shape.inset = inset
            shape:SetRadius(shape.radius)
        end
    end
end

function Kit.Divider(parent, vertical, alpha, layer)
    local line = parent:CreateTexture(nil, layer or "ARTWORK")
    line:SetColorTexture(1, 1, 1, alpha or Kit.LINE_ALPHA.subtle)
    line.vertical = vertical
    dividers[line] = true
    SizeDivider(line)
    return line
end

function Kit.Dot(parent, size, layer)
    local dot = parent:CreateTexture(nil, layer or "ARTWORK")
    dot:SetTexture(Kit.TEX.circle)
    dot:SetSize(size or 8, size or 8)
    return dot
end

---------------------------------------------------------------------------
-- Tweens: one OnUpdate driver, out-cubic easing (or a spring), runs only while
-- something moves. With Kit.reduceMotion on, spatial tweens (position, size) jump to
-- the end and fades are capped at Kit.DUR.micro.
---------------------------------------------------------------------------

Kit.reduceMotion = false

local tweens = {}
local driver

-- A damped spring from 0 to 1: passes 1 at about a third of the time, goes 9.5 % too far, settles.
local function Spring(t)
    return 1 - math.exp(-4.6 * t) * (math.cos(6.13 * t) + 0.75 * math.sin(6.13 * t))
end

local function OnTweenUpdate(self, elapsed)
    elapsed = math.min(elapsed, 0.05) -- a loading hitch slows the first frames instead of skipping them
    for key, tween in pairs(tweens) do
        tween.time = tween.time + elapsed
        local progress = math.min(1, tween.time / tween.duration)
        local eased = 1 - (1 - progress) ^ 3
        if tween.spring and progress < 1 then
            eased = Spring(progress)
        end
        tween.set(tween.from + (tween.to - tween.from) * eased)
        if progress >= 1 then
            tweens[key] = nil
        end
    end
    if not next(tweens) then
        self:Hide()
    end
end

function Kit.Tween(key, duration, from, to, set, spatial, spring)
    if Kit.reduceMotion then
        if spatial then duration = 0 else duration = math.min(duration, Kit.DUR.micro) end
    end
    if from == to or duration <= 0 then
        tweens[key] = nil
        set(to)
        return
    end
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript("OnUpdate", OnTweenUpdate)
    end
    tweens[key] = { time = 0, duration = duration, from = from, to = to, set = set, spring = spring }
    set(from)
    driver:Show()
end

function Kit.StopTween(key)
    tweens[key] = nil
end

---------------------------------------------------------------------------
-- Chat. One prefix for every message: the addon's name in its accent, a colon,
-- then a sentence. Kit.TITLE defaults to the addon's folder name; set it to the
-- name players see ("Quiet Ledger").
---------------------------------------------------------------------------

Kit.TITLE = addonName

function Kit.Print(message, ...)
    if select("#", ...) > 0 then message = string.format(message, ...) end
    local frame = rawget(_G, "DEFAULT_CHAT_FRAME")
    if frame then
        frame:AddMessage(Kit.CODE.accent .. Kit.TITLE .. "|r: " .. tostring(message))
    end
end
