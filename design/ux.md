# Chat Tabs Organizer: UX and visual design spec

Status: design spec for the settings redesign. No addon code is changed by this document.
Targets: WoW Retail 12.1.5 (Interface 120105) and WoW Forever 1.60.1 (Interface 16001).
Companion docs: `design/wording.md` (all final strings). Labels in this file are working labels; where wording.md already has the string, this file uses it.

Units: every size below is in **window units (u)**. At Window Scale 100% one unit is one physical screen pixel on a 1080-pixel-tall screen, and proportionally more on taller screens (see 7.1). Colors are `#RRGGBB @ alpha` (alpha 0 to 1).

---

## 0. Key decisions

1. **One standalone window, one page, no sidebar.** The addon has about 15 settings and one big object (the tab list). A sidebar would be empty furniture. The window is: header, a fake chat window on the left, an inspector on the right, footer.
2. **The fake chat window is the tab editor.** Its tab strip mirrors the real dock. Click a tab to edit it, drag to reorder, double-click to rename, right-click for a menu, "+" to add.
3. **The inspector has three underline tabs: Tab, Appearance, Behavior.** The fake chat stays visible whichever is open, so appearance changes are previewed live next to the controls that make them.
4. **Real chat rendering in the preview.** The body is a real `ScrollingMessageFrame` fed with Blizzard's own format strings (`CHAT_*_GET`, `[n. Channel]` prefixes) and colors from `ChatTypeInfo` at runtime, in the player's chosen chat font and size, on a background drawn with their chosen color and opacity.
5. **Chips, not checkbox grids.** Message types and channels are pill chips in groups. A chip carries a dot in that message type's chat color, so chips and preview lines visibly match.
6. **Own textures, own icons, one bundled OFL font (Inter).** WoW Forever swaps many Retail atlas names for its own art, so atlases would look different per client. We ship small generated white textures (pills, circles, rounded rects, icons) tinted with vertex color, so both clients look identical.
7. **Pixel-perfect root.** The window's root frame is scaled so one unit maps to a whole number of physical pixels, with a Window Scale control (75 to 150%) on top of an automatic baseline per screen height.
8. **The Blizzard Settings entry becomes a stub** with one button that opens the window.

---

## 1. Window structure

### 1.1 Frame

| Part | Size (u) | Notes |
|---|---|---|
| Window | 1040 x 700 | Global name `ChatTabsOrganizerWindow` (needed for `UISpecialFrames`). Strata `HIGH`, `SetToplevel(true)`, movable, clamped to screen. |
| Header | full width x 72 | Drag handle for moving the window. |
| Banner slot | full width x 32, only when shown | Addon off / in combat / first-run notices. Pushes content down; window grows by 32 rather than squeezing content. |
| Content | full width x 572 | Padding 20 on all sides. Left column 600 wide (fake chat), gap 16, right column 384 wide (inspector). |
| Footer | full width x 56 | 1px top divider. |

Background layers (back to front):
1. Drop shadow: `shadow-24` 9-slice texture, 24u outside the window, black @ 0.55.
2. Window fill: `#0E0F14 @ 0.97`, rounded 8 (rr-8 9-slice).
3. Header fill: vertical gradient `#1A1B26 @ 1` (top) to `#12131A @ 1` (bottom), clipped to the top corners. A second, very soft accent glow: `glow-256` texture, accent @ 0.10, 520 x 160, anchored to the header's top-left at (-80, 60). This is our version of EllesmereUI's banner art without shipping a large image.
4. Window border: 1px, `#FFFFFF @ 0.08`, rounded 8 (rro-8 outline 9-slice).
5. Header/footer dividers: 1px, `#FFFFFF @ 0.06`.

### 1.2 Header (72 high)

Left, from x = 20:
- Logo 36 x 36, vertically centered (`Media\Logo64.tga`, made from `assets/chat-tabs-organizer-logo.svg`).
- 12 gap, then the title "Chat Tabs Organizer", Inter SemiBold 20, `#FFFFFF @ 0.95`, top at y = 16.
- Subtitle under it, 4 gap: "Click a tab to edit it. Changes apply right away.", Inter Regular 12, `#FFFFFF @ 0.55`.

Right, from the right edge inward (right padding 16):
- Close button 28 x 28 (icon button, `x` icon 14).
- 12 gap, then Window Scale group: label "Window Scale" (Inter Regular 12 @ 0.55), 8 gap, slider 96 wide (thin track variant), 8 gap, value "100%" (Inter SemiBold 12 @ 0.9, 36 wide, right-aligned). Wheel over the group steps 5%.
- 1px vertical divider 20 high @ 0.08, 16 gap each side.
- Master switch: label "Addon Active" (Inter Regular 12 @ 0.7) + toggle 36 x 20.

The whole header except its controls is a drag area (`RegisterForDrag("LeftButton")`, `StartMoving`/`StopMovingOrSizing` on the window).

### 1.3 Footer (56 high)

- Left, x = 20: "Reload UI" secondary button 112 x 30. Then 16 gap, then the **chat window meter** (see 5.17): 10 pips + "7/10 chat windows" (Inter 11 @ 0.55).
- Center-left (after the meter, 24 gap): a transient status line (Inter 12 @ 0.7) for results such as "Updated 4 tabs." It fades out after 4 s (alpha 1 to 0 over 0.4 s). Errors stay until the next action and use the danger color.
- Right, 20 from the edge: "Close" button, 112 x 30, accent-outline style (see 5.8, "primary outline"), like the reference's Close button.

No "Apply" button in the footer: everything applies live. "Apply Now" lives in the Behavior pane for the rare manual case.

### 1.4 Content: left column (600 x 532 inner)

```
y=0    tab strip          600 x 28
y=28   chat body          600 x 448   (the fake chat)
y=476  edit box (decor)   600 x 28
y=512  hint line          600 x 20    "Drag tabs to reorder. Right-click for more."
```

### 1.5 Content: right column, the inspector (384 x 532 inner)

```
y=0    underline tab strip   384 x 36   Tab | Appearance | Behavior
y=36   divider               384 x 1
y=37   pane (scrolls)        384 x 495
```

The inspector sits on a panel: `#15161E @ 0.85`, rounded 6, border 1px `#FFFFFF @ 0.06`. Pane padding: 16 left/right, 12 top, 16 bottom. Scrollbar: 4 wide, inside the right padding (see 5.15).

The first underline tab is labelled with the selected tab's name (for example "Guild"), not the word "Tab", so it reads as "you are editing Guild". Max width 150, truncated with an ellipsis.

### 1.6 Pages: why no sidebar

There is one page. Everything a player touches is visible at once: the tabs (left), the selected tab or the look or the behavior (right). Three inspector tabs replace EllesmereUI's sidebar plus top tab strip. Adding a sidebar would add a click before every task without adding content.

### 1.7 Blizzard Settings entry

`Settings.RegisterCanvasLayoutCategory(frame, "Chat Tabs Organizer")` + `Settings.RegisterAddOnCategory`. The canvas shows, centered horizontally, top at 60:
- Logo 64 x 64.
- Title "Chat Tabs Organizer" (GameFontNormalHuge or Inter SemiBold 20).
- One line (12 @ 0.6): "Settings open in their own window."
- Primary button 220 x 32: "Open Settings". On click: `HideUIPanel(SettingsPanel)` (verified: `SettingsPanel` frame exists in both clients), then open our window.
- Small hint under it (11 @ 0.45): "/ctabs".

`/ctabs` with no argument opens the window (see wording.md, slash help).

---

## 2. The fake chat window

### 2.1 What it mirrors

The strip shows the real dock as it is now, in the real left-to-right order, plus the addon's tabs that are off (as ghosts, in their configured slot) so they can be turned on and reordered.

Order rule (matches what `OrderDock` produces):
1. Main tab (ChatFrame1). Fixed.
2. Combat Log (ChatFrame2), visible or as a hidden ghost. Fixed.
3. Voice transcription (ChatFrame3, Retail) only if it is currently shown. Fixed.
4. Your other tabs (windows the player made outside the addon), in dock order. Fixed (we don't move them).
5. The addon's tabs (default and custom), in `db.tabOrder`, on and off. Draggable among themselves only.
6. The "+" tab.

Floating (undocked) windows: shown after the "+" tab, separated by a 1px vertical divider 16 high @ 0.12, each with a small `float` icon (10) before the label. They are informational; clicking selects them read-only.

Data sources at runtime: `GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES` for real docked order, `GetChatWindowInfo(id)` for names/shown, `FCF_IsChatWindowIndexActive(id)` for active state (verified in both clients' FloatingChatFrame.lua), `charDB.owned` to map addon tabs to frames.

### 2.2 Tab strip (600 x 28)

Background: none (the scene shows through, like the real chat whose tabs float above the frame).

Tab metrics: height 26 (bottom-aligned, so selected tab touches the body), horizontal padding 12, label Inter SemiBold 12, min width 44, max width 120. Gap between tabs 2. Corner radius 6 on the top corners only (rr-6-top 9-slice).

| Tab kind | Rest | Hover | Selected |
|---|---|---|---|
| Addon tab, on | no fill; label `#FFFFFF @ 0.62` | fill `#FFFFFF @ 0.06`; label @ 0.88 | fill = chat background color at (opacity + 0.12, max 0.95), merges into the body (no bottom edge); label @ 1.0; 2px accent bar along the top edge, inset 6 left/right |
| Addon tab, off | dashed outline 1px `#FFFFFF @ 0.18` (dash texture), no fill; label @ 0.36 | outline @ 0.30; label @ 0.6 | as selected, but label @ 0.6 and the accent bar is replaced by a 2px dashed accent bar @ 0.6 |
| Addon tab, could not open (window limit) | as on, plus a 6px danger dot after the label | same | same; tooltip says why |
| Main tab | as "on", plus `lock` icon 10 @ 0.5 before the label (4 gap) | same | same |
| Combat Log, shown | as main tab | same | same |
| Combat Log, hidden | ghost slot 28 wide: dashed outline @ 0.14, `eye-off` icon 12 @ 0.4 centered, no label | outline @ 0.3, icon @ 0.8, tooltip "Combat Log (hidden)" | selected look, icon @ 1.0 |
| Your other tabs | as "on", plus a 6px hollow ring (`ring-6`) @ 0.5 before the label | same | same, accent bar in `#FFFFFF @ 0.5` instead of accent (they are not ours) |
| "+" | 26 x 26, `plus` icon 12 @ 0.6, no fill | fill @ 0.06, icon in accent | n/a. Disabled at 10 tabs: icon @ 0.2, tooltip from wording.md |

Overflow: if the tabs don't fit in 600, shrink all tabs equally down to min width 44 (labels truncate with "..."). If still too wide, the strip scrolls horizontally: 18 x 26 chevron buttons appear at both ends (`chevron-left/right` 10), mouse wheel over the strip scrolls 60 per notch, and selecting a tab scrolls it into view (tween 0.15 s).

### 2.3 Tab interactions

| Action | Result |
|---|---|
| Click | Select. Inspector switches to the Tab pane only if the Tab pane was already open; on Appearance/Behavior the preview just changes tab (so you can compare looks per tab). The first inspector tab's label updates to the tab name either way. |
| Double-click (addon tab) | Inline rename: an edit box replaces the label in place (same font, 1px accent border, text selected). Width grows with text up to 160. Enter commits, Esc cancels, clicking elsewhere commits. Invalid name: border turns danger, a tooltip-style error bubble appears under the tab (wording.md errors), the box shakes (see 5.18), focus stays. |
| Double-click (other kinds) | Nothing (tooltip explains on hover). |
| Drag (addon tab) | Press, move 4+ u horizontally to start. The tab lifts: a copy follows the cursor (alpha 0.85, shadow-8 under it, y locked to the strip). The original slot collapses to 0 width over 0.12 s. A 2 x 22 accent insertion bar shows at the nearest valid gap (between addon tabs only). Release: tabs slide to their new places (0.12 s, out-cubic) and the order is saved and applied. Esc during drag cancels. Drag outside the strip by more than 40 u vertically: shows the "no drop" state (insertion bar hidden, copy @ 0.5); release cancels. |
| Right-click | Context menu at the cursor (5.13). |
| Hover | Tooltip after 0.35 s with tab kind and state (wording.md "Chat preview" strings). |
| Click "+" | Creates a custom tab, selects it, opens the Tab pane, and immediately starts inline rename on the new tab. New tabs start **on** (open question 4 in wording terms: if the settings agent keeps "off", the tab appears as a ghost instead). |

Keyboard reorder: not via arrow keys (frames that grab keyboard input in WoW risk eating movement keys). Use the context menu's Move Left/Move Right or the inspector's move buttons.

Context menu items by tab kind:
- Addon tab: Rename / Turn Off (or Turn On) / Move Left / Move Right / separator / Remove from Main Tab (check item) / separator / Duplicate (custom tabs; disabled at 10) / Delete (danger; default tabs show it disabled with the wording.md tooltip).
- Main tab: no menu entries except "Hide Combat Log" (check item), to keep one consistent place. (Optional; the toggle also lives in Behavior.)
- Combat Log: "Hide Combat Log" check item.
- Your other tabs: none in v1 (see open question 1).

Move Left/Right are disabled at the ends of the addon group.

### 2.4 Chat body (600 x 448)

Layers, back to front:
1. **Scene**, so opacity is visible: vertical gradient `#2A3247` (top) to `#141822` (bottom), plus two `glow-256` blobs: one accent @ 0.14 at 380 x 380 near top-right, one `#3FB2A0 @ 0.08` at 320 x 320 near bottom-left. Rounded 6 bottom corners. The scene covers strip + body + edit box (so the tab strip also sits on it).
2. **Chat background**: `SetColorTexture(r, g, b, a)` from `appearance.background` (r, g, b, alpha). When "Style Chat Windows" is off, read ChatFrame1's own values with `GetChatWindowInfo(1)` (returns name, fontSize, r, g, b, alpha, shown, ...; Core already reads `shown` as return 7, which fits this order) so the preview shows what the player has.
3. **Lines**: a real `ScrollingMessageFrame` inset 8 left, 8 right, 6 top, 6 bottom:
   - `SetFont(fontFile, mockSize, "")`, `SetShadowOffset(1, -1)`, `SetShadowColor(0, 0, 0, 1)` (Blizzard's chat font has a 1,-1 black shadow; verified in Fonts.xml `NumberFont_Shadow_Med`).
   - `SetFading(false)`, `SetMaxLines(60)`, `SetInsertMode(SCROLLING_MESSAGE_FRAME_INSERT_MODE_BOTTOM)` or the default, `SetJustifyH("LEFT")`, `SetHyperlinksEnabled(false)`, `EnableMouseWheel(false)`.
   - `mockSize` renders at true on-screen size: `fontSize * ChatFrame1:GetEffectiveScale() / mock:GetEffectiveScale()`, clamped 8 to 28. So "14" in the preview is as big as 14 in the real chat.
4. **Empty state** (centered, only when the tab shows nothing): Inter 13 @ 0.5, max width 360, two lines, plus for an off tab a small secondary "Turn On" button 96 x 26 under it.
5. **Off overlay**: when the selected tab is off, the lines are still drawn but the body gets an overlay `#0E0F14 @ 0.45` and a centered pill "This tab is off." with "Turn On".

### 2.5 Sample lines

Content per message type: the preview lines in wording.md section 4. Build each line with Blizzard's own pieces so it is localized and correct on both clients:
- Prefix/format: `ChatFrameUtil.GetOutMessageFormatKey(type)` (returns `_G["CHAT_"..type.."_GET"]`; verified in both branches' ChatFrameUtil.lua line 352). Example: `CHAT_GUILD_GET:format("[Kelzar]") .. "key at 9, need a healer"`.
- Channels: `"[" .. number .. ". " .. displayName .. "] "` then `CHAT_CHANNEL_GET`. Use the player's real channel numbers from `GetChannelList()` when the channel is joined; when not joined, use a plausible number and render the line at 50% color (desaturate: multiply r,g,b by 0.5) to show "not joined yet". Community lines use `ChatFrameUtil.ResolvePrefixedChannelName` when a real community stream is available (verified in both clients).
- Color: `ChatTypeInfo[TYPE].r/g/b`; channels use `ChatTypeInfo["CHANNEL" .. number]`. Important: `ChatTypeInfo` colors are placeholders (white) until `UPDATE_CHAT_COLOR` events arrive (verified: ChatTypeInfoColors.lua initializes them to 1,1,1). Read colors when rendering, never cache, and re-render on `UPDATE_CHAT_COLOR` while the window is shown.
- Names: made-up names from wording.md. If `ChatTypeInfo[TYPE].colorNameByClass` is true, color the name with a fixed fake class per name via `C_ClassColor.GetClassColor(classFile):WrapTextInColorCode(name)` (fall back to `RAID_CLASS_COLORS`).
- Items: wrap item names in quality colors (`ITEM_QUALITY_COLORS[1].hex` for Linen Cloth etc.), plain text, no hyperlink.
- Timestamps: if `ChatFrameUtil.GetTimestampFormat()` returns a format (verified both clients; reads the `showTimestamps` setting), prefix `BetterDate(fmt, fakeTime)` with fake times counting up by 7 to 40 seconds per line.

Which lines show:
- Addon tab: for each message type on that tab, its lines (1 line per type; 2 for Whisper: incoming and an outgoing "To [Kelzar]: ..." line using `CHAT_WHISPER_INFORM_GET`); one line per picked channel; one line per community stream when Communities is on. Order is a fixed, interleaved "script" (so Guild, Trade, Party lines alternate like real chat), not grouped by type. Newest is at the bottom.
- When a chip is turned on, re-render with that type's line(s) moved to the bottom, so the change lands where the eye expects new chat. Body alpha dips 1 to 0.7 to 1 over 0.16 s.
- Main tab: Say, Yell, Emote, System, Loot lines, plus every type that no tab removes. With "Remove from Main Tab" on, removed types are left out and a one-line strip at the bottom of the body says which tabs took them: chips (non-interactive, 18 high) "Guild", "Trade"... each in its tab's selected look. Clicking one selects that tab.
- Combat Log: a few combat-log style lines in its default colors (white/grey), read-only.
- Your other tabs: lines for the types in `frame.messageTypeList` and `frame.channelList` (read-only preview of what that window shows).

### 2.6 Edit box (600 x 28, decorative)

Fill: chat background color at (opacity + 0.10), 1px top border @ 0.08. Text "Say:" in `ChatTypeInfo.SAY` color @ 0.5, Inter 12, x = 10. No mouse. It exists only to make the mock read as a chat window.

### 2.7 Live updates (what re-renders the preview)

| Change | Preview reaction |
|---|---|
| Message chip / channel chip on/off | Re-render lines (2.5) |
| Background color / opacity | Background texture color updates every slider tick (no animation) |
| Font face / size | `SetFont` and re-render |
| Tab renamed / added / deleted / reordered / on-off | Rebuild strip (tweened positions) |
| Real chat changes while open (player docks/renames a window) | Rebuild strip. Hook `FCF_DockUpdate`, `FCF_SetWindowName`, `FCF_Close`, `FCF_OpenNewWindow` with `hooksecurefunc` and refresh only if the window is shown (coalesce to one refresh per frame) |
| `CHANNEL_UI_UPDATE`, `UPDATE_CHAT_COLOR`, `UPDATE_CHAT_COLOR_NAME_BY_CLASS` | Re-render lines and channel chips (events verified in Mainline ChatFrameOverrides.lua, both branches) |

---

## 3. Tab inspector (first inspector tab)

### 3.1 Layout, addon tab selected (384 wide panel, 352 content width)

```
[Name input .............................. 236] [16] Show Tab [toggle 36x20]
Default Tab badge   ·  "On, window 5"                       (status line, 11 @ 0.5)
--------------------------------------------------------------------------
MESSAGES                                                     Clear (link)
Nearby       (chip) (chip) (chip)
Guild        (chip) (chip) (chip)
Group        (chip) (chip) (chip) (chip)
Whispers     (chip) (chip)
Communities  (chip "All Communities")  -> community picker when on
Loot         (chip) (chip) (chip) (chip)
Other        (chip) (chip) (chip)
--------------------------------------------------------------------------
CHANNELS
Joined       (chip 2. Trade) (chip 3. Services) (chip 1. General) ...
Not Joined   row: Services        [Join] [x]
[Add a channel input ............... 268] [Add 76]
Trade also matches Trade - City.                              (hint)
--------------------------------------------------------------------------
Remove from Main Tab                                    [toggle]
--------------------------------------------------------------------------
[<] [>]  Move                         [Duplicate]   [Delete Tab]   (action bar)
```

Detailed metrics:
- **Name row** (height 32): text input 236 x 32 (Inter 14), placeholder "Tab name", max 30 letters. Commit on Enter or focus loss; Esc reverts. Right side: label "Show Tab" (12 @ 0.7) + toggle.
- **Status line** (height 20, 6 below): kind badge (5.10: "Default Tab" or "Custom Tab") + 8 gap + state text 11 @ 0.5: "On", "Off", "On, couldn't open: chat window limit" (danger color).
- **Section header** MESSAGES, 20 above, 10 below (5.11). Right side "Clear" text button (11, accent @ 0.8, hover 1.0) turns every message chip of this tab off.
- **Group rows**: left label column 84 wide, Inter 11 @ 0.45, top-aligned with the first chip row. Chips flow in the remaining 268 width, wrap to new lines, gap 6 horizontal and 6 vertical. 8 between groups.
- Groups and members from wording.md (Nearby, Guild, Group, Whispers, Communities, Loot, Other). A type whose `ChatTypeGroup` doesn't exist in the running client is not shown (current `GroupExists` behavior). A group with no members left is not shown.
- **Chip** (5.6): 6px dot in the type's `ChatTypeInfo` color, then label.
- **Taken elsewhere**: if another addon tab also shows this type, the chip shows a suffix in 11 @ 0.45 after the label: "in Guild" (the other tab's name, truncated to 10 chars) or "in 2 tabs". Tooltip lists them. It stays clickable: showing a type in two tabs is allowed in WoW. If "Remove from Main Tab" is on for a tab that takes it, the main tab's preview reflects it.
- **Communities**: the "All Communities" chip. When on, a sub-block appears under it (indent 84, unroll animation 0.18 s): if the player is in communities, each community as a label row (12 @ 0.8) with its streams as small chips (height 20, font 11) under it. While "All Communities" is on, these are shown checked and disabled (@ 0.5), meaning "all of them, including future ones". Turning "All" off enables picking. (Per-stream routing needs logic support; if the settings agent drops it, show only the "All Communities" chip.) Empty: "You're not in any communities." 12 @ 0.45.
- **CHANNELS**: section header, then:
  - "Joined" row: chips for every channel from `GetChannelList()` in channel-number order. Label shows the number dim: "2." @ 0.45 + "Trade" @ normal. Dot color = `ChatTypeInfo["CHANNEL"..n]`. On = this tab shows it.
  - "Not Joined" rows (only when this tab picks channels the player isn't in): row height 28, name 13 @ 0.8, right side "Join" small secondary button 56 x 22 and an `x` icon button 22 x 22 (remove from this tab). Join calls `JoinChannelByName(name)`; the row shows a spinner-dot pulse until `CHANNEL_UI_UPDATE` moves it to Joined (timeout 5 s, then back to the Join button).
  - Add row: input 268 x 28 (placeholder "Add a channel") + "Add" secondary button 76 x 28. Enter = Add. Adds to this tab; if joined it appears as an on chip, otherwise as a Not Joined row. Duplicate or empty: inline error under the input (11, danger).
  - Hint 11 @ 0.45: "Trade also matches Trade - City."
  - Empty state when not in any channel: 12 @ 0.45 "You're not in any channels. Add one above."
- **Remove from Main Tab** row (height 40, 18 above with a divider): label 13 @ 0.9 + toggle. If the settings agent keeps only the global switch, this row becomes a read-only line "Removed from main tab: on (change in Behavior)" with a link that opens the Behavior pane.
- **Action bar**: sticky at the bottom of the pane (not scrolled), height 48, top divider 1px @ 0.06, fill `#15161E @ 0.98`. Left: icon buttons 28 x 28 `chevron-left`, `chevron-right` (Move Left/Right, tooltips), 8 gap. Right: "Duplicate" secondary 96 x 28 (custom tabs only, hidden for default tabs), 8 gap, "Delete Tab" danger 104 x 28 (custom tabs) or, for default tabs, the same button disabled @ 0.35 with tooltip "Default tabs can be turned off but not deleted."

### 3.2 Other selections

- **Main tab**: name shown as plain text (not an input), badge "Main Tab", note 12 @ 0.55 "The addon doesn't change this tab." Then a "Removed from Main Tab" section listing the removed types/channels as read-only chips grouped by the tab that took them; clicking a chip group selects that tab. If nothing is removed: "Nothing is removed." 12 @ 0.45. Then the global "Remove from Main Tab" toggle row (mirror of Behavior).
- **Combat Log**: plain name, badge "Blizzard", note, and one toggle row "Hide Combat Log".
- **Your other tabs**: plain name, badge "Your Tab", note "Made outside the addon. The addon leaves it alone." Read-only chips of what it shows (from `messageTypeList` and `channelList`), dimmed @ 0.6. See open question 1 for an optional "Manage with Addon" button.
- **No selection** (only possible when every tab was deleted and nothing is shown): centered "Click a tab to edit it." 13 @ 0.5.

---

## 4. Global settings (second and third inspector tabs)

Rows use the two-column pattern of the reference: label left, control right, row height 40 (52 when a one-line description is shown under the label). Alternating row fill like EllesmereUI: odd rows black @ 0.10, even rows black @ 0.20, full pane width, no radius. Label 13 @ 0.9; description 11 @ 0.5, 2 below the label. Control right-aligned at 16 from the panel edge.

### 4.1 Appearance pane

Section note at top (11 @ 0.5): "Applies to every chat window, whisper windows too."

| Row | Control |
|---|---|
| Style Chat Windows | toggle. When off, every row below is disabled (@ 0.35, no mouse) and the preview shows ChatFrame1's own look. |
| Background Color | color swatch 22 x 22 (opens ColorPickerFrame with opacity) |
| Background Opacity | slider 140 + value box 44 ("35%") |
| Font | dropdown 180 x 28; each menu item drawn in its own font face at 13 |
| Font Size | slider 140 + value box 44 ("14") |
| Timestamps | dropdown 180 x 28 (only if the settings agent keeps it) |
| Class Colors | toggle (only if kept) |
| Fade Chat | toggle (only if kept); "Fade After" slider row appears under it, unrolled, when on |

Bottom: "Reset Appearance" text button (11, @ 0.6, hover 1.0), right-aligned, 16 above.

### 4.2 Behavior pane

Toggle rows with descriptions (52 high), the tooltip text from wording.md shown inline as the description, so there are no hidden tooltips here:
- Apply at Login
- Keep Tabs in Order
- Overwrite Tab Settings
- Auto-Join Channels
- Remove from Main Tab (global)
- Hide Combat Log
- Status Messages

Then section header ACTIONS: two secondary buttons in one row, 166 x 30 each, gap 20: "Apply Now", "Join Channels".
Then section header RESET: "Restore Default Tabs" secondary 166 x 30 and "Reset All Settings" danger 166 x 30. Both open a confirm dialog (5.14).

"Addon Active" lives in the header, not here (it is the one switch people look for first).

---

## 5. Component library

All components: corners from the rounded-rect textures in 6.6, 1px borders drawn as the outline variant of the same texture (so corners match), colors as vertex colors on white textures. Hover/press transitions are 0.10 s linear color blends unless noted. Disabled = whole component alpha 0.35 and mouse disabled. WoW has no keyboard focus for buttons, so "focus" applies only to edit boxes.

### 5.1 Toggle (switch)
- Size 36 x 20. Track: pill-20 texture. Knob: circle-16, 2 inset.
- Off: track `#FFFFFF @ 0.14`, knob `#FFFFFF @ 0.55`, knob at left.
- On: track accent @ 0.85, knob `#FFFFFF @ 1.0`, knob at right.
- Hover: track +0.06 alpha (off) or accent-hover (on).
- Press: knob widens to 20 x 16 (pill-16) while the mouse is down, toward the travel direction.
- Animation: knob x and colors tween 0.12 s, out-cubic, via an OnUpdate tween helper (5.18). Click area: the toggle plus its label (label hover also triggers the toggle hover).

### 5.2 Slider + value box
- Track 4 high (pill-4), width 140 in rows (96 in the header). Rest `#FFFFFF @ 0.14`; fill (min to value) accent @ 0.80.
- Thumb: circle-14 `#FFFFFF @ 1.0` with circle-16 `#000000 @ 0.35` behind it as a 1px rim. Hover: thumb circle-16 + rim circle-18. Drag: same as hover, fill accent @ 1.0.
- Hit area: full width x 20. Click on the track jumps there. Wheel over the slider: one step.
- Value box: 44 x 24, 10 gap from the track. Fill `#0B0C10 @ 0.55`, border 1px `#FFFFFF @ 0.12`, radius 4, text Inter 12 @ 0.9 centered. Click to type; Enter commits (clamped, snapped to step); Esc reverts; focus border accent @ 0.9.
- Implementation: a `Slider` frame (`CreateFrame("Slider")`) with our own textures (`SetThumbTexture` with a circle texture), not `MinimalSliderWithSteppersTemplate`; that template exists in both clients (verified in MinimalSlider.xml) but has Blizzard art and steppers we don't want.

### 5.3 Dropdown
- Button 180 x 28. Fill `#1B1C26 @ 0.95`, border `#FFFFFF @ 0.14`, radius 4. Text Inter 13 @ 0.75, x = 10, truncated. `chevron-down` icon 10 @ 0.6 at right 10.
- Hover: border @ 0.24, text @ 0.9, chevron @ 0.9. Open: border accent @ 0.7, chevron rotates 180 (texture `SetRotation(math.pi)`, 0.12 s).
- Menu: width = button width (min 160), anchored 4 below the button (flips above if it would leave the window). Fill `#17181F @ 0.98`, border `#FFFFFF @ 0.12`, radius 6, shadow-8. Padding 4 top/bottom. Items 26 high, text Inter 13 @ 0.8, x = 10. Hover item fill `#FFFFFF @ 0.08` (EllesmereUI's 0.08). Selected item: text @ 1.0, `check` icon 12 accent at right 10. Max height 260, then scrolls (5.15).
- Open: alpha 0 to 1 and y offset +4 to 0, 0.12 s, out-cubic. Close: instant.
- Click outside or Esc closes (7.8).

### 5.4 Color swatch
- 22 x 22, radius 4. Layers: checker-8 texture (tiled, `#FFFFFF @ 0.10` / transparent) so alpha shows; color fill with the value's r,g,b,a; border 1px `#FFFFFF @ 0.25`.
- Hover: border @ 0.5. Click: `ColorPickerFrame:SetupColorPickerAndShow({r,g,b,opacity,hasOpacity=true,swatchFunc,opacityFunc,cancelFunc})` (verified in both clients' ColorPickerFrame.lua; `GetColorAlpha` exists in both). While the picker is open, the swatch gets an accent border @ 0.9. Note: ColorPickerFrame is strata `DIALOG` (verified), so it draws above our `HIGH` window.

### 5.5 Text input
- Heights: 28 (default), 32 (tab name). Fill `#0B0C10 @ 0.55`, border `#FFFFFF @ 0.12`, radius 4, text Inter 13 @ 0.92 with 8 inset, placeholder @ 0.35 (a FontString shown when empty and unfocused).
- Hover: border @ 0.2. Focus: border accent @ 0.9 plus an outer ring 1px accent @ 0.25 (second outline 1u outside). Error: border danger @ 0.9, message under the input (Inter 11, danger, 4 gap).
- Use `CreateFrame("EditBox")` with no template, `SetAutoFocus(false)`, `SetFontObject` from our font objects, `SetTextInsets(8, 8, 0, 0)`.

### 5.6 Chip
- Height 24, pill-24 fill + outline. Padding: 10 left, 12 right. Content: 6 x 6 dot (circle-6) in the type's chat color, 6 gap, label Inter 12.
- Off: fill `#FFFFFF @ 0.04`, border `#FFFFFF @ 0.10`, label @ 0.70, dot @ 0.6.
- Off hover: fill @ 0.08, border @ 0.18, label @ 0.9.
- On: fill accent @ 0.18, border accent @ 0.70, label `#FFFFFF @ 1.0` (Inter SemiBold 12), dot @ 1.0.
- On hover: fill accent @ 0.26, border accent @ 0.9.
- Press: fill +0.06 for the press duration.
- Suffix ("in Guild"): Inter 11 @ 0.45, 6 gap after the label.
- Small variant (community streams): height 20, pill-20, font 11, padding 8/10, dot 5.
- Transition: colors 0.10 s.

### 5.7 Buttons
Common: radius 6, label Inter SemiBold 13, horizontal padding 14, heights 30 (footer, sections) or 28 (inline), min width 76.

| Variant | Rest | Hover | Pressed |
|---|---|---|---|
| Primary (filled) | fill accent @ 0.90, label `#FFFFFF` | fill accent-hover @ 1.0 | fill accent-press |
| Primary outline (footer Close) | fill `#0E0F14 @ 0.9`, border accent @ 0.55, label accent | border accent @ 0.9, label accent-hover | fill accent @ 0.12 |
| Secondary | fill `#FFFFFF @ 0.04`, border `#FFFFFF @ 0.14`, label @ 0.80 | fill @ 0.08, border @ 0.24, label @ 1.0 | fill @ 0.12 |
| Danger | fill none, border danger @ 0.55, label danger-text | fill danger @ 0.14, border danger @ 0.9 | fill danger @ 0.22 |
| Text button (links) | no fill, label accent @ 0.8 (or white @ 0.6) | label @ 1.0 | label @ 0.7 |
| Icon button | 28 x 28 (22 x 22 small), no fill, icon 14 @ 0.6 | fill `#FFFFFF @ 0.08`, icon @ 1.0 | fill @ 0.12 |

Disabled: alpha 0.35, no hover. Pressed state also nudges the label 1u down while the mouse is down.

### 5.8 Inspector tab (underline tabs)
- Height 36, label Inter SemiBold 14, horizontal padding 14, gap 4, left-aligned from x = 16.
- Inactive label @ 0.55, hover @ 0.86, active @ 1.0 (EllesmereUI: dim 0.53, hover 0.86).
- Underline: 2 high, width = text width + 14 (EllesmereUI's measurement), accent @ 1.0, bottom-aligned. It slides between tabs: x and width tween 0.18 s, out-cubic.
- Divider below the strip: 1px `#FFFFFF @ 0.06`.

### 5.9 Mock chat tab
See 2.2.

### 5.10 Badge
- Height 18, pill-18, padding 8, Inter SemiBold 10, uppercase.
- Default Tab / Main Tab / Blizzard / Your Tab: fill `#FFFFFF @ 0.06`, text @ 0.6.
- Custom Tab: fill accent @ 0.16, text accent-hover.

### 5.11 Section header
- Inter SemiBold 11, uppercase (`string.upper` at build time, wording.md writes them in Title Case), `#FFFFFF @ 0.41` (EllesmereUI's TEXT_SECTION alpha). 20 above (0 if first in pane), 10 below.
- Optional trailing rule: 1px `#FFFFFF @ 0.06` from 8 after the text to the right edge, vertically centered.

### 5.12 Tooltip
- Our own frame (not GameTooltip, whose art differs between clients). Strata `TOOLTIP`.
- Fill `#0C0D12 @ 0.96`, border `#FFFFFF @ 0.12`, radius 4, shadow-8. Padding 8 vertical, 10 horizontal. Max width 260. Title (optional) Inter SemiBold 12 @ 0.95, body Inter Regular 12 @ 0.75, 4 between.
- Anchor: above the owner, centered, 6 gap; flips below if clipped; clamped to screen.
- Show after 0.35 s hover; fade in 0.10 s; hide instantly on leave. Moving to another tooltip owner within 0.25 s shows instantly (no delay).

### 5.13 Context menu / popover
- Width 200 (auto-grows to fit up to 260). Fill `#17181F @ 0.98`, border `#FFFFFF @ 0.12`, radius 6, shadow-8. Padding 4 top/bottom.
- Item 26 high, label Inter 13 @ 0.85, x = 12; optional leading icon 12 at x = 10 (label then at 30). Hover fill `#FFFFFF @ 0.08`. Check item: `check` 12 accent at right 10 when checked. Danger item: label danger-text. Disabled item: @ 0.35, still shows its tooltip.
- Separator: 1px `#FFFFFF @ 0.06`, 4 margin top/bottom, 8 inset.
- Opens at the cursor (top-left at cursor), flips to stay inside the window. Open animation: alpha 0 to 1 and scale 0.96 to 1 from the anchor corner, 0.10 s, out. Closes on item click, click outside, Esc, or window hide.
- Same component serves as the "popover" for any future advanced-settings panel (EllesmereUI's cog popovers): popover = menu container with arbitrary rows, width 280, padding 12, title Inter SemiBold 12 @ 0.7 at top.

### 5.14 Confirm dialog
- Overlay over the whole window: `#000000 @ 0.55`, catches all clicks (click on the overlay = Cancel). Fades in 0.12 s.
- Dialog 380 wide, height by content (min 150), centered on the window. Fill `#15161E @ 1.0`, border `#FFFFFF @ 0.10`, radius 8, shadow-24.
- Padding 20. Title Inter SemiBold 15 @ 0.95; 8 gap; body Inter 13 @ 0.7, wraps; 20 gap; buttons right-aligned: Cancel (secondary 100 x 30), 8 gap, action button 100 x 30 (danger for Delete/Reset, primary for Restore/Reload UI).
- Open: alpha 0 to 1 and scale 0.97 to 1, 0.14 s, out. Esc = Cancel (7.8).

### 5.15 Scroll area
- `ScrollFrame` + scroll child, or Blizzard's `WowScrollBox` with `CreateScrollBoxLinearView` (verified in both clients). The inspector panes are short, so a plain ScrollFrame is enough and simpler; use ScrollBox only if you want pooling.
- Our own scrollbar (not `MinimalScrollBar`, verified to exist in both clients, but its art is Blizzard's): track 4 wide pill-4 `#FFFFFF @ 0.06`, thumb pill-4 `#FFFFFF @ 0.22` (hover @ 0.4, drag accent @ 0.8), min thumb height 32, hidden when content fits. Hit area 12 wide. Wheel: 48 per notch, smooth (tween 0.12 s). EllesmereUI uses the same 4-wide track.

### 5.16 Banner
- Height 32, full window width under the header. Fill: warning `#E0A84A @ 0.14` (addon off, combat) or accent @ 0.12 (info). Left icon 14 (`warning` or `info`), 8 gap, text Inter 12 @ 0.9. Right: optional small secondary button 26 high ("Turn On").
- Slides open: height 0 to 32 over 0.18 s, content alpha 0 to 1 over 0.12 s.

### 5.17 Chat window meter
- 10 pips, each 6 x 12, radius 2 (rr-2), gap 3. Then 8 gap and text "7/10 chat windows" Inter 11 @ 0.55.
- Pip colors: used by addon tabs accent @ 0.9; used by other windows (main, Combat Log, your tabs, open whisper windows) `#FFFFFF @ 0.55`; free `#FFFFFF @ 0.10`.
- At 10/10: text and free-pip outline in warning color; tooltip explains the limit (wording.md).
- Counts from `FCF_IsChatWindowIndexActive(1..NUM_CHAT_WINDOWS)`.

### 5.18 Motion
| What | How | Duration / easing |
|---|---|---|
| Window open | AnimationGroup: Alpha 0 to 1 + Translation y -8 to 0 on the body frame | 0.16 s, smoothing "OUT" |
| Window close | Instant hide (like EllesmereUI) | 0 |
| Inspector pane switch | Alpha 0 to 1 + Translation x 6 to 0 on the new pane | 0.12 s, "OUT" |
| Underline slide | OnUpdate tween of x and width | 0.18 s, out-cubic |
| Toggle knob | OnUpdate tween | 0.12 s, out-cubic |
| Chip, button, row color | OnUpdate color blend | 0.10 s, linear |
| Tab reorder / strip rebuild | OnUpdate tween of each tab's x | 0.12 s, out-cubic |
| Menu / dropdown open | Alpha + scale 0.96 to 1 (menu) or y +4 to 0 (dropdown) | 0.10 to 0.12 s, "OUT" |
| Dialog open | Overlay alpha 0.12 s; dialog alpha + scale 0.97 to 1 | 0.14 s, "OUT" |
| Unroll (community block, Fade After row) | Height tween + alpha | 0.18 s, out-cubic |
| Shake (invalid rename) | Translation x: +4, -8, +8, -4 | 4 x 0.05 s |
| Preview change | Body alpha 1 to 0.7 to 1 | 0.16 s |
| Status text fade | Alpha 1 to 0 after 4 s | 0.4 s |

Out-cubic: `1 - (1 - t)^3`. One shared tween helper (a single OnUpdate frame that advances a list of active tweens and removes finished ones) keeps this cheap; AnimationGroups are used only where the final state equals the start of the next (fades, slides that end at 0 offset).

---

## 6. Design tokens

### 6.1 Colors

| Token | Value | Use |
|---|---|---|
| bg.window | `#0E0F14 @ 0.97` | window fill |
| bg.header.top / bottom | `#1A1B26` / `#12131A` | header gradient |
| bg.panel | `#15161E @ 0.85` | inspector panel |
| bg.raised | `#1B1C26 @ 0.95` | dropdown button |
| bg.menu | `#17181F @ 0.98` | menus, dropdown lists |
| bg.input | `#0B0C10 @ 0.55` | inputs, value boxes |
| bg.tooltip | `#0C0D12 @ 0.96` | tooltip |
| bg.row.odd / even | `#000000 @ 0.10` / `@ 0.20` | alternating rows (EllesmereUI values) |
| overlay | `#000000 @ 0.55` | behind dialogs |
| border.subtle | `#FFFFFF @ 0.06` | dividers, panel borders |
| border.default | `#FFFFFF @ 0.12` | inputs, menus |
| border.strong | `#FFFFFF @ 0.24` | hover borders |
| text.primary | `#FFFFFF @ 0.92` | labels |
| text.secondary | `#FFFFFF @ 0.55` | subtitles, descriptions (EllesmereUI dim is 0.53) |
| text.section | `#FFFFFF @ 0.41` | section headers (EllesmereUI value) |
| text.disabled | `#FFFFFF @ 0.30` | |
| accent | `#8A84F2` | soft violet like the reference |
| accent.hover | `#A39EF6` | |
| accent.press | `#736CE0` | |
| accent.text | `#B7B3FA` | accent text on dark (links, Close label) |
| danger | `#E5534B` | |
| danger.text | `#F28B84` | |
| success | `#3FB27F` | |
| warning | `#E0A84A` | |
| scene.top / bottom | `#2A3247` / `#141822` | preview backdrop |
| scene.blob2 | `#3FB2A0 @ 0.08` | preview backdrop |

All accent uses read one table, so switching the accent (open question 5) is a one-line change.

### 6.2 Spacing scale
2, 4, 6, 8, 12, 16, 20, 24, 32. Window padding 20, panel padding 16, row horizontal padding 16, chip gap 6, section gap 20.

### 6.3 Radius
2 (meter pips), 4 (inputs, swatches, tooltips, dropdown button), 6 (buttons, menus, panels, mock tabs, chips use pill), 8 (window, dialogs), pill (toggles, chips, badges, slider tracks).

### 6.4 Typography

Recommended: **bundle Inter** (SIL Open Font License 1.1; github.com/rsms/inter, also on Google Fonts as static TTFs). Two files: `Inter-Regular.ttf` and `Inter-SemiBold.ttf` (static, hinted, roughly 300 to 400 KB each; check the exact size of the release you take), plus `OFL.txt`. Why Inter:
- Designed for screens; tall x-height stays readable at 11 to 13 u, which is where most of this UI lives.
- Latin, Cyrillic and Greek coverage: enUS, deDE, frFR, esES, esMX, ptBR, itIT and ruRU all render in one family.
- Neutral and modern, which is the look the reference has. (EllesmereUI's own UI font, "EUI Highway", is a modified Blue Highway + Roboto mix; its fonts folder is "all rights reserved" as a bundle, so we take none of its files.)

Not chosen: Barlow / Barlow Condensed (OFL, nice condensed headings, but no Cyrillic), Fira Sans (OFL, good, but wider; would need more width per label).

Paths: `Interface\AddOns\ChatTabsOrganizer\Media\Fonts\Inter-Regular.ttf` and `...\Inter-SemiBold.ttf`. Create `Font` objects once (`CreateFont("CTO_Font13")` + `SetFont(path, size, "")`) and use `SetFontObject` everywhere.

Locale fallback: on koKR, zhCN, zhTW use `STANDARD_TEXT_FONT` (the client's own CJK font) for all UI text, with the same sizes +1 (CJK glyphs read small). On every locale, user-entered text (tab names, channel names) uses Inter only if the locale is covered; otherwise `STANDARD_TEXT_FONT`.

No-bundle fallback (if the user declines, open question 3): UI text `Fonts\ARIALN.TTF` (Arial Narrow; the font Blizzard's own chat and number fonts use, verified in Mainline Fonts.xml `NumberFont_Shadow_Med`), sizes +1 because it is narrow; title `Fonts\FRIZQT__.TTF` 20. Both exist in both clients (referenced in both branches' Fonts.xml). Skurri and Morpheus are display faces; never use them for UI text.

| Role | Font | Size | Color |
|---|---|---|---|
| Window title | Inter SemiBold | 20 | text.primary @ 0.95 |
| Subtitle | Inter Regular | 12 | text.secondary |
| Inspector tab | Inter SemiBold | 14 | 0.55 / 0.86 / 1.0 |
| Section header | Inter SemiBold | 11, uppercase | text.section |
| Row label | Inter Regular | 13 | text.primary |
| Row description | Inter Regular | 11 | 0.5 |
| Chip | Inter Regular (on: SemiBold) | 12 | see 5.6 |
| Button | Inter SemiBold | 13 | see 5.7 |
| Input | Inter Regular | 13 (name: 14) | 0.92 |
| Value box | Inter Regular | 12 | 0.9 |
| Tooltip | Inter Regular / SemiBold | 12 | 0.75 / 0.95 |
| Badge | Inter SemiBold | 10, uppercase | see 5.10 |
| Mock tab label | Inter SemiBold | 12 | see 2.2 |
| Mock chat lines | the player's chat font and size | true size (2.4) | chat colors |
| Hint / meter / status | Inter Regular | 11 to 12 | 0.45 to 0.7 |

Note for the settings agent: the current "Default" font option is `Fonts\FRIZQT__.TTF`, but Blizzard's chat default is `Fonts\ARIALN.TTF` 14 (verified above). The preview will make that difference visible.

### 6.5 Icons

Ship our own: white on transparent, drawn on a 32 x 32 canvas at 2x and displayed at 16 or smaller (tint with `SetVertexColor`). Style: 2px strokes at 2x (1px at 1x), round caps, 2px inner padding. Files in `Media\Icons\`:

`plus`, `close` (x), `chevron-down`, `chevron-left`, `chevron-right`, `check`, `lock`, `eye`, `eye-off`, `grip` (6 dots, for future drag handles), `trash`, `copy`, `power`, `warning`, `info`, `float` (window with arrow), `ring-6` (hollow ring, 12 x 12 canvas).

Built-in atlas candidates if we must avoid textures (all "verify in game" on both clients): `common-icon-checkmark`, `common-icon-redx`, `common-icon-plus`, `communities-icon-lock`, `communities-icon-addchannelplus`, `Waypoint-MapPin-ChatIcon`. Reason not to rely on them: WoW Forever replaces many Retail atlas names with its own "-c60" art (documented in EllesmereUI's `EllesmereUI_RetailAtlas.lua` notes), so the same atlas name can look different on each client.

### 6.6 Shape textures (generated)

All white, premultiplied-safe (white RGB everywhere, shape in alpha), drawn by a small script (Python + Pillow: draw at 8x, downsample with a box filter for anti-aliasing). TGA 32-bit uncompressed. Non-power-of-two sizes are fine on both clients (EllesmereUI ships exact-size NPOT TGAs like `pill-<h>.tga` on Retail and Forever).

| File pattern | Canvas | Slice margins | Use |
|---|---|---|---|
| `pill-H.tga`, H = 4..40 | (H + 2) x H | floor(H/2) left and right | toggle track, chips, badges, slider track/fill, scrollbar |
| `pill-o-H.tga`, H = 16..40 | (H + 2) x H, 1px ring | floor(H/2) | chip and badge outlines |
| `circle-D.tga`, D = 4..40 | D x D | none | knob, thumb, dots |
| `rr-R.tga`, R = 2, 4, 6, 8 (plus each at x1.25, x1.5, x2 rounded: 3, 5, 10, 12, 16) | (2R + 2) x (2R + 2) | R all sides | rounded fills |
| `rro-R.tga`, same R set | same, 1px ring | R all sides | rounded 1px outlines |
| `rr-R-top.tga` | same, bottom corners square | R | mock tabs |
| `shadow-8.tga`, `shadow-24.tga` | 64 x 64, Gaussian falloff from a rounded rect | 24 / 32 | menus, window |
| `glow-256.tga` | 256 x 256 radial falloff | none | header glow, preview blobs |
| `checker-8.tga` | 16 x 16 (two 8 x 8 squares) | none, `SetHorizTile/SetVertTile(true)` | swatch alpha |
| `dash-h.tga` / `dash-v.tga` | 8 x 1 / 1 x 8 (4 on, 4 off) | tiled | off-tab and ghost outlines |

Why per-pixel-height pills: a stretched pill texture blurs its round ends. Pick the file by the element's height in physical pixels: `px = floor(heightU * k + 0.5)` (k from 7.1) and use `pill-px`. EllesmereUI does the same (its `SetPillArt` picks `pill-<h>` 2..48 and slices at h/2).

Slicing API: `texture:SetTextureSliceMargins(l, t, r, b)` and `texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)`. These are engine methods (not in wow-ui-source); EllesmereUI calls them on both Retail and Forever builds, which is good evidence they exist in 1.60.1. Verify once in game on Forever.

---

## 7. WoW implementation notes

### 7.1 Root scale and pixel-perfect borders

- Root frame `ChatTabsOrganizerWindow`, parent `UIParent`.
- Baseline per screen: `base = clamp(round05(physH / 1080), 0.75, 2.0)` where `physH = select(2, GetPhysicalScreenSize())`. Then fit: `base = min(base, 0.92 * physH / 700, 0.92 * physW / 1040)` (so the 700 x 1040 window always fits, also on 1366 x 768).
- User factor `user` from the Window Scale control, 0.75 to 1.50, steps of 0.05, shown as 75% to 150%.
- Root scale: `root:SetScale(base * user * PixelUtil.GetPixelToUIUnitFactor() / UIParent:GetEffectiveScale())`. Result: one window unit = `base * user` physical pixels; at 1080p and 100% that is exactly 1 pixel, like EllesmereUI's panel (its formula is `GetScreenWidth() / physW * userScale` on a UIParent child). `PixelUtil.GetPixelToUIUnitFactor` is verified in both clients (`Blizzard_SharedXML/PixelUtil.lua`).
- `k = root:GetEffectiveScale() / PixelUtil.GetPixelToUIUnitFactor()` = physical pixels per unit. Recompute on show, on `UI_SCALE_CHANGED` and `DISPLAY_SIZE_CHANGED`, and on Window Scale change.
- 1px lines: size them with `PixelUtil.SetHeight(tex, 1, 1)` / `PixelUtil.SetWidth(tex, 1, 1)` (verified signature `(region, size, minPixels)`), so a "1u" line is always exactly one physical pixel even at 125%.
- Keep pixel snapping on for line textures (default), or snap anchors yourself: for outlines drawn as 9-slice textures there is nothing to snap, which is another reason to draw borders as outline textures rather than four strips.
- When the Window Scale changes, keep the window's top-left fixed: read `GetLeft()/GetTop()` (times old effective scale), apply the scale, then re-anchor `TOPLEFT` to `UIParent BOTTOMLEFT` at the same screen position divided by the new effective scale. Dragging the slider updates live; save on mouse up.

### 7.2 Window basics

- `SetMovable(true)`, `SetClampedToScreen(true)`, `SetClampRectInsets(0, 0, 0, 0)`, header `RegisterForDrag("LeftButton")`.
- Save position on `OnDragStop`: store `TOPLEFT` x/y relative to `UIParent BOTTOMLEFT` in root units, plus `user` scale, in `ChatTabsOrganizerDB.ui = { x, y, scale }`. On show, if the saved rect would be off screen (resolution changed), center it.
- Build lazily on first open, then keep the frames (WoW can't free frames). Pool chips and rows.
- Strata `HIGH` + `SetToplevel(true)`. Menus, dropdown lists, tooltips and the dialog overlay are separate frames at strata `DIALOG` (tooltips `TOOLTIP`), parented to the root so they scale with it. ColorPickerFrame (strata `DIALOG`, toplevel, verified) appears above the window.
- Clipping: the mock strip, body and inspector pane each `SetClipsChildren(true)` so tweens and scrolled content never draw outside their box.

### 7.3 Esc to close

`CloseSpecialWindows` hides every shown frame named in `UISpecialFrames` in one pass (verified in UIParentPanelManager.lua, both clients). So:
- Add `"ChatTabsOrganizerWindow"` to `UISpecialFrames`.
- When a menu, dropdown list or dialog opens, temporarily replace the window's entry with that frame's global name (e.g. `ChatTabsOrganizerMenu`), and put the window back when it closes. One Esc then closes only the top layer.
- Focused edit boxes get Esc first through `OnEscapePressed` (revert + `ClearFocus`).
- During a tab drag, Esc cancels: give the drag ghost a global name and put it in `UISpecialFrames` for the drag's duration; its `OnHide` cancels the drag.
- Don't use `SetPropagateKeyboardInput` for Esc handling; it is restricted in combat on recent clients and is not needed with the swap above.

### 7.4 Dropdowns and menus: custom, not Blizzard's

`WowStyle1DropdownTemplate` and `MenuUtil.CreateContextMenu` exist in both clients (verified: `Blizzard_Menu/Mainline/MenuTemplates.xml` and `Blizzard_Menu/MenuUtil.lua` in live and forever). They would save code, but their art is Blizzard's and differs on Forever (which has its own `Blizzard_Menu/Camelot/Menu.xml`). We have three menus (font, timestamps, tab context), each under 10 items, so build them with our own menu component (5.13). Fallback: if time is short, `MenuUtil.CreateContextMenu(owner, function(owner, root) ... end)` for the tab context menu is acceptable; it works on both clients.

### 7.5 Tab drag

- Tab buttons: `RegisterForClicks("LeftButtonUp", "RightButtonUp")`, `OnMouseDown` stores cursor x (`GetCursorPosition() / strip:GetEffectiveScale()`) and starts an OnUpdate watcher; past 4 u it becomes a drag. Don't use `StartMoving` on tabs; move the ghost with `SetPoint` from the cursor each frame.
- Insertion index: compare cursor x to the midpoints of addon tabs (fixed tabs excluded).
- On drop, write the new `db.tabOrder` in one go (a new Core helper like `addon:SetTabOrder(keys)` is better than repeated `MoveTab`), then `addon:Apply(false)`.
- Double-click: `OnDoubleClick` script on the tab button. Guard: a drag never fires click or double-click.

### 7.6 Live preview data

- Channels: `GetChannelList()` returns triples (id, name, disabled); already parsed in Core's `GetJoinedChannels`. Expose a variant that keeps numbers for the chips.
- Colors: `ChatTypeInfo[...]` read at render time (2.5).
- Font: `addon:GetFontOption(key).file`.
- Communities: `C_Club.GetSubscribedClubs`, `C_Club.GetStreams`, `ChatFrameUtil.GetCommunitiesChannelName` (verified in both clients' ChatFrameUtil.lua) as Core already does.

### 7.7 Combat

- The window is plain Lua frames, no secure templates, so it can open, scroll and edit in combat.
- `addon:Apply` already queues to `PLAYER_REGEN_ENABLED`. While `InCombatLockdown()` is true, show the combat banner (5.16) and mark changed tabs with a 6px warning dot in the strip until the queued apply runs. Listen to `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED` while shown.
- Don't auto-close in combat (EllesmereUI doesn't either).

### 7.8 Click-outside for menus

A full-root "catcher" frame (strata `DIALOG`, frame level just under the open menu, `EnableMouse(true)`, transparent) closes the menu on any click and swallows that click. Hidden when no menu is open.

### 7.9 Hiding the Combat Log tab (for the logic agent)

Verified in Mainline FloatingChatFrame.lua (both branches): `FCF_Close(frame)` refuses only `DEFAULT_CHAT_FRAME`; it undocks, hides the frame and its tab, and clears its message groups and channels. Blizzard's own tab menu just never offers Close for built-in windows (`IsBuiltinChatWindow` = ChatFrame1, Combat Log, ChatFrame3 voice transcription). So `FCF_Close(ChatFrame2)` should work; showing it again needs `FCF_DockFrame(ChatFrame2, 2)`, `ChatFrame2:Show()`, `ChatFrame2Tab:Show()` (and `SetChatWindowShown(2, true)` if the hide was saved). Risks to check in game: whether Blizzard_CombatLog re-shows its frame or quick-buttons bar on load, and whether the hidden state persists across /reload without re-applying. Re-apply the hide at login when the option is on.

### 7.10 Verified against wow-ui-source (live and forever branches, fetched 2026-11-30)

| API / object | Live | Forever | File |
|---|---|---|---|
| `PixelUtil.GetPixelToUIUnitFactor`, `SetWidth/SetHeight/SetSize/SetPoint`, `GetNearestPixelSize` | yes | yes | Blizzard_SharedXML/PixelUtil.lua |
| `MenuUtil.CreateContextMenu`, `CreateRadioMenu`, `CreateCheckboxContextMenu` | yes | yes | Blizzard_Menu/MenuUtil.lua |
| `WowStyle1DropdownTemplate` | yes | yes | Blizzard_Menu/Mainline/MenuTemplates.xml |
| `ScrollUtil.InitScrollBoxListWithScrollBar`, `InitScrollBoxWithScrollBar` | yes | yes | Blizzard_SharedXML/Shared/Scroll/ScrollUtil.lua |
| `WowScrollBox`, `WowScrollBoxList` templates | yes | yes | .../Scroll/ScrollTemplates.xml |
| `CreateScrollBoxLinearView`, `CreateScrollBoxListLinearView` | yes | yes | .../Scroll/ScrollBoxLinearView.lua |
| `MinimalScrollBar` template | yes | yes | .../Scroll/MinimalScrollBar.xml |
| `MinimalSliderTemplate`, `MinimalSliderWithSteppersTemplate` | yes | yes | .../Slider/MinimalSlider.xml |
| `ColorPickerFrame:SetupColorPickerAndShow`, `GetColorAlpha`; strata DIALOG | yes | yes | Blizzard_ColorPickerFrame/(Shared, Mainline) |
| `Settings.RegisterCanvasLayoutCategory`, `RegisterAddOnCategory`, `OpenToCategory` | yes | yes | Blizzard_Settings_Shared/Blizzard_Settings.lua |
| `SettingsPanel` frame | yes | yes | Blizzard_Settings_Shared/Blizzard_SettingsPanel.xml |
| `CloseSpecialWindows` iterates `UISpecialFrames` | yes | yes | Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua |
| `FCF_Close`, `FCF_DockFrame`, `FCF_UnDockFrame`, `FCF_IsChatWindowIndexActive`, `FCF_OpenNewWindow`, `IsBuiltinChatWindow`, `IsCombatLog` | yes | yes | Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua |
| `ChatFrameUtil.GetOutMessageFormatKey`, `ResolvePrefixedChannelName`, `GetCommunitiesChannelName`, `GetTimestampFormat` | yes | yes | Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua |
| `UPDATE_CHAT_COLOR`, `UPDATE_CHAT_COLOR_NAME_BY_CLASS` handling | yes | yes | Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua |
| `ChatTypeInfo` placeholder white until chat settings load | yes | yes | Blizzard_ChatFrameBase/Shared/ChatTypeInfoColors.lua |
| Chat font = `Fonts\ARIALN.TTF` 14, shadow 1,-1 (`NumberFont_Shadow_Med`) | yes | yes | Blizzard_Fonts_Shared/Mainline/Fonts.xml |

Not verifiable in source (engine methods), check in game on both clients: `Texture:SetTextureSliceMargins`, `SetTextureSliceMode`, `GetPhysicalScreenSize`, `ScrollingMessageFrame` methods, the `GetChatWindowInfo` return order.

---

## 8. States and edge cases

| Case | Behavior |
|---|---|
| Chat window limit reached (10 windows in use) | Meter turns warning. "+" stays enabled if the addon's own tab count is under 10 (a new tab can be created off), but turning a tab on shows the tab with a danger dot and status "On, couldn't open: chat window limit", plus the wording.md error in the footer status. Tooltip on the dot names what to close. |
| Addon tab count at 10 | "+" disabled with tooltip; Duplicate disabled. |
| Addon off ("Addon Active" off) | Warning banner "Chat Tabs Organizer is off..." with "Turn On". Everything stays editable (settings are saved, applied when turned on). The preview still shows the configured tabs, with the body overlay "Preview only" pill top-right (Inter 11 on `#000 @ 0.5`, pill-20). |
| No channels joined | Channels section shows the empty line, Add row still works; picked channels show under Not Joined with Join buttons. |
| Not in any community | Communities block shows "You're not in any communities."; the "All Communities" chip still toggles (applies when the player joins one). |
| Tab name conflict / empty / too long | Inline error (rename) or under the name input; value not saved; input keeps focus. Names are compared case-insensitively against addon tabs, the main tab and Combat Log (current `ValidateTabName`). |
| Name matches one of your other tabs | Allowed by current logic (the addon would adopt that window). Show a warning line (not an error) under the input: "You already have a chat window called %s. The addon will use it." (wording agent to finalize). |
| Empty custom tab (no messages, no channels) | Preview empty state; tab still on; meter counts it. |
| Tab off | Ghost in the strip; preview with off overlay and "Turn On". |
| Small screen (1366 x 768) | Baseline: round05(768 / 1080) = 0.70, raised to the 0.75 floor, then the fit rule (0.92 x 768 / 700 = 1.01) allows it, so the window is 780 x 525 physical pixels. The Window Scale control can't go above the fit limit. On screens where even the floor doesn't fit, the fit rule may go down to 0.6; text gets small but nothing overlaps. |
| Very large screens (4K) | Baseline 2.0, so the window is the same physical proportion as on 1080p. |
| UI scale change while open | Recompute root scale and pill/circle texture choices (7.1). |
| Many tabs (strip overflow) | Shrink, then scroll (2.2). |
| Long tab or channel names | Truncate with "..." in tabs (max 120 wide) and chips (max 180 wide); full name in tooltip. |
| Player renames/closes a managed window outside the addon | Strip rebuilds via hooks; the addon tab shows its configured name; status "On, window missing, Apply Now to reopen" with a text button "Apply Now". |
| Whisper windows (temporary) | Not in the strip (they're not tabs you configure). Counted in the meter only if they occupy a numbered window. |
| Floating windows | Shown after the "+" with a divider (2.1). |
| Combat | Banner, queued apply, warning dots (7.7). |
| First run (no saved data) | Preset picker dialog over the window (wireframe 9.5) before anything is applied. |
| Settings changed that need /reload | Dialog "Reload UI" / "Later" (wording.md). Footer "Reload UI" is always available. |
| Forever vs Retail differences | Hide types whose ChatTypeGroup is missing (already done). ChatFrame3 (voice transcription) only appears if shown. Identical visuals otherwise (own textures, own font). |

---

## 9. Wireframes

### 9.1 Main view (1040 x 700 u), Tab pane open, "Trade" selected

```
+--------------------------------------------------------------------------------------------------------+ y=0
| [LOGO] Chat Tabs Organizer                         Addon Active [==o]  |  Window Scale [---o----] 100%  [X] |  header 72
|  36x36  Click a tab to edit it. Changes apply right away.                                                |
+--------------------------------------------------------------------------------------------------------+ y=72
|  20                                                                                                      |
|  +--------------------------------------------------------------+ 16 +--------------------------------+ |
|  |[lock General][lock Combat..][Guild][Party][Commu..][Trade*][:Whis..:][:Local:][+]|  | Trade      Appearance  Behavior| |  y=92
|  |  (one row: tabs shrink to fit, then scroll; see 2.2)          |    | ¯¯¯¯¯¯                          | |  strip 28 / tabs 36
|  +==============================================================+    +--------------------------------+ |
|  | [2. Trade - City] [Tinkbolt]: WTS [Linen Cloth] x200          |    | [Trade..............] Show [==o] | |
|  | [3. Services - City] [Velyndra]: crafting max-quality ...     |    | DEFAULT TAB  On, window 6        | |
|  | [2. Trade - City] [Mossjaw]: LF enchanter                     |    |                                  | |
|  |                                                               |    | MESSAGES ----------------- Clear | |
|  |                                                               |    | Nearby   (o Say) (o Yell) (o Emote)|
|  |                 chat body 600 x 448                           |    | Guild    (o Guild Chat in Guild) | |
|  |       scene gradient + chat bg (color, opacity)               |    |          (o Officer Chat) ...    | |
|  |       lines in player's chat font, true size                  |    | Group    (o Party) (o Raid) ...  | |
|  |                                                               |    | Whispers (o Whisper) (o B.net)   | |
|  |                                                               |    | Communities (o All Communities)  | |
|  |                                                               |    | Loot     (o Item Loot) (o Money) | |
|  |                                                               |    | Other    (o Achievements) ...    | |
|  |                                                               |    |                                  | |
|  |                                                               |    | CHANNELS ----------------------- | |
|  |                                                               |    | Joined  (*2. Trade) (*3. Services)| |
|  |                                                               |    |         (1. General) (4. LFG)    | |
|  +--------------------------------------------------------------+    | Not Joined                       | |
|  | Say:                                     edit box 600 x 28    |    |  LocalDefense    [Join] [x]      | |
|  +--------------------------------------------------------------+    | [Add a channel.......] [ Add ]   | |
|   Drag tabs to reorder. Right-click for more.        hint 20         | Trade also matches Trade - City. | |
|                                                                      |----------------------------------| |
|        left column 600                                               | [<][>]        [Delete Tab (off)] | |  action bar 48
|                                                                      +--------------------------------+ |
|                                                                           inspector 384 x 532          |
+--------------------------------------------------------------------------------------------------------+ y=644
| [ Reload UI ]  ||||||||.. 8/10 chat windows    Updated 4 tabs.                              [  Close  ] |  footer 56
+--------------------------------------------------------------------------------------------------------+ y=700

Legend: [Tab*] selected (merged into body, accent bar on top)   [: Name :] off tab (dashed)
        (o Label) chip off   (*Label) chip on   o = 6px chat-color dot
```

### 9.2 Inspector: Appearance pane (384 x 532)

```
+--------------------------------------------+
| Trade      Appearance      Behavior        |  36
|            ¯¯¯¯¯¯¯¯¯¯                      |
+--------------------------------------------+
| Applies to every chat window, whisper      |  note 11
| windows too.                               |
|--------------------------------------------|
| Style Chat Windows                  [==o]  |  row 40 (odd)
| Background Color                     [##]  |  row 40 (even), swatch 22
| Background Opacity   [------o-------] [35%]|  row 40, slider 140 + box 44
| Font                 [ Default        v ]  |  row 40, dropdown 180x28
| Font Size            [---o----------] [ 14]|  row 40
| Timestamps           [ None           v ]  |  row 40 (if kept)
| Class Colors                        [o==]  |  row 40 (if kept)
| Fade Chat                           [o==]  |  row 40 (if kept)
|                                            |
|                        Reset Appearance    |  text button
+--------------------------------------------+
```

### 9.3 Inspector: Behavior pane

```
+--------------------------------------------+
| Trade      Appearance      Behavior        |
|                            ¯¯¯¯¯¯¯¯        |
+--------------------------------------------+
| Apply at Login                      [==o]  |  row 52
| Updates your tabs a few seconds after...   |
| Keep Tabs in Order                  [==o]  |
| Docks your tabs next to the main tab...    |
| Overwrite Tab Settings              [==o]  |
| Auto-Join Channels                  [o==]  |
| Remove from Main Tab                [o==]  |
| Hide Combat Log                     [==o]  |
| Status Messages                     [==o]  |
|                                            |
| ACTIONS ---------------------------------- |
| [   Apply Now   ]   [ Join Channels  ]     |  166x30 each, gap 20
| RESET ------------------------------------ |
| [Restore Default Tabs] [Reset All Settings]|  secondary / danger
+--------------------------------------------+
```

### 9.4 Context menu (200 wide) and confirm dialog (380 wide)

```
 cursor
   +------------------------------+          +--------------------------------------------------+
   | Rename                       |  26      |  Delete Tab                                      |  title 15
   | Turn Off                     |  26      |                                                  |
   | Move Left                    |  26      |  Delete the Raid Team tab? Its chat window       |  body 13
   | Move Right                   |  26      |  closes.                                         |
   |------------------------------|  sep 9   |                                                  |
   | Remove from Main Tab      v  |  26      |                       [ Cancel ]  [  Delete  ]   |  100x30 each
   |------------------------------|          +--------------------------------------------------+
   | Duplicate                    |  26       over a #000 @ 0.55 overlay covering the window
   | Delete                (red)  |  26
   +------------------------------+
```

### 9.5 First-run preset picker (modal, 520 x 336)

```
+------------------------------------------------------------+
|  Pick Your Tabs                                     title 15|
|  Pick a starting set. You can change all of it later.  13   |
|                                                            |
|  +-------------------------+  +-------------------------+  |
|  | (*) Standard            |  | ( ) Everything Split    |  |  cards 228 x 92, gap 16
|  | [Guild][Party][Comm][Tr]|  | [Gu][Pa][Co][Tr][Wh][Lo] |  |  mini tab pills, 16 high
|  | Guild, Party, Comm...   |  | Standard plus Whispers..|  |
|  +-------------------------+  +-------------------------+  |
|  +-------------------------+  +-------------------------+  |
|  | ( ) Light               |  | ( ) Start Empty         |  |
|  | [Guild][Trade]          |  | [+]                     |  |
|  | Guild and Trade.        |  | No tabs. Add your own...|  |
|  +-------------------------+  +-------------------------+  |
|                                                            |
|                                   [ Skip ]  [Use These Tabs]| secondary 96 / primary 140, h 30
+------------------------------------------------------------+
Card: fill #FFFFFF @ 0.03, border @ 0.10, radius 6; hover border @ 0.2;
selected: border accent @ 0.8, fill accent @ 0.08, radio dot accent.
```

### 9.6 Blizzard Settings stub (canvas)

```
+--------------------------------------------------------------+
|                         [ LOGO 64 ]                          |  top 60
|                     Chat Tabs Organizer                      |
|              Settings open in their own window.              |
|                   [    Open Settings    ]                    |  220 x 32 primary
|                            /ctabs                            |
+--------------------------------------------------------------+
```

---

## 10. What came from EllesmereUI's source

Studied, not copied: EllesmereUI's license is "all rights reserved", so this spec takes measurements and techniques only. No code, textures, images or fonts from it.

| Our value | EllesmereUI source | Their value |
|---|---|---|
| Section header text alpha 0.41 | EllesmereUI.lua `STYLE.TEXT_SECTION_A` | 0.41 |
| Secondary text alpha 0.55 | `STYLE.TEXT_DIM_A` | 0.53 |
| Border white @ 0.06 to 0.12 | `STYLE.BORDER_A` (global 0.05), `DD_BRD_A` 0.20, `SL_INPUT_BRD_A` 0.12 | white + alpha borders |
| Alternating rows black @ 0.10 / 0.20 | `STYLE.ROW_BG_ODD/EVEN` | 0.1 / 0.2 |
| Slider track white @ 0.14, fill accent @ 0.8 | `SL_TRACK_A` 0.16, `SL_FILL_A` 0.75 | |
| Toggle 36 x 20, 2 inset knob | EllesmereUI_Widgets.lua `TOGGLE_W, TOGGLE_H = 40, 20`, `KNOB_PAD = 2` | 40 x 20 |
| Toggle off track / knob | `TG_OFF` #444 @ 0.65, knob white @ 0.5; on accent @ 0.75, knob white @ 1 | |
| Toggle anim 0.12 s | `ANIM_DUR = 0.075` (0.18 with Relaxed Animations) | we sit between |
| Slider track 4, thumb 14, value box 44 x 24 | `BuildSliderCore(frame, 320, 4, 14, 40, 26, 13, ...)` | track 320 x 4, thumb 14, input 40 x 26, font 13 |
| Dropdown 28 high, items 26, item hover 0.08 | `BuildDropdownControl` 30 high, item 26, `DD_ITEM_HL_A` 0.08, `DD_MAX_HEIGHT` 200 | |
| Underline 2 high, text width + 14 | EllesmereUI_Panel.lua tab bar `_underline:SetSize(textW + 14, 2)`, tab label 16 | |
| Tab bar 36 | `TAB_BAR_H = 40` | |
| Title 20, subtitle 12 | header title 36, desc 14 (bigger window) | |
| Sidebar active indicator 3 wide (not used) | `_indicator:SetWidth(3)` | |
| Footer buttons 112 x 30, hover fade 0.10 s | `MakeFooterBtn`, `FADE_DUR = 0.1`, label 13 | |
| Rows 40 / 52 high | widget rows `ROW_H = 50` | denser for our narrower panel |
| Scrollbar 4 wide | scroll track/thumb width 4 | |
| Rounded outline radius 4 default | EllesmereUI_RoundedCorners.lua `OUTLINE_RADIUS = 4` | |
| Per-pixel-height pill and circle art, sliced at h/2 | `SetPillArt` / `SetCircleArt`, `pill-<h>.tga` 2..48 | technique |
| Pixel-perfect root scale | `mainFrame:SetScale(GetScreenWidth() / physW * userScale)` | technique |
| Motion: menu 0.16, panel 0.18, tooltip 0.22 s fades | EllesmereUI_Motion.lua `KINDS` | we use slightly shorter |
| Close is instant, only opening animates | EllesmereUI_Panel.lua `ClosePanel` comment | same |

---

## 11. Open questions for the user

1. **Your other tabs** (windows you made yourself, outside the addon): show them read-only in the preview, or add a "Manage with Addon" button that turns one into a custom tab?
2. **Hide Combat Log**: is hiding its tab enough for you, or should the addon also keep the Combat Log window from loading at all? (Hiding the tab is the safe choice.)
3. **Bundle the Inter font** (about 0.7 MB, free license) for the modern look, or stay with WoW's built-in Arial Narrow and Friz Quadrata?
4. **New tabs start on or off?** On is faster (you see the tab right away); off lets you set it up before a chat window opens.
5. **Accent color**: the soft violet from the EllesmereUI screenshot, or the blue from our own logo (`#4B9EFF`)?
