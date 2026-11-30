local _, addon = ...
local UI = addon.UI

-- The entry under Options > AddOns only opens the addon's own window.
function addon:RegisterSettingsEntry()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        return
    end

    local panel = CreateFrame("Frame")

    local logo = panel:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(addon.MEDIA .. "Textures\\logo")
    logo:SetSize(64, 64)
    logo:SetPoint("TOP", 0, -60)

    local title = UI.Text(panel, 20, "title", 0.95)
    title:SetPoint("TOP", logo, "BOTTOM", 0, -14)
    title:SetText(addon.DISPLAY_NAME)

    local note = UI.Text(panel, 12, "regular", 0.6)
    note:SetPoint("TOP", title, "BOTTOM", 0, -8)
    note:SetText("Settings open in their own window.")

    local open = UI.Button(panel, "Open Settings", "primary", 220, 32)
    open:SetPoint("TOP", note, "BOTTOM", 0, -18)
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() then
            HideUIPanel(SettingsPanel)
        end
        addon:OpenWindow()
    end)

    local hint = UI.Text(panel, 11, "regular", 0.45)
    hint:SetPoint("TOP", open, "BOTTOM", 0, -10)
    hint:SetText(addon.COMMAND)

    local category = Settings.RegisterCanvasLayoutCategory(panel, addon.DISPLAY_NAME)
    Settings.RegisterAddOnCategory(category)
    self.settingsCategory = category
end
