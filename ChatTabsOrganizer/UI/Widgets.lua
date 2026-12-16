local _, addon = ...
local Kit = addon.Kit
local C = Kit.C

Kit.TITLE = addon.DISPLAY_NAME
Kit.Build("violet")

-- The settings window's own functions, shared between its files. Everything is drawn with the kit
-- (UI\Kit, copied from the shared design: never edit it here); this file adds what the kit lacks.
local UI = {}
addon.UI = UI

---------------------------------------------------------------------------
-- Color swatch
---------------------------------------------------------------------------

function UI.Swatch(parent, getColor, setColor)
    local swatch = CreateFrame("Button", nil, parent)
    swatch:SetSize(Kit.HEIGHT.sm, Kit.HEIGHT.sm)
    swatch.border = Kit.Shape(swatch, "BACKGROUND", 1, 0, Kit.RADIUS.sm)
    swatch.border:SetColor(C.borderStrong)
    swatch.fill = Kit.Shape(swatch, "BACKGROUND", 2, 1, Kit.RADIUS.sm - 1)

    function swatch:Refresh()
        local color = getColor()
        self.fill:SetColor(color.r, color.g, color.b, math.max(0.25, color.alpha))
    end

    swatch:SetScript("OnEnter", function(self) self.border:SetColor(C.text2) end)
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
