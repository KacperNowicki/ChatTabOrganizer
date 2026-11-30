# Chat Tabs Organizer: settings and features (redesign)

What the addon offers after the redesign, and proof that each piece works on both targets. UI layout and wording are covered in other docs (`wording.md`). Terms follow that glossary: **tab**, **main tab**, **default tab**, **custom tab**, **messages**, **channel**, **remove from main tab**.

**Sources.** `live` = Gethe/wow-ui-source branch `live` (12.1.5), `forever` = branch `forever` (1.60.1). Paths are shortened as follows:
- `CFB/` = `Interface/AddOns/Blizzard_ChatFrameBase/`
- `CF/` = `Interface/AddOns/Blizzard_ChatFrame/`
- `CL/` = `Interface/AddOns/Blizzard_CombatLog/`
- `DOC/` = `Interface/AddOns/Blizzard_APIDocumentationGenerated/`
- `KETHO/` = Ketho/BlizzardInterfaceResources, branches `live` and `forever` (`Resources/GlobalStrings/enUS.lua`, `Resources/CVars.lua`, `Resources/GlobalAPI.lua`). Gethe's repo no longer contains GlobalStrings.lua, so global strings, CVars and C globals were checked there.

Tags: **[V]** = verified in source on both branches (the path is given), **[V-live]** / **[V-forever]** = verified on one branch only, **[I]** = inferred, test in game.

> **Correction to the brief.** `ChatTypeGroup["SYSTEM"]` and `ChatTypeGroup["GUILD_ACHIEVEMENT"]` **do exist on both branches**. They are defined in `CFB/Mainline/ChatTypeInfoConstantsOverride.lua`, which `Blizzard_ChatFrameBase.toc` loads as `[Family]\ChatTypeInfoConstantsOverride.lua`. Forever's family is Mainline: it has no Camelot copy of this file, and its toc loads the other `[Family]` files from `Mainline/`. [V]. The current `GroupExists()` check already handles this correctly. Forever's SYSTEM group also includes `PLAYER_LEVEL_UP`.

---

## 1. Hide the Combat Log tab

### How Blizzard handles ChatFrame2 [V]

| Fact | Where |
|---|---|
| `COMBATLOG = ChatFrame2` is set when Blizzard_CombatLog loads. The addon is LoadOnDemand. | `CL/Mainline/Blizzard_CombatLog.lua:22`, `CL/Blizzard_CombatLog.toc` |
| It loads at `PLAYER_LOGIN`: `GameEvent.HandlePlayerLogin` calls `CombatLog_LoadUI()`. | `Interface/AddOns/Blizzard_Game/Shared/EventImplementation.lua:172` (live), `:176` (forever) |
| Its `ADDON_LOADED` handler applies filters and hides the quick-button bar if `COMBATLOG.isDocked and SELECTED_CHAT_FRAME == ChatFrame1`. It never calls `Show`, `FCF_DockFrame` or `SetChatWindowShown`. | `Blizzard_CombatLog_QuickButtonFrame_OnEvent`, lines 1393-1411 |
| QuickButtonFrame OnLoad wraps COMBATLOG's OnShow and OnHide. OnHide hides the bar and calls `C_CombatLog.SetFilteredEventsEnabled(false)`, so hiding the frame stops the work of formatting combat log text. OnShow turns it back on. | lines 1457-1473 |
| It replaces `FCF_DockUpdate` with a version that only adjusts the Combat Log's height. Nothing there shows the frame. | lines 1479-1483 |
| `FCF_Close(frame)` only skips `DEFAULT_CHAT_FRAME`. On ChatFrame2 it calls `FCF_UnDockFrame` (which saves `SetChatWindowDocked(2, nil)`), then `HideUIPanel(frame)`, hides the tab, and runs `RemoveAllMessageGroups()` (saved through `RemoveChatWindowMessages`), `RemoveAllChannels()` and `ReceiveAllPrivateMessages()`. | `CFB/Mainline/FloatingChatFrame.lua` `FCF_Close` (live 1575, forever 1766) |
| The frame's OnHide saves `SetChatWindowShown(id, false)`. Live puts this in XML; forever uses the `FloatingChatFrameMixin:OnHide` method. The behavior is the same. | `CFB/Mainline/FloatingChatFrame.xml`, forever `FloatingChatFrame.lua:118` |
| At login, `FloatingChatFrame_Update` (on `UPDATE_CHAT_WINDOWS`) reads the saved `shown` and `docked` values. If both are off, it hides the frame and tab. The Combat Log counts as a built-in window (`IsBuiltinChatWindow` → `IsCombatLog`), so it isn't closed again. If Blizzard_CombatLog hasn't loaded yet, `FCF_Close` runs instead. Either way it **stays hidden**. | `FloatingChatFrame_Update` (live 321, forever 484), `IsCombatLog` (live 1712) |
| The things that bring it back are `FCF_ResetChatWindows()` (it calls `FCF_DockFrame(ChatFrame2, 2)`) and the `/resetchat` command (it calls `FCF_ResetAllWindows`, which shows the `RESET_CHAT` popup). | live 1670-1705, `CFB/Shared/SlashCommands.lua:1240` |
| Hiding the Combat Log doesn't free a chat window. `FCF_GetNextOpenChatWindowIndex` starts after `C_ChatInfo.GetNumReservedChatWindows()`. | `CFB/Shared/FloatingChatFrame.lua` |
| The `COMBATLOGPAGEUP` and `COMBATLOGPAGEDOWN` key bindings call `ChatFrame2:PageUp()`. They do nothing harmful while it's hidden. | `Interface/AddOns/Blizzard_FrameXML/Bindings_Standard.xml` [V-live] |

**Side effects.** Combat logging itself is not affected. `COMBAT_LOG_EVENT_UNFILTERED` is a separate event with `HasRestrictions = true`, and `GetCurrentEventInfo` now lives in the `CombatLogSecure` namespace (`Environment = "SecureOnly"`). Damage meters such as Details can't rely on ChatFrame2 on either branch. `/combatlog` file logging is a separate slash command. [V: `DOC/CombatLogDocumentation.lua`, `DOC/CombatLogSecureDocumentation.lua`] **What is lost:** whatever message types ChatFrame2 listened to. Blizzard's defaults for this are set in C (`ResetChatWindows`) and can't be checked. They most likely include Experience, Honor and Reputation [I]. The approach below copies those to the main tab so nothing disappears.

### Recommended approach

The preference is account-wide (`db.hideCombatLog`). The state is per character (`charDB.combatLog`), because chat windows are saved per character.

**When.** Use the existing login apply (`PLAYER_ENTERING_WORLD` with isInitialLogin or isReloadingUi, plus 2 seconds). Blizzard_CombatLog has loaded at `PLAYER_LOGIN` by then, and `UPDATE_CHAT_WINDOWS` has been processed. Also run it when the setting is toggled, and 1 second after `hooksecurefunc("FCF_ResetChatWindows", ...)`. If `InCombatLockdown()`, wait for `PLAYER_REGEN_ENABLED`, as `Apply` already does. The step is idempotent: skip it when `not ChatFrame2.isDocked and not ChatFrame2:IsShown() and not ChatFrame2Tab:IsShown()`.

```lua
-- HIDE
local cf, s = ChatFrame2, charDB.combatLog          -- s = { hidden, groups, channels, movedToMain }
if not s.hidden then                                -- snapshot once, so it can be restored exactly
  s.groups, s.channels = {}, {}
  for _, g in pairs(cf.messageTypeList) do s.groups[#s.groups+1] = g end   -- pairs: the list can have holes
  for _, c in pairs(cf.channelList)     do s.channels[#s.channels+1] = c end
end
s.movedToMain = s.movedToMain or {}
for _, g in ipairs(s.groups) do                     -- keep XP / reputation visible
  if not DEFAULT_CHAT_FRAME:ContainsMessageGroup(g) then
    DEFAULT_CHAT_FRAME:AddMessageGroup(g); s.movedToMain[g] = true
  end
end
if FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == cf then
  FCFDock_SelectWindow(GENERAL_CHAT_DOCK, DEFAULT_CHAT_FRAME)
end
FCF_Close(cf)        -- Blizzard's own close path: undock, hide and clear groups, all saved
s.hidden = true

-- RESTORE
FCF_DockFrame(cf, 2)                                -- the same slot FCF_ResetChatWindows uses
for _, g in ipairs(s.groups or {})   do if not cf:ContainsMessageGroup(g) then cf:AddMessageGroup(g) end end
for _, c in ipairs(s.channels or {}) do cf:AddChannel(c) end
for g in pairs(s.movedToMain or {})  do DEFAULT_CHAT_FRAME:RemoveMessageGroup(g) end
charDB.combatLog = { hidden = false }
```

`FCF_DockFrame` → `FCFDock_AddChatFrame` → `FCFDock_UpdateTabs` shows the tab and shows or hides the frame depending on which tab is selected [V live 1938, 2023]. The docked index is saved by `FCF_SaveDock` [V]. You don't need `SetChatWindowShown(2, true)`, because `FloatingChatFrame_Update` re-docks from `docked` alone [V].

**Why `FCF_Close` and not just `Hide()`?** A frame that is only hidden keeps listening for its messages, so XP and reputation would go to an invisible window. `FCF_Close` also matches what Blizzard does for any closed window. Our snapshot replaces the groups it clears. The other option, `FCF_UnDockFrame(cf); cf:Hide(); ChatFrame2Tab:Hide()`, also persists, but leaves that invisible sink.

**Edge cases.**
- If the main tab's remove-from-main-tab bookkeeping (`charDB.mainRemoved`) would remove a group listed in `movedToMain`, keep the tab's setting: a tab that takes XP and removes it from the main tab wins.
- Turning the addon off (Addon Active off) also restores the Combat Log.

---

## 2. Settings inventory

Scope: **A** = account-wide (one layout for every character), **T** = per tab (account-wide), **C** = per character (bookkeeping only), **CVar** = stored by the game, not by us. Priority: **Must / Should / Later**, or **Cut**.

### Global

| Setting | Verdict | Scope | Default | Purpose / why |
|---|---|---|---|---|
| Addon Active (`enabled`) | **Keep, Must** | A | on | Master switch. Off restores the main tab and the Combat Log and leaves the windows alone. |
| Apply at Login (`autoApply`) | **Cut** | | | The addon is pointless if it doesn't apply. Blizzard doesn't save font face, and channels change, so applying at login is always required. Always on, deferred until combat ends. |
| Status Messages (`statusMessages`) | **Cut** | | | Noise. Print only for slash commands and real problems (for example, the chat window limit is reached). |
| Overwrite Tab Settings (`clearManagedFilters`) | **Cut** | | | Always replace. Otherwise the editor and the preview show something different from what the tab really receives. |
| Keep Tabs in Order (`dockTabs`) | **Cut as a setting**, change behavior | | | Dock a tab when it's created, and reorder only when the user reorders in our window. Don't re-dock at every login: that fights users who drag a tab out. Should: when our window opens, read the order back from `GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES` [V]. |
| Auto-Join Channels (`autoJoinChannels`) + Join Channels button | **Cut**, replaced | | | Replaced by a Join action in the channel picker (§4). Blizzard remembers joined channels per character, so joining once is enough [I]. |
| Remove from Main Tab, global (`removeFromMainTab`) | **Change → per tab** | T | see §3 | One switch per tab is clearer: Trade spam should go, guild chat often stays. |
| **Hide Combat Log** | **Add, Must** | A (+C state) | **on** for new installs, **off** for upgrades | The user's request. See §1. |
| **Whispers** (Main tab / Whispers tab / A tab per person) | **Add, Must** | A + CVar `whisperMode` | Whispers tab off → "Main tab" | **This fixes a real bug.** With `whisperMode = "popout"`, `FCFManager_ShouldSuppressMessage` drops whispers from every window except the per-person window [V: `CFB/Mainline/FloatingChatFrame.lua` live 2452], so the current Whispers tab stays empty. The CVar default is `popout` on live and `inline` on forever [V: `KETHO/Resources/CVars.lua`]. Mapping: Main tab or Whispers tab → `inline`; A tab per person → `popout`. Blizzard's own per-person windows are temporary frames created after the 10 numbered windows, so they don't use up a slot [V: `FCF_OpenTemporaryWindow` `maxTempIndex`]. |
| **Timestamps** | **Add, Should** | CVar `showTimestamps` | game value (`none`) | Common request, and the preview shows it. It's a Blizzard Settings dropdown on both branches [V: `Interface/AddOns/Blizzard_SettingsDefinitions_Frame/Social.lua:218`]. Offer the same choices (`none`, `TIMESTAMP_FORMAT_HHMM`, `TIMESTAMP_FORMAT_HHMMSS`, `TIMESTAMP_FORMAT_HHMM_AMPM`, `TIMESTAMP_FORMAT_HHMMSS_AMPM`, `TIMESTAMP_FORMAT_HHMM_24HR`, `TIMESTAMP_FORMAT_HHMMSS_24HR`). Write it with `C_CVar.SetCVar`. |
| Class-colored names | **Cut** | | | Already on. `chatClassColorOverride` defaults to `"0"`, which means always color by class [V: KETHO CVars, `CFB/Shared/ChatFrameUtil.lua` `ChatClassColorOverrideShown`]. |
| Chat text fading | **Later** | A | | Possible with `frame:SetFading(false)`. It isn't saved, so it has to be reapplied at login and on new or temporary windows. On forever, gamepad unfocus calls `SetFading(true)` again [V-forever `FloatingChatFrame.lua:200`]. |
| Per-tab font size / background | **Cut** | | | Docked tabs share one spot, so different backgrounds flash when you switch tabs. Global only. |
| Lock tabs | **Cut** | | | `FCF_DockFrame` already locks docked frames [V], and Edit Mode owns the main tab. |
| Tab flash on new message | **Later** | T | | Blizzard flashes only for whispers (`ChatFrameUtil.FlashTabIfNotShown`) [V]. This would need `hooksecurefunc(frame, "AddMessage")` plus `FCF_StartAlertFlash`, which sits next to the tab-alpha and FADEFRAMES taint guards Blizzard just added (§7). |
| First-run presets | **Add, Should** | A | shown once | Simple / Social / Raider (below). Picks which default tabs are on and hides the Combat Log. Also offered in RESET as "Start over". |
| Import / export layout | **Later** | | | The layout is already account-wide, so every character shares it. |
| Tab selected at login | **Cut** | | | Blizzard always selects the main tab (`FloatingChatFrame_Update` docks id 1 with `selected = true`) [V]. Low value. |
| Auto-leave channels | **Cut** | | | Risky, and nobody asked for it. |
| Apply Now button | **Keep, Should** | | | Repairs things after `/resetchat`, another addon's changes, or a full chat window limit. |
| Restore default tabs / Reset everything | **Keep, Must** | | | In the RESET section. |
| Settings window scale and position | **Add, Should** | A (`db.ui`) | 1.0 | Belongs to our own window (the wording doc has "Window Scale"). |
| Options > AddOns entry + Addon Compartment | **Add, Should** | | | A stub Settings category with one "Open" button, and `## AddonCompartmentFunc` in the TOC. Both branches load the compartment code [V: `Interface/AddOns/Blizzard_Minimap/Blizzard_Minimap.toc`; forever loads Mainline Lua and Camelot XML]. |
| Slash commands | **Change** | | | Keep `/ctabs` (opens the window), `/ctabs apply` and `/ctabs reset`. Drop `list`, `tab <name> on/off`, `join`, `enable` and `disable` from the help (they can stay as hidden aliases). |

### Appearance (global, all chat windows including whisper windows)

| Setting | Verdict | Default | Notes |
|---|---|---|---|
| Style Chat Windows (`appearance.enabled`) | **Keep, Must** | on | Needed so ElvUI, Prat or other skin users can opt out. |
| Background color + opacity | **Keep, Must** | 0.02/0.02/0.02, 35% | `FCF_SetWindowColor` and `FCF_SetWindowAlpha`, saved per window by the game [V]. |
| Font | **Keep, Must** | Default (FRIZQT) | Not saved by the game, so it's reapplied (current behavior). The font files ship with the client [I on forever]. |
| Font size | **Keep, Must** | 14 (range 8-24) | `FCF_SetChatWindowFontSize`, saved per window [V]. |

### Per tab

| Setting | Verdict | Default | Notes |
|---|---|---|---|
| Name | Keep, Must | | 30 characters max. Must be unique and must not match a reserved window's name (current rules). |
| On / off | Keep, Must | per §3 | Off closes the window and keeps the settings. |
| Messages | Keep, Must | per §3 | Catalogue in §3. |
| Channels (picker) | **Change, Must** | per §3 | Replaces the comma-separated text box. See §4. |
| Remove from Main Tab | **Add (per tab), Must** | Trade on, Local on, the rest off | After an uninstall the tab windows still exist, because the game saves them per character, so removed messages aren't lost [I]. That makes "on" a safe default for spammy channels. |
| Order / delete | Keep, Must | | Delete only for custom tabs. |
| "Typing here talks to" | **Later** | | Blizzard sets the edit box chat type automatically only when a tab has exactly one message group or one channel (`ChatFrameMixin:GetDefaultChatTarget`) [V `CFB/Shared/ChatFrame.lua`]. |

### Tab limit

Keep a maximum of 10 tab definitions. Show "X of Y chat windows free" using `Constants.ChatFrameConstants.MaxChatWindows` (10) minus `C_ChatInfo.GetNumReservedChatWindows()` minus the windows already in use [V: `DOC/ChatConstantsDocumentation.lua`, `DOC/ChatInfoDocumentation.lua`].

### Presets (data, first run only)

| Preset | Tabs on | Hide Combat Log | Whispers |
|---|---|---|---|
| Simple | Guild, Trade | yes | Main tab |
| Social | Guild, Party, Communities, Trade, Whispers | yes | Whispers tab |
| Raider | Guild, Party (remove from main tab on), Trade, Loot (if added) | yes | A tab per person |

**Should:** add a 7th default tab, **Loot** (off by default; on in Raider), with Loot, Money, Currency, Professions and Progress. That gives XP and reputation a home once the Combat Log is hidden.

---

## 3. Message type catalogue

Every key below exists in `ChatTypeGroup` on both branches [V: `CFB/Shared/ChatTypeInfoConstants.lua` + `CFB/Mainline/ChatTypeInfoConstantsOverride.lua`]. Hide any type whose groups are all missing (keep the `GroupExists` check).

| Group (UI) | Type | ChatTypeGroup keys | Note |
|---|---|---|---|
| **Chat** | Say | SAY | |
| | Yell | YELL | |
| | Emotes | EMOTE | Includes `CHAT_MSG_TEXT_EMOTE`. |
| **Guild** | Guild | GUILD | Includes `GUILD_MOTD`. |
| | Officer | OFFICER | |
| | Guild Achievements | GUILD_ACHIEVEMENT | Includes `CHAT_MSG_GUILD_ITEM_LOOTED`. |
| | Guild Discord | GUILD_DISCORD | Exists on both. |
| **Group** | Party | PARTY, PARTY_LEADER | |
| | Raid | RAID, RAID_LEADER, RAID_WARNING | |
| | Instance | INSTANCE_CHAT, INSTANCE_CHAT_LEADER | |
| **Private** | Whispers | WHISPER, BN_WHISPER | Merged. WHISPER includes AFK and DND auto-replies. Also see the Whispers setting. |
| **Activity** | Achievements | ACHIEVEMENT | |
| | Loot | LOOT | |
| | Money | MONEY | |
| | Currency | CURRENCY | |
| | Professions | TRADESKILLS, SKILL | |
| | Progress | COMBAT_XP_GAIN, COMBAT_FACTION_CHANGE, COMBAT_HONOR_GAIN | Probably in the Combat Log by default [I]. |
| | NPC Chat | MONSTER_SAY, MONSTER_YELL, MONSTER_EMOTE, MONSTER_WHISPER, MONSTER_BOSS_EMOTE, MONSTER_BOSS_WHISPER | |
| | System | SYSTEM | |
| | Appearances | COLLECTED_APPEARANCE | **Forever only** [V-forever, also in forever's ChatConfigFrame]. Hidden on live. |

**Not offered** (stays wherever Blizzard put it): ERRORS (cut from the current list), AFK, DND, IGNORED, BG_HORDE/ALLIANCE/NEUTRAL, OPENING, PET_INFO, COMBAT_MISC_INFO, TARGETICONS, BN_INLINE_TOAST_ALERT, PET_BATTLE_*, VOICE_TEXT, PING.

**Special cases** [V]:
- `CHANNEL` is *not* channel chat. It covers the channel notices `CHAT_MSG_CHANNEL_JOIN`, `_LEAVE`, `_NOTICE`, `_NOTICE_USER` and `_LIST`. Channel chat is routed only by the frame's channel list (`AddChannel`), and every frame registers `CHAT_MSG_CHANNEL` in `ChatFrameMixin:OnLoad` [V `CFB/Mainline/ChatFrameOverrides.lua:1-30, 327-351`]. Keep adding `CHANNEL` automatically to tabs that have channels, as the code does today.
- `COMMUNITIES_CHANNEL`: every frame registers `CHAT_MSG_COMMUNITIES_CHANNEL` in OnLoad, and those messages also need the stream's `Community:<club>:<stream>` channel in the frame's list. So "Communities" belongs in the channel picker as "All my communities" (stored as the `COMMUNITIES_CHANNEL` group, which is how it works today), not as a message type. Removing that group from the main tab unregisters the event, but OnLoad registers it again at the next login [V], so the login apply has to reassert it (it already does).

**Defaults for the default tabs** (unchanged except where marked):

| Tab | On | Messages | Channels | Remove from main tab |
|---|---|---|---|---|
| Guild | yes | Guild, Officer, Guild Achievements | | off |
| Party | yes | Party, Raid, Instance | | off |
| Communities | yes | | All my communities | off |
| Trade | yes | | Trade, Services | **on** |
| Whispers | no | Whispers | | off (there's no point: Whispers mode decides) |
| Local | no | | General, LocalDefense, LookingForGroup | **on** |
| Loot (new, Should) | no | Loot, Money, Currency, Professions, Progress | | on |

**What the main tab gets by default.** This is set in C (`ResetChatWindows(CHAT_FRAME_DEFAULT_FONT_SIZE)`, `FCF_ResetChatWindows` live 1670) and can't be read from the source. `FCF_OpenNewWindow` gives new windows only SAY, YELL, GUILD, WHISPER, BN_WHISPER, PARTY, PARTY_LEADER and CHANNEL [V]. The main tab most likely has nearly every non-combat group plus all joined world channels [I]. The remove-from-main-tab logic must keep working from runtime state: `DEFAULT_CHAT_FRAME.messageTypeList` and `channelList` (or `GetChatWindowMessages(1)` and `GetChatWindowChannels(1)`, which exist on both [V KETHO GlobalAPI]). It must only remove what is there, and record what it removed, as the code does now.

---

## 4. Channels (channel picker)

APIs [V on both unless marked]:
- `GetChannelList()` returns flat triples `id, name, disabled`. Blizzard's chat config reads it that way (`CreateChatChannelList` in `CF/Mainline/ChatConfigFrame.lua`). The current code assumes pairs-plus-skip; switch to stepping by 3. Show `id .. ". " .. ChatFrameUtil.ResolveChannelName(name)`. That resolves `Community:club:stream` to "Community - Stream" [V `CFB/Shared/ChatFrameUtil.lua`].
- `GetChannelName(nameOrId)` returns `localID, name`. `C_ChatInfo.GetChannelInfoFromIdentifier(name)` returns `ChatChannelInfo {name, shortcut, localID, instanceID, zoneChannelID, channelType}` [V `DOC/ChatInfoDocumentation.lua`, `DOC/ChatConstantsDocumentation.lua`].
- `EnumerateServerChannels()`, `JoinChannelByName`, `JoinPermanentChannel`, `LeaveChannelByName`, `GetChannelDisplayInfo` and `GetNumDisplayChannels` exist as globals [V KETHO GlobalAPI]. The return format of `EnumerateServerChannels` (localized world channel names) is [I].
- Communities: `C_Club.GetSubscribedClubs`, `C_Club.GetStreams`, `GetStreamInfo` and `GetClubInfo` [V `DOC/ClubDocumentation.lua`]. A stream is selectable only if it's a chat channel (`GetChannelName("Community:c:s") > 0`). Guild and Officer streams map to the GUILD and OFFICER message groups, not channels [V `Interface/AddOns/Blizzard_Communities/CommunitiesStreams.lua`], so leave them out of the picker.
- How Blizzard adds a channel to a window: `frame:SetChannelEnabled(channelName, checked)` → `AddChannel`, which calls `AddChatWindowChannel(id, name)` (saved) and returns the zone channel ID [V `CFB/Shared/ChatFrame.lua`, `ChatConfigFrame.lua`]. A frame shows a channel line when `zoneChannelList[i] == zoneChannelID` **or** the names match [V `ChatFrameOverrides.lua:337`].

**What the picker lists:**
1. **Joined channels**, in number order (`GetChannelList`), with a check per tab. World channels show their localized names as the game prints them.
2. **"All my communities"** toggle, plus each community stream that is shown in chat.
3. **Not joined:** server channels from `EnumerateServerChannels()` that aren't joined, each with a **Join** button. Disable it when `C_ChatInfo.InChatMessagingLockdown()` is true [V the function exists; whether it blocks joining is I].
4. Later: free text for a custom channel that isn't joined yet.

**Localization.** The default tabs ship with English names ("Trade", "Services"), which won't match on non-English clients [I]. When a channel is picked, store `{ name = <shown name>, zoneID = info.zoneChannelID }` and match joined channels by `zoneID` first (as Blizzard does), then by name prefix (the current `ChannelMatches`). The first login on a new client should resolve the English defaults by name. If that fails, leave the entry unresolved and show "not joined" in the picker. **Verify in game:** the `zoneChannelID` values for Trade and Services, and whether they are stable across zones and locales [I].

---

## 5. Data model (DB_VERSION 8)

Chat windows, their names, message groups and channels are saved by the game **per character** (`SetChatWindow*`, `AddChatWindowMessages`, `AddChatWindowChannel`) [V: these are the calls; that storage is per character is I]. Our layout is **account-wide**, so every character gets the same tabs. Only bookkeeping is per character.

```lua
ChatTabsOrganizerDB = {              -- account
  version = 8,
  enabled = true,
  firstRunDone = false,              -- true: no presets screen
  hideCombatLog = true,
  whispers = "main",                 -- "main" | "tab" | "perPerson"  (sets CVar whisperMode)
  appearance = { enabled = true, fontKey = "default", fontSize = 14,
                 background = { r = .02, g = .02, b = .02, alpha = .35 } },
  tabs = {                           -- key -> tab
    trade = { name = "Trade", enabled = true, removeFromMain = true,
              groups = {},           -- ChatTypeGroup keys ("COMMUNITIES_CHANNEL" = all communities)
              channels = { { name = "Trade", zoneID = nil }, { name = "Services" } } },
    ...
  },
  tabOrder = { "guild", "party", "communities", "trade", "whispers", "localChannels" },
  nextCustomId = 1,
  ui = { scale = 1.0, point = nil },
}
ChatTabsOrganizerCharDB = {          -- per character
  owned = { [tabKey] = { id = n, name = "..." } },        -- unchanged
  mainRemoved = { groups = {}, channels = {} },           -- unchanged
  combatLog = { hidden = false, groups = {}, channels = {}, movedToMain = {} },
}
```

Timestamps aren't stored: they live in the `showTimestamps` CVar. Groups stay stored as ChatTypeGroup keys rather than catalogue keys, so the catalogue can be regrouped later without another migration.

**Migration v7 → v8** (run after the existing `MigrateDatabase` steps):
1. Give every tab `removeFromMain = db.removeFromMainTab`. This keeps current behavior; only fresh installs get the §3 defaults.
2. Convert `tab.channels`: each string `s` becomes `{ name = s }`.
3. Delete `autoApply`, `dockTabs`, `clearManagedFilters`, `statusMessages`, `autoJoinChannels` and `removeFromMainTab`.
4. Set `hideCombatLog = false`. An upgrade must not hide something without asking.
5. Set `whispers = tabs.whispers.enabled and "tab" or "main"`. Only when the result is `"tab"`, set `whisperMode = "inline"` on the next apply (this fixes the empty-tab bug).
6. Set `firstRunDone = true` and `ui = {}`. Create `charDB.combatLog = { hidden = false }`.
7. Keep the `legacyRaidTabName` handling. Keep the GUILD_ACHIEVEMENT and SYSTEM groups, since they exist.

---

## 6. Sample chat lines (for the preview)

Build each line from the **global string at runtime** (it's localized), and take the color from `ChatTypeInfo[key].r/g/b` at render time. The colors are placeholder white until chat settings load (`CFB/Shared/ChatTypeInfoColors.lua`) [V], so render after `PLAYER_LOGIN`. Player names are shown as `[Name]` links. Channel lines are built as `"|Hchannel:channel:N|h[" .. ResolvePrefixedChannelName(arg4) .. "]|h " .. CHAT_CHANNEL_GET` [V `ChatFrameOverrides.lua:656`]. When timestamps are on, the prefix is `TimeUtil.BetterDate(fmt, time)` [V :660]. In the preview, either strip the `|H…|h` link codes or render them as plain text.

All names below exist on both branches with identical enUS text [V KETHO GlobalStrings live+forever]. The lookup is `_G["CHAT_" .. type .. "_GET"]` [V `ChatFrameUtil.GetOutMessageFormatKey`].

| Type | Global string (enUS) | Preview line | Color key |
|---|---|---|---|
| Say | `CHAT_SAY_GET` "%s says: " | [Thrall] says: Lok'tar! | SAY |
| Yell | `CHAT_YELL_GET` "%s yells: " | [Thrall] yells: For the Horde! | YELL |
| Emotes | `CHAT_EMOTE_GET` "%s " | Thrall waves. | EMOTE |
| Guild | `CHAT_GUILD_GET` "\|Hchannel:GUILD\|h[Guild]\|h %s: " | [Guild] [Jaina]: Raid at 8? | GUILD |
| Officer | `CHAT_OFFICER_GET` "…[Officer]… %s: " | [Officer] [Jaina]: Invites out. | OFFICER |
| Guild Discord | `CHAT_GUILD_DISCORD_GET` "…[Guild Discord]… %s: " | [Guild Discord] [Anduin]: hi | GUILD_DISCORD |
| Guild Achievements | `ACHIEVEMENT_BROADCAST` "%s has earned the achievement %s!" | [Jaina] has earned the achievement [Explore Elwynn]! | GUILD_ACHIEVEMENT |
| Party | `CHAT_PARTY_GET` / `CHAT_PARTY_LEADER_GET` | [Party] [Valeera]: ready / [Party Leader] [Valeera]: pull | PARTY / PARTY_LEADER |
| Raid | `CHAT_RAID_GET` / `CHAT_RAID_LEADER_GET` / `CHAT_RAID_WARNING_GET` "[Raid Warning] %s: " | [Raid] [Rexxar]: ok · [Raid Warning] [Rexxar]: Stack! | RAID / RAID_LEADER / RAID_WARNING |
| Instance | `CHAT_INSTANCE_CHAT_GET` / `_LEADER_GET` | [Instance] [Garrosh]: gg | INSTANCE_CHAT / INSTANCE_CHAT_LEADER |
| Whispers | `CHAT_WHISPER_GET` "%s whispers: " · `CHAT_WHISPER_INFORM_GET` "To %s: " · `CHAT_BN_WHISPER_GET` | [Jaina] whispers: lfg? · To [Jaina]: sure | WHISPER / WHISPER_INFORM / BN_WHISPER |
| Channel | `CHAT_CHANNEL_GET` "%s: " + channel prefix | [2. Trade - City] [Gazlowe]: WTS bags | `"CHANNEL"..localID` |
| Community | `CHAT_COMMUNITIES_CHANNEL_GET` "%s: " + prefix | [5. Friends - General] [Chen]: o/ | `"CHANNEL"..localID` (infoType is CHANNELn [V :340]) |
| Achievements | `ACHIEVEMENT_BROADCAST` | [Thrall] has earned the achievement [Level 10]! | ACHIEVEMENT |
| Loot | `LOOT_ITEM_SELF` "You receive loot: %s" | You receive loot: [Linen Cloth]. | LOOT |
| Money | `YOU_LOOT_MONEY` "You loot %s" | You loot 1 Gold 20 Silver | MONEY |
| Currency | `CURRENCY_GAINED` "You receive currency: %s" | You receive currency: [Valorstones] x10 | CURRENCY |
| Professions | `TRADESKILL_LOG_FIRSTPERSON` "You create %s." · `ERR_SKILL_UP_SI` | You create [Bolt of Linen Cloth]. · Your skill in Tailoring has increased to 51. | TRADESKILLS / SKILL |
| Progress | `COMBATLOG_XPGAIN_FIRSTPERSON` · `FACTION_STANDING_INCREASED` | Kobold Worker dies, you gain 45 experience. · Reputation with Stormwind increased by 250. | COMBAT_XP_GAIN / COMBAT_FACTION_CHANGE |
| NPC Chat | `CHAT_MONSTER_SAY_GET` "%s says: " | Marshal McBride says: Hey, citizen! | MONSTER_SAY |
| System | `ERR_ZONE_EXPLORED` "Discovered: %s" · `ERR_FRIEND_ONLINE_SS` | Discovered: Goldshire | SYSTEM |
| Guild MOTD | `GUILD_MOTD_TEMPLATE` | Guild Message of the Day: "Raid tonight" | GUILD |
| Appearances (forever) | `ERR_LEARN_TRANSMOG_S` "%s has been added to your appearance collection." | [Rugged Leather Boots] has been added to your appearance collection. | COLLECTED_APPEARANCE |
| Tab names | `GENERAL`, `COMBAT_LOG`, `TRADE` | General, Combat Log, Trade | |

The message bodies (loot, XP and so on) arrive already formatted from the server as `arg1`. The strings above are what the server uses, so a preview built from them matches what the player sees [I].

---

## 7. Risks

**Taint (both branches).**
- Every `FCF_*` call from our code taints the dock state (`GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES`, `selected`, `isDirty`) and frame fields such as `isDocked`. Chat frames aren't protected, so this is normally harmless. But Blizzard recently moved tab alerting and alpha state off the tab frames behind `securecallfunction`, because "incoming chat messages, which can be handled from tainted addon filters, would otherwise taint the frame" and the values "feed UIFrameFade, which would carry any taint on into the shared FADEFRAMES" [V `CFB/Shared/ChatFrameUtil.lua:55-92`]. Rules:
  1. Change chat windows only out of combat. Keep the `PLAYER_REGEN_ENABLED` queue, and apply it to the Combat Log toggle and to edits made in the settings window.
  2. Never write to `ChatTypeInfo` or `ChatTypeGroup` (for example `flashTab`).
  3. No `AddMessage` hooks in v1.
  4. Call `HideUIPanel` only indirectly through `FCF_Close`, and only out of combat [I: low risk for non-panel frames].
  5. Never move, lock or resize the main tab. Edit Mode owns it (`FloatingChatFrame_Update` skips `FCF_SetLocked` for it) [V].
- Settings dropdowns that write CVars: use `C_CVar.SetCVar`, not Blizzard's Settings objects, so their setting tables aren't tainted [I].

**Midnight secret values (the code exists on both branches).**
- Whisper window tab names are treated as secret. Blizzard uses a fixed tab width for them "to avoid propagation of secret values" (`FCF_HasSecretName`) [V live 72, forever 72]. **Never read, compare or concatenate the name or chatTarget of temporary windows.** `GetStylableFrames` should only call the color, alpha and font setters on them (it does today).
- Chat event arguments may be secret (`canaccessvalue` checks in `CFB/Shared/ChatFrameFilters.lua`) [V]. The addon never reads message text. Keep it that way, and build the preview from static strings.
- Combat log data is restricted (§1). Hiding ChatFrame2 doesn't interact with that.
- `C_ChatInfo.InChatMessagingLockdown()` exists on both [V]. Skip channel joins while it is true [I].

**Live vs forever.**

| Area | Difference | Impact |
|---|---|---|
| ChatTypeGroup | Forever adds `COLLECTED_APPEARANCE`. Forever's SYSTEM group includes `PLAYER_LEVEL_UP` [V]. | Hide Appearances on live. |
| `whisperMode` default | `popout` on live, `inline` on forever [V KETHO CVars] | The Whispers setting must set the CVar on both. |
| Pet battles | Forever's chat config hides the pet battle channels (`ChatConfigUtil.HasPetBattleChannels` returns false) [V `CF/Camelot/ChatConfigFrameOverrides.lua`] | Already excluded from the catalogue. |
| FloatingChatFrame | Forever is about 350 lines longer: gamepad focus calls `SetFading(false)` and then `SetFading(true)`, and OnHide is a mixin method instead of XML. `FCF_Close`, `FloatingChatFrame_Update`, `FCF_DockFrame` and `FCF_ResetChatWindows` are identical [V]. | The Combat Log approach is identical. A future fade setting would conflict with gamepad focus. |
| Blizzard_CombatLog, the C_ChatInfo and C_Club functions used here, and the Social settings (`chatStyle`, `whisperMode`, `showTimestamps`) | Identical [V] | None. |

**Other.**
- `/resetchat` or Blizzard's "Reset Chat Windows" wipes our tabs and docks the Combat Log again. Hook `FCF_ResetChatWindows` (with `hooksecurefunc`) and re-apply 1 second later, out of combat.
- The tab limit is reached sooner than users expect: the 10 windows include the reserved ones (main tab, Combat Log, and voice in slot 3 [V `IsVoiceTranscription(ChatFrame3)`]).
- The current `GetJoinedChannels` parser assumes pairs. `GetChannelList` returns triples (`id, name, disabled`) [V]. The current heuristic still works, but switch to stepping by 3.
