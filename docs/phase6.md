# Phase 6 test report

These results cover the original Hide'n'Seek gamemode. The comparison starts at Phase 5.12, commit `46234c4`. The map files and LAN rotation stay unchanged.

## Networking

The Prop owner's collision hull already rounds full dimensions outward to the nearest half unit. A compatible client can reconstruct each horizontal half extent in quarter units and the height in half units. Three 10-bit integers and a presence flag carry the same dimensions as the previous three floats and flag. The server still chooses the dimensions and sends each accepted change on the same reliable channel.

- A resize uses **31 payload bits** instead of 97. Reset stays at one bit. Clients that have yet to advertise support and props with any full dimension at least 512 units use the original format.
- In [the hull simulation](../tests/hulls.lua), a full turn in one-degree steps produced 328 changes, with 10,168 payload bits instead of 31,816. The test compares both standing and crouching hulls after every update.
- F1 and the taunt shortcut can include the previous 16-bit token. The server checks the player's current offer, role, round and exact catalog before replying with a fresh token and cooldown. A stale token, changed list or fresh request gets the full list. The server still checks every playback request.
- Reopening the model picker on the same map reuses a complete validated list. The picker checks the current preference and local preview again. **Reload** requests a fresh list. Changing model availability through the feature switch, reconnecting or reloading Lua drops the cache. Six simulated openings with 1,024 models used 11 response batches instead of 66.

Payload counts exclude message names, protocol headers and transport compression.

### Local game measurements

All nine checks passed on a 64-bit Garry's Mod listen server at 1280×720 with ULX, ULib and the LAN sound pack. The client and server both reported a pop-can hull with upper bounds of `(2, 2.25, 7.5)` and the client received a 31-bit resize. TAB displayed the player's name and left room for the bottom HUD.

| Action | First response | Repeat response |
| --- | ---: | ---: |
| Open the 120-sound Taunt Menu | 33,618 bits | 48 bits for a new token and cooldown |
| Open the model picker | 28,130 bits in one batch | No new batch. Pressing Reload requested the full list once. |

The model list is fixed for the map. Its messages carry batch boundaries without request IDs. The client discards incomplete lists and waits until it sends a request before accepting replies. A complete delayed reply from a previous request can still supply the same map's list.

## Server and client work

The Lua tests exercise fixed workloads and count calls. Frame rate and tick time depend on the machine and map.

| Workload | Phase 5.12 | Phase 6 | Behavior checked |
| --- | ---: | ---: | --- |
| [32 players over 66 ticks](../tests/server_think.lua) | 4,224 class lookups | 2,112 | 2,112 class callbacks and the time limit |
| [32 players over four unstuck scans](../tests/unstuck.lua) | 580 shared checks | 20 | 128 individual hull probes |
| [40 stable scoreboard refreshes with 16 players](../tests/scoreboard.lua) | 15,160 position, size and text writes | 0 | A ping change still updates its label. Death and respawn still change row opacity. |
| [240 frames with one moving Prop and 15 unequipped players](../tests/shop_wearables.lua) | 2,599 trail color allocations | 1 | The same beam vertices, fade and visibility rules |

## Validation and LAN accounts

The review covered selector actions, class and team requests, voting, ULX and F1 permissions, developer settings, player preferences, taunt access, dice, sprays and shop transactions. Selector open, replace and reset require an empty request. Choosing a prop takes exactly one 16-bit ID. Invalid callers and malformed class requests are ignored. The server still validates the requested class against the player's team.

The [account check](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_accounts.lua) excludes bots and missing, malformed or all-zero Steam IDs from persistent records. Until Steam supplies an ID, each player has separate selector uses, dice state and spray cooldowns. On authentication, earlier selector uses count once, the later cooldown wins and existing role-specific dice bags survive. GPoints and saved preferences require a usable account ID.

## Four-map test

An isolated dedicated server with ULX and ULib loaded the following maps in sequence. Each ran 14 checks with two Hunters and two Props. **All 56 checks passed.** They covered the eligible map pool, waiting for players, the shop override, team balance, standing hulls, Hunter release and loadout, both taunt lists, selector access and a watermelon disguise with a smaller hull.

| Map | In the vote | Points Shop | Result |
| --- | --- | --- | --- |
| `gm_construct` | No | Off by map override | 14/14 |
| `ph_gonko` | Yes | On | 14/14 |
| `ph_gonkoback` | Yes | On | 14/14 |
| `gm_flatgrass` | No | On | 14/14 |

Both Prop Hunt maps logged missing ceiling material includes and animation sequences. The test server also failed to create physics objects for some models on `ph_gonkoback`. The checks above cover gamemode behavior. They leave visual asset completeness and human multiplayer playtesting open.

Separate dedicated runs passed 18 [unstuck checks](../tests/unstuck_server.lua), 14 [dice checks](../tests/dice_server.lua) and 34 [multiplayer checks](../tests/multiplayer.lua). The multiplayer fixture played three rounds with bots. It covered late joins, observers, damage, scoring, disconnects and a draw.

### Repeat the dedicated test

1. Use a disposable server with the four maps above, the original gamemode and a taunt pack available to both teams. The two Prop Hunt maps should be the only eligible maps for this test. Install the maps separately.
2. Copy [multimap_server.lua](../tests/multimap_server.lua) to `garrysmod/lua/autorun/server/`. Write `run` without a newline to `garrysmod/data/prop_hunt_maps_test.txt`.
3. Start empty with the options below. The test creates a map profile and changes levels. Use a fresh test directory or set aside the generated `data/prop_hunt/maps/gm_construct.json` and `data/prop_hunt_maps_stage.json` before repeating it.

```text
-game garrysmod -console -ip 127.0.0.1 -port 27189 -strictportbind +sv_lan 1 +hostname PH-Maps-Test +maxplayers 8 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_construct
```

Look for `[PH66] DONE 4 maps, 0 failures` and check the log for Lua errors.

### Repeat the client test

Use a disposable local game copy with the default settings, both teams' taunts, player models and the new gamemode. Copy [hunter_listen.lua](../tests/support/hunter_listen.lua) to `garrysmod/lua/autorun/server/` so the host has a Hunter bot to play against. Copy [performance_listen.lua](../tests/support/performance_listen.lua) to `garrysmod/lua/autorun/`. Write `run` without a newline to `garrysmod/data/prop_hunt_client_test.txt`. Start the client with these options.

```text
-game garrysmod -insecure -noworkshop -condebug -ip 127.0.0.1 -port 27185 -strictportbind +sv_lan 1 +hostname PH-Client-Test +maxplayers 16 +gamemode prop_hunt +map gm_construct
```

The script joins Props, resizes the host's disguise, opens TAB, requests taunts twice and checks the model picker before and after pressing Reload. Leave the menus alone until `[PH6QA] DONE`. Inspect the log for failures or Lua errors. Remove both test scripts and the marker before using this copy for normal play.

## Two-player LAN test

**Phases 1.8 and 6.7 complete.** The first [friends playtest](../TODO.md#friends-playtest-feedback) exposed problems with spawning, Hunter release and rounds without living Props. The maintainer confirmed completion of the two-player comparison and both follow-ups with friends. The procedures below remain available for regression testing. Counts in the automated reports refer to separate runs.

**Earlier practice run.** On build `45685cf`, all 163 files in the two project add-ons matched the LAN deployment. One Steam client joined Hunters. A practice bot joined Props mid-round and waited as an observer. We advanced the solo round early. The score stayed 0–0.

**Private server join test.** A separate, hidden Steam P2P server rejected a wrong password and authenticated one local Steam client with the current invite. That client started with no mounted Workshop or folder add-ons. It requested 68 Lua files, reached the map, and downloaded 13 WAVs and 47 OGGs matching the server byte for byte. The original Workshop item was absent from the connection log. The map logged a missing wallpaper material and geometry warnings. This one-client run tested file delivery and authentication only.

In round 2, the server recorded one active player on each side. The human spawned as a Prop and the bot as a Hunter. After hiding time, the Hunter was unlocked with four weapons. The bot supplied no second-client view.

### Friends playtest follow-up

On the original playtest build, three bots played three rounds on `ph_office`. All three times a dead Prop became a Hunter, the server picked a valid marker but the next movement update put the Hunter back at the death location. Correcting the position once while the Hunter was locked did not stick. Freezing input and enabling protection immediately, then locking the position after two simulation ticks, kept the new origin.

The follow-up runs used stationary bots and logged the assigned and actual positions immediately before and after release. Each run lasted three rounds. All 22 former Props kept their new starts, and none of the 33 clear Hunters moved on release.

| Map | Bots | Dead Props becoming Hunters | Hunter releases |
| --- | ---: | ---: | ---: |
| `ph_office` | 3 | 3 | 5 |
| `ph_smallhouse` | 3 | 3 | 4 |
| `ph_office` | 16 | 16 | 24 |

All 91 checks passed on the isolated dedicated server. This run did not identify the exact ceiling from the friends session.

| Test | Passed | What the test checked |
| --- | ---: | --- |
| [Spawns](../tests/spawns_server.lua) | 10 | Forced a stale death location, moved a ceiling onto a blind Hunter and checked release with an overlapping Prop. |
| [Unstuck](../tests/unstuck_server.lua) | 21 | Recovered under a ceiling and rejected occupied landings and low headroom. |
| [Hunters](../tests/hunter_server.lua) | 21 | Held movement and attack inputs through hiding and checked weapons and damage after release. |
| [Multiplayer](../tests/multiplayer.lua) | 39 | Removed both Props during setup. Hunters waited as observers without a lingering freeze or damage protection. The same round retried with one team swap and no extra score. |

### F1 and Prop Selector checks

On an isolated Garry's Mod listen server, the welcome screen showed three tabs. After team selection, all nine host tabs fit at 640×480, 1280×720 and 1920×1080. The smallest layout used shorter labels. Opening F1 alone left both catalogs idle. Player Model loaded 87 choices on first use. Moving Sprays opened in F1 and as a standalone picker. Switching back to Controls hid both pickers. The Roll the Dice tab and button showed matching dice.

The default tab fade left the old page visible while the model preview rendered at full opacity. F1 now switches tabs immediately. At 1920×1080, the first rendered frame after switching from Controls to Player Model and back showed only the selected page at full opacity. To retest, load the model list first and capture each direction in the first `PostRender` after switching.

To reproduce the Prop details check, use a map with `models/props_wasteland/kitchen_stove002a.mdl` as a physics prop. The test substituted this model on an existing stove in memory on a local copy of `ph_office`. No map file changed. Search for `stove002a` as a living Prop and right-click the result. The test showed 200 HP, map prop material, 85 kg, the flavor text and model path without a second physics description.

Run `lua tests/main_menu.lua`, `lua tests/player_models_client.lua`, `lua tests/spray_menu.lua`, `lua tests/selector_features.lua` and `lua tests/selector_client.lua` for the corresponding menu and catalog checks.

### Moving Sprays checks

An isolated client on `ph_office` loaded 55 built-in designs and the personal slot at 1920×1080. The names and paths of all 37 additions matched the approved preview and all 37 materials loaded. A Hunter placed the Gnome. After a restart at 640×480 the picker restored that selection, and a Prop placed the Teal bubble tag. The second run included 64 temporary server entries for a total of 120 slots.

1. During hiding, open **F1 → Moving Sprays**. Verify only the HUD counts down to Hunter release and placement stays disabled.
2. Scroll with the mouse wheel and drag the bar. Check the boundary between stock and server designs and the last tile. Verify Flattywood stays four times as wide as it is tall. Check that the Gnome has a transparent background and that tinting Smile preserves the dark details.
3. Close F1 and use the spray shortcut. Confirm the selected artwork is in view and the color is preserved.
4. After Hunter release, aim at a clear floor and place a spray. Check the cooldown beside **Replace spray** in both menus. Remove the spray before the cooldown expires and confirm the timer continues beside **Place spray**.

Run `lua tests/spray_menu.lua`, `lua tests/spray_client.lua`, `lua tests/spray_art.lua` and `lua tests/sprays.lua` to repeat the automated checks.

### Map voting checks

On an isolated `ph_office` server, the 1920×1080 ballot showed artwork for all 12 choices drawn from a 20-map rotation. The 640×480 test used only `ph_office` and `ph_smallhouse` with Workshop disabled. Both showed their included 320×320 in-game screenshots. The tests shortened the request grace period and the ballot timer on the isolated server.

A separate client joined a loopback dedicated server without the add-on installed. It downloaded both JPGs and their SHA-256 hashes matched the originals. In a second preview check with the JPGs hidden, manually mounted map packages without add-on metadata used the generic icon. Supplying the two installed packages' titles and IDs in the test allowed the game to retrieve and display both Workshop previews through Steam.

1. Join a team, open **F1** and click **Vote to start map vote** beside the current map. Reopen the menu and verify the disabled **Vote requested** button. The match should continue until the round ends.
2. With quorum met, finish the round. Check for **Map vote imminent** below the automatic scoreboard, then verify the notice disappears when voting opens.
3. Vote for **Replay**, click **Minimize**, then press **F1**. Verify the first choice is still marked. Switch to `ph_smallhouse` and check both counts, the winner and the loaded gamemode. The test switched from 1–0 to 0–1 and loaded `ph_smallhouse` in Prop Hunt.

Run `lua tests/main_menu.lua`, `lua tests/map_rotation.lua`, `lua tests/map_vote_client.lua` and `lua tests/map_ballot.lua` for the layout, one-map skip, voting settings, artwork fallbacks, state changes and scoring checks.

### Taunt Menu checks

The in-game checks used a Prop at 640×480 on a listen server and a Hunter at 1280×720 on an isolated dedicated server. The Hunter client joined without a local copy of the add-on. Both models offered 16 gestures. Dance and Wave previews moved, and the server accepted one 9.03-second Dance after Hunter release. These were single-client checks with sound output disabled.

1. Press **C**, select a sound in **Audio**, then switch to **Animation**. Select Wave. Only the preview model should move. Return to **Audio** and check that the preview disappears and the same sound stays selected.
2. As a Prop, check that the preview uses Kleiner and that neither **Perform animation** nor `act dance` moves the player or disguise. Repeat as a blinded Hunter and check for **Wait for Hunter release**.
3. Keep the menu open through Hunter release. Perform Dance once and check that a second gesture is unavailable while it plays. Verify the audio cooldown is unchanged. Close the menu and confirm that the preview entity is removed.

Run `lua tests/taunt_acts.lua`, `lua tests/taunt_animation.lua` and `lua tests/taunt_client.lua` for the permission, model, tab and playback checks.

### Points Shop checks

Use a disposable server and test balance for purchase checks. The dedicated test used one client and seven bots on `ph_office` at 1280×720, then reconnected at 1920×1080 after a server restart. A separate listen-server test covered 640×480.

1. Open **F1 → Points Shop**. Check all five tabs, then select Traffic Cone in **Cosmetics**. Switch to Watermelon during purchase confirmation. The prompt should close without spending GPoints. Check that the model disappears on **Controls**.
2. Confirm Box Hat once, remove it and equip it again. The test balance fell from 240 to 160 exactly once. The equipped hat, category and balance survived a server restart. A 15 GPoint reward then updated the open shop to 175 automatically.
3. Check the preview when changing Hunter models. The cone fit check used Combine Elite, Citizen male 07, Police and Combine Soldier. The preview and in-world hat use the same height, scale and head bone.
4. Observe nearby eliminations with each effect equipped. From about 163 units away the client received 25 confetti particles, 18 sparks and 14 bubbles from three different bots. Recorded particle lifetimes were 2.31–2.75, 1.53–1.89 and 2.01–2.50 seconds respectively. Confetti and bubbles were visible at 1.64 seconds and sparks at 1.14 seconds. These were bot eliminations observed by one client.

Run `lua tests/shop_client.lua`, `lua tests/main_menu.lua`, `lua tests/shop_wearables.lua` and `lua tests/shop_death.lua` for tab layout, interrupted requests, visibility and cleanup. Run `lua tests/shop.lua` and `lua tests/shop_rewards.lua` for persistence and rewards.

### Optional playtest rewards

One client joined a disposable dedicated server with seven bots on `ph_office`. The first run used 1280×720. The second run used 640×480 after restarting the server.

1. Start with 240 test GPoints. Preview Last Fart twice in quick succession. The client played one private preview and spent nothing. Buy Last Fart, Block Fall and MR HIGGLESWORTH in that order. The balance went from 240 to 215, 140 and 90. The tag appeared in the shop and in a local chat sample.
2. Observe a Hunter and a disguised oil drum eliminated nearby with Block Fall equipped. Both fell sideways in red, then broke into cubes without a second ragdoll. The drum used the visible disguise captured before cleanup.
3. Observe a Hunter eliminated with Last Fart equipped. The ordinary ragdoll remained. The client logged one positional sound event about 166 units away, including on a fresh connection without a preview. In-game output was muted, so this verifies triggering and position only.
4. Reconnect after restarting the test server. All three items, the tag, active effect and balance persisted. Equipping, removing and switching back to an owned effect left 90 GPoints and kept the tag. All six tag rows fit at 640×480.

Run `lua tests/shop_fall_server_packet.lua`, `lua tests/shop_death.lua` and `lua tests/shop_fall.lua` to check the model snapshot, private preview, audio generation, effect limits and cleanup.

### Friends playtest checks

Use disposable copies of Garry's Mod with the default settings and a fresh database. Bind to `127.0.0.1`, enable `sv_lan 1` and `sv_hibernate_think 1`, and use at least four slots. Run one fixture at a time. Write `run` without a newline to the matching file under `garrysmod/data/`. Remove the script and marker after each run.

| Test | Host and map | Marker | Expected result |
| --- | --- | --- | --- |
| [Team selection](../tests/support/solo_join_server.lua) | Dedicated `PH-SoloJoin-Test`, port 27193, `gm_flatgrass` | `prop_hunt_solo_join_test.txt` | 11 checks for the initial wait, roster, last Hunter leaving and restart |
| [GPoints](../tests/support/gpoints_server.lua) | Dedicated `PH-GPoints-Test`, port 27194, `gm_flatgrass` | `prop_hunt_gpoints_test.txt` | 13 checks across two Prop eliminations and a timeout |
| [Scoreboard and shop](../tests/support/playtest_listen.lua) | Listen server `PH-Client-Test`, port 27185, `gm_construct`, 1280×720 | `prop_hunt_playtest_test.txt` | 17 checks including waiting, mouse capture, active rates, prices, trails and all 27 previews |

Install dedicated tests in `garrysmod/lua/autorun/server/` with no players connected. The GPoints test observes round totals before account storage. Install the listen test in `garrysmod/lua/autorun/` with the host alone. It adds its own Hunter bot after checking the waiting message. Look for the expected PASS count and a final DONE in the console.

For an account check, start a fresh listen server with two Props and two Hunters. The host starts as a Prop with 0 GPoints. Have a Hunter eliminate the host and let the other Prop survive to timeout. Check that the host has 4 GPoints and one account revision. Swap roles, let the host die as a Hunter and let the Props win again. The host should have 0 GPoints and a second revision. Both results were verified with a local host and three bots.

Run the [server settings test](../README.md#server-convars-and-ulx) with and without ULX. Check that a normal player cannot edit the rates, a permitted player can queue new values, and the rates shown in the shop change at the next round. Use `lua tests/shop_trails.lua` and `lua tests/scoreboard.lua` for the local visibility and input checks.

### Run with two people

Use two separate game clients on the same LAN or private playtest server, with team rotation enabled and no bots. Record the build, map, both pings and any overrides shown by `ph_config_show`. Use the regular gamemode without the automated test script.

For a [Steam peer-to-peer server](https://wiki.facepunch.com/gmod/Downloading_a_Dedicated_Server#peertopeer), share the current connection command and password privately. Start one client without a local copy or subscription to Prop Hunt. Allow server downloads and confirm the map loads, the correct F1 menu opens and both players hear a classic clip and a server-selected clip. The server sends shared and client Lua directly. Keep the gamemode's [Workshop ID](https://wiki.facepunch.com/gmod/Workshop_for_Dedicated_Servers) unset on loose installations. Only the packaged [Steam Workshop build](../README.md#steam-workshop-build) points to this project's listing.

1. **Wait for a team choice.** A joins Props. B leaves the team picker open for at least 15 seconds, then chooses Spectate. Verify that A sees “Waiting for players to join” and that the round clock and scores stay idle.
2. **Start together.** B joins Hunters with **F2**. Both players should spawn once in round one with the score at 0–0. If a third player is available, have them join mid-round. Verify that they spectate until the next round.
3. **Compare both screens.** Check the role prompts, round number, timer, blindfold and Hunter release. Hold **TAB** on both clients and compare rosters and team scores. The bottom info bar should remain visible.
4. **Test a moving disguise.** Replace an eligible object with **Alt+E**, move and turn. Compare the model and shadow from both views. After release, have the Hunter shoot the moving Prop. Compare damage, the elimination notice and the round result. Hunters should gain one team point.
5. **Reverse roles.** Confirm one swap, then let the Prop survive until timeout. Both clients should show one point for Props and the previous point for Hunters.
6. **Retest the reported spawns.** Die as a small Prop under a low ceiling away from the spawn area. Have the other player check the new Hunter during hiding and at release. Confirm the Hunter starts in the spawn area, stays there if clear and can move after release. Check that both teams have living players at the start of each multiplayer round.
7. **Spectate and rejoin.** After the two-player checks, add a third player or practice bot to keep both teams playing. Have B spectate while A moves as a Prop. Use **Jump** to cycle chase, first person and free roam. Check that B can see past the disguise in first person and that **TAB** hides the spectator panel. Rejoin mid-round and verify that B spawns next round.
8. **Check another player.** Hold **TAB**, left-click, select the other player and verify their avatar and Steam profile. Mute and unmute them while they speak. Check that releasing TAB restores normal aim.
9. **Check cosmetics and scoring.** Compare each player's personal spray trail on both screens before and after Hunter release. Only the owner should see a Prop trail. Compare the equipped Hunter hat to the preview. Check the change in each balance against the [active GPoints rates](../README.md#gpoints-scoring) on both sides of a team swap.

Record a pass or a reproduction step for each check, including the round number and affected view. Use these results for [1.8 and 6.7](../TODO.md). The [Phase 2 client checks](disguises.md#phase-2-client-verification) passed with a scripted client and a bot.

## Add-on compatibility

Phase 6.8 passed **94 checks across seven isolated dedicated servers** on `gm_construct`. Every setup loaded the original gamemode and ran a round with one Hunter bot and one Prop bot. The checks covered the 21 server ConVars, menu edits, Hunter release, disguise creation, the Prop Selector, the chat shortcut and both teams' taunt lists.

| Profile | Additional components | Passed |
| --- | --- | ---: |
| `base` | None | 12/12 |
| `dev` | LAN developer menu | 13/13 |
| `ulib` | ULib 2.72 alone | 12/12 |
| `ulx` | ULib 2.72 and ULX 3.81 | 15/15 |
| `owner` | ULib and ULX with another module that registered `ulx tauntmenu` first | 14/14 |
| `content` | Mounted add-on with two model registrations, a spray material and 120 OGG taunts | 12/12 |
| `full` | ULib, ULX, developer menu and 120 loose OGG taunts | 16/16 |

**Command conflict fixed.** Build `45685cf` replaced the earlier module's command when its handler was local. The same test now preserves that registration. Prop Hunt also retries registration when ULX finishes loading. The [Lua regression test](../tests/taunts.lua) checks partial loading and repeated initialization. With the normal ULX setup, an ordinary player was denied access, an admin opened another player's menu, and demotion removed access.

The content test registered a stock Combine model under a new name and rejected a can as a player model. The server listed the extra spray and all 120 taunts. The other five profiles ran with empty taunt lists before the starter content was added. These results cover server discovery and gameplay. Client downloads, custom model rendering and audio playback need separate checks with the actual content pack.

### Starter content checks

The updated `base` profile passed 12 checks with 32 starter sounds and no custom audio. The `pack` profile passed 15 checks with both starter groups, one selected WAV, one extra spray, five extra cosmetics and three extra dice pairs. Both bots received 33 taunts. The separate [two-bot dice test](../README.md#roll-the-dice) passed 21 checks.

For the private LAN profile, the gamemode's Ogg reader measured all 47 selected files and skipped the other 73. A separate dedicated server test used silent files matching all 120 filenames. All 16 checks passed. Both teams received exactly 79 entries, including the 32 starter sounds. The automatic taunt list also contained 79 entries. This test covered selection and timing metadata. It did not measure in-game audio playback.

**LAN deployment.** All 164 add-on files matched build `affa4ec`. The restarted server loaded the private selection from `garrysmod/data/prop_hunt/taunt_pack.json`. Its live catalog contained all 47 reviewed filenames and 32 starter entries. The Hunter, Prop and automatic lists each contained 79 sounds. The server also reported 14 dice outcomes, 21 cosmetics and 16 spray slots. The selection file and LAN audio stay outside Git and the add-on sync.

To repeat `pack`, follow the add-on test below with the [fixture add-on](../tests/support/addon_fixture). Put two valid PCM files named `click.wav` and `skip.wav` under its `sound/prop_hunt/taunts/qa/` folder. Silence is fine. In `garrysmod/data/prop_hunt/`, save `{"custom":["QA/Click.wav"]}` as `taunt_pack.json` and copy the example arrays into [shop.json](shop.md#add-server-cosmetics) and [dice.json](dice.md#add-custom-pairs). The test checks that only `click.wav` joins the starter sounds and that the role lists and shop include the extra items.

### Repeat the add-on test

1. Use an empty, disposable dedicated server with clean data and only `addons/prophunt_original` plus the components in the chosen row. Copy [addons_server.lua](../tests/addons_server.lua) to `garrysmod/lua/autorun/server/`. Write the profile name without a newline to `garrysmod/data/prop_hunt_addons_test.txt`.
2. For `owner`, copy [ph68_owner.lua](../tests/support/ph68_owner.lua) to `garrysmod/addons/ph68_owner/lua/ulx/modules/`. This makes ULX load the test command before the gamemode.
3. For `content`, copy [addon_fixture](../tests/support/addon_fixture) into `garrysmod/addons/` and put a valid taunt pack in that add-on's `sound/phe_taunts/` folder. For `full`, place the pack in `garrysmod/sound/phe_taunts/` instead. The test accepts any nonempty pack. Compare the logged count with the number of eligible files.
4. Start each profile separately with the arguments below. Leave it empty and look for `[PH68] DONE` with the expected count, no `[PH68] FAIL` lines and no Lua errors. Stop the server before switching profiles.

```text
-game garrysmod -console -condebug -noworkshop -ip 127.0.0.1 -port 27190 -strictportbind +sv_lan 1 +hostname PH-Addons-Test +maxplayers 8 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_construct
```
