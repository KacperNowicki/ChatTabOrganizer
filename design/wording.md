# Chat Tabs Organizer: wording

Every string the player sees in the redesign. If a string isn't here, it doesn't ship until it is.

House rules (short version):

- Labels and buttons: 1 to 4 words, Title Case. Short words stay lowercase unless first: a, an, the, and, or, of, in, on, at, to, from, for. Examples: "Remove from Main Tab", "Apply at Login".
- No colons in labels, no "Enable", "Toggle", "Allows you to", no em dashes, no exclamation marks, no emoji.
- Tooltips: one sentence, about 15 words max, says what happens. Skip it when the label already says it.
- Chat output: addon prefix, then a lowercase start, then a short line. Names (tab and channel names) keep their capitals.
- Errors: what went wrong, then what to do. One line.
- Where Blizzard has a global string for the same thing (see section 4), use the global with our text as fallback, for example `GUILD_CHAT or "Guild Chat"`. Free translation and players already know the words.

---

## 1. Glossary

One term per concept. Use it in labels, tooltips, chat output, README and the changelog.

| Term | Means | Don't say |
|---|---|---|
| **tab** | A chat tab in this addon's list (Guild, Party, Trade, your custom ones). | managed tab, chat tab (in labels), window (when you mean the tab), frame |
| **your other tabs** | Tabs the player made outside the addon. Only needed when we have to tell them apart. | unmanaged tabs, user tabs, external tabs |
| **main tab** | The first tab, ChatFrame1. Blizzard names it General, but General is also a channel, and players rename it. | General (for the tab), main chat tab, main chat window, default chat frame, ChatFrame1 |
| **Combat Log** | The Combat Log tab. Always written as Blizzard writes it. | combat log, CL, combat tab |
| **chat window** | Only for two things: the WoW limit of 10 chat windows, and appearance ("all chat windows", which includes whisper windows). | frame, chat frame, panel |
| **messages** | What a tab shows: Say, Guild Chat, Party, Whisper, Item Loot and so on. In prose, "message types" when you need the plural noun. Section label is "Messages". | chat types, message groups, filters, routing, events |
| **channel** | A numbered chat channel: General, Trade, Services, LookingForGroup, LocalDefense, or a custom one. Written the way the game shows it. | named channel, channel pattern, chat channel |
| **community** | A WoW community (the Communities window). Its chat lines show under "Communities". | club, stream, community channel |
| **default tab** | One of the six tabs that ship with the addon. Can be turned off, not deleted. | built-in tab, preset tab, managed tab |
| **custom tab** | A tab the player added with "+". Can be deleted. | user tab, extra tab |
| **on / off** | A tab that's on has a chat window. Turning it off closes that window and keeps its settings. | enabled/disabled (in UI text), ticked/unticked, active/inactive |
| **delete** | Remove a custom tab for good. | remove (for tabs), destroy |
| **apply** | Make the chat windows match the settings: open, update, close and order tabs. Button "Apply Now", command `/ctabs apply`. | sync, rebuild, refresh, configure |
| **remove from main tab** | A tab's messages stop showing in the main tab too, so you don't see them twice. | route, move, filter out, deduplicate |
| **join** | Join a channel, like `/join Trade`. | subscribe, request |
| **appearance** | Background color, opacity, font, font size and the other look settings. | visuals, visual settings, styling, skin |
| **settings** | The addon's window and everything in it. | options, config, configuration, preferences |
| **/reload** | Written as `/reload` in text, "Reload UI" on buttons. | reload the UI, reloadui |

Default tab names stay: **Guild, Party, Communities, Trade, Whispers, Local**. "Party" also carries raid and instance chat; players read "Party" as "my group chat", so no rename.

---

## 2. Window title, subtitle, sections

| Spot | Text |
|---|---|
| Window title (sidebar logo / title bar) | Chat Tabs Organizer |
| Page title | Chat Tabs |
| Page subtitle | Click a tab to edit it. Changes apply right away. |
| Header control | Window Scale |
| Section: chat preview and tab editor | TABS |
| Section inside the editor | MESSAGES |
| Section inside the editor | CHANNELS |
| Section | APPEARANCE |
| Section | BEHAVIOR |
| Section (bottom, for reset buttons) | RESET |

Section headers are small caps like the reference ("CORE TEXT POSITIONS"). Write them in Title Case in code and let the style uppercase them.

If the layout uses top tabs instead of sections, use: **Tabs**, **Appearance**, **Behavior**.

---

## 3. Settings and controls

### Behavior

| Current text | New label | Tooltip |
|---|---|---|
| Enable Chat Tabs Organizer | Addon Active | Off leaves your chat windows alone and puts messages back in the main tab. |
| Apply automatically at login | Apply at Login | Updates your tabs a few seconds after login or /reload. |
| Show status messages | Status Messages | Prints a short line in chat when your tabs update. |
| Remove routed messages from the main chat tab (global) | Remove from Main Tab | Messages that go to another tab stop showing in the main tab. |
| (new, per tab, in the tab editor) | Remove from Main Tab | This tab's messages stop showing in the main tab. |
| Replace filters on managed tabs | Overwrite Tab Settings | Clears what a tab showed before, so it shows only what you pick here. |
| Keep managed tabs docked and in order | Keep Tabs in Order | Docks your tabs next to the main tab, in the order shown above. |
| Auto-join named channels | Auto-Join Channels | Joins the channels your tabs use, like Trade and Services, when tabs update. |
| (new) | Hide Combat Log | Hides the Combat Log tab. Turn off to get it back. |
| Apply now (button) | Apply Now | Opens, updates and closes tabs to match your settings. |
| Join channels (button) | Join Channels | Joins every channel your tabs use. |
| Edit tabs (button) | (gone, the editor is on the page) | |

### Appearance

| Current text | New label | Tooltip |
|---|---|---|
| Apply visual settings to all chat tabs | Style Chat Windows | Off leaves each chat window's own color and font alone. |
| Background color / Choose color | Background Color (swatch, no button text) | no tooltip |
| Background opacity | Background Opacity | no tooltip |
| Font | Font | no tooltip |
| Font size | Font Size | no tooltip |
| (new) | Timestamps | no tooltip |
| (new) | Class Colors | Colors player names in chat by class. |
| (new) | Fade Chat | Old lines fade out when you're not reading chat. |
| (new, slider under Fade Chat) | Fade After | no tooltip |
| (new, header) | Window Scale | no tooltip (scales this settings window, not chat) |

Value formats:

- Background Opacity: `35%`
- Font Size: `14`
- Fade After: `30 sec`
- Window Scale: `100%`
- Font dropdown: Default, Arial Narrow, Morpheus, Skurri (unchanged; "Default" is Friz Quadrata, WoW's own chat font)
- Timestamps dropdown: None, 15:27, 15:27:32, 3:27 PM, 3:27:32 PM (show a live example time, the way Blizzard's own dropdown does)

Section note under APPEARANCE (small grey text, one line):
> Applies to every chat window, whisper windows too.

---

## 4. Tab editor

### Chat preview (the fake chat window)

| Element | Text |
|---|---|
| "+" button tooltip | New Tab |
| "+" disabled tooltip | You have 10 tabs, the most allowed. |
| Tab that is off (dimmed) tooltip | Off. Click to edit, right-click to turn on. |
| Main tab tooltip | Main tab. The addon doesn't change it. |
| Combat Log tab tooltip | Combat Log. The addon doesn't change it. |
| Drag hint (grey, under the preview) | Drag tabs to reorder. Right-click for more. |

Preview lines (sample text shown in the fake window for each picked message type, Blizzard's own chat formats; names are made up and match no real player):

| Type | Preview line |
|---|---|
| Say | Brightmane says: anyone know where the flight master is |
| Yell | Mossjaw yells: Inv to the rare, east side |
| Emote | Velyndra waves at you. |
| Guild Chat | [Guild] [Kelzar]: key at 9, need a healer |
| Officer Chat | [Officer] [Kelzar]: bank tab 3 is full again |
| Guild Announce | [Tinkbolt] has earned the achievement [Level 20]. |
| Party | [Party] [Brightmane]: pulling after drink |
| Raid | [Raid] [Mossjaw]: soaks on group 2 |
| Raid Warning | [Raid Warning] Mossjaw: STACK |
| Instance | [Instance] [Velyndra]: skip this pack |
| Whisper | [Kelzar] whispers: you still need the ore |
| Battle.net Whisper | [Sam] whispers: on tonight |
| Communities | [Raid Friends] [Tinkbolt]: Thursday 8pm, same as last week |
| Trade | [2. Trade - City] [Tinkbolt]: WTS [Linen Cloth] x200 |
| Services | [3. Services - City] [Velyndra]: crafting max-quality bracers, your mats |
| General | [1. General - Stormwind City] [Brightmane]: where do I train fishing |
| LookingForGroup | [4. LookingForGroup] [Mossjaw]: LF1M tank, then go |
| Item Loot | You receive loot: [Copper Ore]x3. |
| Money Loot | You loot 2 Gold, 14 Silver, 6 Copper |
| Currency | You receive currency: [Honor] x50. |
| Trade Skills | You create: [Bolt of Linen Cloth]. |
| Achievements | Velyndra has earned the achievement [Explore Elwynn Forest]. |
| System Messages | Tinkbolt has come online. |
| Errors | Not enough mana |

(Blizzard's real achievement line ends with an exclamation mark. We leave it off here.)

### Editor fields

| Element | Text |
|---|---|
| Name field label | Name |
| Name placeholder | Tab name |
| On/off toggle | Show Tab |
| On/off tooltip | Off closes this tab and keeps its settings. |
| Kind badge, default tab | Default Tab |
| Default badge tooltip | Default tabs can be turned off but not deleted. |
| Kind badge, custom tab | Custom Tab |
| Per-tab remove toggle | Remove from Main Tab (tooltip in section 3) |
| Section | Messages |
| Section | Channels |
| Delete button (custom tabs only) | Delete Tab |

### Message types

Labels match Blizzard's chat settings. Use the global string, fallback in brackets.

| Group header | Label | Blizzard global | Notes |
|---|---|---|---|
| Nearby | Say | `SAY` | |
| Nearby | Yell | `YELL` | |
| Nearby | Emote | `EMOTE` | currently "Emotes" |
| Guild | Guild Chat | `GUILD_CHAT` | currently "Guild" |
| Guild | Officer Chat | `OFFICER_CHAT` | currently "Officer" |
| Guild | Guild Announce | `GUILD_ACHIEVEMENT` | currently "Guild achievements" |
| Guild | Guild Discord | none | keep only if the group exists in the client, as today |
| Group | Party | `PARTY` | covers party leader too |
| Group | Raid | `RAID` | covers raid leader too |
| Group | Raid Warning | `RAID_WARNING` | split from Raid so it can go to its own tab; today it's part of Raid |
| Group | Instance | `INSTANCE_CHAT` | covers instance leader too |
| Whispers | Whisper | `WHISPER` | currently "Whispers" |
| Whispers | Battle.net Whisper | `BN_WHISPER` | currently "Battle.net whispers" |
| Communities | All Communities | none | currently "Communities"; see community picker |
| Loot | Item Loot | `ITEM_LOOT` | currently "Loot" |
| Loot | Money Loot | `MONEY_LOOT` | currently "Money" |
| Loot | Currency | `CURRENCY` | |
| Loot | Trade Skills | `TRADESKILLS` | currently "Professions"; Blizzard's chat settings still say Trade Skills |
| Other | Achievements | `ACHIEVEMENTS` | |
| Other | System Messages | `SYSTEM_MESSAGES` | currently "System" |
| Other | Errors | `ERRORS` | |

Group headers: **Nearby, Guild, Group, Whispers, Communities, Loot, Other**.

### Channel picker

| Element | Text |
|---|---|
| Section title | Channels |
| List header, channels you're in | Joined |
| List header, channels picked but not joined | Not Joined |
| Not-joined row tooltip | You're not in this channel yet. Click Join or turn on Auto-Join Channels. |
| Row button for a not-joined channel | Join |
| Add field placeholder | Add a channel |
| Add button | Add |
| Hint under the field (grey) | Trade also matches Trade - City. |
| Remove a picked channel (x icon) tooltip | Remove |

### Community picker

| Element | Text |
|---|---|
| Toggle | All Communities |
| All Communities tooltip | Shows every community you're in, including ones you join later. |
| List header when All is off | Pick Communities |
| Community row | the community's name, then its channels indented under it |

### Empty states

| When | Text |
|---|---|
| Tab shows nothing yet (in the preview) | This tab shows nothing yet. Pick messages or channels below. |
| Not in any channels | You're not in any channels. Add one above. |
| Not in any communities | You're not in any communities. |
| Tab is off (in the preview) | This tab is off. (button: Turn On) |
| No tab selected | Click a tab to edit it. |
| Addon off (banner across the top) | Chat Tabs Organizer is off. Your chat windows are left alone. (button: Turn On) |
| In combat (banner) | Changes apply after combat. |

### First run: tab presets

| Element | Text |
|---|---|
| Title | Pick Your Tabs |
| Body | Pick a starting set. You can change all of it later. |
| Preset | Standard |
| Description | Guild, Party, Communities and Trade. |
| Preset | Everything Split |
| Description | Standard plus Whispers and Local. |
| Preset | Light |
| Description | Guild and Trade. |
| Preset | Start Empty |
| Description | No tabs. Add your own with +. |
| Primary button | Use These Tabs |
| Secondary button | Skip |

---

## 5. Buttons, menus, dialogs, errors, chat output

### Buttons

| Spot | Current | New |
|---|---|---|
| Footer left | | Reload UI |
| Footer right | | Close |
| Behavior / footer | Apply now | Apply Now |
| Behavior | Join channels | Join Channels |
| Tab list | New tab | + (tooltip "New Tab") |
| Tab editor | Delete tab | Delete Tab |
| Reset section | Restore defaults | Restore Default Tabs |
| Reset section | (only `/ctabs reset`) | Reset All Settings |
| Restore Default Tabs tooltip | | Puts back the six default tabs and deletes custom tabs. |
| Reset All Settings tooltip | | Every setting goes back to default, tabs included. |

### Tab context menu (right-click a tab in the preview)

- Rename
- Turn Off / Turn On
- Move Left
- Move Right
- Remove from Main Tab (checkbox)
- Delete (custom tabs only; default tabs show it greyed out with tooltip "Default tabs can be turned off but not deleted.")

### Confirm dialogs

| Dialog | Title | Body | Buttons |
|---|---|---|---|
| Delete tab | Delete Tab | Delete the %s tab? Its chat window closes. | Delete / Cancel |
| Restore defaults | Restore Default Tabs | Your tabs go back to the six defaults. Custom tabs are deleted. | Restore / Cancel |
| Reset everything | Reset All Settings | Every setting goes back to default. Custom tabs are deleted. | Reset / Cancel |
| Needs a reload | Reload UI | This change needs a /reload. | Reload UI / Later |

(Today the restore dialog uses "Okay". Name the action on the button instead.)

### Errors

In the window (red line under the editor) and in chat where it applies.

| Current | New |
|---|---|
| The name can't be empty. | Give the tab a name. |
| The name must be 30 characters or fewer. | Names can be up to 30 characters. |
| Another tab already uses that name. | You already have a tab called %s. |
| That name belongs to a built-in chat window. | The main tab or Combat Log already uses that name. |
| Unknown tab. | That tab doesn't exist anymore. |
| You can have at most 10 tabs. | You have 10 tabs, the most allowed. Delete one first. |
| Couldn't create X. WoW allows only 10 chat windows; close one you don't use and try again. | Couldn't open %s. WoW allows 10 chat windows, so close one and click Apply Now. |
| Channel already in the list (new) | %s is already on this tab. |
| Channel name empty (new) | Type a channel name first. |
| the color picker is unavailable. | the color picker isn't available in this version of WoW. |
| couldn't build the settings page: err | couldn't open settings (%s). Type /ctabs help for commands. |
| this game version doesn't support the settings page. Use /ctabs help. | couldn't open settings in this version of WoW. Type /ctabs help for commands. |
| the settings page is unavailable. | couldn't open settings. Type /ctabs help for commands. |
| channel joining is unavailable. | can't join channels in this version of WoW. |

### Status messages (chat)

Prefix stays `Chat Tabs Organizer:` in green. Text after it starts lowercase unless it starts with a name.

| Event | Current | New |
|---|---|---|
| Apply Now / `/ctabs apply` | configured 4 tabs; closed 1; styled 6. | updated 4 tabs, closed 1. |
| Apply with no closes | configured 4 tabs. | updated 4 tabs. |
| Apply, window limit hit | ...; couldn't create Trade (the chat window limit is probably full). | updated 3 tabs. Couldn't open Trade, all 10 chat windows are in use. |
| Apply in combat | in combat; tabs will be updated when combat ends. | in combat, tabs update after combat. |
| Apply while off | disabled. Type /ctabs enable to turn it back on. | addon is off. Type /ctabs enable to turn it on. |
| `/ctabs disable` | disabled. Your chat windows were left as they are. | turned off. Your chat windows stay as they are. |
| `/ctabs enable` | (apply summary) | turned on. (then the apply line) |
| `/ctabs reset` | settings reset. | all settings reset. |
| `/ctabs tab trade off` | Trade tab off. | Trade is off. |
| `/ctabs tab trade on` | Trade tab on. | Trade is on. |
| Unknown tab name | no tab named "x". Type /ctabs list. | no tab called "x". Type /ctabs list to see your tabs. |
| Unknown command | unknown command. Type /ctabs help. | unknown command. Type /ctabs help. (fine as is) |
| Join, nothing to join | no enabled tabs list named channels. | none of your tabs use a channel. |
| Join result | channels: requested 2; 1 already joined; 1 failed. | joining 2 channels, already in 1, couldn't join 1. (drop the parts that are 0) |
| Join, all joined | channels: 3 already joined. | already in all 3 channels. |
| New tab added (window) | New tab added. Pick what it shows, then tick it in the list to create it. | New tab added. Pick its messages and channels below. |

### `/ctabs list`

```
your tabs:
1. Guild (on)
2. Party (on)
3. Communities (on)
4. Trade (off)
```
Keep the green "on" and grey "off" colors.

### Slash command help

Lines as printed, no trailing periods:

```
commands:
/ctabs - open settings
/ctabs apply - update your tabs now
/ctabs list - list your tabs
/ctabs tab <name> on|off - turn a tab on or off
/ctabs join - join the channels your tabs use
/ctabs enable | disable - turn the addon on or off
/ctabs reset - reset all settings
/ctabs help - show this list
```

If `/ctabs` alone keeps printing help instead of opening settings, swap the first line for `/ctabs options - open settings`. `/ctabs tabs` can go: the editor is the settings window now (keep it as a silent alias).

### TOC Notes

Current: "Create focused chat tabs and apply live visual settings to all chat windows."
New: `Splits chat into tabs for guild, party, trade and whispers, and styles every chat window.`

### README feature list

Replace "When applied, the addon:" and the "Tab editor" and "Appearance" lists with:

```markdown
## Features

- Tabs for Guild, Party, Communities, Trade, Whispers and Local, plus your own
- Pick which messages and channels each tab shows
- Remove those messages from the main tab so you don't read them twice
- Tabs stay docked in your order and reopen at every login
- Joins Trade, Services and other channels your tabs use, if you want
- One background color, opacity, font and size for every chat window, whisper windows too
- Never touches the main tab's window or the Combat Log
- Works on Retail and WoW Forever

Open settings with `/ctabs`. Click a tab to edit it, or + to add one.
```

Uninstall note, rewritten:

> If you turned on **Remove from Main Tab**, turn it off or type `/ctabs disable` before you remove the addon. Otherwise those messages stay hidden from your main tab.

---

## 6. The 10 worst current strings

| # | Before | After | Why |
|---|---|---|---|
| 1 | Remove routed messages from the main chat tab | Remove from Main Tab | "Routed" is code talk. Nine words for a toggle. |
| 2 | Replace filters on managed tabs | Overwrite Tab Settings | Two invented terms ("filters", "managed tabs") in one label. Tooltip was three sentences. |
| 3 | configured 4 tabs; closed 1; styled 6; couldn't create Trade (the chat window limit is probably full). | updated 4 tabs. Couldn't open Trade, all 10 chat windows are in use. | Reads like a debug log. "Styled 6" means nothing to a player. "Probably" sounds unsure about our own error. |
| 4 | Enable Chat Tabs Organizer | Addon Active | "Enable X" on a checkbox, and the tooltip explained two things at once. |
| 5 | Apply visual settings to all chat tabs | Style Chat Windows | "Visual settings" is vague, and "apply" already means something else in this addon. |
| 6 | built-in (can be turned off, not deleted) | Default Tab (rules go in the tooltip) | Lowercase badge with a rule crammed into brackets. |
| 7 | Tick a tab to create it; untick it to close its window. Changes apply right away. | Click a tab to edit it. Changes apply right away. | Explains how the code works instead of what to do. Semicolons. |
| 8 | channels: requested 2; 1 already joined; 1 failed. | joining 2 channels, already in 1, couldn't join 1. | "Requested" is API talk. Semicolon list. |
| 9 | no enabled tabs list named channels. | none of your tabs use a channel. | Stacked nouns. Takes a second read to parse. |
| 10 | That name belongs to a built-in chat window. | The main tab or Combat Log already uses that name. | Doesn't say which window, so the player can't fix it. |

Close runners-up: "Auto-join named channels" ("named" adds nothing), "Appearance (all chat tabs)" (brackets in a header), "Comma-separated, e.g. Trade, Services" (gone with the channel picker), "New tab added. Pick what it shows, then tick it in the list to create it." (two steps in one status line), restore dialog button "Okay" (doesn't name the action).
