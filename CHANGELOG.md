# Changelog

## 0.4.1 - 2026-12-22

- The sample chat in the settings window now shows only items that are in the game.

## 0.4.0 - 2026-12-22

New look:

- The settings window has a new design, with new colors and an easier to read font.

Channels and communities:

- Channels you join yourself now show in your main tab. Before, they could show nowhere.
- Your communities keep showing in the windows you had them in, and when you turn off All Communities.
- Private channels with similar names, like Trade and Trade-EU, are no longer mixed up.
- Resetting a profile or the default tabs keeps the channels you joined.
- Joined and left messages no longer go missing right after login.

Windows and tabs:

- Windows you undocked stay where you put them.
- Rename a tab in the game's own chat menu and the addon keeps the new name. Before, a second window opened.
- New or moved tabs no longer cause errors in combat. If tabs overlap after a fight, type `/reload`.
- The tab you were on stays in front when several tabs open.

Profiles:

- Renaming or deleting the Default profile no longer moves other characters to another profile.
- The main tab's name no longer follows you to a profile that has none.

Settings window:

- A tab name you typed always goes to the tab you typed it for.
- Dragging a tab and pressing Escape no longer leaves it stuck to the mouse.

## 0.3.7 - 2026-12-16

- Fixed an error when your chat windows were updated during a boss fight, Mythic+ run or PvP match while you're in a community. 0.3.6 only fixed part of it.

## 0.3.6 - 2026-12-05

- Fixed an error when your chat windows were updated during combat or a boss fight while you're in a community.

## 0.3.5 - 2026-12-02

- Supports WoW 12.1.7.
- Appearances can now be picked on Retail too. 12.1.7 gave them their own message type, and your main tab keeps showing them.

## 0.3.4 - 2026-12-01

- New icon that matches the settings window. The minimap button gets a round version.

## 0.3.3 - 2026-11-30

- Window Scale now applies when you let go of the slider, so the window no longer jumps while you click or drag it.
- The scrollbar in the settings can be dragged, and clicking its track jumps there.

## 0.3.2 - 2026-11-30

- Fixed the tabs in the settings preview being hidden behind its background.
- The window subtitle no longer runs into the Profile menu.

## 0.3.1 - 2026-11-30

- Added a minimap button. Click it to open the settings, drag it to move it around the minimap. Hide it with Minimap Button in Behavior or `/ctabs minimap`.

## 0.3.0 - 2026-11-30

New settings window:

- A standalone window built around a copy of your chat window. Click a tab to edit it, drag to reorder, double-click to rename, right-click for more.
- "+" adds an empty tab or a ready-made one (Trade, LFG, Guild, Group, Raid, Whispers, Loot, Local, Communities).
- The preview shows sample chat in your real chat colors, font and size.
- Window Scale slider. Esc closes the window. The Options > AddOns entry and the addons menu by the minimap open it.

Tabs and chat:

- The addon manages every tab, the main tab included. Tabs made before installing are taken over as custom tabs. Groups the addon doesn't offer are left alone.
- Message types and channels are picked per tab with chips. Channels you haven't joined show a Join button.
- New message types: XP & Reputation, NPC Chat, Raid Warning on its own, Appearances (WoW Forever).
- New default tab: Loot (off by default).
- Hide Combat Log. On for new installs, off for upgrades. It comes back hidden after "Reset Chat Windows".
- Whispers setting: in tabs, or a tab per person. This fixes the Whispers tab staying empty on Retail.
- Default channel names also match by channel ID, so they work on non-English clients.

Profiles:

- Per-character profiles with create, rename, delete and copy.
- 0.2 settings become the Default profile.

Appearance:

- Bundled fonts: Inter, Nunito, Exo 2, Alegreya, Cinzel, JetBrains Mono, Dancing Script.

Removed: Apply at Login (always on), Status Messages, Overwrite Tab Settings, Keep Tabs in Order, Auto-Join Channels, and the global Remove from Main Tab switch (each tab, the main tab included, now picks what it shows).

## 0.2.1 - 2026-11-08

- Added support for WoW Forever (Interface 16001). Forever uses the same chat and settings code as Retail, so the addon works the same on both.

## 0.2.0 - 2026-11-03

Fixes:

- The Communities tab now receives community messages. It previously used a message group that doesn't exist, so it stayed empty.
- A tab you turned off and back on now reappears. Closed chat windows keep their name, and the addon used to reuse the hidden window.
- Applying no longer closes chat windows you created yourself that happen to share a disabled tab's name. The main chat window and Combat Log are never touched.
- `/ctabs disable` now persists across reloads.
- The chosen font face is no longer lost after a reload or overwritten when opening the settings.
- The settings page is rebuilt on the current Settings API, replacing option templates removed from the game.
- Updated for patch 12.1.5 (Interface 120105).

New:

- Tab editor: add custom tabs, rename tabs, choose message types and channels per tab, and reorder tabs.
- Option to remove routed messages from the main chat tab (restored when turned off).
- Tabs are applied automatically at login (can be turned off); newly joined channels are picked up automatically; updates during combat wait until combat ends.
- Managed tabs stay docked in the configured order.
- Appearance settings also apply to whisper windows and new chat windows.
- `/ctabs apply` now applies immediately. Added `/ctabs tabs`, `/ctabs list` and `/ctabs join`; `/ctabs tab <name> on|off` accepts tab names.

## 0.1.12 - 2026-07-02

- Added a Join selected channels button that immediately requests named channels from enabled managed tabs.

## 0.1.11 - 2026-06-06

- Fixed the background color swatch layer so the selected color is visible instead of being covered by the border.

## 0.1.10 - 2026-06-05

- Removed the unused Current font dropdown option.
- Wrapped the current chat tab list into short lines so names stay inside the settings panel.
- Fixed color swatch refresh so picked colors are not overwritten by reading the selected chat tab again.

## 0.1.9 - 2026-06-05

- Tightened the settings panel layout so appearance controls fit inside the AddOns options panel.

## 0.1.8 - 2026-06-05

- Added live font-face selection for chat windows.
- Added live visual controls for all current chat tabs.
- Added managed tabs for common chat flows.
- Party tab includes raid, raid warning, and instance chat routing.
- Added manual Apply Now workflow for chat-tab routing.
