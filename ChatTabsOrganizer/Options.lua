local _, addon = ...
local Kit = addon.Kit

-- The entry under Options > AddOns only opens the addon's own window.
function addon:RegisterSettingsEntry()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        return
    end

    local panel = CreateFrame("Frame")

    local logo = panel:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(addon.MEDIA .. "Textures\\logo")
    logo:SetSize(64, 64)
    logo:SetPoint("TOP", 0, -Kit.SPACE.page)

    local title = Kit.Text(panel, "wordmark")
    title:SetPoint("TOP", logo, "BOTTOM", 0, -Kit.SPACE.md)
    title:SetText(addon.DISPLAY_NAME)

    local note = Kit.Text(panel, "small", "text2")
    note:SetPoint("TOP", title, "BOTTOM", 0, -Kit.SPACE.sm)
    note:SetText("Settings open in their own window.")

    local open = Kit.Button(panel, "Open Settings", { variant = "primary" })
    open:SetPoint("TOP", note, "BOTTOM", 0, -Kit.SPACE.lg)
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() then
            HideUIPanel(SettingsPanel)
        end
        addon:OpenWindow()
    end)

    local hint = Kit.Text(panel, "small", "text3")
    hint:SetPoint("TOP", open, "BOTTOM", 0, -Kit.SPACE.md)
    hint:SetText(addon.COMMAND)

    local category = Settings.RegisterCanvasLayoutCategory(panel, addon.DISPLAY_NAME)
    Settings.RegisterAddOnCategory(category)
    self.settingsCategory = category
end
