# ForeverBuffRadar

Beta 0.1.3 | WoW Forever | Creator: Pecirous

Live world buff notifications for players questing, leveling and farming away from capital cities. Not a raid preparation tool.

## Installation
1. Extract the ZIP into your WoW Forever `Interface/AddOns` directory. The resulting folder must be `ForeverBuffRadar`, with `ForeverBuffRadar.toc` directly inside it.
2. Enable ForeverBuffRadar on the character selection AddOns screen. Log in or `/reload`.
3. Log in and play. New installations automatically join the faction network; existing network preferences are preserved. Settings can disable the network. Diagnostics are optional troubleshooting tools. Horde needs no manual setup; Alliance detection still requires community configuration. Network messages use a shared chat channel; reports are not authenticated and delivery is not guaranteed.

## Commands
- `/fb` — help; `/fbsettings` — settings; `/fbui` — tracker controls.
- `/fb on` / `/fb off` — enable or disable.
- `/fbnetwork status` / `/fbnetwork test` — connection and transmission test.
- `/fbnpc debug on` / `/fbnpc history 10` — capture NPC evidence.
- `/fbtracker auras` — aura diagnostics.
- `/fbsetup` — Alliance configuration.
- `/fbdiag` — compatibility checks.

## Buffs and confidence
Horde: Rallying Cry of the Dragonslayer and Warchief's Blessing. Alliance: Dragonslayer and Might of Stormwind (community testing required). Onyxia and Nefarian share an aura; aura alone cannot identify the drop. The six-hour Onyxia cooldown is provisional; other unknown cooldowns remain unknown unless configured. Custom cooldowns are realm/faction scoped; old global overrides are retained in saved data but no longer applied automatically. Layer identity is not verified, so automatic calibration cannot establish a reliable cooldown yet. Player reports are estimates, not confirmed local drops. Buff duration is not the drop cooldown.

## Alliance configuration guide
1. Visit Stormwind City and open `/fbsetup`. Select the buff and start capture before a fresh drop.
2. After the announcement and fresh aura, select View Captured Data. Note the NPC message index and aura spell ID.
3. Enter the index, a distinctive phrase of at least 20 characters from the NPC message (must identify Onyxia for that buff), and the spell ID. Save the rule.
4. Observe another matching announcement followed by a fresh aura to validate the rule locally. Custom rules remain local-only in this beta; they do not transmit announcements or confirmed timers.
5. Report NPC text, aura IDs, durations and screenshots via GitHub Issues. Do not include private chat or account information. Use `/fbnpc history 10` and `/fbtracker auras` to gather evidence.

### A Little Note from the Author

Sorry! As you know, Horde players can't create Alliance toons on a PvP server, so you'll have to configure this yourselves! <3

I've included instructions to make things as easy as possible. Any feedback, screenshots, or buff data you provide will help make ForeverBuffRadar better for everyone.

Thanks for supporting the project!

— Pecirous, Creator of ForeverBuffRadar

## Beta testing
Run `/fbdiag`, test alerts in settings, toggle the addon off/on, reload, check minimap and settings, and test network reception with a second independent player outside the capital. Record actual NPC announcements and aura timing. Do not treat a submitted network message as proof of delivery. Alliance rules, actual cooldowns and layer behavior remain unverified on the live server.

All Rights Reserved. Free to download, install and use for personal gameplay; see LICENSE. Previously distributed MIT-licensed versions retain their original permissions.

## World buff cast bar

The compact cast bar is 200 × 16 at scale 1, with a muted crimson red incoming countdown and 82% opacity. Use `/fbcast test` for a local preview, drag to move, `/fbcast lock` or `unlock`, `/fbcast scale 0.5-1.5`, `/fbcast reset`, or `on`/`off`. Onyxia uses an unverified eight-second estimate from announcement to release; other buffs show an awaiting-drop bar. Green indicates a recent locally confirmed drop. Remote reports are not confirmations.

## Upgrading from ForeverBuffs
Disable or remove the old addon folder before enabling ForeverBuffRadar. With the game closed, back up your SavedVariables files. To migrate settings, copy the account SavedVariables file `ForeverBuffs.lua` to `ForeverBuffRadar.lua` (do not overwrite an existing new file without a backup). The internal saved variable and network protocol names remain unchanged.

## 0.1.3 beta changes

- Accept incoming clock skew up to 10 seconds; prefer server epoch time when available.
- Keep the existing network protocol and channel.
- `/fb realm pvp`, `/fb realm pve`, `/fb realm auto` select local storage scope and reload the UI. Auto preserves legacy blank-realm storage when APIs return no name. Manual scopes start separately; switching back restores the old scope. This does not change server routing.
- Network debug reports rejected tests; status displays clock tolerance.
- In-game regression testing required before public release.

### Radar interface
The mini bar is collapsed by default. Click its arrow to expand or collapse; drag the header when unlocked. Colored icon borders indicate estimated readiness, cooldown, or incoming reports. Unknown buffs are muted. The expanded dashboard includes cooldown progress (only when a cooldown is configured), settings, sync, lock and chat history. `/fbui full` expands the detailed dashboard; `/fbui compact` collapses it. `/fbui hide` and `/fbui show` control visibility. The cast bar remains independent. Dashboard resizing is disabled in this build; use the scale and opacity settings instead.

### Community Radar
Open Community from the expanded radar or `/fbcommunity`. The directory shows recently seen opted-in users on the same faction channel, not all downloads. Share presence is off by default; zone sharing is separately optional. Presence refreshes about every 60 seconds and expires after 180 seconds, so hiding or logging out may take up to three minutes to disappear. Whisper and Invite are manual actions. Existing network settings are preserved. Older clients cannot advertise presence. Network and presence messages are not authenticated.
