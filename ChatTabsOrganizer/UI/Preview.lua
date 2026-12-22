local _, addon = ...
local UI = addon.UI
local Kit = addon.Kit
local C = Kit.C
local S, R = Kit.SPACE, Kit.RADIUS

local WIDTH = 600
local STRIP_HEIGHT, BODY_HEIGHT, EDIT_HEIGHT = 28, 460, 28
local TAB_MIN, TAB_MAX, TAB_GAP = 44, 120, S.half
local GLOW = addon.MEDIA .. "Textures\\glow"

---------------------------------------------------------------------------
-- Sample chat lines, built from Blizzard's own format strings.
---------------------------------------------------------------------------

local NAMES = {
    Kelzar = "MAGE", Brightmane = "PALADIN", Mossjaw = "WARRIOR", Velyndra = "PRIEST",
    Tinkbolt = "ROGUE", Lyrienne = "DRUID", Quillfeather = "HUNTER", Gorvash = "SHAMAN", Sam = nil,
}

local function Name(name)
    local class = NAMES[name]
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color and color.colorStr then
        return "[|c" .. color.colorStr .. name .. "|r]"
    end
    return "[" .. name .. "]"
end

local function Item(name, quality)
    local color = quality == 2 and "ff1eff00" or "ffffffff"
    return "|c" .. color .. "[" .. name .. "]|r"
end

local function Fmt(global, fallback, ...)
    local pattern = _G[global] or fallback
    local ok, text = pcall(string.format, pattern, ...)
    return ok and text or string.format(fallback, ...)
end

-- group: ChatTypeGroup key that must be on the tab. color: ChatTypeInfo key.
local SAMPLES = {
    { group = "SYSTEM", text = function() return "Tinkbolt has come online." end },
    { channel = "Trade", text = function() return Name("Tinkbolt") .. ": WTS " .. Item("Linen Cloth") .. " x200" end },
    { group = "GUILD", text = function() return Fmt("CHAT_GUILD_GET", "[Guild] %s: ", Name("Kelzar")) .. "key at 9, need a healer" end },
    { group = "SAY", text = function() return Fmt("CHAT_SAY_GET", "%s says: ", Name("Brightmane")) .. "anyone know where the flight master is" end },
    { channel = "Services", text = function() return Name("Velyndra") .. ": crafting max-quality bracers, your mats" end },
    { group = "PARTY", text = function() return Fmt("CHAT_PARTY_GET", "[Party] %s: ", Name("Brightmane")) .. "pulling after drink" end },
    { group = "LOOT", text = function() return "You receive loot: " .. Item("Copper Ore") .. "x3." end },
    { channel = "General", text = function() return Name("Lyrienne") .. ": where do I train fishing" end },
    { group = "OFFICER", text = function() return Fmt("CHAT_OFFICER_GET", "[Officer] %s: ", Name("Kelzar")) .. "bank tab 3 is full again" end },
    { group = "WHISPER", text = function() return Fmt("CHAT_WHISPER_GET", "%s whispers: ", Name("Kelzar")) .. "you still need the ore?" end },
    { group = "COMBAT_XP_GAIN", text = function() return "Kobold Worker dies, you gain 45 experience." end },
    { group = "YELL", text = function() return Fmt("CHAT_YELL_GET", "%s yells: ", Name("Mossjaw")) .. "Inv to the rare, east side" end },
    { channel = "Trade", text = function() return Name("Quillfeather") .. ": LF enchanter for " .. Item("Enchant Weapon - Crusader", 2) end },
    { group = "RAID", text = function() return Fmt("CHAT_RAID_GET", "[Raid] %s: ", Name("Mossjaw")) .. "soaks on group 2" end },
    { group = "CURRENCY", text = function() return "You receive currency: |cff00ccff[Honor]|r x50." end },
    { community = true, text = function() return Name("Tinkbolt") .. ": Thursday 8pm, same as last week" end },
    { group = "EMOTE", text = function() return "Velyndra waves at you." end },
    { group = "GUILD_ACHIEVEMENT", text = function() return Name("Tinkbolt") .. " has earned the achievement |cffffff00[Level 20]|r." end },
    { group = "INSTANCE_CHAT", text = function() return Fmt("CHAT_INSTANCE_CHAT_GET", "[Instance] %s: ", Name("Velyndra")) .. "skip this pack" end },
    { group = "WHISPER", color = "WHISPER_INFORM", text = function() return Fmt("CHAT_WHISPER_INFORM_GET", "To %s: ", Name("Kelzar")) .. "yes, 20 more" end },
    { channel = "LocalDefense", text = function() return Name("Gorvash") .. ": horde at the gates" end },
    { group = "MONEY", text = function() return "You loot 2 Gold, 14 Silver, 6 Copper" end },
    { group = "RAID_WARNING", text = function() return Fmt("CHAT_RAID_WARNING_GET", "[Raid Warning] %s: ", "Mossjaw") .. "STACK" end },
    { channel = "LookingForGroup", text = function() return Name("Mossjaw") .. ": LF1M tank, then go" end },
    { group = "BN_WHISPER", text = function() return Fmt("CHAT_BN_WHISPER_GET", "%s whispers: ", "[Sam]") .. "on tonight?" end },
    { group = "ACHIEVEMENT", text = function() return Name("Velyndra") .. " has earned the achievement |cffffff00[Explore Elwynn Forest]|r." end },
    { group = "TRADESKILLS", text = function() return "You create: " .. Item("Bolt of Linen Cloth") .. "." end },
    { group = "MONSTER_SAY", text = function() return Fmt("CHAT_MONSTER_SAY_GET", "%s says: ", "Marshal McBride") .. "Hey, citizen! You look like a stout one." end },
    { group = "COMBAT_FACTION_CHANGE", text = function() return "Reputation with Stormwind increased by 250." end },
    { group = "COLLECTED_APPEARANCE", text = function() return Item("Rugged Leather Boots") .. " has been added to your appearance collection." end },
    { group = "GUILD", text = function() return Fmt("CHAT_GUILD_GET", "[Guild] %s: ", Name("Lyrienne")) .. "anyone up for a dungeon run?" end },
    { channel = "*", text = function() return Name("Lyrienne") .. ": anyone around?" end },
    { group = "PARTY", color = "PARTY_LEADER", text = function() return Fmt("CHAT_PARTY_LEADER_GET", "[Party Leader] %s: ", Name("Velyndra")) .. "ready check" end },
}

local COMBAT_SAMPLES = {
    { "Your Fireball hits Kobold Worker for 1,204 Fire.", 1, 1, 1 },
    { "Kobold Worker's Punch hits you for 38 Physical.", 1, 0.4, 0.4 },
    { "You gain Arcane Intellect.", 0.6, 0.6, 1 },
    { "Kobold Worker dies.", 1, 1, 1 },
}

local function TypeColor(key)
    local info = ChatTypeInfo and ChatTypeInfo[key]
    if info and info.r then
        return info.r, info.g, info.b
    end
    return 1, 1, 1
end

-- Returns { text, r, g, b } lines for the selected tab, oldest first.
local function BuildLines(key)
    local lines = {}
    if key == "combat" then
        for _, sample in ipairs(COMBAT_SAMPLES) do
            lines[#lines + 1] = sample
        end
        return lines
    end

    local tab = addon:GetTab(key)
    local whispersPerPerson = addon:GetProfile().whispers == "person"
    local joined = addon:GetJoinedChannels()
    local shownChannels = {}
    for _, channel in ipairs(joined) do
        if addon:TabChannelFor(key, channel, joined) then
            shownChannels[#shownChannels + 1] = channel
        end
    end
    local communities = tab.communities and addon.GetCommunityChannels() or {}
    local usedChannels = {}

    for _, sample in ipairs(SAMPLES) do
        if sample.group then
            local skip = whispersPerPerson and (sample.group == "WHISPER" or sample.group == "BN_WHISPER")
            if not skip and addon.IndexOf(tab.groups, sample.group) and addon.GroupExists(sample.group) then
                local r, g, b = TypeColor(sample.color or sample.group)
                lines[#lines + 1] = { sample.text(), r, g, b }
            end
        elseif sample.channel then
            for _, channel in ipairs(shownChannels) do
                local matches = sample.channel == "*" and not usedChannels[channel.name]
                    or (sample.channel ~= "*" and addon:ResolveChannel(sample.channel, { channel }) ~= nil)
                if matches then
                    usedChannels[channel.name] = true
                    local r, g, b = TypeColor("CHANNEL" .. channel.number)
                    lines[#lines + 1] = { "[" .. channel.number .. ". " .. addon:GetChannelLabel(channel.name) .. "] " .. sample.text(), r, g, b }
                    break
                end
            end
        elseif sample.community and communities[1] then
            local number = GetChannelName(communities[1])
            if Kit.IsSecret(number) then
                number = nil -- in restricted moments: white, and no number
            end
            local r, g, b = TypeColor("CHANNEL" .. (number or ""))
            lines[#lines + 1] = { "[" .. (number and number .. ". " or "") .. addon:GetChannelLabel(communities[1]) .. "] " .. sample.text(), r, g, b }
        end
    end
    return lines
end

---------------------------------------------------------------------------
-- Preview
---------------------------------------------------------------------------

function UI.BuildPreview(parent)
    local preview = {}

    -- Scene behind the chat, so background opacity is visible.
    local scene = CreateFrame("Frame", nil, parent)
    scene:SetPoint("TOPLEFT")
    scene:SetSize(WIDTH, STRIP_HEIGHT + BODY_HEIGHT + EDIT_HEIGHT)
    scene:SetClipsChildren(true)
    Kit.Shape(scene, "BACKGROUND", 0, 0, R.md, true):SetColor(C.bg3)
    local gradient = scene:CreateTexture(nil, "BACKGROUND", nil, 1)
    gradient:SetPoint("TOPLEFT", 0, -R.md)
    gradient:SetPoint("BOTTOMRIGHT")
    gradient:SetColorTexture(1, 1, 1, 1)
    if gradient.SetGradient and CreateColor then
        gradient:SetGradient("VERTICAL", CreateColor(C.bg0[1], C.bg0[2], C.bg0[3], 1), CreateColor(C.bg3[1], C.bg3[2], C.bg3[3], 1))
    end
    local glowA = scene:CreateTexture(nil, "BACKGROUND", nil, 2)
    glowA:SetTexture(GLOW)
    glowA:SetSize(420, 420)
    glowA:SetPoint("CENTER", scene, "TOPRIGHT", -88, -60)
    glowA:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.16)
    local glowB = scene:CreateTexture(nil, "BACKGROUND", nil, 2)
    glowB:SetTexture(GLOW)
    glowB:SetSize(360, 360)
    glowB:SetPoint("CENTER", scene, "BOTTOMLEFT", 60, 40)
    glowB:SetVertexColor(C.success[1], C.success[2], C.success[3], 0.10)

    -- Tab strip
    -- Sibling frames at the same level draw in any order, so the strip, body
    -- and edit box are put explicitly above the scene.
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetFrameLevel(scene:GetFrameLevel() + 10)
    strip:SetPoint("TOPLEFT")
    strip:SetSize(WIDTH, STRIP_HEIGHT)
    strip:SetClipsChildren(true)
    preview.strip = strip

    local insert = strip:CreateTexture(nil, "OVERLAY")
    insert:SetSize(S.half, Kit.HEIGHT.sm)
    insert:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    insert:Hide()

    -- Body
    local body = CreateFrame("Frame", nil, parent)
    body:SetFrameLevel(scene:GetFrameLevel() + 2)
    body:SetPoint("TOPLEFT", 0, -STRIP_HEIGHT)
    body:SetSize(WIDTH, BODY_HEIGHT)
    local chatBackground = body:CreateTexture(nil, "BACKGROUND", nil, 3)
    chatBackground:SetAllPoints()
    chatBackground:SetColorTexture(1, 1, 1, 1)

    local messages = CreateFrame("ScrollingMessageFrame", nil, body)
    messages:SetPoint("TOPLEFT", S.sm, -S.sm)
    messages:SetPoint("BOTTOMRIGHT", -S.sm, S.sm)
    messages:SetFading(false)
    messages:SetMaxLines(120)
    messages:SetJustifyH("LEFT")
    messages:SetShadowOffset(1, -1)
    messages:SetShadowColor(0, 0, 0, 1)
    if messages.SetHyperlinksEnabled then
        messages:SetHyperlinksEnabled(false)
    end
    messages:EnableMouseWheel(false)

    local empty = Kit.Text(body, "body", "text2")
    empty:SetPoint("CENTER")
    empty:SetWidth(360)
    empty:SetWordWrap(true)
    empty:SetJustifyH("CENTER")
    empty:SetText("This tab shows nothing yet. Pick messages or channels on the right.")

    local offOverlay = CreateFrame("Frame", nil, body)
    offOverlay:SetAllPoints()
    offOverlay:SetFrameLevel(body:GetFrameLevel() + 5)
    local dim = offOverlay:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints()
    dim:SetColorTexture(C.bg0[1], C.bg0[2], C.bg0[3], 0.45)
    local pill = CreateFrame("Frame", nil, offOverlay)
    pill:SetSize(220, Kit.HEIGHT.lg)
    pill:SetPoint("CENTER")
    Kit.Surface(pill, Kit.HEIGHT.lg / 2, C.pop, C.popBorder)
    local pillText = Kit.Text(pill, "small", "text1")
    pillText:SetPoint("LEFT", S.lg, 0)
    pillText:SetText("This tab is off.")
    local turnOn = Kit.Button(pill, "Turn On", { size = "sm" })
    turnOn:SetPoint("RIGHT", -S.sm, 0)
    turnOn:SetScript("OnClick", function()
        addon:SetTabEnabled(UI.state.sel, true)
        UI.Changed({ reorder = true })
    end)

    local previewOnly = CreateFrame("Frame", nil, body)
    previewOnly:SetSize(96, 20)
    previewOnly:SetPoint("TOPRIGHT", -S.sm, -S.sm)
    previewOnly:SetFrameLevel(body:GetFrameLevel() + 6)
    Kit.Shape(previewOnly, "BACKGROUND", 1, 0, 10):SetColor(C.scrim)
    local previewOnlyText = Kit.Text(previewOnly, "small", "text1")
    previewOnlyText:SetPoint("CENTER")
    previewOnlyText:SetText("Preview only")

    -- Edit box (decoration) and hint
    local editBox = CreateFrame("Frame", nil, parent)
    editBox:SetFrameLevel(scene:GetFrameLevel() + 2)
    editBox:SetPoint("TOPLEFT", 0, -(STRIP_HEIGHT + BODY_HEIGHT))
    editBox:SetSize(WIDTH, EDIT_HEIGHT)
    local editBackground = editBox:CreateTexture(nil, "BACKGROUND", nil, 3)
    editBackground:SetAllPoints()
    editBackground:SetColorTexture(1, 1, 1, 1)
    local editLine = Kit.Divider(editBox)
    editLine:SetPoint("TOPLEFT")
    editLine:SetPoint("TOPRIGHT")
    local sayText = Kit.Text(editBox, "small", "text2")
    sayText:SetPoint("LEFT", S.sm, 0)
    Kit.SetText(sayText, (SAY or "Say") .. ":")

    local hint = Kit.Text(parent, "small", "text3")
    hint:SetPoint("BOTTOMLEFT", 0, S.xs)
    hint:SetText("Drag tabs to reorder. Double-click to rename. Right-click for more.")

    -----------------------------------------------------------------------
    -- Look (background, font) follows the appearance settings
    -----------------------------------------------------------------------

    function preview:RefreshLook()
        local profile = addon:GetProfile()
        local appearance = profile.appearance
        local r, g, b, a
        local fontFile, fontSize
        if appearance.enabled then
            local bg = appearance.background
            r, g, b, a = bg.r, bg.g, bg.b, bg.alpha
            fontFile = addon:GetFontOption(appearance.fontKey).file
            fontSize = appearance.fontSize
        else
            local _, size, cr, cg, cb, ca = GetChatWindowInfo(1)
            r, g, b, a = cr or 0, cg or 0, cb or 0, ca or 0.25
            fontFile = ChatFrame1 and ChatFrame1:GetFont() or "Fonts\\ARIALN.TTF"
            if size == 0 then
                size = CHAT_FRAME_DEFAULT_FONT_SIZE -- never changed
            end
            fontSize = size or 14
        end
        chatBackground:SetVertexColor(r, g, b, a)
        editBackground:SetVertexColor(r, g, b, math.min(0.95, a + 0.10))
        preview.tabColor = { r, g, b, math.min(0.95, a + 0.12) }

        -- Draw the text at the size it has in the real chat window.
        local trueSize = fontSize
        if ChatFrame1 and ChatFrame1.GetEffectiveScale and messages:GetEffectiveScale() > 0 then
            trueSize = fontSize * ChatFrame1:GetEffectiveScale() / messages:GetEffectiveScale()
        end
        trueSize = addon.Clamp(trueSize, 8, 32)
        messages:SetFont(fontFile, trueSize, "")
        if not messages:GetFont() then
            messages:SetFont("Fonts\\ARIALN.TTF", trueSize, "")
        end
        preview:RefreshStripColors()
    end

    -----------------------------------------------------------------------
    -- Strip
    -----------------------------------------------------------------------

    local tabs = {}
    local renamer

    local function StripItems()
        local items = { { key = "main", kind = "main", name = addon:GetTabName("main") } }
        if addon.IsCombatLogShown() then
            items[#items + 1] = { key = "combat", kind = "combat", name = addon.GetWindowName(2) ~= "" and addon.GetWindowName(2) or (COMBAT_LOG or "Combat Log") }
        else
            items[#items + 1] = { key = "combat", kind = "ghost" }
        end
        for _, key in ipairs(addon:GetTabOrder()) do
            local tab = addon:GetTab(key)
            items[#items + 1] = { key = key, kind = "tab", name = tab.name, off = not tab.enabled }
        end
        items[#items + 1] = { key = "plus", kind = "plus" }
        return items
    end

    local function PaintTab(button)
        local selected = button.key == UI.state.sel
        local hover = button:IsMouseOver()
        if selected then
            local color = preview.tabColor or C.scrim
            button.bg:SetColor(color[1], color[2], color[3], color[4])
            button.bg:SetShown(true)
        elseif hover then
            button.bg:SetColor(C.windowBorder)
            button.bg:SetShown(true)
        else
            button.bg:SetShown(false)
        end
        button.bar:SetShown(selected and button.kind ~= "plus")
        local lit = selected or hover
        if button.off then
            Kit.SetTone(button.label, lit and "text2" or "text3")
        else
            Kit.SetTone(button.label, lit and "text1" or "text2")
        end
        if button.icon then
            local small = button.kind == "ghost" or button.kind == "plus"
            Kit.Tint(button.icon, small and lit and "text1" or (button.kind == "plus" and "text2" or "text3"))
        end
        button.outline:SetShown(button.off or button.kind == "ghost")
    end

    function preview:RefreshStripColors()
        for _, button in ipairs(tabs) do
            if button:IsShown() then
                PaintTab(button)
            end
        end
    end

    local function TabMenu(button)
        local key = button.key
        if key == "combat" then
            Kit.ShowMenu(nil, {
                { text = "Hide Combat Log", checked = addon:GetProfile().hideCombatLog, func = function()
                    addon:GetProfile().hideCombatLog = not addon:GetProfile().hideCombatLog
                    UI.Changed()
                end },
            })
            return
        end
        if key == "main" then
            Kit.ShowMenu(nil, {
                { text = "Rename", func = function() preview:StartRename(button) end },
                { text = "Hide Combat Log", checked = addon:GetProfile().hideCombatLog, func = function()
                    addon:GetProfile().hideCombatLog = not addon:GetProfile().hideCombatLog
                    UI.Changed()
                end },
            })
            return
        end
        local tab = addon:GetTab(key)
        local order = addon:GetTabOrder()
        local index = addon.IndexOf(order, key)
        local custom = addon:TabKind(key) == "custom"
        Kit.ShowMenu(nil, {
            { text = "Rename", func = function() preview:StartRename(button) end },
            { text = tab.enabled and "Turn Off" or "Turn On", func = function()
                addon:SetTabEnabled(key, not tab.enabled)
                UI.Changed({ reorder = true })
            end },
            { text = "Move Left", disabled = index == 1, func = function()
                addon:MoveTab(key, -1)
                UI.Changed({ reorder = true })
            end },
            { text = "Move Right", disabled = index == #order, func = function()
                addon:MoveTab(key, 1)
                UI.Changed({ reorder = true })
            end },
            { separator = true },
            { text = "Duplicate", disabled = #order >= addon.MAX_TABS, func = function()
                local newKey, err = addon:CreateCustomTab(tab)
                if newKey then
                    UI.state.sel = newKey
                    UI.Changed({ reorder = true })
                else
                    UI.SetStatus(err, true)
                end
            end },
            { text = "Delete", danger = true, disabled = not custom,
                tooltip = not custom and "Default tabs can be turned off but not deleted." or nil,
                func = function() UI.ConfirmDeleteTab(key) end },
        })
    end

    local function PlusMenu(button)
        if Kit.IsMenuOpenFor(button) then
            Kit.HideMenu()
            return
        end
        local items = {
            { text = "Empty Tab", note = "pick everything yourself", func = function() preview:CreateTab(nil) end },
            { separator = true },
            { header = true, text = "Ready-made" },
        }
        for _, template in ipairs(addon.TAB_TEMPLATES) do
            items[#items + 1] = { text = template.name, note = template.note, func = function() preview:CreateTab(template) end }
        end
        Kit.ShowMenu(button, items, 260)
    end

    function preview:CreateTab(template)
        local key, err = addon:CreateCustomTab(nil, template)
        if not key then
            UI.SetStatus(err, true)
            return
        end
        UI.state.sel = key
        UI.state.pane = "tab"
        UI.Changed({ reorder = true })
        UI.SetStatus("Added " .. addon:GetTab(key).name .. ".")
        if not template then
            for _, button in ipairs(tabs) do
                if button.key == key and button:IsShown() then
                    preview:StartRename(button)
                end
            end
        end
    end

    -- Drag to reorder: works only among the addon's tabs.
    local drag

    local function CursorX()
        local x = GetCursorPosition()
        return x / strip:GetEffectiveScale() - strip:GetLeft()
    end

    -- The other addon tabs, left to right, without the one being dragged.
    local function OtherTabs()
        local list = {}
        for _, button in ipairs(tabs) do
            if button:IsShown() and button.kind == "tab" and button.key ~= drag.key then
                list[#list + 1] = button
            end
        end
        return list
    end

    -- New position in the tab order: one more than the tabs left of the cursor.
    local function DropIndex(x)
        local index = 1
        for _, button in ipairs(OtherTabs()) do
            if x > button:GetLeft() - strip:GetLeft() + button:GetWidth() / 2 then
                index = index + 1
            end
        end
        return index
    end

    local function StopDrag()
        local current = drag
        if current then
            drag = nil
            strip:SetScript("OnUpdate", nil)
            insert:Hide()
            current.button:SetAlpha(1)
        end
        return current
    end
    strip:SetScript("OnHide", StopDrag) -- closed while the button is down: no OnMouseUp comes

    -- Called from the tab's OnMouseUp, which WoW sends before OnClick.
    local function FinishDrag()
        local current = StopDrag()
        if current and current.moving then
            current.button.dragged = true
            drag = current
            local position = DropIndex(CursorX())
            drag = nil
            addon:SetTabPosition(current.key, position)
            UI.Changed({ reorder = true })
            UI.SetStatus("Tab order saved.")
        end
    end

    local function UpdateDrag()
        if not drag then
            strip:SetScript("OnUpdate", nil)
            return
        end
        local x = CursorX()
        if not drag.moving and math.abs(x - drag.startX) > 4 then
            drag.moving = true
            drag.button:SetAlpha(0.6)
            Kit.HideTip()
        end
        if drag.moving then
            local others = OtherTabs()
            local target = others[DropIndex(x)]
            insert:ClearAllPoints()
            if target then
                insert:SetPoint("BOTTOMRIGHT", target, "BOTTOMLEFT", 0, 2)
            elseif others[#others] then
                insert:SetPoint("BOTTOMLEFT", others[#others], "BOTTOMRIGHT", 0, 2)
            else
                insert:SetPoint("BOTTOMLEFT", drag.button, "BOTTOMLEFT", 0, 2)
            end
            insert:Show()
        end
    end

    local function TabButton(index)
        local button = tabs[index]
        if button then
            return button
        end
        button = CreateFrame("Button", nil, strip)
        button:SetHeight(STRIP_HEIGHT)
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button.bg = Kit.Shape(button, "BACKGROUND", 1, 0, R.md, true)
        button.bar = button:CreateTexture(nil, "ARTWORK")
        button.bar:SetHeight(S.half)
        button.bar:SetPoint("TOPLEFT", R.md, 0)
        button.bar:SetPoint("TOPRIGHT", -R.md, 0)
        button.bar:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
        button.outline = CreateFrame("Frame", nil, button)
        button.outline:SetAllPoints()
        for _, side in ipairs({ "LEFT", "TOP", "RIGHT" }) do
            local line = Kit.Divider(button.outline, side ~= "TOP", Kit.LINE_ALPHA.strong)
            if side == "TOP" then
                line:SetPoint("TOPLEFT", S.xs, 0)
                line:SetPoint("TOPRIGHT", -S.xs, 0)
            else
                line:SetPoint("TOP" .. side, 0, -S.xs)
                line:SetPoint("BOTTOM" .. side, 0, 0)
            end
        end
        button.label = Kit.Text(button, "button", "text2")
        button.label:SetJustifyH("CENTER")
        button:SetScript("OnEnter", function(self)
            PaintTab(self)
            if self.tip then
                Kit.ShowTip(self, self.tip)
            end
        end)
        button:SetScript("OnLeave", function(self)
            PaintTab(self)
            Kit.HideTip()
        end)
        button:SetScript("OnMouseDown", function(self, mouseButton)
            self.dragged = nil -- let go beside the tab, the last drag had no OnClick
            if mouseButton == "LeftButton" and self.kind == "tab" then
                drag = { key = self.key, button = self, startX = CursorX() }
                strip:SetScript("OnUpdate", UpdateDrag)
            end
        end)
        button:SetScript("OnMouseUp", function(self, mouseButton)
            if mouseButton == "LeftButton" then
                FinishDrag()
            end
        end)
        button:SetScript("OnClick", function(self, mouseButton)
            if self.dragged then
                self.dragged = nil
                return
            end
            if self.kind == "plus" then
                PlusMenu(self)
                return
            end
            if mouseButton == "RightButton" then
                if UI.state.sel ~= self.key then
                    UI.Select(self.key)
                end
                TabMenu(self)
                return
            end
            if UI.state.sel ~= self.key then
                UI.Select(self.key)
            end
        end)
        button:SetScript("OnDoubleClick", function(self)
            if self.kind == "tab" or self.kind == "main" then
                preview:StartRename(self)
            end
        end)
        tabs[index] = button
        return button
    end

    function preview:RefreshStrip()
        local items = StripItems()
        local natural, total = {}, 0
        for index, item in ipairs(items) do
            local button = TabButton(index)
            button.key, button.kind, button.off = item.key, item.kind, item.off
            if button.icon then
                button.icon:Hide()
            end
            local iconName = (item.kind == "main" and "home") or (item.kind == "combat" and "lock")
                or (item.kind == "ghost" and "eye-off") or (item.kind == "plus" and "plus") or nil
            if iconName then
                button.icons = button.icons or {}
                button.icons[iconName] = button.icons[iconName] or Kit.Icon(button, iconName, (item.kind == "ghost" or item.kind == "plus") and Kit.ICON.sm or Kit.ICON.xs)
                button.icon = button.icons[iconName]
                button.icon:Show()
            end
            Kit.SetText(button.label, item.name or "")
            local width
            if item.kind == "ghost" or item.kind == "plus" then
                width = STRIP_HEIGHT
            else
                button.label:ClearAllPoints() -- measured whole, not as it was laid out last time
                width = Kit.Clamp(Kit.Snap(button.label:GetStringWidth() + S.lg + (iconName and S.lg or 0)), TAB_MIN, TAB_MAX)
            end
            natural[index] = width
            total = total + width + TAB_GAP

            if item.kind == "ghost" then
                button.tip = "Combat Log (hidden)."
            elseif item.kind == "plus" then
                button.tip = #addon:GetTabOrder() >= addon.MAX_TABS and ("You have " .. addon.MAX_TABS .. " tabs, the most allowed.") or "New Tab"
            elseif item.kind == "main" then
                button.tip = "Main tab. Always first and always on."
            elseif item.kind == "combat" then
                button.tip = "Combat Log. You can hide it, nothing else."
            elseif item.off then
                button.tip = "Off. Click to edit, right-click to turn on."
            else
                button.tip = nil
            end
            button:Show()
        end
        for index = #items + 1, #tabs do
            tabs[index]:Hide()
        end

        -- If they don't fit, the widest tab gives way first, so as few names as possible are cut.
        while total > WIDTH do
            local widest
            for index, item in ipairs(items) do
                if item.kind ~= "ghost" and item.kind ~= "plus" and natural[index] > (widest and natural[widest] or TAB_MIN) then
                    widest = index
                end
            end
            if not widest then
                break
            end
            natural[widest] = natural[widest] - S.xs
            total = total - S.xs
        end

        local x = 0
        for index, item in ipairs(items) do
            local button = tabs[index]
            local width = natural[index]
            button:SetWidth(width)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, 0)
            x = x + width + TAB_GAP
            if button.icon then
                button.icon:ClearAllPoints()
                if item.kind == "ghost" or item.kind == "plus" then
                    button.icon:SetPoint("CENTER")
                else
                    button.icon:SetPoint("LEFT", S.sm, 0)
                end
            end
            button.label:ClearAllPoints()
            if button.icon and button.icon:IsShown() and item.kind ~= "ghost" and item.kind ~= "plus" then
                button.label:SetPoint("LEFT", button.icon, "RIGHT", S.xs, 0)
                button.label:SetPoint("RIGHT", -S.sm, 0)
            else
                button.label:SetPoint("LEFT", S.sm, 0)
                button.label:SetPoint("RIGHT", -S.sm, 0)
            end
            PaintTab(button)
        end
    end

    function preview:StartRename(button)
        if not renamer then
            renamer = Kit.Input(strip, 112, { height = Kit.HEIGHT.sm })
            renamer:SetFrameLevel(strip:GetFrameLevel() + 10)
            renamer:SetScript("OnEnterPressed", function(self)
                local ok, err = addon:RenameTab(self.key, self:GetText())
                if not ok then
                    self:SetError(true)
                    UI.SetStatus(err, true)
                    return
                end
                self.done = true
                self:ClearFocus()
                self:Hide()
                UI.Changed()
            end)
            renamer:SetScript("OnEscapePressed", function(self)
                self.done = true
                self:ClearFocus()
                self:Hide()
            end)
            renamer:HookScript("OnEditFocusLost", function(self)
                if not self.done then
                    self:GetScript("OnEnterPressed")(self)
                    if self:IsShown() then
                        self.done = true
                        self:Hide()
                    end
                end
            end)
        end
        renamer.key = button.key
        renamer.done = false
        renamer:SetError(false)
        renamer:ClearAllPoints()
        renamer:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, S.half)
        renamer:SetWidth(math.max(112, button:GetWidth()))
        renamer:SetText(addon:GetTabName(button.key))
        renamer:Show()
        renamer:SetFocus()
        renamer:HighlightText()
    end

    -----------------------------------------------------------------------
    -- Body
    -----------------------------------------------------------------------

    function preview:RefreshBody()
        local key = UI.state.sel
        messages:Clear()
        local lines = BuildLines(key)
        for _, line in ipairs(lines) do
            messages:AddMessage(line[1], line[2], line[3], line[4])
        end
        local tab = key ~= "combat" and addon:GetTab(key)
        empty:SetShown(#lines == 0)
        offOverlay:SetShown(tab and key ~= "main" and not tab.enabled or false)
        previewOnly:SetShown(not addon:GetProfile().active)
    end

    function preview:Refresh()
        preview:RefreshLook()
        preview:RefreshStrip()
        preview:RefreshBody()
    end

    return preview
end

function UI.ConfirmDeleteTab(key)
    local tab = addon:GetTab(key)
    if not tab then
        return
    end
    Kit.Confirm("Delete Tab", "Delete the " .. tab.name .. " tab? Its chat window closes.", "Delete", true, function()
        local order = addon:GetTabOrder()
        local index = addon.IndexOf(order, key)
        addon:DeleteTab(key)
        UI.state.sel = order[index] or order[index - 1] or "main"
        UI.Changed()
        UI.SetStatus("Deleted " .. tab.name .. ".")
    end)
end
