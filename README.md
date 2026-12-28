# ForeverBuffRadar

Beta 0.1.5.5 | WoW Forever | Creator: Pecirous

Live world buff notifications for players questing, leveling and farming away from capital cities. Not a raid preparation tool.

## Installation
1. Extract the ZIP into your WoW Forever `Interface/AddOns` directory. The resulting folder must be `ForeverBuffRadar`, with `ForeverBuffRadar.toc` directly inside it.
2. Enable ForeverBuffRadar on the character selection AddOns screen. Log in or `/reload`.
3. Log in and play. New installations automatically join the faction network; existing network preferences are preserved. Settings can disable the network. Diagnostics are optional troubleshooting tools. Horde and Might of Stormwind now have built-in rules. Alliance Onyxia may still require community configuration. Network messages use a shared chat channel; reports are not authenticated and delivery is not guaranteed.

## New in 0.1.4.5

- Fresh aura reports independent of NPC confirmation.
- Network stage diagnostics and `/fbnetwork bufftest` local validation (no live broadcast).
- Existing protocol and interface retained.

## New in 0.1.4.4
- Queue fresh reports during temporary channel disconnects and retry after reconnect within the existing freshness window.
- Align outgoing clock tolerance with receiving validation.
- Refresh channel ID before processing incoming messages.
- Accept known spell IDs for fresh personal aura detection.
- Network status shows broadcast and reported-alert settings.

## New in 0.1.4.3

- Fresh personal aura reports sent across the community channel, separately from verified drops. Both clients need this update for these reports.
- Scale animation runs before optional launcher sweep effects.

## New in 0.1.4.2
- Classic circular radar launcher artwork with transparent outer edges and animated sweep.
- Independent radar launcher: left-click toggles the dashboard, right-click opens Settings, Shift-drag moves the icon.
- Smooth dashboard visibility and animated scaling; 1% scale and backdrop opacity adjustments.
- Use `/fbui icon` to reset the launcher position.

## New in 0.1.4.1
- Expanded cross-zone detection and location-independent personal aura notifications.
- Faction emblems and subtle faction-colored glows.
- First-time setup wizard; existing players can reopen it in Settings.
- Hourly Activity Insights with AM/PM labels.
- Expanded locations and multiplayer delivery remain subject to live beta testing.

## Commands
- `/fb` — help; `/fbsettings` — settings; `/fbui` — tracker controls.
- `/fb on` / `/fb off` — enable or disable.
- `/fbnetwork status` / `/fbnetwork test` — connection and transmission test.
- `/fbnpc debug on` / `/fbnpc history 10` — capture NPC evidence.
- `/fbtracker auras` — aura diagnostics.
- `/fbsetup` — Alliance configuration.
- `/fbdiag` — compatibility checks.

## Buffs and confidence
Horde: Rallying Cry of the Dragonslayer and Warchief's Blessing. Alliance: Dragonslayer and Might of Stormwind (community testing required). Onyxia and Nefarian share an aura; aura alone cannot identify the drop. Estimated drop cooldowns are retired; saved overrides are retained but ignored. Layer identity remains unverified. Player reports are estimates, not confirmed local drops. Buff duration is not the drop cooldown.

## Alliance configuration guide
Might of Stormwind has a built-in Crier rule; these steps are optional for collecting additional Stormwind evidence and remain available for custom Onyxia rules.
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
The mini bar is collapsed by default. Click its arrow to expand or collapse; drag the header when unlocked. Colored icon borders indicate observed, reported, confirmed or incoming buffs. Unknown buffs are muted. The expanded dashboard includes last drop age, personal buff duration, settings, sync, lock and chat history. `/fbui full` expands the detailed dashboard; `/fbui compact` collapses it. `/fbui hide` and `/fbui show` control visibility. The cast bar remains independent. Dashboard resizing is disabled in this build; use the scale and opacity settings instead.

### Community Radar
Open Community from the expanded radar or `/fbcommunity`. The directory shows recently seen opted-in users on the same faction channel, not all downloads. Share presence is off by default; zone sharing is separately optional. Presence refreshes about every 60 seconds and expires after 180 seconds, so hiding or logging out may take up to three minutes to disappear. Whisper and Invite are manual actions. Existing network settings are preserved. Older clients cannot advertise presence. Network and presence messages are not authenticated.

## 0.1.3.1 beta changes

- Retired estimated world buff cooldowns, readiness predictions, reminders and calibration controls.
- Dashboard shows elapsed time since last known drop, live announcements and personal buff duration.
- Preserves community discovery, network protocol and compact crimson cast bar.

- Unified Buffs, Community and Settings tabs; no separate settings or community window.
- Developer feedback: Pecirous#1475. Copy BattleTag selects text for Ctrl+C; Whisper Developer attempts a Battle.net friend conversation and falls back to manual contact.
- Existing scale and opacity preferences are retained; /fbui reset restores new defaults.

## New in 0.1.4.6
Developer News tab and direct authenticated-by-server-character MOTD; no untrusted relays. Developer must be online on the same network for delivery. /fbmotd set fixing Message, clear, resend, status. Cast bar test now runs an eight-second estimated countdown and three-second simulated confirmation. Live NPC timing remains unverified.

### 0.1.4.7 Beta - World Buff Intelligence Update
Remote confirmed alerts are opt-in via Remote alerts everywhere in Settings. Incoming remote alerts are limited to configured candidate distribution zones by default; sender location/layer is unknown. History charts only locally verified drops; unmatched remote reports and personal aura observations are separate counts. No saved history is deleted.

History includes buff summary cards, hourly chart, and expandable detailed statistics. Observed activity is not a prediction.

### 0.1.4.8 Beta - Distribution correction
Reissues the 0.1.4.7 History redesign with synchronized version metadata. No gameplay changes.

## 0.1.4.9 Beta — Community History Test
- History now includes local observations, direct player TIMER reports, and anonymous relayed history from reachable upgraded peers. Local, multi-character corroborated, and reported counts are separate. Corroboration is not proof of a server-wide drop.
- History storage is separate from live timers, retaining up to 2,000 approximate episodes per realm/faction for 30 days. Reports within 60 seconds are grouped; layer identity remains unknown, so separate simultaneous layer drops may be merged. Older local history remains untouched.
- The community channel exchanges bounded batches of up to eight observations using the existing ten-second transmission limiter. Automatic requests run approximately every five minutes; responses are staggered and rate-limited, rotating through available records. Recovery is gradual and incomplete if no online peer has the data. Relays do not add independent witness counts and do not transmit original reporter names.
- Existing broadcasts / sync settings apply. History > Sharing toggles historical exchange; disabling does not erase archived history. Custom Alliance rules remain local-only, as in earlier releases. Realm scoping must match on both clients (check /fbnetwork status); the same faction is required. The network cannot discover all installations or guarantee cross-layer/faction coverage.
- History offers 24-hour, 7-day and 30-day views, All reports / Local + multi / Local only filters, hoverable hourly bins, separate confidence counts, and a Sync history button. Personal aura gains are not counted as world drops. No cooldown predictions added.
- Existing local-only slash statistics remain unchanged. Use the History window for community analytics.

### In-game multiplayer beta checklist
1. Back up the old AddOns/ForeverBuffRadar folder and account SavedVariables/ForeverBuffRadar.lua with the game closed. Install this ZIP in the same folder and retain SavedVariables.
2. Both testers should use 0.1.4.9 on the same realm scope and faction, ideally outside the same guild/party to test the faction channel. Enable Network and Auto sync in Settings and Sharing in History. Check /fbnetwork status.
3. Run /fbhistory test on one client. Wait up to 90 seconds for HISTORY TEST ACK from the other player. Then reverse roles. This does not insert a test drop or trigger an alert. /fbhistory status shows packets, backfill responses and ACK counts.
4. On the client with existing real drop history, open History. On the other client, click Sync history (or /fbhistory sync); wait up to 90 seconds, longer if live traffic or cooldowns take priority. The receiver should show reported episodes; the sender retains local entries. Repeat after several minutes for more batches.
5. Observe a real supported world buff drop on one tester. Check the second client's All reports view, local-only filter, and hover details. Repeated traffic must not create extra episodes or change the receiver's local timer. If two independent characters observe the same drop, the remote observer should see multi-character corroboration when both direct reports arrive.
6. Reload both clients; archive should persist. Toggle Sharing off and confirm no new history exchange, then re-enable; existing data stays visible. Test all date filters and empty history. Screenshots and /fbhistory status help diagnose issues.
7. Do not publish until the actual two-client handshake, live data and UI checks pass. The offline simulation is not proof that the Forever channel delivers addon chat correctly.

Offline validation for this package: all Lua files compiled under Lua 5.4; simulated clients exercised the existing channel encoder/decoder, history request/reply, ACK handshake, legacy TIMER + history duplicates, distinct-character corroboration, relay neutrality, rejection of invalid packets, sharing opt-out, reload persistence, date/source filters, mocked UI refresh and archive expiration. Actual WoW Forever client/API behavior and visual fit remain untested.

## 0.1.5.0 Beta — Calendar History
- Daily timeline is the default history view. Move between individual calendar dates or choose a date from the month calendar (up to the rolling 30-day archive). Today returns to the current date.
- Each day shows two buff summaries, a 24-hour timeline grouped by 30-minute slots, and a paginated chronological log with exact recorded times and evidence category (local, multi-character or reported). Hover slots to see the timestamps in that group.
- Weekly heatmap displays a seven-calendar-day window ending on the selected date. The two colors represent each buff; hover cells for counts by source, or click a cell to open the daily timeline on that date.
- The previous 24-hour / 7-day / 30-day hourly activity view remains available under Hourly activity, including detailed statistics.
- Clock and evidence filters apply to all three views. Server time uses an approximate current offset; history is not guaranteed server-wide or layer-specific. Dates with no observations do not prove no drop occurred.
- Existing archive, saved variables, network protocol, settings and live buff detection remain intact. No network or timer changes are included in this build.

### Calendar beta checks
Open History and confirm Daily timeline is selected. Use the date arrows, Today, and Choose date (including a different month); switch between Local, UTC and Server~; check old dates, empty days, exact timestamp tooltips, the evidence filter, pagination and the weekly heatmap-to-day click. Switch to Hourly activity and confirm the original ranges and expanded statistics still work. Reload and confirm existing history is present. This package requires actual in-game visual and interaction checks.
Offline validation: Lua syntax and simulated client tests passed for daily/weekly/hourly views, calendar selection across months, exact recorded timestamps, source filtering, pagination, UTC/server/local date grouping, selected-date persistence across midnight, and weekly click-through. Prior history transport tests also passed. Actual in-game layout and client interactions still require testing.

## 0.1.5.1 Beta — News publisher
- Developer character matching accepts the authorized character's server-reported spacing, capitalization, grave accent representation and realm suffix. It still requires the server-reported sender to match an existing developer character (Back Stàbbeth or Axe Fugger); ordinary users cannot publish.
- The News tab shows announcement status, recorded publication time, cached message, and network status. The developer-only publisher includes a status selector, message editor, Publish, Resend and Clear.
- /fbmotd status prints the detected character name and authorization result, last submission and receive/rejection counts. /fbmotd request or Check for news schedules a rate-limited request. A developer must be online on the receiving faction channel; publication is not global across factions or servers.
- Existing MOTD wire format and SavedVariables are unchanged. The new request is supported by upgraded peers; older builds may still reject realm-suffixed developer names.
- Actual in-game delivery and the publisher layout require live testing.

## 0.1.5.2 Beta — Developer whitelist
- Divine Diddle added to the existing authorized News publisher and receiver whitelist. No other feature changes.


## 0.1.5.3 Beta — Compact personal timers
- The small radar header now shows both personal world buff timers side by side, with recognizable buff icons and short names. Horde sees Dragonslayer and Warchief; Alliance sees Dragonslayer and Stormwind.
- Active timers count down once per second, turn gold with five minutes left, and show Inactive when no aura is present. Active with unknown duration is shown without a guessed countdown. A red name/icon indicates incoming or release activity.
- The existing compact dimensions, draggable header and expand/collapse dropdown are unchanged. Network status is moved into Community; the full Buffs, Community, Settings and News tabs remain.
- No changes to buff detection, networking, history, notifications or saved settings.


## 0.1.5.4 Beta — Alliance Stormwind Crier
- Built-in Alliance Might of Stormwind announcement and release cues based on the documented Forever Stormwind Crier NPC dialogue (Wowhead Forever NPC 269863). A generic news yell alone does not trigger an alert.
- Capture includes NPC say, yell, monster emote and raid boss emote. Added Elwynn Forest, Westfall and Redridge Mountains to supported distribution-area checks; actual NPC and exact phrase checks remain mandatory.
- Alliance Rend dialogue is now correctly assigned to Might of Stormwind, not Warchief's Blessing. Paired local confirmation requires a known Might of Stormwind aura ID, its exact name, and a fresh acquisition within the existing confirmation window.
- Local incoming alerts are enabled with no manual Stormwind rule; untested incoming broadcast is not enabled. Confirmed drops continue using the existing verified-record workflow.
- Use /fbnpc status for per-event counts and unreadable payloads, /fbnpc history 10 for source/event/zone and exact captured dialogue, and /fbtracker auras for live aura IDs. Alliance live timing and exact in-game delivery still require testing. Onyxia custom configuration, Horde announcement rules and compact buff timers are unchanged.


## 0.1.5.5 Beta — Persistent Alliance capture
- NPC messages and captured fresh auras are saved per character, realm, faction and buff. Evidence survives zone changes, taxi travel, normal logout and /reload. A capture may be paused, resumed or saved from anywhere after obtaining both required pieces of evidence.
- Start / Resume does not erase earlier messages. /fbsetup pause (or cancel) pauses without deleting evidence; select the appropriate buff and use View Captured Data or Save Configuration even when no capture is running.
- To intentionally erase the selected buff's stored capture, use /fbsetup clear capture confirm. A saved rule does not erase its evidence.
- Aura scanning takes a fresh baseline on entering a zone/login; previous session expiry timestamps are never compared. Earlier fresh aura observations remain available for pairing with their original captured dialogue.
- Includes the 0.1.5.4 Stormwind Crier fixes. Live testing of Alliance announcements and SavedVariables across travel is still needed.
