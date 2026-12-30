# Prop Hunt for Garry's Mod

[![Prop Hunt Hide'n'Seek. A Combine Elite chases a wooden crate in boots through the ph_office hallway.](docs/branding/readme.png)](docs/branding/README.md)

**Prop Hunt (Hide'n'Seek) v1.0** is a hide-and-seek gamemode for Garry's Mod. Props disguise themselves as objects and try to survive until time runs out. Hunters have to find them without losing too much health shooting ordinary objects. Teams swap roles between rounds.

[Play](#your-first-round) · [Features](#features) · [Steam Workshop build](#steam-workshop-build) · [Host from source](#host-from-source) · [Credits and license](CREDITS.md) · [Development checklist](TODO.md)

## Your first round

Join the host's server with downloads enabled. For LAN play, enter `connect <address>:<port>` in the game console using the address and port from the host. The server sends the gamemode scripts. You can join without installing the old Workshop release. Install the map and any required content if the host supplies them separately.

Choose **Auto-assign** to join the smaller team. A late arrival spectates until the next round. Press **F1** for the current rules and [controls](#keyboard-shortcuts), **F2** to choose a team and **TAB** for the [scoreboard](#scoreboard). Hold **TAB** and left-click to open player cards and mute voice chat locally.

| Role | What to try first |
| --- | --- |
| Props | Stand on the ground and press **E** to copy an object. You have 30 seconds to hide by default. **R** locks or unlocks rotation. Right-click to [look around](#free-camera) and again to return to your aim. **P** opens the [Prop Selector](#prop-selector). |
| Hunters | Wait for the blindfold to lift. Check suspicious objects with a crowbar or firearm. Each ordinary prop you damage costs 5 HP by default. Listen for [automatic taunts](#automatic-taunts) to narrow down a hiding spot. |

Press **C** for [taunts](#taunts) and **G** for [sprays](#moving-sprays). Open **F1** for the [Points Shop](#points-shop), [Roll the Dice](#roll-the-dice) and [player models](#player-models). If you're trapped, type **!unstuck** in chat. Hosts can change the defaults or disable features.

### Languages

Prop Hunt supports 34 languages. It follows your Garry's Mod language by default. Use the dropdown at the top of **F1** or the welcome screen to pick a different language, including Arabic and Hindi. Your choice stays on this computer and only affects Prop Hunt. Missing translations fall back to English. See [languages and translation checks](docs/phase8.md) for the full list and review status.

## Features

- **During a round** · [Prop collision](#disguises-and-movement) · [Prop Selector](#prop-selector) · [Free camera](#free-camera) · [Hit registration](#hunter-hit-registration) · [HUD](#in-game-hud) · [Spectating](#deaths-and-spectating)
- **Player options** · [Taunts](#taunts) · [Moving sprays](#moving-sprays) · [Roll the Dice](#roll-the-dice) · [Player models](#player-models) · [Points Shop](#points-shop) · [GPoints](#gpoints-scoring) · [Cosmetics and trails](#cosmetics-and-trails)
- **Maps and servers** · [Map voting](#map-voting) · [Server settings](#server-configuration) · [Manage content](#manage-content) · [ULX](#server-convars-and-ulx)

## Steam Workshop build

The v1.0 package includes Prop Hunt, its Fretta base and 32 menu backgrounds. Its [19 audio taunts](#taunts) play from installed game content. The package contains no audio files, custom maps, private server settings or LAN developer menu.

[Subscribe on the Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3865642989) and enable the add-on in Garry's Mod. Disable other copies of Prop Hunt and Fretta, including any loose source installation. Restart the game, select **Prop Hunt** and start on `gm_construct` or a Prop Hunt map you have installed.

### Build the package locally

From a Git checkout, run the [Workshop builder](tools/build_workshop.py) with Python 3 and Git on your PATH. Adjust the path to Garry's Mod's `gmad.exe` if needed.

```powershell
py -3 -B tools/build_workshop.py --gmad "C:\Program Files (x86)\Steam\steamapps\common\GarrysMod\bin\gmad.exe"
```

This command builds without a Workshop ID. The builder extracts the archive, checks every file and writes `build/workshop/prop_hunt.gma` and `build/workshop/workshop.jpg` locally. Publishing is a separate step.

To update this project's Workshop listing, append `--workshop-id 3865642989`. Only the packaged manifest gets that ID. The source manifest stays free of Workshop IDs so loose server installs remain independent of Steam subscriptions.

The optional `--with-classic` build in `build/private/` includes 13 upstream recordings for local testing only. Their redistribution permissions remain unverified.

## Host from source

The source checkout includes the original Hide'n'Seek recordings. To host with only the 19 stock taunts, use the [Workshop build](#steam-workshop-build) and [disable custom sound discovery](#installing-the-sound-pack) if your server already has taunt packs.

1. Copy [`addons/prophunt_original`](addons/prophunt_original) into `garrysmod/addons/`. Check that `garrysmod/addons/prophunt_original/gamemodes/prop_hunt/prop_hunt.txt` exists. This one add-on includes Fretta. Disable other copies of Prop Hunt, Fretta and older custom `ulx_ph_*` scripts to avoid conflicting menus and commands.
2. Restart Garry's Mod, select **Prop Hunt** and start a game on `gm_construct` for a first check. On a dedicated server, use `+sv_lan 1 +gamemode prop_hunt +map gm_construct` for LAN play. Install at least two eligible maps for [map voting](#map-voting). Some maps require mounted content such as Counter-Strike: Source.
3. In multiplayer, have two players pick teams to start the first round together. For solo practice, launch single-player and pick a team. Open **F1 → Server settings** as the host or a superadmin, or run `ph_config_show` in the server console. See [persistent settings](#persistent-settings) to save changes.

The [LAN developer menu](#lan-developer-menu) and [ULX integration](#server-convars-and-ulx) are optional. Keep test scripts out of a live server's autorun folder. Before upgrading, back up the server's player database and `garrysmod/data/prop_hunt/` to preserve purchases, preferences and admin settings.

## Original Hide'n'Seek

This fork builds on [Kowalski7cc's original release at b4fef29](https://github.com/kowalski7cc/prophunt-hidenseek-original/commit/b4fef293ac9c83058ffe814cd1fae521630d8fd1). See [credits and asset sources](CREDITS.md) and the [upstream license](addons/prophunt_original/COPYNG). The [standalone prototype](#standalone-prototype) is archived for reference.

See the [Phase 6 test report](docs/phase6.md) for performance and map checks. The [add-on compatibility table](docs/phase6.md#add-on-compatibility) covers the standalone gamemode, developer menu, ULib, ULX and mounted content.

### Sync the LAN server

Run the first command from the repository root to preview changes. Run the second to apply them. Replace the example path with the folder containing `garrysmod`.

```powershell
py -3 tools/sync_lan.py "D:\GMod-PropHunt"
py -3 tools/sync_lan.py "D:\GMod-PropHunt" --apply
```

The script reads the working copies of tracked files in both add-ons, including uncommitted edits. It backs up files it replaces under the server's `backups` folder and verifies each copy. Server-only files stay in place. Sync runs on demand and leaves the server running.

For small edits to existing Lua files, add `--live` to the `--apply` command. This spaces out Lua writes so Garry's Mod has time to reload the settings before the menu. Check the server console with `ph_config_show` and reopen `!phdev` to verify **Hunter health** and **SMG grenades**. Restart the server and reconnect clients when adding files or changing the sound pack.

### Export the original source

The annotated tag `original-hidenseek-b4fef29` points to the untouched upstream commit. Its root corresponds to `addons/prophunt_original` in this project. This command exports the 103 original files with their original line endings, even on Windows. The developer menu stays separate.

```powershell
git -c core.autocrlf=false -c core.eol=lf archive --format=zip -o ../original-hidenseek.zip original-hidenseek-b4fef29 gamemodes addon.json README.md COPYNG
```

## Main menu

The welcome screen opens when you join. Select **Choose Team** or close the window to continue to team selection. Press **F1** during play to reopen the menu. Closing it now returns you to the game.

- **How to play** explains each role, the Hunter loadout, damage penalties, health rewards and flashlights.
- **Controls** lets you [change Prop Hunt shortcuts](#keyboard-shortcuts) and check your Garry's Mod bindings and chat commands. Uncheck **Menu sounds** to silence window and button sounds on this computer. Taunts and gameplay sounds still play. You can also use `ph_menu_sounds 0` to mute the menus or `ph_menu_sounds 1` to turn them back on.
- **Server rules** shows round timing, taunt intervals, disguise limits and credits. The menu follows the active settings. A change queued for the next round appears when it takes effect.
- **[Roll the Dice](#roll-the-dice)** shows your team's possible outcomes, the active effect and the time until your next roll.
- **[Points Shop](#points-shop)** shows your GPoints balance, badges, trails, death effects, Hunter cosmetics and [chat tags](#chat-tags).
- **[Player Model](#player-models)** lets you preview and choose your Hunter model and decide whether to use it as an undisguised Prop.
- **[Moving Sprays](#moving-sprays)** lets you choose artwork, preview its color and motion, and place or remove your spray.
- **[Server settings](#server-settings-in-f1)** lets the host and superadmins adjust the current map during play.
- **[Taunt access](#taunt-access)** lets the host and superadmins manage manual and automatic sounds across maps.

On small screens, hover over a shortened tab name to see the full name. From **F1**, choose **Change Team** or request a [map vote](#map-voting) when the server has a choice of maps. During a round, living Hunters and Props can open **Taunts**. Living Props can also open the **Prop Selector**.

Run `lua tests/main_menu.lua` with Lua 5.4 to check the welcome screen, menu actions, timing and team picker handoff.

### Player preferences

Join the same server with the same Steam account on another computer and these choices follow you.

| Menu | What the server remembers |
| --- | --- |
| Prop Selector | Material filter and sort order |
| Taunt Menu | Stars, Favorites only, pitch, sort column and direction |
| Points Shop | Last category you opened |
| Player model | Hunter model and whether to use it as an undisguised Prop |
| Moving Sprays | Design, color, opacity and motion |

The first time you join, Prop Hunt uses your existing model and spray settings for any missing choices. Opening the Taunt Menu imports matching local stars. Removing a star on one computer keeps it off even if another computer still has an older favorite. Missing materials and sound packs keep their saved choices for when they return.

Keybinds, search text and personal spray files stay on each computer. Choosing **My GMod spray** uses the image configured on the computer you're playing on. The server saves preferences separately from GPoints and purchases in Garry's Mod player data under `prop_hunt.menu.v1`. If saving is unavailable, a chat message lets you know that changes are temporary.

Run `lua tests/preferences.lua` and `lua tests/preferences_client.lua` with Lua 5.4 to check account separation, first-time imports, reconnects and storage failures.

### Player models

[![Player Models. Choose your Hunter model. Three Hunter models stand shoulder to shoulder.](docs/branding/features/10-player-models.png)](docs/branding/features/10-player-models.png)

After joining, open **F1 → Player Model**. You can also type **!models** in chat or run `ph_models` in the console. Search by name or path and click a model to preview and select it. Changes apply on your next spawn.

Hunters start with **Random (classic four)**, which picks Combine, Prison Guard, Elite or Police. Props start as Kleiner in a T-pose with arms extended to the sides and palms down. Check **Use my Hunter model as a Prop** to use your selection in the same pose. With Random, Props reuse your last Hunter model or draw one if needed. [Reset to default](docs/disguises.md#reset-to-default) always restores the model you started that life with.

Prop Hunt saves both choices in your [player preferences](#player-preferences) and leaves `cl_playermodel` alone. In the console, set `ph_hunter_model` to a listed name, such as `ph_hunter_model "police"`, or use `ph_hunter_model ""` for Random. Set `ph_prop_use_hunter_model` to `1` to match your Hunter model or `0` for Kleiner.

The picker lists built-in models and compatible Workshop models registered on the server, up to 1,024 per map. The server checks size, animation, bones and hitboxes for both roles. You also need the model installed locally to select it. If the server lacks your saved choice, Hunters use Random and your preference stays saved.

Run `lua tests/player_models.lua` and `lua tests/player_models_client.lua` to check the catalog and picker. For the [pose and hit tests](tests/player_models_server.lua), use the [multiplayer setup](#multiplayer-test) with that file alone, hostname `PH-Model-Test` and map `gm_flatgrass`. Write `model-test-ready` without a newline to `garrysmod/data/prop_hunt_model_test.txt` before starting. Expect five passes and `[PHPM] DONE`.

### Keyboard shortcuts

Open **F1 → Controls**. Click a key and press a new keyboard key, or press **Esc** to cancel. Changes take effect immediately and are saved on your computer. The menu explains conflicts and keeps the previous key.

| Action | Default | How to use it |
| --- | --- | --- |
| Prop Selector | **P** | As a living Prop, press the key or type **!propselector** |
| Taunt Menu | **C** | While alive, press the key or type **!tauntmenu** |
| [Moving Sprays](#moving-sprays) | **G** | Aim at a wall or floor, then press the key or type **!mspray** |
| Previous scoreboard page | **Page Up** | Hold the scoreboard key while paging |
| Next scoreboard page | **Page Down** | Hold the scoreboard key while paging |

Right-click a menu shortcut and select **Clear** to disable it. Assign a new key to turn it back on. Scoreboard paging needs a key in each direction. **Restore defaults** resets all five keys and enables all three menu shortcuts.

Use Garry's Mod's keyboard options to change native actions such as Use, Reload and Show Scores. Prop Hunt leaves those bindings alone. Run `lua tests/keybinds.lua` to check saved preferences, conflicts and input focus.

## Team selection and balancing

Press **F2** to open the team picker directly. Select **Join Hunters**, **Join Props** or **Spectate**. **Auto-assign** joins the smaller team and picks randomly on ties.

The picker shows live roster counts, including eliminated players. Spectators and unassigned players do not count toward either side. When a team is locked, the text below its preview explains why. The server checks your choice again when you click.

Multiplayer shows **Waiting for players to join** until at least two players have joined Hunters or Props. Players still connecting, choosing a team or spectating don't count. A bot on a team counts for practice. The round clock starts once both sides have spawned. Anyone joining during a round spawns at the start of the next one.

If the server drops to one player, the current round finishes and the survivor waits on their team for another player. Single-player still allows unscored solo practice.

The server checks each request against the same [team rules](addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_teams.lua) as the picker. Players already on a side can switch directly to the other side only between rounds, and only if the move keeps the teams balanced or narrows an existing gap. Fretta's team-switch cooldown still applies. These choices refer to the current roster. Teams normally trade roles at the next round.

Before spawning, the server corrects gaps larger than one with the fewest possible changes. It prioritizes bots, then players least recently reassigned, then newer arrivals. With normal role rotation enabled, a player selected for balance stays on their current side for that round. The correction never kills or respawns a player. Setting `SWAP_TEAMS_EVERY_ROUND` to `0` in the original configuration disables rotation even after a team scores.

Run `lua tests/teams.lua` from the repository root with Lua 5.4 to check rosters of up to 16 players, round announcements, team picker layout and choices made while the roster changes.

## Scoreboard

Hold **TAB** to compare Hunters and Props while you play. Your row is highlighted in your team's color. The controller icon marks bots and the green check marks players who requested a vote. Each team lists the most kills first, then fewer deaths, then names in alphabetical order.

The scoreboard leaves the original team, round and time bar visible. If the roster needs more than one page, hold **TAB** and use the keys shown at the bottom of the scoreboard. The defaults are **Page Up** and **Page Down**. Opening the scoreboard again returns to the first page.

While holding **TAB**, **left-click** to enable the cursor. Select a player or spectator to see a larger avatar, open their Steam profile or mute their voice locally. Release **TAB** to return to play. Bots have no profile, and your own card has no mute button.

Run `lua tests/scoreboard.lua` with Lua 5.4 to check live roster changes, sorting, small-screen column widths, paging and HUD clearance.

## Winning and scoring

The server records the Hunters and Props in play after each round starts. Only those players count toward the result. Leaving the server or moving to Spectator takes a player out of contention. A late joiner waits for the next round.

- Hunters win when the last Prop is out and a Hunter survives, even if the clock expires during the delayed death check.
- Props win when the last Hunter is out or at least one Prop survives until time runs out.
- If both sides are eliminated together, the result is a draw. If everyone leaves, the round ends quietly. Solo practice also ends without a score.

The team totals on **TAB** count rounds won by each role. A draw leaves both team scores unchanged. Kills and deaths still count toward your personal [GPoints balance](#gpoints-scoring). When players trade roles at the start of the next round, the team scores stay with Hunters and Props.

<a name="prop-collision"></a>

## Disguises and movement

[![Improved Prop Collision. Hide in tighter spaces. A Combine Elite studies the collision hull around a soda can.](docs/branding/features/01-improved-prop-collision.png)](docs/branding/features/01-improved-prop-collision.png)

A soda can fits through openings that would stop a crate. Stand on the ground and press **E** on an eligible object to copy it. The movement box follows the disguise's width, depth and full height. If a new disguise cannot fit, move into a clearer space and try again.

Press **R** to lock or unlock your rotation. Turning a long object changes how much space it needs. If a wall blocks the turn, the disguise keeps its last safe angle.

The [disguise measurements and test instructions](docs/disguises.md) cover the movement box. Run `lua tests/hulls.lua` with Lua 5.4 to check offset models, blocked turns and simulated client/server updates.

## Prop Selector

[![Prop Selector. Preview your next disguise. Kleiner stands in his in-game T-pose beside six disguises in the Prop Selector.](docs/branding/features/02-prop-selector.png)](docs/branding/features/02-prop-selector.png)

As a living Prop, press the Prop Selector key (**P** by default) or type **!propselector**. Search by name, material or model path. Filter by material or sort by name or maximum HP. Right-click a prop for a larger preview, health, weight and material. Stand on the ground and left-click a card to change disguise. You get five successful selector changes per round. Normal **E** copies remain free. See [selector rules](docs/disguises.md#prop-selector).

Aim at a nearby stationary object and use **Replace aimed prop**, **Alt+E** or **Alt+left click** to take its place. The shortcuts follow your Walk, Use and Attack bindings. Success costs one selector change and locks your rotation if supported. Press **R** to unlock.

Choose **[Reset to default](docs/disguises.md#reset-to-default)** to return to your starting model. Leave enough room to stand. The reset uses one change and keeps your health percentage.

## Free camera

[![Free Camera. Look around without turning. A camera orbits a wooden crate.](docs/branding/features/03-free-camera.png)](docs/branding/features/03-free-camera.png)

Watch a Hunter walk past without turning your disguise. As a living Prop, **right-click** once and move the mouse to orbit. **Right-click** again to return to your aim. Movement and **E** still follow your original aim, so leave orbit before trying to copy something you spotted behind you. See the [camera controls and checks](docs/disguises.md#free-camera-orbit).

## Getting unstuck

If a solid object traps you, stay still for two seconds or type **!unstuck** in chat for a faster check. You can also use `ph_unstuck` in the console. Only you see the reply. Living Props and released Hunters can use it during a round.

The server checks for a nearby safe landing. You keep your health, disguise, rotation lock and selector changes. A successful move starts a ten-second cooldown. If the server finds no safe exit, you stay in place. See [recovery limits and tests](docs/disguises.md#unstuck-recovery).

<a name="spectating"></a>

## Deaths and spectating

[![Spectator Mode. Switch players and views. A spectator follows a Hunter tracking a watermelon.](docs/branding/features/13-spectator-mode.png)](docs/branding/features/13-spectator-mode.png)

Changing disguise preserves the percentage of health remaining, even when the new object has just one HP. The HUD rounds surviving health up to a whole number.

Joining Hunters or Props during a round puts you in observer mode until the next round starts. Eliminated players also wait for the next round. Switching to Spectator removes you from play without a suicide penalty.

While observing, press **Space** (Jump) to switch between chase, first person and free roam. **Left-click** (primary fire) or **right-click** (secondary fire) to cycle forward or backward through players. Eliminated players can follow living teammates. Spectators can follow either team. If a target dies or leaves, the camera picks another eligible player or returns to free roam.

### Spectator HUD

During a round, the panel at the top shows the camera mode and your current controls. In chase and first person, it also shows the name and team of the player you follow. The original bar at the bottom shows **your** team, the round and the remaining time.

In first person, the spectator camera looks through the followed Prop's disguise. Switch to chase to see the disguise again. Other Props stay visible in both views.

If you joined late or were eliminated, the panel tells you when you can play again. If you chose Spectator, it shows the team selection shortcut. Open **F1 → Controls → Spectating** to check your bindings. The panel hides while the scoreboard, main menu, team picker or developer menu is open.

Run `lua tests/spectator.lua`, `lua tests/hulls.lua` and `lua tests/main_menu.lua` to check camera modes, disguise rendering, team restrictions, key bindings and menu visibility.

### Elimination and hazard damage

A Hunter who eliminates a disguised Prop gets one kill and the [Hunter kill bonus](#elimination-rewards). The Prop gets one death. The server removes the disguise and resets its collision bounds before spectating.

[Hammer hazards](docs/disguises.md#hammer-map-hazards) can damage both teams during rounds. A trap elimination counts as a death and can decide the round. No player earns a kill or bonus health for it.

## Round spawns

Each round restores map objects and removes unowned map pickups before players spawn. Player equipment and objects added by other add-ons are excluded from the pickup filter.

Spawning clears the previous life's death time, respawn countdown and door cooldown. Team scores carry over when players swap sides.

At round start the server [rebuilds the spawn list](addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_spawns.lua) after map cleanup and team balancing. Only Hunters and Props who can respawn enter play. Spectators and players still choosing a team keep their current view.

Players get first choice of their team's markers, then shared starts such as `info_player_start` and `info_player_deathmatch`. A standing player must fit, and spots already assigned this round are reserved. When markers run out, the server checks nearby ground up to 96 units away before trying the other team's starts. It never asks the engine to kill an occupant to make room.

The server checks up to 48 units below each candidate for walkable ground, support under the player's center and room to stand. It reserves a spot for everyone before anyone spawns. As players leave spectator mode, it checks that each blind Hunter stays at their assigned start. At release, a grounded Hunter with enough space stays put. If a Hunter is blocked or suspended, the server tries the original spot and then another clear start. Other players keep their positions.

If the server cannot reserve safe starts or a multiplayer round lacks a living team, it retries the same round after the break. The failed attempt awards no points and the retry keeps the first team swap. Check the map's start entities if the console reports `[Prop Hunt] No clear spawn` or `[Prop Hunt] No clear Hunter start`.

Run `lua tests/spawns.lua` from the repository root with Lua 5.4 to check spawn priority, crowded starts, blocked areas and team changes. For an in-game test, place `tests/spawns_server.lua` in `garrysmod/lua/autorun/server/` on an empty disposable LAN server named `PH-Spawns-Test`. Start `prop_hunt` on `gm_flatgrass` and look for ten `[PHSpawn] PASS` lines followed by `[PHSpawn] DONE`.

## Hunter loadout

Hunters start each round with a crowbar and three firearms. The dedicated server tests use the original weapon and ammo settings.

| Weapon | Loaded | Reserve |
| --- | ---: | ---: |
| Shotgun | 6 | 64 |
| SMG | 45 | 255 |
| .357 revolver | 6 | 12 |

By default, each Hunter receives one SMG grenade directly at spawn. Fretta selects the player's preferred weapon once if they own it. Otherwise the game chooses the starting weapon. Switching to Props clears the weapons and ammunition.

Hunters stay blind and locked from spawn until hiding ends. They cannot move, fire or inflict weapon damage during this time. A mid-round respawn uses the time remaining in that round.

Run `lua tests/hunter_loadout.lua` to check the grants and weapon preference. For the [dedicated Hunter test](tests/hunter_server.lua), follow the [multiplayer setup](#multiplayer-test) below with that file alone, hostname `PH-Hunter-Review` and map `gm_flatgrass`. Expect 21 passes across two rounds and `[PH31] DONE`. The two bots swap roles and try primary fire, secondary fire and movement before and after release.

## Hunter balance

Open **F1 → Server settings** to set **Hunter health** (1–200 HP, default 100) and **SMG grenades** (0–3, default 1). Choose **Apply** to queue the loadout for the next round. Zero grenades leaves the SMG's primary fire available.

Every Hunter starts with the same health and grenade count for the whole round, including respawns. Changing the loadout cannot refill a living Hunter's health or ammo. The health setting also caps healing from eliminations. Players switching to Props start with 100 HP and no grenades, regardless of their [player model](#player-models).

To keep a loadout on this map, use **F1 → Server settings → Save for map**. See [persistent settings](#persistent-settings) to share a loadout across maps.

For the [balance test](tests/hunter_balance_server.lua), use the [multiplayer setup](#multiplayer-test) with that file alone, hostname `PH-Balance-Test` and map `gm_flatgrass`. Expect 35 passes and `[PH36] DONE` across four rounds. The bots test both limits, respawns, team swaps, healing and changes queued during play.

## Wrong-prop penalties

A Hunter loses **5 HP by default** for damaging an ordinary physics prop. Change **Wrong prop penalty** in **F1 → Server settings** and choose **Apply** to change it immediately. Set it to zero to disable the penalty. In-game help shows the active value.

- A shotgun blast that hits one barrel costs 5 HP, regardless of how many pellets hit it. Hitting two different barrels costs 10 HP. A second shot counts separately.
- Explosions can damage several props. Each damaged prop counts. A lethal penalty counts as one Hunter self-kill and follows the normal round rules.
- Only positive damage accepted by the engine on visible, solid `prop_physics` or `prop_physics_multiplayer` objects counts. Disguise bans only affect what a Prop can copy. Doors, buttons, players, player disguises and canceled hits cost nothing.

Run `lua tests/hunter_penalty.lua` to check the damage rules. For the [dedicated penalty test](tests/hunter_penalty_server.lua), use the [multiplayer setup](#multiplayer-test) below with that file alone, hostname `PH-Penalty-Test` and map `gm_flatgrass`. Expect 19 passes and `[PH32] DONE`. The test changes the live penalty on the disposable server without saving a profile.

## Elimination rewards

Hunters regain up to **100 HP per elimination** by default. In **F1 → Server settings**, set **Hunter kill bonus** to an integer from **0 to 100 HP** and press **Apply**. The next elimination uses that value, even mid-round. In-game help shows the active rule. Set the bonus to **0** to disable healing and keep kill credit.

Healing stops at the round's **Hunter health** setting. With the default 100 HP limit, a 17 HP bonus takes a Hunter from 20 to 37 HP or from 95 to 100 HP. A Hunter already at 125 HP keeps all 125. Nonlethal hits and map hazards give no reward.

Run `lua tests/hunter_reward.lua` for damage and scoring checks. For the [dedicated reward test](tests/hunter_reward_server.lua), follow the [multiplayer setup](#multiplayer-test) with that file alone, hostname `PH-Reward-Test` and map `gm_flatgrass`. Six bots play two rounds. Expect 19 passes and `[PH33] DONE`.

<a name="hit-registration"></a>

## Hunter hit registration

[![Hit Registration. Shoot through the gaps. A crosshair finds a garden gnome under a chair.](docs/branding/features/04-hit-registration.png)](docs/branding/features/04-hit-registration.png)

Aim between a chair's legs to hit the gnome hiding underneath. Shots follow the disguise's physics model, so gaps in the artwork may differ from the openings you can shoot through. Crowbar swings can reach the visible model, and shots can hit the starting model's lower body after spawn or reset.

An SMG grenade can hit several Props. Each takes damage once, with less damage farther from the explosion. See [hit registration and weapon tests](docs/disguises.md#hit-registration).

## Flashlights

Use the standard flashlight key (**F** by default). Living Props can use it throughout the round, including while hiding. Hunters can use it once their blindfold comes off. Copying a prop or returning to your starting model keeps the current light setting.

Your own disguise lets the beam through. With the flashlight on, disguises taller than 16 units fade to 28% of their usual opacity on your screen so you can see the lit area. Other players see the usual model. In orbit, the beam follows your aim while you look around.

Lights switch off on death, team change, respawn and round end. Spectators, players waiting to spawn and players between rounds cannot turn them on. Players can always switch off their own light, even if their class loses permission to turn it on.

Run `lua tests/rounds.lua` for the round and permission checks and `lua tests/hulls.lua` for local and remote rendering. For the [flashlight test](tests/hunter_flashlight_server.lua), use the [multiplayer setup](#multiplayer-test) with that file alone, hostname `PH-Flashlight-Test` and map `gm_flatgrass`. Expect 22 passes and `[PH35] DONE` over two rounds. To check the beam visually, face a wall as a vending machine and toggle the flashlight in normal and orbit views. Switch to Hunter and check that a lit Prop remains opaque.

<a name="hud"></a>

## In-game HUD

[![In-Game HUD. Track health, time and rounds. The HUD shows 200 health and the remaining round time.](docs/branding/features/12-in-game-hud.png)](docs/branding/features/12-in-game-hud.png)

As a Prop, check the [padlock beside your health](docs/disguises.md#rotation-lock) before turning. An open gray lock means your disguise can turn. A closed lock holds your angle until you press **R** to unlock it.

Fretta centers the original team, round and time bar 32 pixels above the bottom edge for both teams. Opening TAB, switching teams or equipping the SMG keeps the bar in place. The scoreboard ends 96 pixels above the bottom edge.

The Hunter release countdown and the orbit shortcut use Garry's Mod's default Derma skin. Both hide while TAB is open. The orbit hint follows the player's secondary attack binding. These two panels use [DPanel](https://wiki.facepunch.com/gmod/DPanel), DLabel and DImage. They are created on initialization and replaced on Lua refresh, following [Facepunch's Derma guide](https://wiki.facepunch.com/gmod/Derma_Basic_Guide).

Run `lua tests/round_hud.lua` and `lua tests/rotation_hud.lua` from the repository root. In Garry's Mod, test orbit while hiding, open and close TAB, then equip the SMG as a Hunter with a grenade in reserve. At 640×480 and 1920×1080, check that the bar stays centered at the same height for Props and Hunters.

### Resolution and aspect ratio

Changing resolution keeps the Prop Selector search, filters and current details open. The details window sits beside the selector when space allows. If a smaller screen forces either window to shrink, it returns to your chosen size when space is available again. The LAN developer menu keeps unsaved settings and shows a scrollbar on shorter screens.

The [display tests](tests/support/display_sizes.lua) exercise open menus and HUD panels from 640×480 through 3840×2160, including 5:4, 4:3, 16:10, 16:9 and ultrawide displays. To check resizing in game, filter the selector, right-click a prop and change resolution with both windows open. Check the filter and **Choose prop** button, then restore the previous size. Repeat with a pending change in the developer menu and use **Revert** to discard it.

### Kill feed

Each box in the upper right centers the weapon or skull icon alongside the player names. Long names end in an ellipsis so both players and the icon fit. Self-eliminations show the player once.

When eliminations would cover a round announcement or spectator controls, the oldest notices disappear first. Notices that fit beside the panel keep their usual display time.

Run `lua tests/kill_feed.lua` to check icon sizes, spacing, long names and changes in resolution. In game, check several eliminations together while the round or spectator panel is visible.

### Round starts and results

At the start of a round, Hunters and Props see their role, objective and round number for up to four seconds. The Prop prompt uses your current **Use** key. Both prompts disappear by Hunter release. Spectators and players waiting to spawn keep the [spectator HUD](#spectator-hud).

Between scored rounds, the result panel shows the winning team and both teams' total round wins. A draw leaves the scores unchanged. Solo practice and rounds that end without a result skip the panel.

Hold **TAB** to see the scoreboard. Closing it returns to the current announcement only while it still applies. The original bottom info bar stays in place during play.

Run `lua tests/round_screens.lua` to check announcement timing, changes of team, menu visibility, draws and score updates.

## Round timing

The round controller uses named, one-shot timers for lobby checks, round starts, round clocks and between-round breaks. Each callback checks the round it belongs to before changing state. A round can finish only once, so delayed death checks and the clock cannot award two results. The server checks the adjusted timer before publishing a new HUD deadline. A game length of zero or less means unlimited time.

Hunters regain their view and movement when hiding ends, when they die or when the round ends early. Pending callbacks from a previous spawn cannot lock or release a Hunter in a later round.

Run `lua tests/rounds.lua` from the repository root with Lua 5.4 to simulate map and player resets, round transitions, Hunter cleanup, clock changes and competing round results.

## Hunter and Prop interactions

Run [the four-bot interaction test](tests/hunter_interactions_server.lua) using the [multiplayer setup](#multiplayer-test) with that file alone, hostname `PH-Interactions-Test` and map `gm_flatgrass`. Expect 22 passes and `[PH37] DONE` across three rounds.

1. One Hunter shoots two matching barrels. Only the ordinary barrel costs the Hunter health. Damage to the disguised Prop survives a reset, and the second Hunter earns the kill and healing by finishing the elimination. The eliminated Prop can follow the surviving teammate.
2. The teams swap. Both Props leave for Spectator during hiding. The last departure ends the round once and clears both blindfolds.
3. The remaining pair rebalances with the queued Hunter loadout. The previous round's timer cannot release the Hunter early.

Run the [spawn](#round-spawns), [replacement](docs/disguises.md#replace-an-object) and [grenade](docs/disguises.md#hit-registration) tests separately for blocked positions and blasts that hit both a disguise and an ordinary prop.

## Multiplayer test

To repeat the [two-player LAN test](docs/phase6.md#two-player-lan-test), have two people join the normal gamemode. No test script is required.

### Automated bot test

Use a disposable dedicated server with the two project add-ons, default settings and at least six slots. Copy [the multiplayer test](tests/multiplayer.lua) into that server's `garrysmod/lua/autorun/server/` directory only. Start it with these arguments.

```text
-game garrysmod -console -condebug -ip 127.0.0.1 -port 27184 -strictportbind +sv_lan 1 +hostname PH-Multiplayer-Test +maxplayers 8 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_construct
```

The test uses bots to check late joins, spectator targets, disguise health, eliminations, disconnects, team changes and scoring across three rounds. It also removes all living Props during setup and checks that the server retries the round without awarding points or swapping twice. Look for `[PH18] DONE` in the console with no `FAIL` lines or Lua errors. Stop the test server afterward. This script stays outside LAN sync.

## Roll the Dice

[![Roll the Dice. Try your luck this round. Two Hunters react to a pair of dice by the fireplace.](docs/branding/features/07-roll-the-dice.png)](docs/branding/features/07-roll-the-dice.png)

After the Hunters are released, living players on either team can roll for a random effect. You might recover health, slow down or get a bonus unique to your team. Open **F1 → Roll the Dice** to see your team's possible outcomes and remaining cooldown. Type **!rtd** or **!roll** in chat to roll directly. The console commands are `ph_rtd` and `rtd`. Only you see your result and its countdown.

Timed effects last up to **12 seconds**. The **60-second cooldown** starts when you roll, including instant health changes. Death, respawn, switching sides and the end of the round clear timed effects but keep the cooldown. A Steam account that reconnects on the same map keeps its remaining wait. LAN players without a Steam ID get a separate cooldown for each connection. A map change starts a new game.

The [36 built-in outcomes](docs/dice.md) give each team up to 26 possible rolls. Both teams share 16, including **Sonar** to count nearby opponents and **Beacon** to give away your position. Hunters get ten more, including **Tight Group** for a steadier shot. Props get ten of their own, including **Bubble Wrap** to halve the next hit. **Second Wind** and **Winded** change HP by 15% of maximum health. At full HP or 1 HP, a blocked change turns into a temporary speed boost or penalty.

Each outcome appears once before your list reshuffles. Disabling wrong-prop penalties removes two rolls from the Hunter list on the next draw. A penalty roll ends when it applies. Map hazards always deal their usual damage. Servers can [add up to 16 benefit and drawback pairs](docs/dice.md#add-custom-pairs) using the [content editor](#manage-content) or `garrysmod/data/prop_hunt/dice.json`.

The gamemode handles rolls without ULX. Leave the older `ulx_ph_rtd.lua` add-on disabled. Run `lua tests/dice.lua` and `lua tests/dice_effects.lua` from the repository root to check the draw, cooldown and movement rules. The Hunter damage, F1 and HUD suites also cover the roll effects.

To test all 36 effects with two bots, use a disposable dedicated server with a clean data folder and this gamemode installed. Copy `tests/dice_server.lua` into `garrysmod/lua/autorun/server/` and write exactly `phase-5-5-qa` to `garrysmod/data/prop_hunt_dice_test.txt` without a trailing newline. Start the server with these arguments and leave it empty.

```text
-game garrysmod -console -condebug -ip 127.0.0.1 -port 27184 -strictportbind +sv_lan 1 +hostname PH-Dice-Test +maxplayers 8 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_flatgrass
```

Look for 43 `[PH55] PASS` lines followed by `[PH55] DONE` in `garrysmod/console.log`. The test assigns effects directly to the bots and changes the temporary server's round settings.

## Points Shop

[![Points Shop. Spend GPoints on cosmetics. A Hunter wearing a traffic cone compares a melon and a box.](docs/branding/features/06-points-shop.png)](docs/branding/features/06-points-shop.png)

Open **F1 → Points Shop**, type **!shop** in chat or run `ph_shop` in the console to check your [GPoints](#gpoints-scoring) and browse the catalog. Pick a category tab, select **Buy & equip** and confirm the price. You can equip one item per category. Switching or removing an owned item is free. All rewards are cosmetic.

The [catalog and economy review](docs/shop.md) lists 145 standard items and nine additional trails for players with Team Fortress 2 mounted. Hosts can use the [content editor](#manage-content) or [load a pack](docs/shop.md#add-server-cosmetics) from `garrysmod/data/prop_hunt/shop.json`.

Every category opens with the lowest prices first. In **Cosmetics**, click the **GPoints** column header to reverse the order. Select a hat to try it on before buying or equipping it. Hunters see their current model. Other players see their saved Hunter model or a classic Hunter if they use random selection. Selecting another item cancels any open purchase confirmation.

The shop updates your balance and inventory automatically after purchases, equipment changes and round rewards. If the server fails to reply, **Retry** checks your account without repeating the purchase.

### GPoints scoring

Both teams use the same rules. At the end of a scored round, the server adds your kills, death and team result to your balance in one transaction. Your balance stops at zero. If you start with 0, die and your team wins, you finish with **4 GPoints**. Finishing a round gives no separate payout.

| Event | Default change | Server ConVar |
| --- | ---: | --- |
| Eliminate an opposing Prop | +1 per kill | `ph_gpoints_kill` |
| Die | −1 | `ph_gpoints_death` |
| Team wins | +5 | `ph_gpoints_win` |
| Team loses | −5 | `ph_gpoints_loss` |

A draw counts only kills and deaths. You must start the round on a team and stay on it through the result. Switching teams, going to Spectators or disconnecting forfeits the entire adjustment. Eliminated players watching their team still qualify. Bots never receive points, but playing against bots counts when both teams start with players. Solo practice and cancelled rounds leave balances unchanged.

Admins can set each amount from **0 to 1,000** in whole GPoints. Enter a positive amount for a deduction or `0` to disable that event. For example, use `ph_gpoints_death 2` in the server console or `ulx phcvar ph_gpoints_death 2` with [ULX permission](#server-convars-and-ulx). The new rates apply next round. Save them with `ph_config_save_map` or set [persistent defaults](#persistent-settings). The shop shows the active rates.

### Scoreboard badges

Choose from 28 badges priced from 10 to 150 GPoints. Try Lucky 8, Pirate Radio or Full Spectrum. Your badge appears beside your name on **TAB**.

### Cosmetics and trails

[![Cosmetics &amp; Trails. Leave a trail as a Hunter. Two Hunters run past a staircase with plasma and electric trails.](docs/branding/features/11-cosmetics-and-trails.png)](docs/branding/features/11-cosmetics-and-trails.png)

Try on a traffic cone, add a plasma trail or choose a death effect. You can preview hats on your Hunter model before buying. The prices below include all nine optional Team Fortress 2 trails.

| Category | Items and prices in GPoints | When you see them |
| --- | --- | --- |
| Trails | 33 from 15 to 100, including Fairy Dust, Jet Stream and My GMod spray | A Hunter's trail appears to others after release. A Prop's trail appears only on that Prop's own screen, including while hiding. |
| Death effects | 19 from 15 to 90, including Confetti, Double Helix and Stargazer | Nearby players see or hear your chosen effect where you were eliminated. |
| Cosmetics | 47 hats from 10 to 80, including Pop Can, Chef Hat and Balloon Star | Living Hunters wear these after release. They stay off Props and out of first-person views. |
| [Chat tags](#chat-tags) | 27 from 10 to 100, including Decoy, Just A Can and Prop Legend | A colored tag appears before your name in public and team chat. |

**Block Fall** turns your Hunter or current disguise red, tips it sideways through 90° and scatters blocks. **Last Fart** plays a short sound at the same spot. Click **Preview** in the shop to hear it privately before buying. These share one death effect slot, so equipping either replaces your current effect.

**My GMod spray** leaves fading copies of the logo selected in **Options → Multiplayer**. Enable Moving Sprays on the server and sprays in your game. Other players' download and spray settings still apply.

Trails fade when you stop moving. The game draws trails and accessories locally. They have no collision and do not change hit detection.

The server saves your balance, purchases and equipped items under your Steam account in Garry's Mod player data. These persist across maps and restarts on that server. Phase 5.6 balances and badges carry over automatically. Data from the old ULX shop stays separate. Leave `ulx_ph_shop.lua` disabled to avoid a second shop responding to **!shop**.

Run `lua tests/shop.lua`, `lua tests/shop_rewards.lua` and `lua tests/shop_client.lua` from the repository root. Check visibility and cleanup with `lua tests/shop_wearables.lua` and `lua tests/shop_death.lua`. The round, main menu and scoreboard suites cover how the shop fits into play.

### Chat tags

Open **F1 → Points Shop → Chat tags** to preview each tag in its chat color. Buying one equips it immediately. Use **Remove** to hide it or **Equip** to switch back for free. Your scoreboard badge and other cosmetics stay equipped.

The game adds **[Admin]** or **[Superadmin]** automatically based on the speaker's current permissions. Staff tags appear before cosmetic tags, so an admin who equips Decoy appears as **[Admin] [Decoy]** followed by their name. Staff tags are reserved for those roles and have no shop price or item ID.

Tags appear only on messages Garry's Mod delivers to you. Team chat stays private, and the game keeps the usual team and dead markers, name colors and text filtering. Add-ons that replace chat formatting may handle those messages themselves.

Run `lua tests/chat_tags.lua` to check tag order, role changes, native chat markers and filtering.

## Moving sprays

[![Moving Sprays. Pick a color and a motion. An officer inspects three sprays on a brick wall.](docs/branding/features/05-moving-sprays.png)](docs/branding/features/05-moving-sprays.png)

Choose your personal spray or one of 55 designs from Garry's Mod. The gallery includes 15 multiplayer logos, three Sandbox Paint decals, 12 game graphics, five impact marks and splatters, eight prop icons and 12 graffiti designs. All use artwork already installed with the game.

Wide designs like **Flattywood** keep their proportions as they move. Prop icons use the original small spawn menu images, so they can look soft up close. The personal spray slot updates when your own file becomes available, even if the picker is already open.

Aim at a flat wall or floor within 192 units. Open **F1 → Moving Sprays**, choose artwork, then click **Place spray**. For quick access outside F1, press **G**, type **!mspray** or **!movingspray** in chat, or run `ph_sprays` in the console.

Use the mouse wheel over the gallery or drag the horizontal scrollbar to browse the designs. [Server artwork](#server-artwork) follows the built-in designs. Choose **My GMod spray** to use the image set in Garry's Mod under **Options → Multiplayer**.

Use the color mixer or enter RGB values to tint the image. Alpha controls opacity from 0 (invisible preview) to 255 (full opacity). Set it above zero before placing. **Reset color** restores white and full opacity. Your [player preferences](#player-preferences) include the design, tint and opacity.

Choose **Motion** at the bottom of the menu to preview **Still**, **Pulse** (the default), **Spin**, **Sway**, **Bounce**, **Slide** or **Orbit**. Spin turns the image in place. Orbit moves it in a circle while keeping it upright. Still keeps the artwork fixed and lets animated textures play their frames. The menu remembers your choice. To change the motion of an existing spray, choose a new one and click **Replace spray** when the cooldown ends.

Personal sprays rely on Garry's Mod's own spray downloads. Players who disable them or lack the owner's file won't see that image. Each client looks up the [player's spray identifier](https://wiki.facepunch.com/gmod/Player%3AGetPlayerInfo) and reads the artwork from its game files. If only the downloaded `.dat` exists, the client keeps a temporary VTF under `data/prop_hunt/sprays/` until it leaves the map.

Living Hunters and Props can place sprays after Hunter release. Exit orbit mode first. The server checks that the whole 38-unit square fits on a fixed surface. Floor designs face the player who placed them. The artwork animates in place and everyone can see it, even after its owner dies.

You can have one spray at a time. The 20-second cooldown appears beside **Place spray** or **Replace spray**. **Remove mine** clears your spray without resetting the timer. Sprays disappear when their owner disconnects or the round ends. Admins can type **!clearmsprays** to clear the map.

### Server artwork

Hosts can add up to 64 designs in `garrysmod/materials/prop_hunt/sprays/` or the same materials folder in a mounted add-on. Use square PNGs or depth-tested `UnlitGeneric` VMTs with `$vertexcolor` and `$vertexalpha` enabled. Use letters, digits, underscores and hyphens in file names, with lowercase extensions and at most 64 characters including the extension.

For example, put `signal.vmt` and `signal.vtf` together and set `$basetexture` to `prop_hunt/sprays/signal`. Use an `AnimatedTexture` proxy for a framed VTF. The server registers PNGs, VMTs and matching VTFs for download on map load. Supply any other dependencies through the server's content pack. Missing or incompatible artwork is unavailable in the picker.

Run `lua tests/sprays.lua`, `lua tests/spray_client.lua`, `lua tests/spray_art.lua` and `lua tests/spray_menu.lua` to check placement, rendering, artwork and the menu.

## Taunts

[![Taunt Menu. Play a sound. Bust a move. An officer dances to a tabletop radio.](docs/branding/features/08-taunt-menu.png)](docs/branding/features/08-taunt-menu.png)

A well-timed sound can draw a Hunter away from a teammate. Living Hunters and Props can play audio and [preview gestures](#animation-taunts). Press **C** by default, type **!tauntmenu** in chat, choose **Taunts** in **F1**, or run `ph_tauntmenu` in the console during a round. The original F3 random taunt stays disabled.

The menu opens on **Audio**. Search for **Classic** or **GMod** to filter by starter group. The [starter list](addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_taunt_pack.lua) uses three Classic voices and 16 GMod voice lines and effects from mounted game content. The number of available sounds also depends on the server's files and [access settings](#taunt-access).

| Installation | Sounds with standard access |
| --- | --- |
| [Steam Workshop build](#steam-workshop-build) | 19 stock sounds from mounted game content |
| Source checkout | 32 sounds, including 13 additional Classic WAVs from Hide'n'Seek |
| [Private LAN playtest](docs/phase6.md#starter-content-checks) | 79 sounds from the source checkout's 32 starters plus 47 clips the host installed separately. The custom clips and selection file stay outside the repository and Workshop build. |

Select a sound and click **Play selected**, or double-click its row. Click **Length** to sort by duration. The pitch slider remembers your last value from 50 to 255. Click **Reset pitch** to return to 100. The server plays the sound from your player and enforces the cooldown, which defaults to two seconds. Reopening the menu keeps the remaining wait.

**Keep on screen** returns control to the game with the list visible. Press the key shown in the title to use the list again. The shortcut checkbox preserves the original `ulx_tauntmenu_c_bind` preference. Chat and F1 still work with the shortcut disabled.

### Animation taunts

Open **Animation** and select a gesture to preview it on a separate model. Hunters see their current player model. Props see Kleiner, and their disguise stays still. The list shows up to 16 native gestures, depending on which animations the model supports.

Only living Hunters can click **Perform animation** after release. The same rules apply to console commands such as `act dance`. Wait for the current gesture to finish before starting another. Gestures leave the audio cooldown and automatic taunt timer alone.

### Taunt favorites and search

Click a **star** to save or remove a taunt. Check **Favorites only** to narrow the list, or click the **Favorite** column heading to group starred sounds together. The number beside **Favorites only** counts your saved sounds available on this server.

Type part of a name, filename or folder in the search box. Search ignores capitalization and matches both spaces in the displayed name and underscores in the original filename. **Clear** removes the search text and keeps your current filter and sort order. If a filter hides your selection, select a visible taunt before playing.

Hunters and Props share your [saved stars](#player-preferences). The menu reads original ULX favorites and keeps entries from other sound packs and teams. If your current team has no starred sounds, the menu shows all available sounds until favorites are available again. If an OGG, WAV or MP3 shares a name with another clip, the menu shows their extensions and remembers each star separately. Your stars and search have no effect on automatic taunts.

### Taunt access

As the host or a superadmin, open **F1 → Taunt access** after joining. Each sound has three independent checkboxes.

| Column | When checked |
| --- | --- |
| Hunters | Living Hunters can select the clip in the Taunt Menu. |
| Props | Living Props can select it manually. |
| Auto | The server can play it automatically for a living Prop or Prop bot. |

New sounds start with all three boxes checked. For an automatic-only clip, leave just **Auto** checked. Clear all three boxes to disable playback. The server still registers selected custom files for download even when playback is disabled. Use the [sound pack selection](#installing-the-sound-pack) to exclude files from downloads.

Search for a filename or folder, then click a column heading to change the entire set of matches, including rows below the screen. If every match is checked, clicking the heading clears that column. Otherwise it checks them all. **Clear** removes the search. **Reload** discards edits. **Save for all maps** applies every change, including hidden rows. If another admin saves first, review the updated list before editing again.

Changing a team's manual choices closes its open Taunt Menus. Reopen the menu for the new list. Changes to **Auto** take effect on the next scheduled taunt. Clearing the last automatic sound stops the countdown.

The server stores exceptions in `garrysmod/data/prop_hunt/taunt_access.json` and backs up the last different file as `taunt_access_previous.json`. Keys are lowercase filenames relative to the custom folder or starter names such as `classic | woohoo.wav`. Values add 1 for Hunters, 2 for Props and 4 for Auto. For example, `{"bells/chime.wav": 3, "whistle.ogg": 4}` lets either team select the chime and reserves the whistle for automatic playback. Zero disables all three uses. Omitted sounds allow all three.

After editing the file by hand, run `ph_taunt_access_reload` in the server console. An invalid reload keeps the last working permissions. An invalid file at startup disables playback until corrected. This command only updates permissions. Restart after installing new audio files.

### Automatic taunts

The server starts a **45-second countdown** for each living Prop, including bots, as soon as the round is active. This includes hiding time. Hunters and spectators never taunt automatically. Each Prop gets a freshly shuffled list of sounds on spawn. During that life, automatic taunts use each track once before the list reshuffles. An empty sound pack disables automatic playback.

Play a manual taunt to restart the countdown. Opening the menu or trying to play during a cooldown leaves the timer alone. Automatic taunts have no effect on the manual cooldown. The next automatic interval starts when the current automatic clip finishes. Death, team changes and round end cancel the countdown.

Props see their own timer above the bottom HUD, with a separate manual cooldown when needed. Hold **TAB** to hide both timers while the scoreboard is open. Check **F1 → Server rules** for the current settings.

In **F1 → Server settings**, set **Auto-taunt interval** and click **Apply**. Use **0** to switch automatic taunts off while keeping manual taunts available. A changed interval restarts the wait for living Props. If an automatic clip is playing, the new interval starts after the clip finishes. The interval can be [saved per map or shared](#persistent-settings).

Run `lua tests/auto_taunts.lua`, `lua tests/round_hud.lua` and `lua tests/phdev.lua` to check the timers, HUD and settings.

### Installing the sound pack

Place custom sounds under `garrysmod/sound/prop_hunt/taunts/` or in a mounted add-on's `sound/prop_hunt/taunts/` folder. Existing `sound/phe_taunts/` packs still work. When both folders contain the same relative filename, the new folder takes priority. Stars and permissions follow the relative name. All three formats work with favorites, per-team permissions and automatic taunts.

| Format | Files you can install directly |
| --- | --- |
| OGG | Ogg Vorbis. For Opus inside an OGG file, use the importer below. |
| WAV | 8-bit or 16-bit integer PCM, mono or stereo, at 11,025, 22,050 or 44,100 Hz. |
| MP3 | Constant or variable bitrate MPEG Layer III at 11,025, 22,050 or 44,100 Hz, up to 16,000 frames per clip (about seven minutes at 44,100 Hz). |

The server logs skipped WAVs and MP3s. It measures MP3 frames for the automatic timer because [Garry's Mod's SoundDuration](https://wiki.facepunch.com/gmod/Global.SoundDuration) only supports constant-bitrate MP3s. The measured time includes encoder padding.

Without a selection file, the server discovers compatible files in both folders and their subfolders. This also applies to the Workshop build. To limit downloads, create `garrysmod/data/prop_hunt/taunt_pack.json` before starting the server. Use `{"custom":[]}` to keep just the starter groups for your installation. The following example keeps both starter groups and adds only two custom sounds.

```json
{
  "classic": true,
  "gmod": true,
  "custom": ["bells/chime.wav", "whistle.ogg"]
}
```

Set either group to `false` to hide it. With a selection file present, an empty or omitted `custom` list excludes all custom files. Use relative filenames with forward slashes, including extensions. Matching ignores capitalization. Invalid settings log a warning and load only the starter groups. Use [Taunt access](#taunt-access) to restrict individual sounds by role or automatic playback.

Restart after changing the pack. The server registers selected custom sounds for download. The entire menu, including starter sounds, fits up to 512 entries within a 48 KiB message budget. Custom audio and settings stay outside this repository and LAN sync.

The gamemode includes the manual controls and automatic playback from the custom ULX Taunt Menu. Leave the old `ulx_ph_taunt_menu.lua` autorun script disabled to avoid duplicate shortcuts and timers. The menu works without ULX.

With ULX installed, admins can use `ulx tauntmenu [player]` to open the menu for themselves or another eligible player. If another add-on already registered that command, it keeps control of it. Players can still open Prop Hunt's menu with `ph_tauntmenu` in the game console.

Run `lua tests/taunt_catalog.lua`, `lua tests/taunts.lua`, `lua tests/taunt_client.lua`, `lua tests/taunt_access.lua` and `lua tests/taunt_access_client.lua` with Lua 5.4 to check sound discovery, playback rules and both menus.
Run `lua tests/taunt_acts.lua` and `lua tests/taunt_animation.lua` to check gesture permissions, model support and previews.

#### Importing other audio formats

The optional [taunt importer](tools/import_taunts.py) converts **FLAC, M4A, AAC, Opus, OGG, WAV and MP3** to mono 44,100 Hz Ogg Vorbis. Use it on your computer with Python 3 and FFmpeg with `libvorbis` on your PATH. The game server needs only the resulting sounds. You can install compatible clips directly to avoid re-encoding them.

In PowerShell, open the repository folder. Replace the first path with your file or folder and the second with a separate destination. Preview the batch first, then run the second command to convert it.

```powershell
py -3 tools/import_taunts.py "C:\Taunt sources" "C:\My pack\sound\prop_hunt\taunts" --dry-run
py -3 tools/import_taunts.py "C:\Taunt sources" "C:\My pack\sound\prop_hunt\taunts"
```

The importer preserves subfolders and leaves originals untouched. It skips existing output files and duplicate names, even if the capitalization differs. Give clips like `bell.flac` and `bell.m4a` different names if you want both in one folder. Install the converted pack as described above. Run `py -3 tests/test_import_taunts.py` to check the importer using synthetic sounds.

## Map voting

[![Map Voting. Choose the next map. Two Hunters inspect pinned photos of ph_office and ph_backyard.](docs/branding/features/09-map-voting.png)](docs/branding/features/09-map-voting.png)

At the end of a match, players choose the next map and stay in Prop Hunt. The server looks for installed maps with the original `ph_`, `cs_` and `de_` prefixes. With one eligible map it skips the vote and loads that map directly. With none it restarts the current map.

Every map on the ballot, including **Replay**, uses the same preview lookup. The game checks for a server thumbnail, then a local map browser image in `maps/thumb/` or `maps/`. For mounted Workshop maps it can also load the parent add-on's preview. Voting stays available while Steam responds. If no artwork loads, the row keeps a map icon.

To supply a preview for any map, put a square PNG or JPG in `garrysmod/materials/prop_hunt/maps/` or the equivalent folder in a mounted add-on. Use the lowercase map name, for example `ph_warehouse.png`. PNG takes priority over JPG. The server registers previews for maps in the rotation when it loads the map. The included screenshots for `ph_office` and `ph_smallhouse` also work offline.

To request an earlier vote, open **F1** and click **Vote to start map vote** beside the current map, or enter `voteforchange` in the game console. The button changes to **Vote requested** and TAB shows a green check. The server counts connected human players, including spectators, at the round break. By default at least 75% must have requested a vote and the map must have been running for 30 seconds. The current round always finishes first. **Map vote imminent** appears during the brief wait before the ballot opens.

Click a map to vote. **Minimize** hides the ballot and keeps your vote. Press **F1** to reopen it and choose a different map before time runs out. The list shows up to 12 maps, including **Replay** when the current map qualifies. Larger pools get a random selection of other maps. Ties are decided randomly among the leaders. If nobody votes, a different map is chosen at random. The winner appears for five seconds before the level changes.

| Server setting | Default | Effect |
| --- | --- | --- |
| `fretta_voting_enabled` | 1 | Set to 0 to disable ballots and requests. Eligible maps then rotate in alphabetical order. |
| `fretta_voting_gamemode` | 1 | Set to 0 to disable early requests while keeping end-of-match map voting. |
| `fretta_votesneeded` | 0.75 | Fraction of human players needed for an early vote, rounded up to a whole player. |
| `fretta_votegraceperiod` | 30 | Seconds from map start before an early vote can begin. |
| `fretta_votetime` | 20 | Seconds to vote, limited to 5–120. |

Restart the server or reload the map after installing this version to clear Fretta's old gamemode chooser. Run `lua tests/map_rotation.lua`, `lua tests/map_ballot.lua` and `lua tests/map_vote_client.lua` with Lua 5.4 to check rotation, counting and the ballot. For an in-game check, finish a match with two eligible maps, switch your vote and confirm the winner loads in Prop Hunt. With one eligible map, the F1 request button and ballot should both be absent.

<a name="server-tools"></a>

## Server configuration

[![Server Tools. Save settings for each map. A CRT displays the server’s round settings.](docs/branding/features/14-server-tools.png)](docs/branding/features/14-server-tools.png)

On a large map, give Props a longer head start. Open **F1 → Server settings**, adjust **Hiding time** and choose **Apply** to try it next round. Choose **Save for map** to keep that head start on future visits to this map.

The gamemode owns the [shared settings](addons/prophunt_original/lua/prop_hunt/settings.lua). It runs with or without the developer menu. The round controller reads the active settings before spawning players. Newly connected clients receive the current round's values, including the hiding period shown in the HUD and help.

### Server settings in F1

After joining, press **F1 → Server settings** as the listen-server host or a superadmin. This tab works on LAN and public servers without ULX or the developer add-on. The server checks access on every request. A temporary `phdev_grant` gives access only to the LAN developer menu.

Edit the numbers and choose **Apply** to try them until the map changes or restarts. This leaves [feature switches](#feature-toggles) unchanged. Choose **Save for map** to keep the applied values on future visits, including feature switches and changes waiting for the next round. **Server rules** continues to show the active round.

| Setting | When the change takes effect |
| --- | --- |
| Wrong prop penalty and Hunter kill bonus | Immediately |
| Taunt cooldown | On the next taunt. A running cooldown keeps its original duration. |
| Auto-taunt interval | Immediately. Set it to 0 to turn off automatic taunts. |
| Hunter health, SMG grenades, round time and hiding time | At the start of the next round |
| Between rounds | At the next break |

**Defaults** previews the original game values. **Revert** undoes your edits. **Reload** discards your draft and fetches the latest server values. If another admin changes the settings first, the server rejects the outdated edit and displays the newer values for review.

**Save for map** becomes available once you apply or revert your edits. It saves the server's current settings for [this map](#map-specific-settings), including changes made in the [LAN developer menu](#lan-developer-menu). Saving the shared profile still requires the server console.

Run `lua tests/main_menu.lua`, `lua tests/server_settings_client.lua`, `lua tests/settings_requests.lua` and `lua tests/server_settings.lua` from the repository root with Lua 5.4. To check both menus in game, keep F1 open while another admin applies a change in `!phdev`. Try applying the older draft and verify that F1 shows the newer settings.

### Manage content

Open **F1 → Server settings → Manage content** as the host or a superadmin. Search by name, ID or status to manage badges, trails, death effects, Hunter cosmetics, chat tags, Moving Sprays and individual RTD outcomes. Audio stays in [Taunt access](#taunt-access).

**Disable** hides an entry and preserves purchases. **Remove** lets you keep ownership or refund owners and clear the purchase. Refunds use the price paid, or the listed price at removal for older purchases. Offline owners receive the adjustment on their next account access. Restoring an item never reverses a refund.

For example, run `ph_content badge list` in the server console, then `ph_content badge disable 1`. With ULX, use `ulx phcontent badge disable 1`. The [admin guide](docs/content.md) covers adding entries, restoring them, refunds and backups. See [feature toggles](#feature-toggles) to switch a whole category on or off.

### Server ConVars and ULX

Each [server setting](#server-settings-in-f1) has a native ConVar. Hover over a number in **F1 → Server settings** to see its name and range. In the **server console**, enter `ph_hide_time` to read the configured hiding time or `ph_hide_time 20` to set it to 20 seconds. The ConVars work with or without ULX.

With ULX and ULib installed, open **Cmds → Prop Hunt → phcvar** in XGUI. Choose the ConVar and leave the value blank to read it, or enter a whole number to change it. You can also use the Garry's Mod console.

| Command | Result |
| --- | --- |
| `ulx phcvar ph_hide_time` | Show the configured hiding time and the current round's value if it differs. |
| `ulx phcvar ph_hide_time 20` | Give Props 20 seconds to hide starting next round. |
| `ulx phcvar ph_auto_taunt_delay 0` | Disable automatic taunts immediately. |
| `ulx phcvar ph_hunter_grenades 2` | Give each Hunter two SMG grenades starting next round. |
| `ulx phcvar ph_gpoints_win 8` | Give each winning player 8 GPoints starting next round. |
| `ulx phcvar ph_gpoints_loss 0` | Disable the team loss deduction starting next round. |
| `ulx phcvar ph_shop_enabled 0` | Close the Points Shop and pause GPoint awards. |
| `ulx phcvar ph_shop_enabled 1` | Reopen the shop and resume awards. |

The `ulx phcvar` permission defaults to superadmins. Server owners can grant it separately through ULib. It covers 29 ConVars across [nine gameplay settings](#persistent-settings), [four GPoints rates](#gpoints-scoring) and [sixteen feature switches](#feature-toggles). It grants no general console access or permission to save profiles. Replies go to the caller.

ConVars, F1 and the LAN developer menu share the same values and [timing rules](#server-settings-in-f1). Use whole numbers and leave at least five seconds to hunt. The server restores the previous value if an edit fails validation. If you have F1 open during another admin's change, choose **Reload** to see it.

Edits last until the map changes or restarts. Use **Save for map** in F1 or `ph_config_save_map` in the server console to keep the current settings on that map. For defaults shared across maps, see [persistent settings](#persistent-settings).

Run `lua tests/convars.lua` and `lua tests/ulx_convars.lua` for the standalone checks. The [dedicated server test](tests/convars_server.lua) uses a disposable server on `127.0.0.1:27189` named `PH-ConVars-Test` with `sv_lan 1`, `sv_hibernate_think 1` and no players. Install the script under `garrysmod/lua/autorun/server/` and prepare these files under `garrysmod/data/`.

| File | Test contents |
| --- | --- |
| `prop_hunt_convar_test.txt` | `with-ulx` for stock ULX and ULib or `standalone` for neither, without a newline |
| `prop_hunt/settings.json` | `{"penalty":8,"duration":150,"hide":15}` |
| `prop_hunt/maps/gm_construct.json` | `{"penalty":13,"duration":90,"hide":20}` |

Start on `gm_construct`. The ULX run uses a bot to check permissions. Both runs change to `gm_flatgrass` and finish with `[PH511] DONE` and the selected test mode.

### Feature toggles

Each switch accepts `0` for off and `1` for on. All sixteen start enabled unless a profile overrides them or a map disables team swapping. Use **Cmds → Prop Hunt → phcvar** in XGUI, enter `ulx phcvar ph_rtd_enabled 0` as a permitted player, or enter `ph_rtd_enabled 0` directly in the server console. Omit the value to check the current setting.

| Server ConVar | Profile key | What changes when turned off |
| --- | --- | --- |
| `ph_selector_enabled` | `selector` | Disables the Prop Selector, replacement and reset. Props can still copy with Use, including while walking. |
| `ph_shop_enabled` | `shop` | Hides the Points Shop and stops purchases, equipment changes and GPoints gains and deductions. Players keep their balances, items and equipped rewards. |
| `ph_rtd_enabled` | `dice` | Stops new rolls and clears active effects. Existing cooldowns continue. |
| `ph_sprays_enabled` | `sprays` | Clears placed Moving Sprays and blocks new ones. |
| `ph_taunts_enabled` | `taunts` | Stops new audio taunts, automatic taunts and player gestures. A clip already playing can finish. |
| `ph_chat_tags_enabled` | `tags` | Hides staff and cosmetic chat tags and disables the tag category in the shop. |
| `ph_player_models_enabled` | `models` | Hides the model picker. New spawns use random Hunter models and Kleiner for undisguised Props. |
| `ph_cosmetics_enabled` | `cosmetics` | Hides trails, Hunter accessories and death effects. Scoreboard badges and chat tags are independent. |
| `ph_badges_enabled` | `badges` | Hides scoreboard badges and the Badges category. |
| `ph_trails_enabled` | `trails` | Hides trails and the Trails category. |
| `ph_death_effects_enabled` | `deathEffects` | Stops death effects and hides the Death effects category. |
| `ph_hats_enabled` | `hats` | Hides Hunter hats and the Cosmetics category. |
| `ph_free_camera_enabled` | `orbit` | Returns orbiting Props to normal third person and disables free camera. |
| `ph_unstuck_enabled` | `unstuck` | Stops automatic and requested unstuck checks. Spawn safety stays active. |
| `ph_auto_swap_enabled` | `swap` | Skips automatic side swaps from the next round. Team balancing still follows the server rules. |
| `ph_hunter_flashlight_enabled` | `flashlight` | Turns off Hunter flashlights. Props can still use theirs. |

Players receive changes while connected and when joining. Switching off a feature preserves saved player preferences. To keep a change for this map, use `ph_config_save_map` in the server console. To disable rolls and sprays across maps, add `"dice": 0` and `"sprays": 0` to the [shared JSON profile](#persistent-settings) and run `ph_config_reload`.

For a dedicated test, install [features_server.lua](tests/features_server.lua) under `garrysmod/lua/autorun/server/` on a disposable server named `PH-Features-Test` at `127.0.0.1:27189`. Use `sv_lan 1`, `sv_hibernate_think 1`, `mp_flashlight 1`, no players and at least two bot slots. Restore the following files under `garrysmod/data/` before each run.

| File | Contents |
| --- | --- |
| `prop_hunt_feature_test.txt` | `with-ulx` for stock ULX and ULib or `standalone` for neither, without a newline |
| `prop_hunt/settings.json` | `{"penalty":8,"sprays":0}` |
| `prop_hunt/maps/gm_construct.json` | `{"sprays":1,"swap":0}` |

Start on `gm_construct`. The test toggles all sixteen features during a bot round, saves the map overrides and changes to `gm_flatgrass`. Look for `[PH512] DONE` followed by the test mode.

### Persistent settings

The server uses the original defaults unless a map script or a server profile overrides them. To set persistent defaults, put a JSON object in `garrysmod/data/prop_hunt/settings.json` on the server. All keys are optional. Omitted keys use the map's defaults.

```json
{
  "penalty": 5,
  "taunt": 2,
  "autoTaunt": 45,
  "duration": 300,
  "hide": 30,
  "pause": 8,
  "reward": 100,
  "hunterHealth": 100,
  "hunterGrenades": 1,
  "pointsKill": 1,
  "pointsDeath": 1,
  "pointsWin": 5,
  "pointsLoss": 5
}
```

| Profile key | Server ConVar | Allowed integers | Unit |
| --- | --- | --- | --- |
| `penalty` | `ph_hunter_penalty` | 0–50 | HP lost for shooting a wrong prop |
| `taunt` | `ph_taunt_delay` | 1–30 | seconds between manual taunts |
| `autoTaunt` | `ph_auto_taunt_delay` | 0–600 | seconds before a Prop taunts automatically. Set to 0 to disable. |
| `duration` | `ph_round_time` | 30–900 | seconds, including hiding |
| `hide` | `ph_hide_time` | 3–120 | seconds |
| `pause` | `ph_round_pause` | 3–30 | seconds between rounds |
| `reward` | `ph_hunter_kill_bonus` | 0–100 | HP per Hunter elimination of a disguised Prop |
| `hunterHealth` | `ph_hunter_health` | 1–200 | Hunter starting and maximum HP |
| `hunterGrenades` | `ph_hunter_grenades` | 0–3 | SMG grenades per Hunter spawn |
| `pointsKill` | `ph_gpoints_kill` | 0–1000 | GPoints earned per Prop kill |
| `pointsDeath` | `ph_gpoints_death` | 0–1000 | GPoints lost per death |
| `pointsWin` | `ph_gpoints_win` | 0–1000 | GPoints earned per team win |
| `pointsLoss` | `ph_gpoints_loss` | 0–1000 | GPoints lost per team loss |

Leave at least five seconds for hunting. Each profile must be a JSON object of at most 4,096 bytes. At startup the server skips invalid profiles and logs the reason. If either profile fails validation during a reload, the server keeps the current and queued settings.

Use these commands in the **dedicated server console**. The LAN and public launchers share the same profile when they use the same server directory.

| Command | Effect |
| --- | --- |
| `ph_config_show` | Print profile sources, active values and values queued for the next round. |
| `ph_config_save_map` | Save only this map's differences from its inherited settings. Equivalent to **Save for map** in F1. |
| `ph_config_save` | Save all applied and queued values to the shared profile. The previous version goes to `settings_previous.json`. This command is blocked while a map profile is present to avoid copying local overrides to every map. |
| `ph_config_reload` | Read both profiles from disk. Timing and loadout changes follow the same rules as **Apply**. Use **Reload** in F1 or reopen the LAN developer menu to see updated values. |

Both profiles stay outside Git and LAN sync. The [original configuration](addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_config.lua) defines the match time limit and banned models. Use [sound pack selection](#installing-the-sound-pack) to choose taunts and [Taunt access](#taunt-access) to set permissions.

### Map-specific settings

The server starts with the gamemode and map script defaults, then applies `garrysmod/data/prop_hunt/settings.json`, then `garrysmod/data/prop_hunt/maps/<map>.json`. Use the lowercase map name without `.bsp`. Omitted keys inherit the previous layer.

For example, put the following in `garrysmod/data/prop_hunt/maps/gm_construct.json` to allow 20 seconds of hiding and disable SMG grenades on that map.

```json
{
  "hide": 20,
  "hunterGrenades": 0
}
```

Saving records only values that differ from the inherited settings. Future changes to shared defaults still reach every setting you left unchanged. The previous map file is backed up in `prop_hunt/maps/backups/<map>.json` under the server's data folder.

After editing either file by hand, run `ph_config_reload` in the server console. The map save button refuses to overwrite unreviewed file changes. To remove a map's overrides, move its profile out of the maps folder and run `ph_config_reload`.

Run `lua tests/map_settings.lua` for profile checks. For the [dedicated test](tests/map_settings_server.lua), use a disposable server with the three data files listed in the test header. Load the test in `garrysmod/lua/autorun/server/` and start on `gm_construct` with `-ip 127.0.0.1 -port 27184 -strictportbind +sv_lan 1 +sv_hibernate_think 1 +hostname PH-MapConfig-Test +gamemode prop_hunt`. Expect 13 passes and `[PH53] DONE` after a trip to `gm_flatgrass` and back.

## LAN developer menu

The optional [developer add-on](addons/ph_dev_menu) uses the configuration built into this [version of Prop Hunt](addons/prophunt_original). It is separate from the Workshop package.

Install both add-ons from this checkout together and start the LAN server. Join as a superadmin or listen-server host and type **`!phdev`** in chat or **`phdev`** in the game console. To assign a key, use `bind F6 phdev` only if that key is free.

| Control | When it takes effect |
| --- | --- |
| −30 s or +30 s | Immediately changes the current round clock. At least five seconds must remain for hunting. |
| Wrong prop penalty | On **Apply** |
| Hunter kill bonus | On **Apply**. Set to 0 to disable healing. |
| Taunt cooldown | The next taunt played after **Apply**. A running cooldown keeps its original duration. |
| Auto-taunt interval | On **Apply**. A changed value starts a new countdown. Set to 0 for **Off**. |
| Hunter health and SMG grenades | Next round after **Apply**. The menu shows the queued values. |
| Total round time and hiding time | Next round after **Apply**. The hiding period counts toward the total. |
| Between rounds | Next break after **Apply** |
| Movement bounds | Local preview of your own prop's movement hull. Toggle it off in the same menu. |

**Revert** discards unsaved edits. **Defaults** stages the settings from startup or the last successful profile reload. **Apply** changes this map only. The server rejects invalid or outdated edits and denies menu access when `sv_lan` is off.

For a temporary tester, run `phdev_grant` in the **server console** to list connected players. Run `phdev_grant <user ID>` to open the menu for that player or `phdev_revoke <user ID>` to withdraw temporary access. Access ends on disconnect or map load. These commands do not change ULX groups.

Run `lua tests/phdev.lua` with Lua 5.4 from the repository root for simulated client and server checks.

## Standalone prototype

A standalone hide-and-seek gamemode built on Garry's Mod's built-in `base` gamemode. It has no dependency on Prop Hunt: Enhanced, X2Z, Fretta, or ULX.

This archived prototype has a menu entry and loads shared Lua on both the server and client. For playable teams, rounds and disguises, install [Prop Hunt v1.0](#steam-workshop-build).

### Try the standalone build

1. Close Garry's Mod and copy [`gamemodes/ph_standalone`](gamemodes/ph_standalone) into your game's `garrysmod/gamemodes/` directory.
2. Start Garry's Mod and select **Prop Hunt Standalone** in the gamemode menu.
3. Start a local game on `gm_construct`. Look for `[Prop Hunt Standalone] Client loaded` in the developer console.

For a dedicated server, use `+gamemode ph_standalone +map gm_construct` in the launch options. Individual maps may require extra content.

### Prototype layout

| File | Purpose |
| --- | --- |
| [ph_standalone.txt](gamemodes/ph_standalone/ph_standalone.txt) | Gamemode identifier, base, and menu settings |
| [init.lua](gamemodes/ph_standalone/gamemode/init.lua) | Server entry point and files sent to clients |
| [cl_init.lua](gamemodes/ph_standalone/gamemode/cl_init.lua) | Client entry point |
| [shared.lua](gamemodes/ph_standalone/gamemode/shared.lua) | Definitions used on both sides |

For the complete v1.0 game, use [Prop Hunt (Hide'n'Seek)](#steam-workshop-build). The standalone prototype is separate from the release.
