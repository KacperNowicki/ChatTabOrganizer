-- Minimal fake WoW API, copied from the shared kit's tests (2026-12-16) and extended with
-- ScrollingMessageFrame, the color picker and the chat windows (the last part of the file).
-- FLAVOR is "retail" or "forever" (set by run.py). Only add calls the game really has.
ADDON_NAME = ADDON_NAME or "ChatTabsOrganizer"
FLAVOR = FLAVOR or "retail"
os.setlocale("C") -- %w is A-Z, a-z and 0-9 only; Windows would add letters of its own alphabet
CLOCK = 1000
function GetTime() return CLOCK end
NOW = 1793800000
function time(t) if t then return os.time(t) end return NOW + math.floor(CLOCK - 1000) end
date = os.date
GetServerTime = time
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
tinsert = table.insert
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end

local timers = {}
C_Timer = { After = function(d, fn) timers[#timers + 1] = { at = CLOCK + d, fn = fn } end }
function Advance(sec)
    CLOCK = CLOCK + sec
    local again = true
    while again do
        again = false
        for i, t in ipairs(timers) do
            if t.at <= CLOCK then table.remove(timers, i); t.fn(); again = true; break end
        end
    end
end

-- Frames
-- A strict stand-in for the widget API. Unknown methods, bad arguments, unknown script
-- names and missing media files raise errors, so a typo fails the tests instead of passing
-- silently. Positions are worked out from the anchors (in screen units, honouring scale),
-- which is enough to simulate hovers, clicks, the mouse wheel and drags: see the Sim*
-- functions at the end of this section.
local registered = {}
SCREEN = { w = 1920, h = 1080, uiScale = 768 / 1080 }   -- physical pixels; UIParent's scale
Mouse = { x = 0, y = 0, down = {} }
NAMED_OBJECTS, MEDIA_USED, CHAT_LOG, SETTINGS_CATEGORIES = {}, {}, {}, {}

local allFrames, bootFrames, booted, moving = {}, {}, false, nil
local POINTS = {
    TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 },
    RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}
local LAYERS = { BACKGROUND = true, BORDER = true, ARTWORK = true, OVERLAY = true, HIGHLIGHT = true }
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local FRAME_SCRIPTS = { OnShow = 1, OnHide = 1, OnUpdate = 1, OnEvent = 1, OnEnter = 1, OnLeave = 1, OnMouseDown = 1,
    OnMouseUp = 1, OnMouseWheel = 1, OnDragStart = 1, OnDragStop = 1, OnSizeChanged = 1 }
local SCRIPTS = {
    Frame = FRAME_SCRIPTS,
    Button = setmetatable({ OnClick = 1, OnDoubleClick = 1, OnEnable = 1, OnDisable = 1 }, { __index = FRAME_SCRIPTS }),
    Slider = setmetatable({ OnValueChanged = 1, OnMinMaxChanged = 1, OnEnable = 1, OnDisable = 1 }, { __index = FRAME_SCRIPTS }),
    GameTooltip = FRAME_SCRIPTS,
    EditBox = setmetatable({ OnTextChanged = 1, OnEditFocusGained = 1, OnEditFocusLost = 1, OnEnterPressed = 1,
        OnEscapePressed = 1, OnTabPressed = 1, OnChar = 1 }, { __index = FRAME_SCRIPTS }),
    ScrollFrame = setmetatable({ OnScrollRangeChanged = 1, OnVerticalScroll = 1, OnHorizontalScroll = 1 }, { __index = FRAME_SCRIPTS }),
}
local TOOLTIP_ANCHORS = { ANCHOR_LEFT = 1, ANCHOR_RIGHT = 1, ANCHOR_TOP = 1, ANCHOR_BOTTOM = 1, ANCHOR_TOPLEFT = 1,
    ANCHOR_TOPRIGHT = 1, ANCHOR_BOTTOMLEFT = 1, ANCHOR_BOTTOMRIGHT = 1, ANCHOR_CURSOR = 1, ANCHOR_CURSOR_RIGHT = 1,
    ANCHOR_NONE = 1, ANCHOR_PRESERVE = 1 }
local CLICKS = { LeftButtonUp = 1, RightButtonUp = 1, MiddleButtonUp = 1, LeftButtonDown = 1, RightButtonDown = 1,
    MiddleButtonDown = 1, AnyUp = 1, AnyDown = 1 }
local MOUSE_BUTTONS = { LeftButton = 1, RightButton = 1, MiddleButton = 1 }

local function isObj(o) return type(o) == "table" and rawget(o, "_kind") ~= nil end
local function isFrame(o) return isObj(o) and rawget(o, "_children") ~= nil end
local function describe(o)
    if not isObj(o) then return tostring(o) end
    local label = rawget(o, "label")
    local text = rawget(o, "_name") or (isObj(label) and rawget(label, "_text")) or rawget(o, "_text")
    return o._kind .. (text and (" '" .. tostring(text) .. "'") or "")
end
local function num(v, what)
    if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
        error(what .. " must be a number, got " .. tostring(v), 3)
    end
end
local function unit(v, what)
    if type(v) ~= "number" or v ~= v or v < 0 or v > 1 then error(what .. " must be 0..1, got " .. tostring(v), 3) end
end
local function color(r, g, b, a, what)
    unit(r, what .. " red"); unit(g, what .. " green"); unit(b, what .. " blue")
    if a ~= nil then unit(a, what .. " alpha") end
end
local function flag(v, what)
    if v ~= nil and type(v) ~= "boolean" then error(what .. " must be true or false, got " .. tostring(v), 3) end
end

-- Media: anything under Interface\AddOns must belong to this addon and exist on disk.
local function fileExists(path)
    local fh = io.open(path, "rb")
    if fh then fh:close(); return true end
end
local function checkMedia(path, isFont)
    if type(path) == "number" then return end
    if type(path) ~= "string" or path == "" then error("media path must be a string, got " .. tostring(path), 3) end
    local norm = path:gsub("/", "\\")
    local rest = norm:match("^[Ii]nterface\\[Aa]dd[Oo]ns\\(.+)$")
    if rest then
        local addon, file = rest:match("^([^\\]+)\\(.+)$")
        if addon ~= ADDON_NAME then error("media path points into another addon: " .. path, 3) end
        local base = ADDON_DIR .. "/" .. file:gsub("\\", "/")
        local found = fileExists(base)
        if not found and not isFont then found = fileExists(base .. ".tga") or fileExists(base .. ".blp") end
        if not found then error("media file not found: " .. path, 3) end
    elseif not norm:match("^[Ii]nterface\\") and not norm:match("^[Ff]onts\\") then
        error("media path should start with Interface\\ or Fonts\\: " .. path, 3)
    end
    if isFont and not norm:lower():match("%.[to]tf$") then error("font path needs its .ttf extension: " .. path, 3) end
    MEDIA_USED[path] = true
end

-- Geometry --------------------------------------------------------------------
local function screenSize() return 768 * SCREEN.w / SCREEN.h, 768 end

local function effScale(o)
    if rawget(o, "_screen") then return SCREEN.uiScale end
    if not rawget(o, "_children") then return effScale(o._parent) end
    local s = o._scale or 1
    if o._parent then return s * effScale(o._parent) end
    return s
end

local function plainText(text)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "  "):gsub("||", "|")
    return text
end
local function fontSize(fs)
    if fs._fontSize then return fs._fontSize end
    local object = fs._fontObject
    return object and object._fontSize or 12
end
local function textWidth(fs)
    local widest = 0
    for line in (plainText(fs._text) .. "\n"):gmatch("(.-)\n") do
        local _, count = line:gsub("[^\128-\191]", "")
        if count > widest then widest = count end
    end
    return widest * fontSize(fs) * 0.55
end
local function textLines(fs, bounded)
    local lines = 0
    for line in (plainText(fs._text) .. "\n"):gmatch("(.-)\n") do
        local _, count = line:gsub("[^\128-\191]", "")
        local width = count * fontSize(fs) * 0.55
        if fs._wrap and bounded and bounded > 0 then lines = lines + math.max(1, math.ceil(width / bounded)) else lines = lines + 1 end
    end
    return lines
end

local resolve
local function anchoredBox(o, stack)
    local es = effScale(o)
    local L, R, CX, T, B, CY
    for _, p in ipairs(o._points) do
        local rel = p.rel
        if p.toParent then rel = o._parent or false end
        local tl, tb, tw, th
        if rel then
            tl, tb, tw, th = resolve(rel, stack)
            if not tl then return nil end
        else
            tl, tb = 0, 0
            tw, th = screenSize()
        end
        local f, pf = POINTS[p.relPoint], POINTS[p.point]
        local x, y = tl + tw * f[1] + p.x * es, tb + th * f[2] + p.y * es
        if pf[1] == 0 then L = x elseif pf[1] == 1 then R = x else CX = x end
        if pf[2] == 0 then B = y elseif pf[2] == 1 then T = y else CY = y end
    end
    return es, L, R, CX, T, B, CY
end

-- Returns left, bottom, width, height in screen units, or nil while the region has no anchors.
resolve = function(o, stack)
    if rawget(o, "_screen") then
        local w, h = screenSize()
        return 0, 0, w, h
    end
    -- A scroll child is placed by its scroll frame.
    local owner = rawget(o, "_scrollOwner")
    if owner and #o._points == 0 then
        local l, b, _, h = resolve(owner, stack)
        if not l then return nil end
        local es = effScale(o)
        local w, height = (o._w or 0) * es, (o._h or 0) * es
        return l, b + h + (owner._scroll or 0) * effScale(owner) - height, w, height
    end
    if #o._points == 0 then return nil end
    stack = stack or {}
    if stack[o] then error("anchor loop through " .. describe(o), 0) end
    stack[o] = true
    local es, L, R, CX, T, B, CY = anchoredBox(o, stack)
    stack[o] = nil
    if not es then return nil end
    local w, h = o._w and o._w * es, o._h and o._h * es
    if L and R then w = R - L end
    if T and B then h = T - B end
    if o._kind == "FontString" then
        if not w then w = textWidth(o) * es end
        if not h then h = textLines(o, w / es) * fontSize(o) * 1.25 * es end
    end
    w, h = w or 0, h or 0
    if w < -0.01 or h < -0.01 then error(("negative size %.1f x %.1f for %s"):format(w, h, describe(o)), 0) end
    local left = L or (R and R - w) or (CX and CX - w / 2)
    local bottom = B or (T and T - h) or (CY and CY - h / 2)
    if not left or not bottom then return nil end
    if rawget(o, "_clamped") then
        local sw, sh = screenSize()
        if w <= sw then left = math.max(0, math.min(sw - w, left)) end
        if h <= sh then bottom = math.max(0, math.min(sh - h, bottom)) end
    end
    return left, bottom, w, h
end

local function visible(o)
    while o do
        if not o._shown then return false end
        o = o._parent
    end
    return true
end
local function run(o, script, ...)
    local fn = o._scripts and o._scripts[script]
    if fn then fn(o, ...) end
end
local function strataOf(o)
    while o do
        if o._strata then return o._strata end
        o = o._parent
    end
    return "MEDIUM"
end
local function levelOf(o)
    if o._level then return o._level end
    if o._parent then return levelOf(o._parent) + 1 end
    return 0
end

-- The frame that would get the mouse at a point, plus a second frame when two
-- unrelated frames tie for it (same strata and level), which the game resolves at random.
-- What a scroll frame scrolled out of view gets no mouse.
local function scrolledAway(f, x, y)
    while f do
        local owner = rawget(f, "_scrollOwner")
        if owner then
            local l, b, w, h = resolve(owner)
            if not l or x < l or x >= l + w or y < b or y >= b + h then return true end
        end
        f = f._parent
    end
    return false
end
function FrameAt(x, y)
    local best, bestStrata, bestLevel, tie
    for _, f in ipairs(allFrames) do
        if f._mouse and visible(f) and not scrolledAway(f, x, y) then
            local l, b, w, h = resolve(f)
            if l and x >= l and x < l + w and y >= b and y < b + h then
                local s, lv = STRATA[strataOf(f)], levelOf(f)
                if not best or s > bestStrata or (s == bestStrata and lv > bestLevel) then
                    best, bestStrata, bestLevel, tie = f, s, lv, nil
                elseif s == bestStrata and lv == bestLevel then
                    tie = f
                end
            end
        end
    end
    return best, tie
end

local function setHover(target)
    local old = Mouse.over
    if old == target then return end
    Mouse.over = target
    -- A disabled button gets neither, unless it asked for them.
    if old and (not old._disabled or old._motionOff) then run(old, "OnLeave", true) end
    if target and Mouse.over == target and (not target._disabled or target._motionOff) then run(target, "OnEnter", true) end
end

-- Children first, then the frame itself, as the client does. A hidden edit box loses the keyboard after its OnHide.
local focused
local function notify(o, script)
    for _, c in ipairs({ unpack(o._children) }) do
        if c._shown then notify(c, script) end
    end
    run(o, script)
    if script == "OnHide" and focused == o then
        focused = nil
        run(o, "OnEditFocusLost")
    end
end
local function setShown(o, shown)
    shown = shown and true or false
    if o._shown == shown then return end
    local parentVisible = not o._parent or visible(o._parent)
    o._shown = shown
    if parentVisible and rawget(o, "_children") then
        notify(o, shown and "OnShow" or "OnHide")
        -- A hovered frame that disappears gets OnLeave, as in the game.
        if not shown and Mouse.over and not visible(Mouse.over) then setHover(nil) end
    end
end

-- Classes ---------------------------------------------------------------------
local metas = {}
local function class(kind, parent)
    local c = setmetatable({}, { __index = parent })
    metas[kind] = { __index = function(_, k)
        local m = c[k]
        if m ~= nil then return m end
        if k == "SetMotionScriptsWhileDisabled" then return nil end -- buttons only; the kit asks first
        if type(k) == "string" and k:match("^%u") then error("unknown " .. kind .. " method '" .. k .. "'", 2) end
    end }
    return c
end
local function self_(o, kind)
    if not isObj(o) then error("method called without its object (use ':')", 3) end
    if kind and o._kind ~= kind then error("expected a " .. kind .. ", got " .. describe(o), 3) end
end

local Region = class("Region")
function Region:SetPoint(point, a, b, c, d)
    self_(self)
    if not POINTS[point] then error("SetPoint: bad point " .. tostring(point), 2) end
    local p = { point = point, relPoint = point, x = 0, y = 0 }
    if type(a) == "number" then
        if c ~= nil or d ~= nil then error("SetPoint: too many arguments after the offsets", 2) end
        p.toParent, p.x, p.y = true, a, b
    elseif a == nil and b == nil and c == nil and d == nil then
        p.toParent = true
    else
        if type(a) == "string" then
            p.rel = _G[a]
            if not isObj(p.rel) then error("SetPoint: no frame named " .. a, 2) end
        elseif a == nil then
            p.rel = false
        elseif isObj(a) and a._kind ~= "Font" then
            p.rel = a
        else
            error("SetPoint: bad relative region " .. tostring(a), 2)
        end
        if type(b) == "string" then
            if not POINTS[b] then error("SetPoint: bad relative point " .. b, 2) end
            p.relPoint, p.x, p.y = b, c or 0, d or 0
        elseif type(b) == "number" then
            if d ~= nil then error("SetPoint: too many arguments", 2) end
            p.x, p.y = b, c
        elseif b ~= nil then
            error("SetPoint: bad relative point " .. tostring(b), 2)
        end
    end
    num(p.x, "SetPoint x"); num(p.y, "SetPoint y")
    if p.rel == self then error("SetPoint: a region cannot be anchored to itself", 2) end
    for i, old in ipairs(self._points) do
        if old.point == point then self._points[i] = p; return end
    end
    self._points[#self._points + 1] = p
end
function Region:ClearAllPoints() self_(self); self._points = {} end
function Region:SetAllPoints(rel)
    self_(self)
    if rel ~= nil and not isObj(rel) then error("SetAllPoints: bad region " .. tostring(rel), 2) end
    if rel == self then error("SetAllPoints: a region cannot fill itself", 2) end
    self._points = {
        { point = "TOPLEFT", relPoint = "TOPLEFT", x = 0, y = 0, rel = rel, toParent = rel == nil },
        { point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = 0, y = 0, rel = rel, toParent = rel == nil },
    }
end
function Region:GetNumPoints() self_(self); return #self._points end
function Region:GetPoint(i)
    self_(self)
    local p = self._points[i or 1]
    if not p then return nil end
    local rel = p.rel
    if p.toParent then rel = self._parent end
    return p.point, rel or nil, p.relPoint, p.x, p.y
end
function Region:SetSize(w, h)
    self_(self); num(w, "SetSize width"); num(h, "SetSize height")
    if w < 0 or h < 0 then error("SetSize: negative size", 2) end
    self._w, self._h = w, h
end
function Region:SetWidth(w)
    self_(self); num(w, "SetWidth")
    if w < 0 then error("SetWidth: negative width " .. w, 2) end
    if w == 0 and self._kind == "FontString" then w = nil end -- 0 means: as wide as the text
    self._w = w
end
function Region:SetHeight(h)
    self_(self); num(h, "SetHeight")
    if h < 0 then error("SetHeight: negative height " .. h, 2) end
    self._h = h
end
local function box(o)
    local l, b, w, h = resolve(o)
    if not l then return nil end
    local es = effScale(o)
    return l / es, b / es, w / es, h / es
end
function Region:GetWidth()
    self_(self)
    local _, _, w = box(self)
    if w then return w end
    if self._kind == "FontString" and not self._w then return textWidth(self) end
    return self._w or 0
end
function Region:GetHeight()
    self_(self)
    local _, _, _, h = box(self)
    if h then return h end
    if self._kind == "FontString" and not self._h then return textLines(self, self._w) * fontSize(self) * 1.25 end
    return self._h or 0
end
function Region:GetSize() return self:GetWidth(), self:GetHeight() end
function Region:GetLeft() self_(self); local l = box(self); return l end
function Region:GetBottom() self_(self); local _, b = box(self); return b end
function Region:GetRight() self_(self); local l, _, w = box(self); return l and l + w end
function Region:GetTop() self_(self); local l, b, _, h = box(self); return l and b + h end
function Region:GetCenter()
    self_(self)
    local l, b, w, h = box(self)
    if not l then return nil end
    return l + w / 2, b + h / 2
end
function Region:Show() self_(self); setShown(self, true) end
function Region:Hide() self_(self); setShown(self, false) end
function Region:SetShown(shown)
    self_(self)
    if type(shown) ~= "boolean" then error("SetShown needs true or false, got " .. tostring(shown), 2) end
    setShown(self, shown)
end
function Region:IsShown() self_(self); return self._shown end
function Region:IsVisible() self_(self); return visible(self) end
function Region:SetAlpha(a) self_(self); unit(a, "SetAlpha"); self._alpha = a end
function Region:GetAlpha() self_(self); return self._alpha or 1 end
function Region:GetParent() self_(self); return self._parent end
function Region:GetName() self_(self); return self._name end
function Region:GetObjectType() self_(self); return self._kind end
function Region:IsMouseOver()
    self_(self)
    if not visible(self) then return false end
    local l, b, w, h = resolve(self)
    return l ~= nil and Mouse.x >= l and Mouse.x < l + w and Mouse.y >= b and Mouse.y < b + h
end
-- True only for the frame that has the mouse: not for one under a dialog.
function Region:IsMouseMotionFocus() self_(self); return Mouse.over == self end

local function newObj(kind, parent)
    local o = { _kind = kind, _parent = parent, _shown = true, _points = {} }
    return setmetatable(o, metas[kind])
end

-- Textures
local Texture = class("Texture", Region)
function Texture:SetTexture(path)
    self_(self, "Texture")
    if path ~= nil then checkMedia(path) end
    self._texture = path
end
function Texture:GetTexture() self_(self, "Texture"); return self._texture end
function Texture:SetColorTexture(r, g, b, a)
    self_(self, "Texture"); color(r, g, b, a, "SetColorTexture")
    self._texture, self._fill, self._vertex = "color", { r, g, b, a or 1 }, nil
end
function Texture:SetVertexColor(r, g, b, a) self_(self, "Texture"); color(r, g, b, a, "SetVertexColor"); self._vertex = { r, g, b, a or 1 } end
function Texture:GetVertexColor() self_(self, "Texture"); return unpack(self._vertex or { 1, 1, 1, 1 }) end
function Texture:SetTexCoord(...)
    self_(self, "Texture")
    local n = select("#", ...)
    if n ~= 4 and n ~= 8 then error("SetTexCoord takes 4 or 8 numbers, got " .. n, 2) end
    for i = 1, n do unit((select(i, ...)), "SetTexCoord") end
    self._coords = { ... }
end
function Texture:SetRotation(radians) self_(self, "Texture"); num(radians, "SetRotation"); self._rotation = radians end
function Texture:SetGradient(orientation, from, to)
    self_(self, "Texture")
    if orientation ~= "VERTICAL" and orientation ~= "HORIZONTAL" then error("SetGradient: bad orientation " .. tostring(orientation), 2) end
    if type(from) ~= "table" or not from.isColor or type(to) ~= "table" or not to.isColor then
        error("SetGradient needs two colors made with CreateColor", 2)
    end
    self._gradient = { from, to }
end
function Texture:SetTextureSliceMargins(l, r, t, b)
    self_(self, "Texture"); num(l, "slice margin"); num(r, "slice margin"); num(t, "slice margin"); num(b, "slice margin")
end
function Texture:SetTextureSliceMode(mode) self_(self, "Texture"); num(mode, "slice mode") end
function Texture:SetDrawLayer(layer, sublevel)
    self_(self, "Texture")
    if not LAYERS[layer] then error("bad draw layer " .. tostring(layer), 2) end
    if sublevel ~= nil then num(sublevel, "draw sublevel") end
end

-- Fonts and font strings
local Font = class("Font")
function Font:SetFont(path, size, flags)
    self_(self)
    checkMedia(path, true)
    num(size, "SetFont size")
    if size <= 0 then error("SetFont: size must be positive", 2) end
    if flags ~= nil and type(flags) ~= "string" then error("SetFont: flags must be a string", 2) end
    self._fontFile, self._fontSize = path, size
    return true
end
function Font:GetFont() self_(self); return self._fontFile, self._fontSize, "" end
function Font:SetTextColor(r, g, b, a) self_(self); color(r, g, b, a, "SetTextColor"); self._color = { r, g, b, a or 1 } end
function Font:GetName() self_(self); return self._name end
function Font:SetJustifyH(j)
    self_(self)
    if j ~= "LEFT" and j ~= "CENTER" and j ~= "RIGHT" then error("SetJustifyH: bad value " .. tostring(j), 2) end
    self._justifyH = j
end
function CreateFont(name)
    if type(name) ~= "string" or name == "" then error("CreateFont needs a name", 2) end
    local font = setmetatable({ _kind = "Font", _name = name }, metas.Font)
    _G[name] = font
    if booted then NAMED_OBJECTS[name] = "Font" end
    return font
end
local function gameFont(name, size)
    local font = CreateFont(name)
    font._fontFile, font._fontSize = "Fonts\\FRIZQT__.TTF", size
end
gameFont("GameFontHighlightSmall", 10)
gameFont("GameFontHighlight", 12)
gameFont("GameFontHighlightLarge", 16)
gameFont("GameFontNormal", 12)
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

local FontString = class("FontString", Region)
function FontString:SetFontObject(font)
    self_(self, "FontString")
    if type(font) == "string" then font = _G[font] end
    if not isObj(font) or font._kind ~= "Font" then error("SetFontObject needs a font object", 2) end
    if not font._fontFile then error("SetFontObject: font object " .. tostring(font._name) .. " has no font set", 2) end
    self._fontObject, self._fontSize = font, nil
    -- Assume the worst the game could do: the font object's color and alignment replace the
    -- string's own, so code that forgets to set them again shows up here.
    self._justifyH = font._justifyH or "CENTER"
    if font._color then self._color = { unpack(font._color) } end
end
function FontString:GetFontObject() self_(self, "FontString"); return self._fontObject end
FontString.SetFont = Font.SetFont
function FontString:GetFont()
    self_(self, "FontString")
    local object = self._fontObject
    return self._fontFile or (object and object._fontFile), fontSize(self), ""
end
function FontString:SetText(text)
    self_(self, "FontString")
    if text ~= nil and type(text) ~= "string" and type(text) ~= "number" and not rawequal(text, SECRET) then
        error("SetText got a " .. type(text), 2)
    end
    if not self._fontObject and not self._fontFile then error("SetText before a font was set", 2) end
    self._text = text ~= nil and tostring(text) or nil
end
function FontString:GetText() self_(self, "FontString"); return self._text end
function FontString:SetTextColor(r, g, b, a) self_(self, "FontString"); color(r, g, b, a, "SetTextColor"); self._color = { r, g, b, a or 1 } end
function FontString:GetTextColor() self_(self, "FontString"); return unpack(self._color or { 1, 1, 1, 1 }) end
function FontString:SetJustifyH(j)
    self_(self, "FontString")
    if j ~= "LEFT" and j ~= "CENTER" and j ~= "RIGHT" then error("SetJustifyH: bad value " .. tostring(j), 2) end
    self._justifyH = j
end
function FontString:GetJustifyH() self_(self, "FontString"); return self._justifyH or "CENTER" end
function FontString:SetJustifyV(j)
    self_(self, "FontString")
    if j ~= "TOP" and j ~= "MIDDLE" and j ~= "BOTTOM" then error("SetJustifyV: bad value " .. tostring(j), 2) end
end
function FontString:SetWordWrap(wrap)
    self_(self, "FontString")
    if type(wrap) ~= "boolean" then error("SetWordWrap needs true or false", 2) end
    self._wrap = wrap
end
function FontString:GetUnboundedStringWidth() self_(self, "FontString"); return textWidth(self) end
local function boundedWidth(fs)
    if fs._w then return fs._w end
    local left, right
    for _, p in ipairs(fs._points) do
        if POINTS[p.point][1] == 0 then left = true elseif POINTS[p.point][1] == 1 then right = true end
    end
    if left and right then
        local _, _, w = box(fs)
        return w
    end
end
function FontString:GetStringWidth()
    self_(self, "FontString")
    -- As in the game: the length on one line, also when the text wraps.
    local bounded = not self._wrap and boundedWidth(self)
    return bounded and math.min(bounded, textWidth(self)) or textWidth(self)
end
function FontString:GetStringHeight()
    self_(self, "FontString")
    return textLines(self, boundedWidth(self)) * fontSize(self) * 1.25
end
-- True when the text is cut off with "..." because it does not fit its width.
function FontString:IsTruncated()
    self_(self, "FontString")
    local bounded = boundedWidth(self)
    return not self._wrap and bounded ~= nil and textWidth(self) > bounded + 0.01
end
function FontString:SetDrawLayer(layer, sublevel)
    self_(self, "FontString")
    if not LAYERS[layer] then error("bad draw layer " .. tostring(layer), 2) end
    if sublevel ~= nil then num(sublevel, "draw sublevel") end
end

-- Frames
local Frame = class("Frame", Region)
function Frame:CreateTexture(name, layer, template, sublevel)
    self_(self)
    if name ~= nil then error("CreateTexture: give textures no global name", 2) end
    if layer ~= nil and not LAYERS[layer] then error("CreateTexture: bad layer " .. tostring(layer), 2) end
    if template ~= nil then error("CreateTexture: no templates in this addon", 2) end
    if sublevel ~= nil then
        num(sublevel, "CreateTexture sublevel")
        if sublevel < -8 or sublevel > 7 then error("CreateTexture: sublevel out of range", 2) end
    end
    local t = newObj("Texture", self)
    t._layer, t._sublevel = layer or "ARTWORK", sublevel or 0
    self._regions[#self._regions + 1] = t
    return t
end
function Frame:CreateFontString(name, layer, template)
    self_(self)
    if name ~= nil then error("CreateFontString: give font strings no global name", 2) end
    if layer ~= nil and not LAYERS[layer] then error("CreateFontString: bad layer " .. tostring(layer), 2) end
    local fs = newObj("FontString", self)
    fs._layer, fs._sublevel = layer or "ARTWORK", 0
    fs._wrap = true
    if template ~= nil then fs:SetFontObject(template) end
    self._regions[#self._regions + 1] = fs
    return fs
end
local function checkScript(self, name, fn, allowNil)
    self_(self)
    if not (SCRIPTS[self._kind] or FRAME_SCRIPTS)[name] then error(self._kind .. " has no script " .. tostring(name), 3) end
    if not (type(fn) == "function" or (allowNil and fn == nil)) then error("script handler must be a function", 3) end
end
function Frame:SetScript(name, fn) checkScript(self, name, fn, true); self._scripts[name] = fn end
function Frame:GetScript(name) checkScript(self, name, nil, true); return self._scripts[name] end
function Frame:HookScript(name, fn)
    checkScript(self, name, fn)
    local old = self._scripts[name]
    self._scripts[name] = old and function(...) old(...); fn(...) end or fn
end
function Frame:RegisterEvent(e)
    self_(self)
    if type(e) ~= "string" or e == "BOGUS_EVENT" then error("unknown event") end
    for _, f in ipairs(registered[e] or {}) do if f == self then return end end
    registered[e] = registered[e] or {}; table.insert(registered[e], self)
end
function Frame:UnregisterEvent(e)
    self_(self)
    for i, f in ipairs(registered[e] or {}) do
        if f == self then table.remove(registered[e], i); return end
    end
end
function Frame:SetFrameStrata(strata)
    self_(self)
    if not STRATA[strata] then error("bad frame strata " .. tostring(strata), 2) end
    self._strata = strata
end
function Frame:GetFrameStrata() self_(self); return strataOf(self) end
function Frame:SetFrameLevel(level)
    self_(self); num(level, "SetFrameLevel")
    if level < 0 or level ~= math.floor(level) then error("bad frame level " .. level, 2) end
    self._level = level
end
function Frame:GetFrameLevel() self_(self); return levelOf(self) end
function Frame:SetToplevel(on) self_(self); flag(on, "SetToplevel") end
function Frame:Raise() self_(self) end
function Frame:SetMovable(on) self_(self); flag(on, "SetMovable"); self._movable = on end
function Frame:SetClampedToScreen(on) self_(self); flag(on, "SetClampedToScreen"); self._clamped = on end
function Frame:SetClipsChildren(on) self_(self); flag(on, "SetClipsChildren") end
function Frame:EnableMouse(on)
    self_(self)
    if type(on) ~= "boolean" then error("EnableMouse needs true or false", 2) end
    self._mouse = on
end
function Frame:IsMouseEnabled() self_(self); return self._mouse and true or false end
function Frame:EnableMouseWheel(on)
    self_(self)
    if type(on) ~= "boolean" then error("EnableMouseWheel needs true or false", 2) end
    self._wheel = on
end
function Frame:RegisterForDrag(...)
    self_(self)
    self._drag = {}
    for i = 1, select("#", ...) do
        local b = select(i, ...)
        if not MOUSE_BUTTONS[b] then error("RegisterForDrag: bad button " .. tostring(b), 2) end
        self._drag[b] = true
    end
end
function Frame:SetScale(scale)
    self_(self); num(scale, "SetScale")
    if scale <= 0 then error("SetScale: scale must be above 0, got " .. scale, 2) end
    self._scale = scale
end
function Frame:GetScale() self_(self); return self._scale or 1 end
function Frame:GetEffectiveScale() self_(self); return effScale(self) end
function Frame:SetParent(parent)
    self_(self)
    if parent ~= nil and not isFrame(parent) then error("SetParent needs a frame", 2) end
    if parent == self._parent then return end
    -- A visible frame is hidden first and shown again under the new parent, with both scripts.
    local wasVisible = visible(self)
    if wasVisible then
        notify(self, "OnHide")
        local over = Mouse.over
        while over and over ~= self do over = over._parent end
        if over then setHover(nil) end
    end
    if self._parent then
        for i, c in ipairs(self._parent._children) do
            if c == self then table.remove(self._parent._children, i); break end
        end
    end
    self._parent = parent
    if parent then parent._children[#parent._children + 1] = self end
    self._strata, self._level = nil, nil -- the new parent's strata, one level above it
    if wasVisible and visible(self) then notify(self, "OnShow") end
end
local function placeMoving()
    local f = moving.frame
    local es = effScale(f)
    f._points = { { point = "TOPLEFT", relPoint = "BOTTOMLEFT", rel = false,
        x = (Mouse.x - moving.dx) / es, y = (Mouse.y - moving.dy) / es } }
end
function Frame:StartMoving()
    self_(self)
    if not self._movable then error("StartMoving on a frame that is not movable", 2) end
    local l, b, _, h = resolve(self)
    if not l then error("StartMoving on a frame with no position", 2) end
    moving = { frame = self, dx = Mouse.x - l, dy = Mouse.y - (b + h) }
end
function Frame:StopMovingOrSizing()
    self_(self)
    if moving and moving.frame == self then
        placeMoving()
        -- The game leaves the frame where clamping put it.
        local l, b, _, h = resolve(self)
        local es = effScale(self)
        self._points[1].x, self._points[1].y = l / es, (b + h) / es
        moving = nil
    end
end

local function newFrame(kind, name, parent)
    local f = newObj(kind, parent)
    f._children, f._regions, f._scripts = {}, {}, {}
    f._name = name
    if parent then parent._children[#parent._children + 1] = f end
    allFrames[#allFrames + 1] = f
    if not booted then bootFrames[#bootFrames + 1] = f end
    if name then
        _G[name] = f
        if booted then NAMED_OBJECTS[name] = kind end
    end
    return f
end

local Button = class("Button", Frame)
function Button:RegisterForClicks(...)
    self_(self, "Button")
    self._clicks = {}
    for i = 1, select("#", ...) do
        local c = select(i, ...)
        if not CLICKS[c] then error("RegisterForClicks: bad click type " .. tostring(c), 2) end
        self._clicks[c] = true
    end
end
local function setEnabled(self, on)
    on = on and true or false
    if (not self._disabled) == on then return end
    self._disabled = not on
    run(self, on and "OnEnable" or "OnDisable")
end
function Button:SetEnabled(on)
    self_(self)
    if type(on) ~= "boolean" then error("SetEnabled needs true or false, got " .. tostring(on), 2) end
    setEnabled(self, on)
end
function Button:Enable() self_(self); setEnabled(self, true) end
function Button:Disable() self_(self); setEnabled(self, false) end
function Button:IsEnabled() self_(self); return not self._disabled end
function Button:SetMotionScriptsWhileDisabled(on)
    self_(self)
    if type(on) ~= "boolean" then error("SetMotionScriptsWhileDisabled needs true or false", 2) end
    self._motionOff = on
end
function Button:SetHighlightTexture(texture, blend)
    self_(self, "Button")
    if isObj(texture) then
        if texture._kind ~= "Texture" then error("SetHighlightTexture needs a texture", 2) end
    else
        checkMedia(texture)
    end
    if blend ~= nil and blend ~= "ADD" and blend ~= "BLEND" then error("SetHighlightTexture: bad blend mode", 2) end
end

local Slider = class("Slider", Frame)
function Slider:SetOrientation(o)
    self_(self, "Slider")
    if o ~= "HORIZONTAL" and o ~= "VERTICAL" then error("SetOrientation: bad value " .. tostring(o), 2) end
end
function Slider:SetMinMaxValues(lo, hi)
    self_(self, "Slider"); num(lo, "slider minimum"); num(hi, "slider maximum")
    if lo > hi then error("SetMinMaxValues: minimum above maximum", 2) end
    self._min, self._max = lo, hi
end
function Slider:GetMinMaxValues() self_(self, "Slider"); return self._min, self._max end
function Slider:SetValueStep(step) self_(self, "Slider"); num(step, "slider step"); self._step = step end
function Slider:SetObeyStepOnDrag(on) self_(self, "Slider"); flag(on, "SetObeyStepOnDrag") end
function Slider:SetThumbTexture(texture)
    self_(self, "Slider")
    if not isObj(texture) or texture._kind ~= "Texture" then checkMedia(texture) end
end
local function slide(self, value, user)
    if not self._min then error("slider value set before its range", 3) end
    value = math.max(self._min, math.min(self._max, value))
    if value == self._value then return end
    self._value = value
    run(self, "OnValueChanged", value, user)
end
function Slider:SetValue(value) self_(self, "Slider"); num(value, "slider value"); slide(self, value, false) end
function Slider:GetValue() self_(self, "Slider"); return self._value or self._min or 0 end
Slider.SetEnabled, Slider.Enable, Slider.Disable, Slider.IsEnabled = Button.SetEnabled, Button.Enable, Button.Disable, Button.IsEnabled

local Tooltip = class("GameTooltip", Frame)
function Tooltip:SetOwner(owner, anchor, x, y)
    self_(self)
    if not isFrame(owner) then error("GameTooltip:SetOwner needs a frame", 2) end
    if anchor ~= nil and not TOOLTIP_ANCHORS[anchor] then error("GameTooltip:SetOwner: bad anchor " .. tostring(anchor), 2) end
    if x ~= nil then num(x, "tooltip x") end
    if y ~= nil then num(y, "tooltip y") end
    self._owner, self.lines = owner, {}
end
function Tooltip:GetOwner() self_(self); return self._owner end
function Tooltip:ClearLines() self_(self); self.lines = {} end
local function tipText(v, what)
    if type(v) ~= "string" and type(v) ~= "number" then error(what .. " text must be a string, got " .. type(v), 3) end
    return tostring(v)
end
function Tooltip:AddLine(text, r, g, b, wrap)
    self_(self)
    text = tipText(text, "AddLine")
    if r ~= nil or g ~= nil or b ~= nil then color(r, g, b, nil, "AddLine") end
    flag(wrap, "AddLine wrap")
    self.lines[#self.lines + 1] = { left = text }
end
function Tooltip:AddDoubleLine(left, right, lr, lg, lb, rr, rg, rb)
    self_(self)
    left, right = tipText(left, "AddDoubleLine"), tipText(right, "AddDoubleLine")
    if lr ~= nil or lg ~= nil or lb ~= nil then color(lr, lg, lb, nil, "AddDoubleLine left") end
    if rr ~= nil or rg ~= nil or rb ~= nil then color(rr, rg, rb, nil, "AddDoubleLine right") end
    self.lines[#self.lines + 1] = { left = left, right = right }
end
function Tooltip:Show()
    self_(self)
    if not self._owner then error("GameTooltip:Show before SetOwner", 2) end
    setShown(self, true)
end
function Tooltip:Hide() self_(self); self._owner = nil; setShown(self, false) end

-- Edit boxes: text, focus and the scripts the kit uses. Only one box has the focus at a time.
local EditBox = class("EditBox", Frame)
function EditBox:SetAutoFocus(on) self_(self, "EditBox"); flag(on, "SetAutoFocus") end
EditBox.SetFontObject = function(self, font)
    self_(self, "EditBox")
    if type(font) == "string" then font = _G[font] end
    if not isObj(font) or font._kind ~= "Font" then error("SetFontObject needs a font object", 2) end
    if not font._fontFile then error("SetFontObject: font object has no font set", 2) end
    self._fontObject = font
end
function EditBox:SetTextColor(r, g, b, a) self_(self, "EditBox"); color(r, g, b, a, "SetTextColor"); self._color = { r, g, b, a or 1 } end
function EditBox:GetTextColor() self_(self, "EditBox"); return unpack(self._color or { 1, 1, 1, 1 }) end
function EditBox:SetJustifyH(j)
    self_(self, "EditBox")
    if j ~= "LEFT" and j ~= "CENTER" and j ~= "RIGHT" then error("SetJustifyH: bad value " .. tostring(j), 2) end
end
function EditBox:SetTextInsets(l, r, t, b)
    self_(self, "EditBox"); num(l, "inset"); num(r, "inset"); num(t, "inset"); num(b, "inset")
end
function EditBox:SetMaxLetters(n) self_(self, "EditBox"); num(n, "SetMaxLetters") end
function EditBox:SetText(text)
    self_(self, "EditBox")
    if type(text) ~= "string" and type(text) ~= "number" then error("EditBox:SetText got a " .. type(text), 2) end
    if not self._fontObject then error("EditBox:SetText before a font was set", 2) end
    self._text = tostring(text)
    run(self, "OnTextChanged", false)
end
function EditBox:GetText() self_(self, "EditBox"); return self._text or "" end
function EditBox:HasFocus() self_(self, "EditBox"); return focused == self end
function EditBox:SetFocus()
    self_(self, "EditBox")
    if focused == self then return end
    local old = focused
    focused = self
    if old then run(old, "OnEditFocusLost") end
    run(self, "OnEditFocusGained")
end
function EditBox:ClearFocus()
    self_(self, "EditBox")
    if focused ~= self then return end
    focused = nil
    run(self, "OnEditFocusLost")
end
function EditBox:HighlightText() self_(self, "EditBox") end
function GetCurrentKeyBoardFocus() return focused end
function EditBox:SetCursorPosition(n) self_(self, "EditBox"); num(n, "SetCursorPosition") end
-- Typing: as the player would, with OnTextChanged's userInput flag set.
function SimType(box, text)
    if focused ~= box then box:SetFocus() end
    box._text = text
    run(box, "OnTextChanged", true)
end
function SimEnter(box) run(box, "OnEnterPressed") end

-- Scroll frames: one scroll child, a vertical offset clamped to the range.
local ScrollFrame = class("ScrollFrame", Frame)
function ScrollFrame:SetScrollChild(child)
    self_(self, "ScrollFrame")
    if not isFrame(child) then error("SetScrollChild needs a frame", 2) end
    child._scrollOwner = self
    self._child = child
end
function ScrollFrame:UpdateScrollChildRect() self_(self, "ScrollFrame") end
function ScrollFrame:GetScrollChild() self_(self, "ScrollFrame"); return self._child end
function ScrollFrame:GetVerticalScrollRange()
    self_(self, "ScrollFrame")
    local child = self._child
    local childHeight = child and (child._h or 0) or 0
    return math.max(0, childHeight - self:GetHeight())
end
function ScrollFrame:SetVerticalScroll(offset)
    self_(self, "ScrollFrame"); num(offset, "SetVerticalScroll")
    if offset < -0.01 or offset > self:GetVerticalScrollRange() + 0.01 then error("SetVerticalScroll out of range: " .. offset, 2) end
    self._scroll = offset
end
function ScrollFrame:GetVerticalScroll() self_(self, "ScrollFrame"); return self._scroll or 0 end

-- Scrolling message frames: the chat preview.
SCRIPTS.ScrollingMessageFrame = FRAME_SCRIPTS
local Messages = class("ScrollingMessageFrame", Frame)
Messages.SetFont, Messages.GetFont = Font.SetFont, Font.GetFont
Messages.SetJustifyH = Font.SetJustifyH
function Messages:SetFading(on) self_(self); flag(on, "SetFading") end
function Messages:SetMaxLines(n) self_(self); num(n, "SetMaxLines") end
function Messages:SetShadowOffset(x, y) self_(self); num(x, "shadow x"); num(y, "shadow y") end
function Messages:SetShadowColor(r, g, b, a) self_(self); color(r, g, b, a, "SetShadowColor") end
function Messages:SetHyperlinksEnabled(on) self_(self); flag(on, "SetHyperlinksEnabled") end
function Messages:Clear() self_(self); self._lines = {} end
function Messages:AddMessage(text, r, g, b)
    self_(self)
    if type(text) ~= "string" then error("AddMessage got a " .. type(text), 2) end
    if not self._fontFile then error("AddMessage before a font was set", 2) end
    color(r, g, b, nil, "AddMessage")
    self._lines = self._lines or {}
    self._lines[#self._lines + 1] = text
end
function Messages:GetNumMessages() self_(self); return #(self._lines or {}) end

PixelUtil = {
    SetWidth = function(region, w) region:SetWidth(w) end,
    SetHeight = function(region, h) region:SetHeight(h) end,
}
LOCALE = "enUS"
function GetLocale() return LOCALE end

local KINDS = { Frame = true, Button = true, Slider = true, EditBox = true, ScrollFrame = true, ScrollingMessageFrame = true }
function CreateFrame(kind, name, parent, template)
    if not KINDS[kind] then error("CreateFrame: this mock has no " .. tostring(kind) .. " (add it to the whitelist if the game does)", 2) end
    if name ~= nil and (type(name) ~= "string" or name == "") then error("CreateFrame: bad name", 2) end
    if parent ~= nil and not isFrame(parent) then error("CreateFrame: parent must be a frame, got " .. tostring(parent), 2) end
    if template ~= nil then error("CreateFrame: no templates in this addon (got " .. tostring(template) .. ")", 2) end
    local f = newFrame(kind, name, parent)
    if kind == "Button" then
        f._mouse, f._clicks = true, { LeftButtonUp = true }
    elseif kind == "Slider" or kind == "EditBox" then
        f._mouse = true -- released versions drag sliders and click boxes without asking for the mouse
    end
    return f
end
function Fire(event, ...)
    for _, f in ipairs({ unpack(registered[event] or {}) }) do
        local h = f._scripts.OnEvent
        if h then h(f, event, ...) end
    end
end

UIParent = newFrame("Frame", "UIParent")
UIParent._screen = true
Minimap = newFrame("Frame", "Minimap", UIParent)
Minimap:SetSize(140, 140)
Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -30, -30)
GameTooltip = newFrame("GameTooltip", "GameTooltip", UIParent)
GameTooltip._shown, GameTooltip._strata, GameTooltip.lines = false, "TOOLTIP", {}
SettingsPanel = newFrame("Frame", "SettingsPanel", UIParent)
SettingsPanel._shown = false
function HideUIPanel(frame) frame:Hide() end
Settings = {
    RegisterCanvasLayoutCategory = function(frame, name)
        if not isFrame(frame) or type(name) ~= "string" then error("RegisterCanvasLayoutCategory(frame, name)", 2) end
        return { frame = frame, name = name }
    end,
    RegisterAddOnCategory = function(category)
        if type(category) ~= "table" or not category.frame then error("RegisterAddOnCategory needs a category", 2) end
        SETTINGS_CATEGORIES[#SETTINGS_CATEGORIES + 1] = category
    end,
}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m)
    assert(type(m) == "string", "chat message must be a string")
    CHAT_LOG[#CHAT_LOG + 1] = m
    print("[chat] " .. m)
end }
UISpecialFrames, SlashCmdList, StaticPopupDialogs = {}, {}, {}
function StaticPopup_Show(name, a, b, data) LAST_POPUP = { name = name, data = data } end
YES, NO = "Yes", "No"
RAID_CLASS_COLORS = { MAGE = { colorStr = "ff3fc7eb" }, WARRIOR = { colorStr = "ffc69b6d" }, DRUID = { colorStr = "ffff7c0a" } }
function GetCursorPosition() return Mouse.x, Mouse.y end
function GetPhysicalScreenSize() return SCREEN.w, SCREEN.h end
function IsMouseButtonDown(button)
    if button ~= nil and not MOUSE_BUTTONS[button] then error("IsMouseButtonDown: bad button " .. tostring(button), 2) end
    return Mouse.down[button or "LeftButton"] and true or false
end
function CreateColor(r, g, b, a)
    color(r, g, b, a, "CreateColor")
    return { isColor = true, r = r, g = g, b = b, a = a or 1 }
end
MenuUtil = { CreateContextMenu = function(owner, gen)
    local root = { items = {} }
    function root:CreateButton(text, fn) table.insert(self.items, { text = text, fn = fn }) end
    gen(owner, root); LAST_MENU = root
end }

function hooksecurefunc(owner, name, fn)
    if type(owner) == "string" then owner, name, fn = _G, owner, name end
    local orig = owner[name]
    owner[name] = function(...) local a, b, c = orig(...); fn(...); return a, b, c end
end
booted = true

-- Simulated input ---------------------------------------------------------------
-- Runs OnUpdate on every visible frame that has one, `count` times.
function SimFrames(count, elapsed)
    for _ = 1, count or 1 do
        -- A frame whose anchors gave it a new size hears about it, as in the game.
        for _, f in ipairs(allFrames) do
            if f._scripts.OnSizeChanged and visible(f) then
                local _, _, w, h = box(f)
                if w and (w ~= f._seenW or h ~= f._seenH) then
                    f._seenW, f._seenH = w, h
                    run(f, "OnSizeChanged", w, h)
                end
            end
        end
        local due = {}
        for _, f in ipairs(allFrames) do
            if f._scripts.OnUpdate and visible(f) then due[#due + 1] = f end
        end
        for _, f in ipairs(due) do
            local fn = f._scripts.OnUpdate
            if fn and visible(f) then fn(f, elapsed or 0.02) end
        end
    end
end

-- Moves the mouse to a point; frames get OnLeave / OnEnter as in the game.
function SimMoveTo(x, y)
    Mouse.x, Mouse.y = x, y
    if moving then placeMoving() end
    setHover((FrameAt(x, y)))
end

-- Puts the mouse on a frame (fx, fy = 0..1 inside it, default the middle). Fails if the
-- frame is hidden, takes no mouse input, or is covered by another frame at that point.
local function aim(frame, fx, fy, what)
    if not isFrame(frame) then error(what .. " needs a frame, got " .. tostring(frame), 3) end
    if not visible(frame) then error(what .. ": " .. describe(frame) .. " is not visible", 3) end
    if not frame._mouse then error(what .. ": " .. describe(frame) .. " does not take mouse input", 3) end
    local l, b, w, h = resolve(frame)
    if not l or w <= 0 or h <= 0 then error(what .. ": " .. describe(frame) .. " has no area on screen", 3) end
    local sw, sh = screenSize()
    local x, y = l + w * (fx or 0.5), b + h * (fy or 0.5)
    if x < 0 or x >= sw or y < 0 or y >= sh then error(what .. ": " .. describe(frame) .. " is off screen", 3) end
    local top, tie = FrameAt(x, y)
    if top ~= frame then error(what .. ": " .. describe(frame) .. " is covered by " .. describe(top), 3) end
    if tie then error(what .. ": " .. describe(frame) .. " and " .. describe(tie) .. " overlap at the same frame level", 3) end
    SimMoveTo(x, y)
end
function SimHover(frame, fx, fy) aim(frame, fx, fy, "SimHover") end

-- The mouse button goes down. The game's own code then takes the keyboard from a box when the left button
-- is pressed anywhere else (ClearCurrentKeyboardFocus in Blizzard_Game\Mainline\EventImplementation.lua).
local function press(button)
    Mouse.down[button] = true
    Fire("GLOBAL_MOUSE_DOWN", button)
    if button == "LeftButton" and focused and focused ~= Mouse.over then focused:ClearFocus() end
end

-- A full click. Returns false when the button is disabled.
function SimClick(frame, button, fx, fy)
    button = button or "LeftButton"
    if not MOUSE_BUTTONS[button] then error("SimClick: bad button " .. tostring(button), 2) end
    aim(frame, fx, fy, "SimClick")
    if frame._disabled then return false end
    press(button)
    if visible(frame) then run(frame, "OnMouseDown", button) end
    Mouse.down[button] = nil
    Fire("GLOBAL_MOUSE_UP", button)
    if visible(frame) then run(frame, "OnMouseUp", button, true) end
    if visible(frame) and frame._kind == "Button" and (frame._clicks[button .. "Up"] or frame._clicks.AnyUp) then
        run(frame, "OnClick", button, false)
    end
    setHover((FrameAt(Mouse.x, Mouse.y)))
    return true
end

-- A click on empty screen (or on whatever is there): closes menus that watch for it.
function SimClickAt(x, y, button)
    SimMoveTo(x, y)
    local target = FrameAt(x, y)
    if target then
        local l, b, w, h = resolve(target)
        return SimClick(target, button, (x - l) / w, (y - b) / h)
    end
    press(button or "LeftButton")
    Mouse.down[button or "LeftButton"] = nil
    Fire("GLOBAL_MOUSE_UP", button or "LeftButton")
end

-- Mouse wheel over a frame: goes to it or the nearest parent that listens for the wheel.
function SimWheel(frame, delta)
    if not isFrame(frame) or not visible(frame) then error("SimWheel: " .. describe(frame) .. " is not a visible frame", 2) end
    if delta ~= 1 and delta ~= -1 then error("SimWheel: delta is 1 (up) or -1 (down)", 2) end
    local l, b, w, h = resolve(frame)
    if not l then error("SimWheel: " .. describe(frame) .. " has no position", 2) end
    SimMoveTo(l + w / 2, b + h / 2)
    local target = frame
    while target and not (target._wheel and target._scripts.OnMouseWheel) do target = target._parent end
    if not target then error("SimWheel: nothing under " .. describe(frame) .. " listens for the mouse wheel", 2) end
    run(target, "OnMouseWheel", delta)
end

-- Press on a frame, move by (dx, dy) screen units in a few steps, release.
function SimDrag(frame, dx, dy, steps, fx, fy)
    aim(frame, fx, fy, "SimDrag")
    steps = steps or 4
    local button = "LeftButton"
    press(button)
    run(frame, "OnMouseDown", button)
    local dragging = frame._drag and frame._drag[button]
    if dragging then run(frame, "OnDragStart", button) end
    for _ = 1, steps do
        Mouse.x, Mouse.y = Mouse.x + dx / steps, Mouse.y + dy / steps
        if moving then placeMoving() end
        SimFrames(1)
    end
    Mouse.down[button] = nil
    Fire("GLOBAL_MOUSE_UP", button)
    SimFrames(1)
    if dragging then run(frame, "OnDragStop") end
    run(frame, "OnMouseUp", button, true)
    setHover((FrameAt(Mouse.x, Mouse.y)))
end

-- Dragging a slider's thumb to a value, then letting go.
function SimSlide(slider, value)
    aim(slider, nil, nil, "SimSlide")
    if slider._kind ~= "Slider" then error("SimSlide needs a slider", 2) end
    press("LeftButton")
    run(slider, "OnMouseDown", "LeftButton")
    local step = slider._step or 1
    slide(slider, math.floor(value / step + 0.5) * step, true)
    Mouse.down.LeftButton = nil
    run(slider, "OnMouseUp", "LeftButton", true)
end

-- The Escape key: the box with the keyboard gets it; without one it closes the windows listed in
-- UISpecialFrames. Returns true if any closed.
function SimEscape()
    local closed = false
    if focused and focused._scripts.OnEscapePressed then
        run(focused, "OnEscapePressed")
        return false
    end
    for _, name in pairs(UISpecialFrames) do -- the live list, as CloseSpecialWindows does
        local frame = _G[name]
        if isFrame(frame) and frame:IsShown() then frame:Hide(); closed = true end
    end
    return closed
end

-- Starts a new game session: forgets every frame, font, event and slash command the addon made.
function ResetUI()
    for name in pairs(NAMED_OBJECTS) do _G[name] = nil end
    NAMED_OBJECTS, MEDIA_USED, SETTINGS_CATEGORIES = {}, {}, {}
    for k in pairs(registered) do registered[k] = nil end
    allFrames = { unpack(bootFrames) }
    for _, f in ipairs(bootFrames) do
        f._scripts = {}
        for i = #f._children, 1, -1 do
            local keep = false
            for _, b in ipairs(bootFrames) do if b == f._children[i] then keep = true end end
            if not keep then table.remove(f._children, i) end
        end
    end
    wipe(UISpecialFrames); wipe(SlashCmdList); wipe(StaticPopupDialogs)
    GameTooltip:Hide(); SettingsPanel:Hide()
    Mouse.x, Mouse.y, Mouse.down, Mouse.over = 0, 0, {}, nil
    moving, focused = nil, nil
end

-- Character and money
MONEY = 10000000
function GetMoney() return MONEY end
function SetMoney(m) MONEY = m; Fire("PLAYER_MONEY") end
function AddMoney(d) SetMoney(MONEY + d) end
PLAYER = "Tester"
function UnitName(u) if u == "NPC" or u == "npc" then return NPC_NAME, NPC_REALM end return PLAYER, nil end
function GetRealmName() return "Silvermoon" end
function UnitClass() return "Mage", "MAGE" end

Enum = { PlayerInteractionType = { Merchant = 5, TaxiNode = 6, MailInfo = 17, Auctioneer = 21, AccountBanker = 68, Gossip = 3 },
    BankType = { Character = 0, Guild = 1, Account = 2 } }
WARBAND = 0
C_Bank = { FetchDepositedMoney = function() return WARBAND end,
    DepositMoney = function(kind, amount) end, WithdrawMoney = function(kind, amount) end }

-- Mail
MAILBOX = {}
function GetInboxNumItems() return #MAILBOX end
function GetInboxHeaderInfo(i)
    local m = MAILBOX[i]; if not m then return end
    return nil, nil, m.sender, m.subject, m.money or 0, m.cod or 0, 3, m.items or 0
end
function GetInboxInvoiceInfo(i)
    local m = MAILBOX[i]; if not m or not m.invoice then return end
    local v = m.invoice
    return v.type, v.item, v.player, v.bid, v.buyout, v.deposit, v.cut, 0, 0, 0, v.count
end
function TakeInboxMoney(i) end
function AutoLootMailItem(i) end
function TakeInboxItem(i, s) end
SEND = {}
function SendMail(to, subject, body) end
function GetSendMailMoney() return SEND.money or 0 end
function GetSendMailPrice() return SEND.postage or 30 end
C_Mail = { GetCraftingOrderMailInfo = function(i) return MAILBOX[i] and MAILBOX[i].order end }
AUCTION_OUTBID_MAIL_SUBJECT = "Outbid on %s"
AUCTION_EXPIRED_MAIL_SUBJECT = "Auction expired: %s"
AUCTION_REMOVED_MAIL_SUBJECT = "Auction cancelled: %s"
AUCTION_WON_MAIL_SUBJECT = "Auction won: %s"
AUCTION_SOLD_MAIL_SUBJECT = "Auction successful: %s"

-- Items
ITEMS = { [123] = { "Tranquility Bloom", 0 }, [456] = { "Azeroot", 0 }, [789] = { "Junk Ring", 30000 } }
C_Item = {
    GetItemInfo = function(x)
        local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
        local it = ITEMS[id]; if not it then return end
        return it[1], nil, 1, 1, 1, nil, nil, 1, nil, 134400, it[2]
    end,
    GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end,
    GetItemID = function(loc) return loc.id end,
    GetItemName = function(loc) return ITEMS[loc.id][1] end,
}
C_AuctionHouse = {
    StartCommoditiesPurchase = function() end, ConfirmCommoditiesPurchase = function() end,
    PostCommodity = function() end, PostItem = function() end, PlaceBid = function() end, CancelAuction = function() end,
    CalculateCommodityDeposit = function(id, dur, qty) return 1000 * qty end,
    CalculateItemDeposit = function(loc, dur, qty) return 5000 end,
    GetCancelCost = function() return 2500 end,
    GetNumItemSearchResults = function() return 1 end,
    GetItemSearchResultInfo = function(key, i) return { auctionID = 99, itemLink = "|cff|Hitem:456::|h[Azeroot]|h|r", quantity = 1 } end,
    GetItemKeyInfo = function() return { itemName = "Azeroot" } end,
}
-- Merchant
REPAIR = 0
function GetRepairAllCost() return REPAIR, REPAIR > 0 end
function RepairAllItems(guild) end
function BuyMerchantItem(i, q) end
function BuybackItem(i) end
function GetBuybackItemInfo(i) return "Thing", nil, 500, 1 end
C_MerchantFrame = { GetItemInfo = function(i) return { name = "Thread", price = 1000, stackCount = 1 } end }
BAGS = {}
C_Container = { UseContainerItem = function() end, GetContainerItemInfo = function(b, s) return BAGS[b .. ":" .. s] end }
C_QuestLog = { GetTitleForQuestID = function(id) return "Quest " .. id end }

-- Loads the addon's files in .toc order (or the given list), the way the game does.
function LoadAddon(dir, files)
    local ns = {}
    if not files then
        files = {}
        for line in io.lines(dir .. "/" .. ADDON_NAME .. ".toc") do
            line = line:gsub("%s+$", "")
            if line ~= "" and line:sub(1, 1) ~= "#" then files[#files + 1] = (line:gsub("\\", "/")) end
        end
    end
    for _, f in ipairs(files) do
        local fh = assert(io.open(dir .. "/" .. f, "rb"))
        local src = fh:read("*a"); fh:close()
        local chunk = assert(loadstring(src, "@" .. f))
        chunk(ADDON_NAME, ns)
    end
    return ns
end

-- WoW-style serializer, to measure the saved file size.
function Serialize(v, indent, out)
    out = out or {}
    indent = indent or ""
    local t = type(v)
    if t == "table" then
        out[#out + 1] = "{\n"
        for k, x in pairs(v) do
            out[#out + 1] = indent .. "\t[" .. (type(k) == "string" and string.format("%q", k) or tostring(k)) .. "] = "
            Serialize(x, indent .. "\t", out)
            out[#out + 1] = ",\n"
        end
        out[#out + 1] = indent .. "}"
    elseif t == "string" then out[#out + 1] = string.format("%q", v)
    else out[#out + 1] = tostring(v) end
    return out
end
function debugstack() return "Interface/AddOns/" .. ADDON_NAME .. "/x.lua:1: in function" end
function UpdateAddOnMemoryUsage() end
function GetAddOnMemoryUsage() return 812.4 end
CLAIMED = nil
C_CraftingOrders = { FulfillOrder = function() end, GetClaimedOrder = function() return CLAIMED end }
function DepositGuildBankMoney(amount) end
function WithdrawGuildBankMoney(amount) end
C_AuctionHouse.ConfirmPostItem = function() end
C_AuctionHouse.ConfirmPostCommodity = function() end
C_MerchantFrame.SellAllJunkItems = function() end
QUEST_TITLE = nil                                   -- the title in the quest reward window
function GetTitleText() return QUEST_TITLE end

-- The version comes from the .toc, as in the game.
C_AddOns = { GetAddOnMetadata = function(_, field)
    for line in io.lines(ADDON_DIR .. "/" .. ADDON_NAME .. ".toc") do
        local value = line:match("^## " .. field .. ":%s*(.-)%s*$")
        if value then return value end
    end
end }

-- The game's string.format refuses %d for whole numbers beyond 32 bits (214,748 gold in
-- copper) with "integer overflow attempting to store"; plain Lua quietly prints nonsense.
local plainFormat = string.format
string.format = function(fmt, ...)
    local n = 0
    for spec in tostring(fmt):gmatch("%%[%-%+ #0]*%d*%.?%d*([%a%%])") do
        if spec ~= "%" then
            n = n + 1
            local v = select(n, ...)
            if (spec == "d" or spec == "i") and type(v) == "number" and (v > 2147483647 or v < -2147483648) then
                error(plainFormat("integer overflow attempting to store %.0f", v), 2)
            end
        end
    end
    return plainFormat(fmt, ...)
end

-- A "secret" value, as the game hands out in instances: it can be passed around, but
-- joining it to text or reading into it is an error. SECRET stands in for any of them.
local function secretError() error("attempt to use a secret value", 2) end
SECRET = setmetatable({}, { __concat = secretError, __index = secretError, __newindex = secretError,
    __lt = secretError, __le = secretError, __len = secretError, __call = secretError,
    __tostring = function() return "<secret>" end })
function issecretvalue(v) return rawequal(v, SECRET) end

-- Hooks that can be taken off again, so a test file can load the addon more than once.
local hooked = {}
function hooksecurefunc(owner, name, fn)
    if type(owner) == "string" then owner, name, fn = _G, owner, name end
    local orig = owner[name]
    hooked[#hooked + 1] = { owner, name, orig }
    owner[name] = function(...) local a, b, c = orig(...); fn(...); return a, b, c end
end
function UnhookAll()
    for i = #hooked, 1, -1 do local h = hooked[i]; h[1][h[2]] = h[3] end
    hooked = {}
end

-- Test results. Every test file reports through Check(); tests/run.py prints the totals
-- and exits with an error code when anything failed.
CHECKS_PASSED, CHECKS_FAILED = 0, 0
function Check(name, cond, detail)
    if cond then CHECKS_PASSED = CHECKS_PASSED + 1 else CHECKS_FAILED = CHECKS_FAILED + 1 end
    print((cond and "ok   " or "FAIL ") .. name .. (detail and (" -> " .. tostring(detail)) or ""))
    return cond and true or false
end

---------------------------------------------------------------------------
-- Chat windows, channels and the color picker, as Chat Tabs Organizer uses them.
---------------------------------------------------------------------------

function GetBuildInfo()
    if FLAVOR == "forever" then return "1.60.1", "1", "Dec 1 2026", 16001 end
    return "12.1.7", "1", "Dec 1 2026", 120107
end

ChatTypeGroup, ChatTypeInfo = {}, {}
for _, group in ipairs({ "SAY", "YELL", "EMOTE", "GUILD", "OFFICER", "GUILD_ACHIEVEMENT", "PARTY", "PARTY_LEADER", "RAID",
    "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "WHISPER", "BN_WHISPER", "LOOT", "MONEY",
    "CURRENCY", "TRADESKILLS", "SKILL", "ACHIEVEMENT", "COMBAT_XP_GAIN", "COMBAT_FACTION_CHANGE", "COMBAT_HONOR_GAIN",
    "MONSTER_SAY", "MONSTER_YELL", "MONSTER_EMOTE", "MONSTER_WHISPER", "MONSTER_BOSS_EMOTE", "MONSTER_BOSS_WHISPER",
    "SYSTEM", "CHANNEL", "COMMUNITIES_CHANNEL" }) do
    ChatTypeGroup[group] = { "CHAT_MSG_" .. group }
    ChatTypeInfo[group] = { r = 1, g = 0.5, b = 0.25 }
end
ChatTypeGroup.COLLECTED_APPEARANCE = { "CHAT_MSG_COLLECTED_APPEARANCE" }
ChatTypeInfo.COLLECTED_APPEARANCE = { r = 1, g = 1, b = 0 }
COMBAT_LOG, VOICE, GENERAL, SAY = "Combat Log", "Text to Speech", "General", "Say"
Constants = { ChatFrameConstants = { MaxChatWindows = 10 } }
CHAT_FRAME_DEFAULT_FONT_SIZE = 18

local function set(list, value, on)
    for i, v in ipairs(list) do
        if v == value then if not on then table.remove(list, i) end return end
    end
    if on then list[#list + 1] = value end
end
local function has(list, value)
    for _, v in ipairs(list) do if v == value then return true end end
    return false
end
CHAT_WINDOWS = {}
for id = 1, 10 do
    local frame = { id = id, messageTypeList = {}, channelList = {}, font = { "Fonts\\ARIALN.TTF", 14, "" } }
    function frame:GetID() return self.id end
    function frame:GetEffectiveScale() return SCREEN.uiScale end
    function frame:GetFont() return unpack(self.font) end
    function frame:SetFont(path, size, flags) checkMedia(path, true); num(size, "SetFont size"); self.font = { path, size, flags } end
    -- The game registers this one for every window from the start, without a message group for it.
    frame.events = { CHAT_MSG_COMMUNITIES_CHANNEL = true }
    local function listen(g, on)
        for _, event in ipairs(ChatTypeGroup[g] or {}) do frame.events[event] = on end
    end
    function frame:AddMessageGroup(g) set(self.messageTypeList, g, true); listen(g, true) end
    function frame:RemoveMessageGroup(g) set(self.messageTypeList, g, false); listen(g, nil) end
    function frame:ContainsMessageGroup(g) return has(self.messageTypeList, g) end
    function frame:RemoveAllMessageGroups()
        for _, g in ipairs(self.messageTypeList) do listen(g, nil) end
        self.messageTypeList = {}
    end
    function frame:AddChannel(c) set(self.channelList, c, true) end
    function frame:RemoveChannel(c) set(self.channelList, c, false) end
    function frame:ContainsChannel(c) return has(self.channelList, c) end
    function frame:RemoveAllChannels() self.channelList = {} end
    frame.AddMessage = DEFAULT_CHAT_FRAME.AddMessage
    CHAT_WINDOWS[id] = { name = "", size = 14, r = 0, g = 0, b = 0, a = 0.25, shown = false }
    _G["ChatFrame" .. id] = frame
end
CHAT_WINDOWS[1].name, CHAT_WINDOWS[1].shown = "General", true
CHAT_WINDOWS[2].name, CHAT_WINDOWS[2].shown = "Combat Log", true
CHAT_WINDOWS[3].name = "Text to Speech"
DEFAULT_CHAT_FRAME, COMBATLOG = ChatFrame1, ChatFrame2
ChatFrame1.messageTypeList = { "SAY", "YELL", "GUILD", "WHISPER", "SYSTEM", "CHANNEL" }
ChatFrame1.channelList = { "General", "Trade" }
CHAT_FRAMES = {}
GENERAL_CHAT_DOCK = { DOCKED_CHAT_FRAMES = { ChatFrame1, ChatFrame2 } }
ChatFrame1.isDocked, ChatFrame2.isDocked = 1, 1

-- Every change to the dock, for tests that expect none. In a fight the game blocks an addon
-- that shows or hides the main window, which any change to the dock does.
DOCK_CHANGES = 0
local function dockChanged()
    DOCK_CHANGES = DOCK_CHANGES + 1
    if COMBAT then error("ADDON_ACTION_BLOCKED: the chat dock was changed in combat", 0) end
end
-- As in the game, a docked window is not saved as shown.
function GetChatWindowInfo(id)
    local w, position = CHAT_WINDOWS[id], nil
    for i, frame in ipairs(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES) do
        if frame.id == id then position = i end
    end
    return w.name, w.size, w.r, w.g, w.b, w.a, w.shown and not position, false, position, false
end
-- Docking and undocking rebuild a window's group and whisper lines (Retail 12.1.7). For lines from
-- a boss fight their hidden values make that an error, at the very end, before the dock is saved.
local function rebuildLines(frame)
    if FLAVOR == "retail" and frame.hiddenLines then error("attempt to compare local 'arg3' (a secret string value)", 0) end
end
-- What the game remembers for the next login: docked is a place in the dock, shown an undocked window.
function FCF_SaveDock()
    for i, frame in ipairs(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES) do CHAT_WINDOWS[frame.id].docked = i end
end
FCF_SaveDock()
function FCF_IsChatWindowIndexActive(id)
    return CHAT_WINDOWS[id].shown or _G["ChatFrame" .. id].isDocked
end
function FCF_OpenNewWindow(name, noDefaultChannels)
    for id = C_ChatInfo.GetNumReservedChatWindows() + 1, Constants.ChatFrameConstants.MaxChatWindows do
        if not FCF_IsChatWindowIndexActive(id) then
            local w, frame = CHAT_WINDOWS[id], _G["ChatFrame" .. id]
            w.r, w.g, w.b, w.a = 0, 0, 0, 0.25
            frame:RemoveAllMessageGroups()
            frame:RemoveAllChannels()
            FCF_SetWindowName(frame, name)
            w.shown = true
            FCF_DockFrame(frame, #GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES + 1, true)
            return frame
        end
    end
end
function FCF_Close(frame)
    if frame == DEFAULT_CHAT_FRAME then return end
    FCF_UnDockFrame(frame)
    CHAT_WINDOWS[frame.id].shown = false
    frame:RemoveAllMessageGroups()
    frame:RemoveAllChannels()
end
-- A docked window lies on the main one: the place it had by itself is gone.
function FCF_DockFrame(frame, index, selected)
    if frame.isDocked then return end
    dockChanged()
    local docked = GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES
    table.insert(docked, index and math.min(index, #docked + 1) or #docked + 1, frame)
    frame.isDocked, frame.place = 1, nil
    CHAT_WINDOWS[frame.id].shown = false
    rebuildLines(frame)
    FCF_SaveDock()
    if selected then FCFDock_SelectWindow(GENERAL_CHAT_DOCK, frame) end
end
function FCF_UnDockFrame(frame)
    if frame == DEFAULT_CHAT_FRAME or not frame.isDocked then return end
    dockChanged()
    CHAT_WINDOWS[frame.id].docked = nil
    set(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES, frame, false)
    frame.isDocked = nil
    if GENERAL_CHAT_DOCK.selected == frame then GENERAL_CHAT_DOCK.selected = GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES[1] end
    rebuildLines(frame)
    FCF_SaveDock()
end
-- The player drags a tab out of the dock and puts the window somewhere.
function SimUndock(frame, x, y)
    FCF_UnDockFrame(frame)
    CHAT_WINDOWS[frame.id].shown, frame.place = true, { x, y }
end
function FCF_SetWindowName(frame, name)
    if not name or name == "" then
        name = ({ GENERAL, COMBAT_LOG, VOICE })[frame.id] or ("Chat " .. frame.id)
    end
    CHAT_WINDOWS[frame.id].name = name
end
function FCF_SetWindowColor(frame, r, g, b) local w = CHAT_WINDOWS[frame.id]; w.r, w.g, w.b = r, g, b end
function FCF_SetWindowAlpha(frame, a) CHAT_WINDOWS[frame.id].a = a end
function FCF_SetChatWindowFontSize(_, frame, size) CHAT_WINDOWS[frame.id].size = size end
function FCF_OpenTemporaryWindow() end
function FCF_ResetChatWindows() end
function FCFDock_GetSelectedWindow(dock) return dock.selected or ChatFrame1 end
function FCFDock_SelectWindow(dock, frame) dockChanged(); dock.selected = frame end

-- number, name, disabled for each joined channel.
CHANNELS = { { 1, "General - Elwynn Forest" }, { 2, "Trade - City" }, { 5, "MyGuildFriendsAndTheirFriendsToo" } }
function GetChannelList()
    local out = {}
    for _, c in ipairs(CHANNELS) do out[#out + 1] = c[1]; out[#out + 1] = c[2]; out[#out + 1] = false end
    return unpack(out)
end
function GetChannelName(name)
    for _, c in ipairs(CHANNELS) do if c[2] == name or c[1] == name then return c[1], c[2], 0 end end
    return 0, nil, 0
end
JOINED = {}
function JoinChannelByName(name) JOINED[#JOINED + 1] = name end
-- The game's own channels, "Trade" or "Trade - City". Any other channel is one the player joined: 0.
local ZONE_CHANNELS = { General = 1, Trade = 2, LocalDefense = 22, LookingForGroup = 26, Services = 42 }
C_ChatInfo = {
    GetNumReservedChatWindows = function() return 3 end, -- the main window, the Combat Log and voice
    GetChannelInfoFromIdentifier = function(name) return { zoneChannelID = ZONE_CHANNELS[name:match("^(%a+) %- ") or name] or 0 } end,
}
C_Club = { GetSubscribedClubs = function() return {} end, GetStreams = function() return {} end }
CVARS = { whisperMode = "popout" }
function GetCVar(name) return CVARS[name] end
function SetCVar(name, value) CVARS[name] = value end
COMBAT = false
function InCombatLockdown() return COMBAT end
RELOADED = 0
function ReloadUI() RELOADED = RELOADED + 1 end

ColorPickerFrame = {
    SetupColorPickerAndShow = function(self, info) self.info = info; self.color = { info.r, info.g, info.b, info.opacity } end,
    GetColorRGB = function(self) return self.color[1], self.color[2], self.color[3] end,
    GetColorAlpha = function(self) return self.color[4] end,
}

-- Every frame under a parent, for the tests.
function Descendants(frame, out)
    out = out or {}
    for _, child in ipairs(frame._children) do
        out[#out + 1] = child
        Descendants(child, out)
    end
    return out
end
