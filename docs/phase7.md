# Phase 7 performance checks

For the multiplayer listen tests below, install [hunter_listen.lua](../tests/support/hunter_listen.lua) in `garrysmod/lua/autorun/server/`. It adds one Hunter bot after the host picks Props. Use one client fixture at a time in `garrysmod/lua/autorun/` with its matching marker. Remove the helper with the other test files when finished.

## 7.1 Baseline

The comparison uses the movement files from `423fe74` and the same local release candidate on both sides. Only [sh_hulls.lua](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_hulls.lua) and [rotation_lock.lua](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/rotation_lock.lua) change between runs. The game copies use the 19 stock sounds, no Workshop mounts and no LAN data.

### Package size

The local default GMA contained 142 files and occupied **12,809,550 bytes**. The 32 menu backgrounds account for most of the download. Even halving all Lua would save about 2.5% of the archive.

| Contents | Bytes | Share |
| --- | ---: | ---: |
| 32 backgrounds | 12,026,429 | 93.89% |
| 102 Lua files | 648,363 | 5.06% |
| Map previews, logo and icon | 86,978 | 0.68% |
| Manifests, credits and license | 38,704 | 0.30% |
| GMA metadata and checksum | 9,076 | 0.07% |

Measure the default package separately from the repository, private sound packs and README artwork. Phase 7.2 adds 714 bytes across the two Lua sources. The existing archive and all images are unchanged.

### Client and menus

The [listen-server check](phase6.md#repeat-the-client-test) now measures consecutive `PostRender` intervals with `SysTime`. Add `-windowed -w 1280 -h 720 -nojoy -novid -nosound +fps_max 0 +mat_vsync 0` to the client options. The script checks the view at each end of both 2.8-second windows. Look for both `[PH7]` lines and `[PH6QA] DONE`, with no failures or Lua errors.

| View on gm_construct | Baseline intervals | Median | p95 | 7.2 intervals | Median | p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Pop can in third person | 574 | 3.816 ms | 10.058 ms | 573 | 3.876 ms | 9.754 ms |
| F1 Player Model tab | 464 | 5.264 ms | 10.381 ms | 446 | 5.466 ms | 11.371 ms |

These short client samples depend on load and window focus. Use them as a reference when profiling the UI. The server measurements below isolate the work changed in 7.2.

The owner received a 31-bit hull update. The first taunt list used 3,746 bits for 19 entries and reopening used 48 bits. The model catalog used 28,130 bits in one batch. Reopening reused it and Reload fetched one fresh copy. These counts exclude message names and transport overhead.

Run `lua tests/selector_client.lua replace reset --benchmark` with Lua 5.4 in the repository root. The [selector test](../tests/selector_client.lua) counts work in a 303-item offer while checking the resulting model IDs.

| Workload | Name formatting calls | Sort comparisons |
| --- | ---: | ---: |
| Open and sort by Name | 5,676 | 2,822 |
| Type `crate` one letter at a time | 23,584 | 11,776 |
| Total | 29,260 | 14,598 |

## 7.2 Prop movement and rotation

The server checks the real disguise position in both `Think` and `PlayerPostThink`. It writes only changed positions and angles. This catches late movement and external displacement without a distance threshold. Each successful turn saves the angle with its hull offset. A blocked turn keeps the accepted angle and retries on the next update. The rotation loop uses the player iterator directly.

### Reproduce the write counts

Run `lua tests/pose_updates.lua` from the repository root. To reproduce the baseline, run the same [test file](../tests/pose_updates.lua) with `--baseline` from a separate checkout with the original two movement files. The test loads the actual hooks with simulated entities and counts setter calls. It holds yaw fixed and moves each selected player once per tick between the two callbacks.

| 16 Props over 66 ticks | Previous SetPos | Previous SetAngles | New SetPos | New SetAngles |
| --- | ---: | ---: | ---: | ---: |
| Stationary | 2,112 | 1,056 | 0 | 0 |
| Four moving | 2,112 | 1,056 | 264 | 0 |
| All moving | 2,112 | 1,056 | 1,056 | 0 |

All six cases had zero hull traces and zero net sends. The test also checks movement as small as 1/4096 of a unit, drift, blocked turns after a Lua refresh, rotation locking, disabled support, default models and respawns.

### Dedicated server timing

The [server fixture](../tests/support/pose_server.lua) creates 16 bots on `gm_flatgrass`. Eight wear pop cans, four with rotation locked. One pass calls the rotation hook once and the final movement hook for every player. In the moving case, each Prop moves 0.125 units between hooks. Bot positioning and assertions are outside the timed intervals.

| Hook time per pass | Previous median | New median | Previous p95 | New p95 |
| --- | ---: | ---: | ---: | ---: |
| Stationary | 24.779 µs | 21.594 µs | 40.870 µs | 34.976 µs |
| All eight Props moving | 23.124 µs | 20.803 µs | 40.366 µs | 32.851 µs |

Each run discards five warm-up batches and measures 50 batches of 100 passes. Each percentile describes the average time per pass across those batches. The table reports the median of each statistic over three alternating pairs of runs on the same machine. Compare each row across builds. The two cases use different timing boundaries. These figures cover only the two callbacks and cannot predict total tick time or FPS.

To repeat, copy the server fixture to `garrysmod/lua/autorun/server/` in an empty, disposable dedicated server. Write `run` without a newline to `garrysmod/data/prop_hunt_pose_test.txt`. Launch with the following options.

```text
-game garrysmod -console -condebug -ip 127.0.0.1 -port 27191 -strictportbind -insecure -noworkshop +sv_lan 1 +hostname PH-Pose-Test +maxplayers 20 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_flatgrass
```

Check for the external drift pass, both timing lines and `[PH7] DONE` without Lua errors. Stop the disposable server and remove its autorun and marker before loading other tests. Keep the fixtures outside the distributed add-on.

### Regression results

All 58 standalone Lua scripts and six Python tests passed. The listen server passed all nine checks before and after the change, with identical hull and menu payloads. Nine separate dedicated server runs passed **133 gameplay checks**.

| Test | Passed | What it verified |
| --- | ---: | --- |
| [Rotation](../tests/rotation.lua) | 13 | Reload, held keys, support toggles, death and parenting |
| [Hit registration](../tests/hit_registration.lua) | 8 | No extra or missed model hits, same-tick movement and owner reset |
| [Moving surfaces](../tests/movers.lua) | 21 | Zero position error across 15 lift, platform and door cases with a pop can, barrel and vending machine |
| [Disguises](../tests/disguises.lua) | 19 | Rotated couch bounds, blocked turns and resizing |
| [Unstuck](../tests/unstuck_server.lua) | 21 | Recovery preserves pose, disguise and lock state |
| [Replacement](../tests/replacement.lua) | 16 | Object replacement and obstructed paths |
| [Reset](../tests/reset_default.lua) | 16 | Return to the starting model and hull |
| [Hunter weapons](../tests/hunter_shots_server.lua) | 6 | Moving targets, obstructions, misses and direct hits |
| [SMG grenades](../tests/hunter_grenade_server.lua) | 13 | Blast falloff, owner and model damage, rewards and decoy penalties |

The [two-player playtest](phase6.md#two-player-lan-test) remains on hold. These tests use a single local Steam client or bots.

## 7.3 Prop Selector

The [client selector](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_selector.lua) keeps the server's catalog order and offer IDs. It formats titles as needed and builds searchable text on the first nonempty search. The original name, including its source prefix, material and model path remain searchable. Cards and details share the full title even when a card truncates it.

Sorting by name or HP orders a separate list of references. The selector keeps one such order at a time. Changing sort mode may sort the full offer even when only a few items match. Subsequent search and material changes just scan that order. Closing the selector releases the per-offer caches, so a later offer can safely reuse the same IDs. The change adds 1,000 bytes to the client Lua file and leaves the network payload unchanged.

| Lua 5.4 workload with 303 props | Previous name calls | New name calls | Previous comparisons | New comparisons |
| --- | ---: | ---: | ---: | ---: |
| Open and sort by Name | 5,676 | 303 | 2,822 | 2,822 |
| Type `crate` in five steps | 23,584 | 0 | 11,776 | 0 |

Run `lua tests/selector_client.lua replace reset --benchmark` from the repository root. The test also checks literal search, widening a filter, equal names and HP, restored options, stale clicks, screen resizing and reused IDs across offers.

### In-game check

The [listen-server fixture](../tests/support/selector_listen.lua) supplies a deterministic 303-item catalog through the real server offer, Derma menu and selection code. All eight checks passed on `3992198` and the local 7.3 build. After scrolling 3,000 pixels and switching sort and material options, the recycled first card selected Crate 219 (offer ID 84). The server applied its pop-can model and consumed exactly one change.

| Five consecutive search updates | Median | p95 |
| --- | ---: | ---: |
| 7.2 | 7.297 ms | 7.426 ms |
| 7.3 | 0.070 ms | 0.093 ms |

Each row covers 21 repetitions on the same PC at 1280×720 after the first search. The timer covers text changes and filtering from `c` through `crate`. It excludes clearing the query, first-time sorting, preview rendering and network latency.

To repeat, use the [client launch options](phase6.md#repeat-the-client-test) with a disposable `gm_construct` listen server. Install only the selector fixture in `garrysmod/lua/autorun/` and write `run` without a newline to `garrysmod/data/prop_hunt_selector_test.txt`. Leave the controls alone until `[PH73] DONE`. Check for eight passes, the timing line and no failures or Lua errors. Remove the fixture and marker when finished.

## 7.4 HUD and cosmetics

Fretta now lays out the HUD when the screen or a child changes size. The team, round and timer still check their values each frame. The timer formats only changed whole seconds, and the bar keeps its original fonts, padding and bottom alignment. Only dead players outside the spectator team need a respawn deadline.

### In-game measurements

The [render fixture](../tests/support/render_listen.lua) counted calls to the live HUD's `PerformLayout` and the three bottom labels' `SetText` methods for 2.5 seconds as an unequipped Prop. Both builds kept the bar centered at the same size for each resolution.

| Build | Resolution | Bar size | Frames | Full layouts | Label writes |
| --- | --- | --- | ---: | ---: | ---: |
| 7.3 (`4f07d13`) | 1280×720 | 263×48 | 457 | 457 | 1,371 |
| 7.4 | 1280×720 | 263×48 | 460 | 0 | 2 |
| 7.3 (`4f07d13`) | 1920×1080 | 306×48 | 445 | 445 | 1,335 |
| 7.4 | 1920×1080 | 306×48 | 457 | 0 | 2 |

The two writes updated the timer. Separate checks widened the round from 9 to 10, rolled the timer from 01:00 to 00:59, paused it with `-1` and restored live values. The fixture also checked trail rendering during movement, removal on unequip and the traffic cone's height on the shop preview model.

To repeat, follow the [client launch instructions](phase6.md#repeat-the-client-test) with a fresh disposable client, default cosmetics and no equipped trail. Install only `render_listen.lua` in `garrysmod/lua/autorun/` and write `run` without a newline to `garrysmod/data/prop_hunt_render_test.txt`. Leave the controls alone until `[PH74] DONE`. Expect ten passes and no Lua errors. Remove the fixture and marker when finished.

### Lua operation counts

Run `lua tests/round_hud.lua --benchmark` and `lua tests/shop_wearables.lua --benchmark` from the repository root. For the baseline, run the same test scripts by absolute path with the 7.3 checkout as the working directory. Each workload covers 240 frames at a simulated 120 Hz.

| Workload | Operation | 7.3 | 7.4 |
| --- | --- | ---: | ---: |
| Orbit and both taunt clocks | Width reads | 724 | 4 |
| Orbit and both taunt clocks | Screen dimension reads | 1,200 | 480 |
| Expired taunts, orbit off | Team, alive and observer checks for notices | 960 | 0 |
| All slots empty | Catalog lookups | 4,080 | 0 |
| Local trail and eight Hunter hats | Catalog lookups | 4,080 | 2,160 |
| Local trail and eight Hunter hats | Temporary vectors and angles | 6,240 | 0 |

The cosmetic test simulates eight Props and eight released Hunters. Both cases still read 4,080 local networked values so equipment changes take effect immediately. Other Props' gear stays private. The transform count covers Lua constructors and vector additions inside the draw hooks. It excludes engine return values and two reusable hat transforms created at load.

The six client files grew by 1,396 bytes in total. These measurements show work avoided in specific hooks. They do not establish an overall FPS gain or replace a multiplayer playtest.

## 7.5 Server work and network traffic

The comparison uses `5512526` as the 7.4 baseline. The nine changed Lua files add 4,968 bytes to the uncompressed add-on.

### Server callbacks

Prop Hunt inherits Fretta's `Think`. Calling the derived table's parent sent the same callback through Fretta twice. Fretta now calls its own parent directly and checks the registered classes for custom handlers before iterating the players. This preserves the base game tick, round timeouts, late class registration and inherited callbacks. A custom handler now runs once per applicable player per tick.

The automatic taunt scheduler uses the player iterator and checks round state once per pass. It checks again after emitting a sound in case another hook ended the round. Each eligible player keeps a separate deadline and shuffle bag.

### Menu traffic

The server rebuilds the Prop Selector catalog on every request to check live map entities, restrictions and presentation data. It keeps one compressed snapshot and can share it when both the ordered rows and starting ID match. A client reopening from F1 or its shortcut can acknowledge the last ID with 16 bits. If the rows still match, the server sends 24 bits containing the remaining changes and the ID to count from. The client decodes fresh rows from its cached packet. The server always issues fresh choices and validates them against the current disguise and map sources. Legacy clients, chat commands and stale acknowledgements receive full offers.

Map ballots send full states at opening, on sync and for the winner. Clients that support compact updates receive the ballot ID, their choice and absolute counts between those states. Old clients continue to receive full states. A missed tally cannot shift later totals.

| Standalone Lua 5.4 workload | Phase 7.4 | Phase 7.5 |
| --- | ---: | ---: |
| Stock class reads, 32 players over 66 ticks | 4,224 | 0 |
| Custom callbacks, all 32 using the same class over 66 ticks | 4,224 | 2,112 |
| Round reads, 10 taunt checks with 32 players and no sounds due | 320 | 10 |
| Compressions, 8 Props each opening the same 303 rows 5 times | 40 | 1 |
| Server ballot payload, 16 simulated voters and 12 maps | 65,376 bytes | 14,944 bytes |

The ballot test spaces votes 0.2 seconds apart. Both builds sent 288 messages. Compact updates saved 77.1% of the payload in that scenario. Reproduce the table with `lua tests/server_think.lua --benchmark`, `lua tests/auto_taunts.lua --benchmark`, `lua tests/selector_network.lua --benchmark` and `lua tests/map_ballot.lua --benchmark`. Run those same scripts by absolute path from the 7.4 checkout for comparison.

### Dedicated load test

The [load fixture](../tests/support/load_server.lua) runs on a disposable dedicated server with equal teams. It counts class reads and custom Prop callbacks separately from timing. Each run discards five warm-up batches and records 50 batches of 100 `GAMEMODE:Think()` calls. The menu burst opens a 303-row synthetic catalog for every Prop, then repeats after 0.8 seconds. The rows are synthetic so that both builds see identical data. The server uses its real offer generation, compression and network writers.

| Bots | Stock class reads per tick, 7.4 → 7.5 | Custom Prop callbacks per tick, 7.4 → 7.5 | Selector replies on reopen, 7.4 → 7.5 |
| ---: | ---: | ---: | ---: |
| 4 | 8 → 0 | 4 → 2 | 1,320 → 6 bytes |
| 16 | 32 → 0 | 16 → 8 | 5,280 → 24 bytes |
| 32 | 64 → 0 | 32 → 16 | 10,560 → 48 bytes |

At 32 bots the first selector replies still totaled 14,960 bytes. The 16 new acknowledgements add 32 bytes upstream on reopen. All 32 taunt menus continued to use 48-bit replies on reopen. The counts cover serialized payloads without message headers or transport overhead. Bots do not measure real network latency or client delivery.

| 32 bots, median of three alternating run pairs | 7.4 | 7.5 |
| --- | ---: | ---: |
| Median per stock `Think` call | 9.678 µs | 0.156 µs |
| p95 per stock `Think` call | 11.329 µs | 0.431 µs |
| First selector burst for 16 Props | 46.882 ms | 4.875 ms |
| Repeat selector burst for 16 Props | 38.329 ms | 4.036 ms |

The `Think` percentiles describe batch averages. Selector times include building the test rows and counting payloads. The timings cover these specific calls only. Real maps also spend time finding eligible entities, and a changing catalog can require more full sends.

To repeat, install only `load_server.lua` under `garrysmod/lua/autorun/server/`. Write the bot count (`4`, `16` or `32`) to `garrysmod/data/prop_hunt_load_test.txt`. Launch a fresh empty server for each count.

```text
-game garrysmod -console -condebug -ip 127.0.0.1 -port 27192 -strictportbind -insecure -noworkshop +sv_lan 1 +hostname PH-Load-Test +maxplayers 36 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_flatgrass
```

### Client and server together

The [menu fixture](../tests/support/menus_listen.lua) passed eight checks with one local Steam client. It exercised ID rollover, a compact reopen, applying the new choice once, a changed catalog, ballot negotiation, opening, a minimized tally and the winner reveal. It leaves the actual map unchanged.

Use the [client launch instructions](phase6.md#repeat-the-client-test) with only `menus_listen.lua` in `garrysmod/lua/autorun/` and `run` without a newline in `garrysmod/data/prop_hunt_menus_test.txt`. Leave the controls alone. Both fixtures finish with `[PH75] DONE`. Check for no failures or Lua errors and remove the fixtures and markers before running other tests. The two-player playtest remains on hold.

## 7.6 Lua consolidation

Prop Hunt inherits several Fretta methods. Calling `self.BaseClass` inside those methods could enter Fretta a second time before reaching the engine. HUD painting, disconnects and team requests now call Fretta's parent directly. This removes a second HUD state check and a duplicate reconnect record. Team requests still reach the engine once.

The [render fixture](../tests/support/render_listen.lua) counted `RefreshHUD` calls and distinct frame numbers during a 2.5-second sample at 1280 × 720. Repeat the [7.4 client checks](#74-hud-and-cosmetics) using the updated fixture for both builds.

| Build | HUD frames | Refresh calls | Calls per frame | Centered info bar |
| --- | ---: | ---: | ---: | --- |
| 7.5 (`c914358`) | 41 | 82 | 2 | 263 × 48 px |
| 7.6 | 50 | 50 | 1 | 263 × 48 px |

Both runs recorded zero idle layouts and two label writes. Frame counts vary with load. The measured improvement is one fewer check per frame. Live and dead players now share a round countdown that switches from the start to the end time at the same boundary. The respawn countdown keeps its own deadline.

### Shared code

- [One ordered list](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_client_files.lua) registers 37 modules for download on the server and loads them on the client. The Derma helpers load before the team picker. Client settings bind last.
- Ten client files share [stock Derma helpers](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_derma.lua) for labels, buttons and placement. Each menu still controls its layout and actions.
- The initial [selector catalog](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_selector_catalog.lua) refactor matched all 30,560 comparison rows from 7.5. The subsequent flavor text rewrite keeps the material rules and deliberately changes the descriptions.

Counting every `.lua` file under `addons/prophunt_original` gives 657,525 bytes across 103 files in 7.5 and 650,946 bytes across 105 files after consolidation. The **6,579 bytes saved** represent 1.0% of uncompressed Lua. Artwork and sounds are unchanged.

### Prop Selector flavor text

The [server catalog](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_selector_lore.lua) adds a distinct line for each of 413 models. The final 7.6 source includes 685,149 bytes across 106 Lua files. The additional 34,203 bytes cover the new copy and lookup changes. Clients receive the descriptions in the existing selector offer.

Two isolated server passes compared 4,409 rows across 20 maps. The 394 distinct selectable models retained their names, stats, order and IDs. Another 19 named models have descriptions but did not appear in these runs. No offer repeated a description. The largest compressed test list grew from 8,258 to 12,482 bytes for 262 props, within the 60,000-byte limit.

### Regression checks

All 60 standalone Lua suites, both selector variants and six Python tests passed. Run `lua tests/client_bootstrap.lua`, `lua tests/map_rotation.lua`, `lua tests/server_think.lua` and `lua tests/selector_features.lua` from the repository root for focused coverage of load order, timers, inheritance and selector precedence.

On an isolated GMod client, all nine F1 pages opened individually. Switching from Player Model to Controls hid the model. The [7.5 menu and load checks](#75-server-work-and-network-traffic) passed with one local client and a separate 32-bot server. The [two-bot selector test](../tests/selector.lua) exercised 95 models on `gm_flatgrass`, including bans, stale choices and the next round's quota. Removing one bot afterward added exactly one entry to `GAMEMODE.ReconnectedPlayers`. Run the listen and dedicated servers in sequence to avoid a shared SourceTV port.

## 7.7 Package size and image quality

**Keep all 32 original backgrounds.** Lossless progressive JPEG saved 385,054 bytes (3.00% of the GMA) but took longer to load in 127 of 128 paired menu changes. The larger savings required a second lossy encode of every scene.

### Package comparison

The Phase 7.6 checkout at `a52192c` supplied the game files. The local default Workshop build included the credits and 19 stock sound references. It excluded the Classic recordings and private LAN content. Each `gmad` archive extracted to 145 files, with all 113 files outside the backgrounds folder identical across builds. These sizes measure the raw GMA before Steam delivery.

| JPEG encoding | 32 scenes (bytes) | GMA (bytes) | GMA savings | Pixels changed | RGB PSNR |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original | 12,026,429 | 12,845,361 | — | — | — |
| Optimized sequential | 12,026,429 | 12,845,361 | 0.00% | 0 | Exact |
| Optimized progressive | 11,641,375 | 12,460,307 | 3.00% | 0 | Exact |
| Quality 90 | 10,987,642 | 11,806,574 | 8.09% | 40,983,184 | 46.55 dB |
| Quality 85 | 7,912,169 | 8,731,101 | 32.03% | 53,654,417 | 42.58 dB |

All candidates kept 1920×1080, 4:2:0 sampling and the original ICC profile. The two lossless runs used libjpeg-turbo's coefficient transform with optimized Huffman tables. Sequential output was already byte-for-byte identical. For each quality setting, the encoder started again from the original JPEG. A pixel counted as changed if any RGB channel differed. Peak signal-to-noise ratio (PSNR) uses the combined squared error over all 66,355,200 pixels. Small differences may be invisible to a player.

### GMod menu checks

An isolated Windows x64 client loaded all 32 extracted progressive images through the Prop Hunt main menu. Each material reported the expected name and dimensions without a material error. For the timing run, the client alternated which encoding it loaded first for each scene. After one warm-up pass, four passes measured 128 calls to `ChangeBackground()` per encoding with `SysTime()`.

| Encoding | Median | 95th percentile |
| --- | ---: | ---: |
| Original | 19.73 ms | 21.76 ms |
| Progressive | 32.20 ms | 34.78 ms |

These times cover the synchronous background switch on this PC. The test excluded the fade and in-round rendering.

### Repeat the checks

1. Run `python tests/test_workshop.py` from the repository root. It checks slots 01 through 32. With FFmpeg installed it also checks that every scene decodes at full resolution and has distinct pixels.
2. For the lossless comparison, use `jpegtran -copy all -optimize -progressive -outfile candidate.jpg original.jpg` in a temporary folder. Omit `-progressive` for sequential output. Compare `ffmpeg -v error -i original.jpg -pix_fmt rgb24 -f hash -hash sha256 -` with the same command on the candidate. FFmpeg independently confirmed all 32 progressive RGB matches.
3. Swap only the staged background files. Create and extract each GMA with `gmad`, then compare each extracted file with its staged source. With the archive timestamp fixed to the commit time and the checksum refreshed, repeat builds of the original and progressive packages were byte-identical to their respective first builds.

## 7.8 Release candidate checks

The candidate uses the game files at `285883d` with the local packaging script and credits used for 7.7. Two builds produced the same **12,845,361-byte GMA**. Both extractions and both isolated GMod installations matched all 145 files by SHA-256. Restoring the previous commit timestamp and recalculating the GMA checksum reproduced the 7.7 reference hash.

The package includes 32 distinct 1920×1080 backgrounds and 19 stock taunt references. It excludes the private LAN pack, Classic recordings and test fixtures. All runs used loopback with Workshop mounting disabled. The separate [two-player LAN test](phase6.md#two-player-lan-test) remains on hold.

### Gameplay

All **161 checks** passed in eleven fresh dedicated server runs. The [nine 7.2 suites](#regression-results) accounted for 133. The [selector](../tests/selector.lua) added 18 and [Hunter spawns](../tests/spawns_server.lua) added 10. Each ran alone on `gm_flatgrass` except the disguise suite on `gm_construct`.

- Six trace sweeps recorded 3,342 model hits with zero misses, extra hits or owner interceptions. The SMG grenade checks covered direct damage, falloff, decoys and single kill rewards.
- The pop can, barrel and vending machine finished all 15 moving-surface cases with zero pose error.
- The selector offered 95 models in 5,016 bytes. It rejected stale and banned choices and reset the change limit next round.
- The spawn checks covered low ceilings, trapped Hunters at release and stale death positions after switching teams. A Hunter with a clear spawn stayed put at release.

### Performance

The 60 standalone Lua suites, both selector variants and eight Python tests passed with FFmpeg available. The [movement](#reproduce-the-write-counts), [selector](#73-prop-selector), [HUD and cosmetics](#lua-operation-counts) and [server](#75-server-work-and-network-traffic) workloads retained their optimized operation counts. Typing `crate` took zero additional name formatting calls or sort comparisons. The five-open workload compressed the 303-row catalog once across eight Props. The vote workload used 14,944 bytes across 288 messages.

| Dedicated workload | Earlier median | Candidate median | Candidate p95 |
| --- | ---: | ---: | ---: |
| 16 bots, stationary movement hooks | 21.594 µs | 20.967 µs | 35.118 µs |
| 16 bots, eight moving Props | 20.803 µs | 21.036 µs | 32.169 µs |
| 32 bots, stock `Think` | 0.156 µs | 0.156 µs | 0.441 µs |

The candidate values are medians of three runs of the [pose](#dedicated-server-timing) and [load](#dedicated-load-test) fixtures. The earlier medians use the 7.2 and 7.5 results. Timing varies between runs. With 4, 16 and 32 bots, stock class reads stayed at zero. The 32-bot selector replies totaled 14,960 bytes for 16 initial opens and 48 bytes on reopen. The selector bursts took 5.668 ms initially and 3.841 ms on reopen.

### Client checks

All **54 checks** passed across the performance (9), selector (8), ballot and menu (8), F1 (9) and HUD (10 at each resolution) runs. The listen server used one local player on `gm_construct`. The client received the 31-bit pop-can hull change. The 19-row taunt list took 3,746 bits on first open and 48 bits on repeat. The model catalog took 28,130 bits and reopened from cache.

- Five successive filter changes on 303 selector rows took 0.071 ms at the median and 0.096 ms at p95. Clicking the recycled card applied the correct choice once.
- The map ballot stayed minimized when the tally arrived and showed the winner at the end.
- The F1 check verified one visible page at a time, a live 3D preview on Player Model and immediate removal of that panel when switching to Controls.
- The centered HUD refreshed once per frame over 421 frames at 1280×720 and 427 at 1920×1080. Each idle sample recorded zero layout passes and two label writes. The bar measured 263×48 and 306×48 respectively. Trail activation, removal and hat placement passed at both sizes.

The historical [client samples](#client-and-menus) were faster, so the same test also ran on 7.2 (`3992198`) in the same client. The last four runs alternated candidate, 7.2, candidate, 7.2 at 1280×720. Each cell shows the median frame interval over 2.8 seconds.

| View | Candidate 1 | 7.2 repeat 1 | Candidate 2 | 7.2 repeat 2 |
| --- | ---: | ---: | ---: | ---: |
| Pop can | 4.281 ms | 4.371 ms | 4.527 ms | 4.540 ms |
| Player Model | 5.818 ms | 5.737 ms | 6.025 ms | 5.754 ms |

The pop-can medians were within 0.1 ms of 7.2 in both pairs. Player Model took 0.081 ms and 0.271 ms longer per frame in the two samples. Recheck that view over longer windows before drawing a conclusion about the cause.

To repeat the [F1 check](../tests/support/tabs_listen.lua), use the [isolated client instructions](phase6.md#repeat-the-client-test) with only `tabs_listen.lua` in `garrysmod/lua/autorun/`. Write `run` with no newline to `garrysmod/data/prop_hunt_tabs_test.txt`. Leave all features enabled and let the fixture select Props. Expect nine `[PH78] PASS` lines and `[PH78] DONE`. Stop the client and remove the marker and fixture before running the next check.
