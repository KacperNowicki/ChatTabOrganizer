# Redesign decisions (0.3.0)

Three design docs feed this redesign. Where they disagree, this file wins.

- `ux.md`: layout, components, tokens, WoW implementation notes.
- `settings.md`: what the addon offers, Blizzard API research, data model v8.
- `wording.md`: every string.

## Settled

| Topic | Decision | Source |
|---|---|---|
| Window | One standalone window, 1040 x 700, no sidebar. Fake chat on the left (600), inspector on the right (384) with three tabs: the selected tab's name, Appearance, Behavior. | ux.md 0, 1 |
| Blizzard Settings entry | Stub page with one "Open Settings" button. Plus an Addon Compartment entry. | ux.md 1.7, settings.md 2 |
| Header | Logo, "Chat Tabs Organizer", subtitle, Addon Active toggle, Window Scale, close. | ux.md 1.2 |
| Behavior pane | Only: Whispers (Main Tab / Whispers Tab / Per Person), Hide Combat Log, Apply Now, Restore Default Tabs, Reset All Settings. | settings.md 2 overrides ux.md 4.2 |
| Cut settings | Apply at Login (always on), Status Messages (only print for commands and problems), Overwrite Tab Settings (always replace), Keep Tabs in Order (dock on create, reorder only from our window), Auto-Join Channels (Join button in the picker instead), global Remove from Main Tab. | settings.md 2 |
| Remove from Main Tab | Per tab. Defaults: Trade and Local on, others off. Upgrades copy the old global value to every tab. | settings.md 2, 5 |
| Hide Combat Log | Must. On for new installs, off for upgrades. Close via FCF_Close, re-hide after FCF_ResetChatWindows. **Do not move its message types to the main tab** (user: too spammy). Remember them per character so showing it again restores them. Its types (XP, reputation, honor) are offered as the "XP & Reputation" chip so the user puts them in any tab, or nowhere. | settings.md 1, user 2026-11-30 |
| Whispers | New setting that drives CVar `whisperMode`. Fixes the empty Whispers tab on Retail. | settings.md 2 |
| Appearance pane | Style Chat Windows, Background Color, Background Opacity, Font, Font Size. No class colors (already Blizzard default). | settings.md 2, ux.md 4.1 |
| Header | No Window Scale control in v1 (later). Keep the automatic pixel-perfect baseline scale. | user 2026-11-30 |
| Messages section | Groups and labels from wording.md, minus Errors, plus: XP & Reputation, NPC Chat, Appearances (Forever only) under Other. | wording.md 4, settings.md 3 |
| Communities | Lives in the Channels section as an "All Communities" chip, not in Messages. | settings.md 3 |
| Channels | Chip per joined channel (GetChannelList stepped by 3), Not Joined rows with Join, Add field. Store `{ name, zoneID }`; match by zone ID first so non-English clients work. | settings.md 4 |
| New default tab | Loot (off): Item Loot, Money Loot, Currency, Trade Skills, XP & Reputation. Remove from Main Tab on. | settings.md 3 |
| Tab strip | Mirrors the real dock. Main tab and Combat Log locked; your other tabs shown read-only; off tabs dashed; "+" adds; drag, double-click rename, right-click menu. | ux.md 2 |
| Preview | Real ScrollingMessageFrame, Blizzard format strings and ChatTypeInfo colors, player's font at true size. | ux.md 2.4, settings.md 6 |
| Textures | Our own generated white shape textures (pill, circle, rounded rect, shadow, glow, icons). Nothing from EllesmereUI. | ux.md 6.5, 6.6 |
| Data | DB_VERSION 8 per settings.md 5. | settings.md 5 |
| Later | Timestamps, first-run presets, Window Scale slider, text fading, tab flash, import/export, per-tab chat target. | settings.md 2, user 2026-11-30 |
| Approved by user | Whispers setting (fixes empty Whispers tab), channel matching by zone ID, the keep / cut lists above. | user 2026-11-30 |

## User decisions, 2026-11-30 (second round, these override rows above)

| Topic | Decision |
|---|---|
| Manage all tabs | The addon manages every chat tab. The main tab is editable like any tab (pick its messages and channels; it can't be turned off, deleted or moved). Windows the player made before are adopted as custom tabs on first run. No read-only "your other tabs". Combat Log: hide or show only. |
| Remove from Main Tab | Dropped. Every tab, the main tab included, picks exactly what it shows. The "in Guild" chip suffix shows where else a message type goes. |
| Whispers | Two choices: In Tabs (whisperMode inline; tabs with Whisper on show them) or Tab per Person (popout). |
| Profiles | Per-character profiles. A profile holds tabs, channels, appearance and behavior. Every character uses one profile (new characters start on "Default"). Header has a profile picker; a Profiles dialog lists profiles with the characters using them, New, Rename, Delete, and "Copy [profile] to [profile]". |
| Channel list | In each tab's editor (main tab included): chips for every joined channel, a "Not Joined" row with a Join button for channels the tab uses but the character isn't in, and an Add field. No separate Channels pane and no automatic leaving (user, 2026-11-30). |
| Fonts | Bundle OFL fonts. UI: Inter. Window title: Cinzel. Chat font choices: WoW built-ins (Friz Quadrata "Default", Arial Narrow, Morpheus, Skurri) plus bundled Inter, Nunito, Exo 2, Alegreya, Cinzel, JetBrains Mono, Dancing Script. |
| Inspector tabs | Selected tab name, Appearance, Behavior. |
| Window Scale | Header slider 75 to 150% scales the settings window, like EllesmereUI (user, 2026-11-30). |

## Waiting on the user

1. Font: bundle Inter (OFL, about 0.7 MB) or use WoW's Arial Narrow and Friz Quadrata.
2. Accent color: soft violet (#8A84F2) or the logo blue (#4B9EFF).
3. New tabs start on or off.
4. Your other tabs: read-only, or a button to hand one over to the addon.
