-- Kit tokens: the numbers every addon of ours shares. The design sheet is design\tokens.md;
-- change a value here and in the sheet together (design\tests check the grid and the contrast
-- of what is here; tools\palette_check.py checks a whole palette).
--
-- Grid: every size, gap and offset is a multiple of 4. A step of 2 is allowed for small
-- side adjustments (icon insets, the gap between a label and its hint). Hairlines are 1.
local addonName, ns = ...

local Kit = ns.Kit or {}
ns.Kit = Kit
Kit.ADDON = addonName
Kit.VERSION = 1

-- Spacing. Paddings, gaps and offsets come from this list.
Kit.SPACE = {
    half = 2,     -- side adjustments only
    xs = 4,
    sm = 8,
    md = 12,
    lg = 16,
    xl = 20,      -- window padding
    xxl = 24,
    section = 32, -- between groups of settings
    page = 40,
}

-- Corner radius. A control inside a 1 px border gets radius - 1 for its fill.
Kit.RADIUS = {
    sm = 4,  -- tooltips, inputs inside a table, small tags
    md = 8,  -- buttons, inputs, dropdowns, cards, menus, dialogs
    lg = 12, -- windows, toasts, floating panels
}

-- Heights of controls. Width follows the content, rounded up to a multiple of 4.
Kit.HEIGHT = {
    xs = 20, -- switch track
    sm = 24, -- small button, chip, menu header
    md = 28, -- input, dropdown, segmented, icon button, menu row
    lg = 32, -- default button
    xl = 40, -- the one main action of a screen
}

-- Rows in lists and tables.
Kit.ROW = {
    dense = 28, -- tables of numbers
    normal = 32, -- lists, settings rows without a description
    comfy = 40, -- rows with an icon
    rich = 48, -- rows with a title and a second line
}

-- Square icon sizes. 14 is the one side step (a 14 icon in a 28 button keeps 7 px each side;
-- prefer 16).
Kit.ICON = { xs = 12, sm = 16, md = 20, lg = 24, xl = 32, item = 40 }

-- Window chrome.
Kit.WINDOW = {
    pad = 20,       -- content inset from the window edge
    header = 56,    -- title bar (72 when it carries a subtitle line and a logo of 40)
    footer = 44,    -- status line and secondary actions
    gap = 16,       -- between panels inside the window
}

-- Type roles: font file, size, colour token. Sizes go in steps of 2; nothing is smaller than 12.
-- Bundled fonts (SIL OFL, licences in Media\Kit\Fonts\licenses): Manrope for everything, Cinzel
-- only for the addon's name in its window header. Our Manrope files have even digits by default.
Kit.TYPE = {
    wordmark = { "Cinzel-SemiBold", 20, "text1" }, -- the addon's name, window header only
    title = { "Manrope-SemiBold", 16, "text1" },     -- dialog and panel titles
    heading = { "Manrope-SemiBold", 14, "text1" },   -- card titles, settings group names
    body = { "Manrope-Regular", 14, "text1" },       -- paragraphs, list primary text
    button = { "Manrope-SemiBold", 12, "text1" },    -- button labels
    control = { "Manrope-Medium", 12, "text2" },     -- chips, segments, dropdown values, menu rows
    small = { "Manrope-Regular", 12, "text2" },      -- meta lines, table cells, descriptions
    number = { "Manrope-SemiBold", 12, "text1" },    -- values that matter (gold, item level)
    caption = { "Manrope-SemiBold", 12, "text3" },   -- section labels, upper case
}

-- Motion. Arriving things ease out, leaving things ease in and are faster. Switches and menus
-- spring over base: there in 100 ms, a small step too far, then back.
Kit.DUR = { micro = 0.12, short = 0.20, base = 0.28, long = 0.42 }
Kit.STAGGER = 0.022

-- Soft shadow under what floats (Kit.Shadow): how far it spreads outside the frame, how far it
-- reaches under it (a third of spread, at least the corner radius), how far it drops, its alpha.
Kit.SHADOW = {
    tip = { spread = 12, inner = 4, drop = 4, alpha = 0.45 },     -- tooltips
    menu = { spread = 24, inner = 8, drop = 8, alpha = 0.50 },    -- menus
    window = { spread = 48, inner = 16, drop = 16, alpha = 0.55 }, -- windows, dialogs
}

-- Colours, as hex. Kit.Build turns them into { r, g, b, a } tables in Kit.C.
-- The palette is Rosé Pine (main), fixed for our rules (chosen 2026-12-14; design\palettes.html):
-- its own surfaces, iris, gold and love, with the text lifted to read on every surface, a darker
-- pressed step, menus on Rosé Pine's overlay, and a mint-teal for success. Licence at the end.
Kit.HEX = {
    -- Surfaces, darkest first.
    bg0 = "191724", -- window base (Rosé Pine base)
    bg1 = "1F1D2E", -- panels, cards, controls at rest (surface)
    bg2 = "26233A", -- hover, raised (overlay)
    bg3 = "2B293E", -- pressed, selected segment (ours: between overlay and highlight med)
    pop = "26233A", -- menus, tooltips and dialogs that float over the window (overlay)

    -- Text. Contrast on bg1 / bg3: text1 14.2 / 12.1, text2 8.3 / 7.1, text3 5.3 / 4.5, off 3.2 / 2.7.
    text1 = "EEECFE", -- main text (Rosé Pine text, lifted)
    text2 = "B8B4D3", -- secondary text (subtle, lifted)
    text3 = "938FAD", -- faint: section labels, hints (muted, lifted)
    off = "6E6A86",   -- disabled (Rosé Pine muted)

    -- Meaning. Never the accent for these, and never only colour: a word or a sign goes with it.
    danger = "EB6F92",      -- the red itself: error borders, badges (love)
    dangerText = "EB6F92",  -- errors as text; a destructive button on hover (love)
    dangerQuiet = "EA9A97", -- a destructive action at rest: muted on purpose, red means "go" too (Rosé Pine moon's rose)
    warning = "F6C177",     -- something is missing or wears out (gold)
    success = "30DCC0",     -- done, gained (ours: between foam and pine; Rosé Pine has no green)
    loss = "EB6F92",        -- money or numbers going down (data, not an error) (love)
}

-- Borders and lines: white at an alpha, pre-blended over the surface they sit on.
Kit.LINE_ALPHA = { subtle = 0.06, normal = 0.12, strong = 0.24 }

-- Accents. Each addon has one, and it is the addon's identity. Pick it from this list: each one
-- passes design\tools\palette_check.py on these surfaces (above 4.5:1 on every surface, clear of
-- item quality colours and of the meaning colours above).
Kit.ACCENTS = {
    iris = "C4A7E7",      -- Rosé Pine's own accent
    violet = "ACA9FE",    -- Chat Tabs Organizer, Quiet Ledger (lighter than their 8A84F2, which sits near Rare and Epic)
    moonstone = "B5BFE8", -- Coveted (paler than 9FB4FF, which sat near Heirloom)
    rose = "EAACC8",      -- dusty, kept apart from the love red
}
Kit.DEFAULT_ACCENT = "iris"

-- The colour palette is based on Rosé Pine (rosepinetheme.com), used under the MIT licence:
--
-- MIT License
--
-- Copyright (c) 2023 Rosé Pine
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy
-- of this software and associated documentation files (the "Software"), to deal
-- in the Software without restriction, including without limitation the rights
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
-- copies of the Software, and to permit persons to whom the Software is
-- furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in all
-- copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.
