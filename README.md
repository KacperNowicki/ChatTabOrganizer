# Chat Tabs Organizer

<p align="center">
  <img src="assets/chat-tabs-organizer-logo.svg" alt="Chat Tabs Organizer logo" width="180">
</p>

Chat Tabs Organizer is a World of Warcraft addon for Retail and WoW Forever. It sorts your chat into tabs, lets you pick exactly what each tab shows, and styles every chat window.

## How it works

Type `/ctabs`, click the minimap button, pick the addon in the addons menu by the minimap, or open **Options > AddOns > Chat Tabs Organizer**. Drag the minimap button to move it; hide it under Behavior or with `/ctabs minimap`.

The settings window is built around a copy of your chat window:

- Click a tab to edit it. Drag tabs to reorder them, double-click to rename, right-click for more.
- **+** adds an empty tab or a ready-made one: Trade, LFG, Guild, Group, Raid, Whispers, Loot, Local or Communities.
- Each tab, including the main tab, picks its messages (Say, Guild Chat, Party, Whisper, Item Loot, XP & Reputation and more) and its channels.
- Channels you use but haven't joined get a Join button.
- The preview shows sample chat in your real chat colors, font and size, and updates as you change things.

The addon manages every chat tab. Tabs you made before installing it are taken over as custom tabs, and anything the addon doesn't offer (error messages, AFK notices and so on) is left alone.

### Appearance

Background color and opacity, font and font size, for every chat window, whisper windows included. Fonts: WoW's own (Friz Quadrata, Arial Narrow, Morpheus, Skurri) plus Inter, Nunito, Exo 2, Alegreya, Cinzel, JetBrains Mono and Dancing Script.

### Behavior

- **Whispers:** show them in your tabs, or give each person their own tab like Blizzard's default.
- **Hide Combat Log:** hides the Combat Log tab. Combat logging, Details and DBM keep working.

### Profiles

Each character uses a profile. A profile holds the tabs, appearance and behavior. New characters start on Default. Use the Profile menu at the top of the window to switch, create, rename, delete or copy profiles.

Window Scale in the header resizes the settings window.

## Install

1. Put the `ChatTabsOrganizer` folder in your game's `Interface/AddOns` folder: `_retail_/Interface/AddOns` for Retail, `_forever_/Interface/AddOns` for WoW Forever.
2. Restart the game or run `/reload`.
3. Type `/ctabs`.

## Commands

```text
/ctabs                open settings
/ctabs apply          update your chat tabs now
/ctabs tab trade off  turn a tab on or off by name
/ctabs reset          reset this character's profile
/ctabs minimap        show or hide the minimap button
```

## License

[CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/): you can share and change it, but not sell it, and forks keep the same license. Donations and CurseForge rewards for free forks are fine. The bundled fonts keep their own SIL Open Font License; see `ChatTabsOrganizer/Media/Fonts/licenses` and `ChatTabsOrganizer/Media/Kit/Fonts/licenses`. Details in [LICENSE](LICENSE).
