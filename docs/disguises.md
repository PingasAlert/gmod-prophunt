# Disguise mechanics and movement bounds

## What happens when a Prop changes shape

1. [The Prop class](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/player_class/class_prop.lua) hides the player model and creates one owned `ph_prop` with 100 HP.
2. [PlayerUse](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/init.lua) checks that the player is standing on the ground and using a physics prop. The server's `TryPropDisguise` checks the owner and source before copying the model and skin. It scales health by volume and preserves the fraction remaining.
3. [The hull code](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_hulls.lua) checks clearance before changing the model or health. It centers the model over the player's feet and sets matching standing and crouched boxes. The server sends both horizontal half-extents and the height to the owner. [The client](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_init.lua) also uses the height for the third-person view.
4. With rotation support enabled, [the rotation hook](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/rotation_lock.lua) follows view yaw until locked. With support disabled the box follows body yaw. If the new footprint would overlap a solid obstacle, the disguise keeps the previous angle.
5. [The disguise entity](../addons/prophunt_original/gamemodes/prop_hunt/entities/entities/ph_prop/init.lua) handles damage and keeps fractional health. Death, disconnect and respawn call [RemoveProp](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_player.lua) to clear the entity and rotation state.

## Prop eligibility

The original classes are `prop_physics` and `prop_physics_multiplayer`. A living Prop must own its disguise. The source must be visible, solid, at normal scale, and have a valid model, physics object, positive volume and usable bounds. Scaled objects are excluded because copying the model alone would give the disguise different dimensions. A rejected change leaves the current model, health and movement box intact. Holding E shows at most one rejection message per second.

Edit `BANNED_PROP_MODELS` in [sh_config.lua](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_config.lua) using full model paths. Both direct copies and E use the current list. Matching ignores capitalization, surrounding spaces, slash direction, repeated separators and a leading `./`. The server preserves the source path when applying a permitted model.

Run `lua tests/hulls.lua` for invalid source data and state preservation. For the [dedicated eligibility checks](../tests/eligibility.lua), use the disposable server setup below with `tests/eligibility.lua`, hostname `PH-Eligibility-Test` and map `gm_flatgrass`. Expect 11 `[PH211] PASS` lines and `[PH211] DONE`. The test temporarily bans the soda can in memory.

## Prop Selector

The native selector adapts the project's custom menu, model descriptions and filters. It runs without ULX or an external gamemode. Open with the selector key (**P** by default), `!propselector`, the legacy `!phepropselector` chat alias or `ph_propselector` in the console. Change the shortcut in [F1 → Controls](../README.md#keyboard-shortcuts) or disable it in the selector. The interface reuses a pool of preview panels and snaps windows to a 24-pixel grid or each other.

Hover over a prop to rotate it. The map icon marks props found on the current map. Narrow the list with search and the material filter, then sort by name or maximum HP. **Catalog order** returns to the server's original order. Right-click a prop for a larger preview, weight, material, description and model path. **Choose prop** and a left-click on the grid both use one change on success. Once you run out of changes, clicking a prop only opens its details.

The server looks up flavor text by model path, so a prop keeps its line whether it came from the map or the mounted catalog. To write a line for another model, use its lowercase directory and filename without `.mdl` in [sv_selector_lore.lua](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_selector_lore.lua). For example, `models/props_junk/popcan01a.mdl` uses `popcan01a` under `models/props_junk`. Unlisted models get a stable fallback. Run `lua tests/selector_features.lua` to check for duplicate or overlong lines.

The server measures curated models and searches the original thirteen model folders in small batches. It checks up to 39 candidates per folder and lists up to 160 discovered models and 256 map models alongside the curated set. The selector's original size and name filters can exclude some objects that you can still copy with E. Each card shows maximum HP. Changes preserve your remaining health percentage.

Each menu opening sends a compressed list with numeric IDs. The server checks the current player, offered ID, current bans, model, available space and remaining changes. Only successful changes count toward the five per round. Hunters, spectators and dead players cannot spend them.

Run `lua tests/selector_client.lua` for mocked input and panel checks. Run [tests/selector.lua](../tests/selector.lua) on an empty disposable server using the setup below with hostname `PH-Selector-Test` and map `gm_flatgrass`. The bots exercise the catalog, stale and invalid selections, bans, damage retention, the five-use limit and the next round. Verify the final layout in a connected client.

### Replace an object

Aim with the player's view, even in orbit mode. Use the selector button, **Walk + Use**, **Walk + Attack** or the legacy console command `phe_replaceprop`. The server traces up to 160 units. Normal E copies leave the object in place. Replacement removes the target from the current round after checking its eligibility, floor support, room to stand and a clear path for the new hull. Map cleanup restores map-placed objects. No map files are edited.

Use an upright, stationary, opaque physics prop that meets the selector's size and name limits. Named, owned, held, parented or constrained objects are excluded. The disguise copies the target's model, skin, material, color and yaw. The server preserves fractional health, enables rotation lock when available and charges one selector change. Failed attempts leave the player and target in place.

The full width and height of the new disguise must clear living players along the entire path, even when you can see the target. Touching edges are allowed. If a player blocks the path, you keep your health and selector use and can retry once the path clears.

Use the selector test setup with [tests/replacement.lua](../tests/replacement.lua) alone. Expect 16 passing checks, including direct replacement, a low obstacle, a Hunter blocking the path, a banned model, a named object, two different barrel angles and both input shortcuts.

### Reset to default

**Reset to default** restores the model you spawned with in a T-pose, along with the standing and ducking hulls. The server remembers that model for the whole life, so changing your [player model](../README.md#player-models) in F1 takes effect at the next spawn. A reset exits orbit and keeps an active rotation lock.

The server checks the full standing space first. Low ceilings, occupied spaces and attempts to reset twice cost no changes. A successful reset uses one of the five changes. The new maximum is 100 HP. For example, a one-HP prop with 75% health remaining returns with 75 HP.

Run `lua tests/selector_client.lua replace reset` to exercise both buttons with mocked VGUI. Run [tests/reset_default.lua](../tests/reset_default.lua) alone in the disposable selector setup. It temporarily changes the rotation support setting. The test checks clearance, ownership, fractional health, hull restoration, repeated use, lock behavior, recopying, death and the next round.

The selector, replacement and reset fixtures share a hostname. Install only one at a time. The default Derma layout was checked in local Garry's Mod at 640×480, 1280×720 and 1920×1080. At 1080p, choosing a barrel, resetting, replacing a nearby barrel, resetting again and choosing from search results took the counter from five to zero. At zero, both clicks opened details and the buttons that spend changes were disabled. The multiplayer fixtures used bots.

### Unstuck recovery

The server checks the current standing or crouching movement box four times per second. Recovery requires a sustained collision with a solid while the player stays within two units of the first blocked position. Standing still in a hiding place, touching a wall and sharing space with a passable player are safe. A player wedged in an open gap without penetrating anything cannot use this to teleport out.

During an active round, living Props and released Hunters recover automatically after two seconds of obstruction. Type **!unstuck** or use `ph_unstuck` to shorten that check to half a second. The reply is private. Both commands share a one-second request limit. A successful move starts a ten-second cooldown shared with automatic recovery. Changing disguise keeps this cooldown.

The server first checks for a shallow floor clip. If your upper body is caught in a ceiling, it checks for a floor directly below, up to 128 units down. The lower half of your movement box must have a clear path, and your whole body must fit at the landing.

If neither works, the server samples eight horizontal directions, nearest distances first, up to 48 units away. It checks the leading sides of the movement box along the route. Every landing needs space clear of other players and walkable ground under the center. Deeply embedded players and blocked exits can leave no safe option. Recovery never falls back to a spawn point or restores lost health.

Run `lua tests/unstuck.lua` for the timing, eligibility, command, ceiling and lifecycle tests. For a physics test, use the disposable dedicated server setup below with hostname `PH-Unstuck-Test` and map `gm_flatgrass`. Install [tests/unstuck_server.lua](../tests/unstuck_server.lua) alone in the test server's `garrysmod/lua/autorun/server`. Expect 21 passes and `[PH215] DONE`. The fixture tests a can, vending machine, barrel and Hunter, including ceiling clips with a clear, occupied or low landing. It uses real timers for automatic and chat recovery and advances the obstruction time for individual geometry checks.

## Measurements on gm_construct

The diagnostic compares the source object's unrotated bounding box with the player's standing hull. Dimensions are X × Y × Z in Source units. These measurements describe movement and do not establish where hits register.

| Object | Model bounds | Phase 2.1 hull | Phase 2.2 hull |
| --- | --- | --- | --- |
| Can | 3.84 × 4.35 × 7.36 | 4 × 4 × 4 | 4 × 4.5 × 7.5 |
| Barrel | 29.00 × 29.00 × 45.56 | 30 × 30 × 45 | 29 × 29 × 46 |
| Couch | 45.32 × 77.37 × 32.95 | 78 × 78 × 16 | 45.5 × 77.5 × 33 |

Phase 2.1 used only the top coordinate for height. Phase 2.2 subtracts the bottom coordinate and projects the full horizontal dimensions onto the world axes at the current yaw. [Player:SetHull](https://wiki.facepunch.com/gmod/Player:SetHull) uses a world-aligned box, so a diagonal couch still has empty corners. Full dimensions round outward to half units with a one-unit minimum.

The same measurements held on `gm_flatgrass`. Both standing and crouched boxes matched. The couch swapped width and depth at 90° and covered the diagonal at 45°. A fixed obstacle above the can blocked the barrel transformation, preserving the can's health and dimensions.

## Hit registration

Hunter shots use the copied model's physics shape. The server keeps the owner's normal movement hull and collision group for doors and platforms. It sets both [FSOLID_CUSTOMRAYTEST and FSOLID_CUSTOMBOXTEST](https://wiki.facepunch.com/gmod/Enums/FSOLID) on the hidden player. This lets crowbar swings and blast visibility checks reach the disguise. Only native damage to the disguise reduces its health, even when the engine also reports the same explosion on the player.

The server shrinks the invisible player's single bone and places it inside the starting model's torso. When copying a prop, a downward trace locates a surface in the middle of the model. The tiny owner hitbox sits just inside that surface, or at half height for a model with an open center. An exact shot through a gap can still intersect the tiny hitbox. Removal restores the original bone scale, position and collision flags.

On spawn and reset, the server freezes the starting model's [standing animation](https://wiki.facepunch.com/gmod/Entity:ResetSequence) and extends the arms into a T-pose. The legs and torso retain their standing hitboxes. Copying an object clears the arm adjustments. Independent disguises use [lag compensation](https://wiki.facepunch.com/gmod/Entity:SetLagCompensated). When rotation support is disabled, the default model follows its parent and uses the player's compensation.

On `gm_flatgrass`, the [hit registration test](../tests/hit_registration.lua) compared each disguise with a stationary physics object of the same model and angle. Each case samples three 13 × 13 grids in both directions. The six cases cover a can, barrel, couch at 0° and 45°, a table at 90° and a change back to the can. All 6,084 samples agreed on hits and misses, with no owner interceptions or depth differences over half a unit. The reference is the object's physics mesh. Fine visual details can differ, and the test does not simulate network latency.

To repeat, use the disposable server setup below with `tests/hit_registration.lua`, hostname `PH-Hit-Test` and map `gm_flatgrass`. Expect eight `[PH23] PASS` lines followed by `[PH23] DONE`. The first check covers Kleiner at seven heights. The final check covers movement and owner cleanup after death.

Run each weapon test separately with the same disposable server setup on `gm_flatgrass`. Both use real attacks by bots. Testing a remote player's aim under network delay still requires a connected client.

| Test | Hostname | Expected result |
| --- | --- | --- |
| [SMG, revolver, shotgun and crowbar](../tests/hunter_shots_server.lua) | `PH-Shots-Test` | Six passes and `[PH34S] DONE`, including an intentional miss, solid cover and a moving target. |
| [SMG grenades](../tests/hunter_grenade_server.lua) | `PH-Grenade-Test` | 13 passes and `[PH34G] DONE`. The first two blasts check direct damage, falloff and a distant kill. The third kills the last Prop and damages an ordinary barrel. With a 17 HP reward and a 5 HP penalty, the Hunter goes from 30 to 42 HP. |

## Doors and moving platforms

Only an accepted door use starts the one-second delay. Using buttons or copying props leaves the timer alone. The delay still covers all three door classes and resets on spawn.

The old in-vehicle collision group let moving doors pass through disguised players. A lift moved 96 units while the test Prop fell through or stayed behind. Keeping the original group lets Source carry the player and resolve obstructions. The disguise follows the player through the existing pose updates.

To repeat the [mover tests](../tests/movers.lua), use the disposable server setup below with `tests/movers.lua`, hostname `PH-Mover-Test` and map `gm_flatgrass`. The fixture spawns two bots, a sliding door, a swinging door and platforms. Source prints non-brush model notices for the temporary brush entities. Expect 21 `[PH29] PASS` lines followed by `[PH29] DONE`. The checks cover a can, barrel and vending machine, both directions of platform travel, a wall behind the player, rotation and disguise alignment. Check map-specific locks, scripted door behavior and rider camera smoothness separately with a LAN client.

## Hammer map hazards

The [server hazard handler](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_hazards.lua) checks the attacking entity during a round. It supports `trigger_hurt`, `point_hurt`, `env_laser`, `env_beam`, `env_explosion`, `env_fire`, `func_rotating`, sliding and rotating doors, linear movers, trains and platforms. Damage credited to a player, a separate flame entity or the world still follows the existing rules. A map that routes damage through one of those sources may behave differently.

Hunters take engine damage. Props lose fractional disguise health whether the hazard hits the player or the visible copy. On each server tick, the handler pairs hits from the same source on the two entities and uses the first hit's damage. Independent traps and repeated pulses still count. Changing model preserves the remaining percentage. Eliminations count once, clear the disguise and participate in round scoring without awarding a Hunter kill or health bonus.

Run [tests/hazards.lua](../tests/hazards.lua) using the disposable server setup below, hostname `PH-Hazard-Test` and map `gm_flatgrass`. Expect 19 `[HZ] PASS` lines and `[HZ] DONE`. Two bots swap teams over two rounds. Real `trigger_hurt` volumes and a `point_hurt` input exercise engine damage. The laser and rotating brush checks inject damage with those entities as the source. They do not test beam geometry or the timing of a specific map's outputs.

For a LAN check, enter a trap as a disguised Prop, leave it and change models. Confirm the health percentage stays the same. Check the death notice and scoreboard for both teams, including a trap that eliminates the last player on a team.

## Movement delay

Tested commit `cf18329` on a disposable `gm_flatgrass` server. A barrel moved back and forth at 250 units per second. The server's [Think hook](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/rotation_lock.lua) placed the model before player movement. At the end of movement it trailed by one 15 ms tick, or 3.75 units at full speed. A second position update during `PlayerPostThink` eliminated that gap in 209 moving samples.

One LAN client sampled the X positions of its own barrel and another bot's barrel during steady movement. The time equivalents below are distances divided by speed, not ping measurements.

| Client view | Original, 2,634 frames | Temporary server update, 2,702 frames |
| --- | --- | --- |
| Own barrel | 33.74 units behind (135 ms) | 44.99 units behind (180 ms) |
| Other barrel | 11.25 units ahead (45 ms) | 0.06 units apart on average |

The [camera](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_init.lua) follows the local player's [predicted movement](https://wiki.facepunch.com/gmod/Prediction). The server now updates the disguise after movement. For the owner, the [disguise renderer](../addons/prophunt_original/gamemodes/prop_hunt/entities/entities/ph_prop/cl_init.lua) draws at the predicted feet with the model offset rotated by the accepted yaw, then clears the render override. Other players see the server pose. Collision and hit registration remain on the server.

### Verification after both fixes

On a private LAN server, one game client and three bots tested straight movement with a barrel and turns with a couch, both unlocked and locked. Temporary instrumentation measured the model immediately before drawing. Position errors below are in Source units.

| Scenario | Owner draw samples | Maximum owner error | Maximum remote error |
| --- | ---: | ---: | ---: |
| Barrel | 108 | 0.0000 | 0.1351 |
| Couch turning | 106 | 0.0000 | 0.1221 |
| Couch locked | 1,044 | 0.0000 | 0.1251 |

Server alignment error was zero at the recorded precision in 2,066 moving samples, and the locked angle held. A separate comparison across five directions matched the reference barrel on all 2,220 hit and miss decisions. The reference object itself missed some center traces. This checks consistency with the game's physics mesh.

The dedicated hit registration test also checks for trailing movement before the next Think update.

### Disguise shadows

The original movement fix changed the local model's position inside `ENT:Draw`. By then the game could already have placed its ground shadow at the older network position. In a sideways barrel test, the two positions differed by about 47 Source units. Reversing direction moved the detached shadow to the opposite side.

The owner's client now prepares one predicted position in [PreRender](https://wiki.facepunch.com/gmod/GM:PreRender) and requests a [shadow update](https://wiki.facepunch.com/gmod/Entity:UpdateShadow) when that position changes. The model and its shadow use the same position until the end of the frame. The renderer clears the override even when the model was outside the view.

In an isolated game, all 1,695 samples taken before opaque drawing matched the expected model origin during movement. The test covered a barrel, couch, can and the default disguise. Separate screenshots confirmed the barrel's shadow stayed beneath it during a moving jump.

Run `lua tests/hulls.lua` to check movement, reversal, rotation offsets, flashlight passes, cleanup and spectator views. In game, strafe in both directions across a bright floor, jump and repeat in orbit mode. The shadow should follow the disguise and remain visible on the ground during the jump.

## Transformation clearance

Before changing a disguise or expanding its footprint on a turn, the server checks the proposed box against the map and solid objects with [a hull trace](https://wiki.facepunch.com/gmod/util.TraceHull). Player collision groups can exclude another player's body from that trace, so the server also checks for overlap with each living participant's current standing or crouched box. Spectators are ignored. Boxes can touch without overlapping.

If space is blocked, the previous model, skin, health, angle and hull remain in place. The player can try again once the area clears. The check uses the space available at the instant of the change. A door or platform that moves into the player afterward is a separate interaction.

The dedicated test covers a low ceiling, narrow gap, uphill edge, a second player and a moving object. It retries after blockers clear. Run `lua tests/hulls.lua` for the additional crouched player, observer and touching-face cases.

## Disguise health

Props start with 100 HP. Each copied model has a capacity of its physics volume divided by 250, limited to 1–200 HP. The disguise keeps the fraction of health remaining until the next hit. Only the HUD rounds up. For example, a player at 75% health sees 1 HP on a can, retains 0.75 HP internally and has 150 HP after switching to a 200 HP model.

Previously, changing from 1/100 HP to a model with a volume of 429 and back could leave 1.0000000000000002 HP. That displayed as 2 HP and let the player survive a one-point hit. The calculation now reuses the fraction and removes floating-point noise within 1e-12 of positive whole HP.

Run `lua tests/hulls.lua` for 4,000 changes across all starting health values from 1 to 100, fractional damage and the lethal hit. The dedicated server test in `tests/multiplayer.lua` checks that damage taken as a barrel persists through ten trips to a can and back.

## Rotation lock

Press **Reload** (R by default) to hold the disguise at its last safe angle. You can move, look around and copy another model while locked. Press Reload again to follow the camera. If there isn't enough room to turn, the model keeps its previous angle until the turn is safe. Each press gives a brief center-screen confirmation.

The rotation panel uses the native health display's background opacity. An open gray padlock means the disguise can turn. A closed padlock follows the health label's color, amber at 20 HP and above and red below 20 HP. The server sends the state only to the owner. The icon hides with the health HUD, while spectating and when rotation support is disabled. On narrow screens it moves above health to stay clear of the round bar. Run `lua tests/rotation_hud.lua` to check colors, visibility and placement.

The server sets up rotation when the Prop class creates the disguise. It checks `ph_rotation_support` on each update. Setting it to `0` clears the lock and follows body yaw, including when copying a new model. Setting it back to `1` restores camera tracking. A new life always starts unlocked.

To test, use the disposable server instructions below with [tests/rotation.lua](../tests/rotation.lua) as the only test script and `PH-Rotation-Test` as the hostname. The test changes the archived server setting. Expect 13 passes and `[PH26] DONE`. It drives Reload through bot commands and checks held input, camera turns, disguise changes, live settings and death. Run `lua tests/hulls.lua` for the blocked-turn case.

## Third-person camera

The camera follows the Prop's predicted feet and current aim. It eases changes in disguise height and checks clearance above the player before sweeping back up to 80 units. Obstructions shorten the view immediately. The camera eases back out after the obstruction clears. The owner's disguise is excluded from both sweeps.

Run `lua tests/camera.lua` for wall and ceiling clearance, size changes, movement, teleportation and recovery at 30 and 120 FPS. On an isolated `gm_flatgrass` client, the camera stopped about 32 units back with an oil drum 50 units behind the player and recovered to 80 after turning away.

### Stair movement

The camera pulls in immediately when obstructed. It waits for 32 units of level travel or a stationary pause of 0.18 seconds before easing out. That keeps it from zooming out between risers at walking speed. The camera counts height changes across multiple frames and tolerates a brief loss of ground contact within one step. Jumps and larger drops release the hold.

The camera smooths vertical changes within the player's step height while grounded. The horizontal position and aim follow the current frame. The camera's collision check shrinks to fit narrow disguises so a nearby riser doesn't pull the view into the player.

While the client interpolates a step, the edge of a small Prop's camera probe can briefly start inside the next riser. A zero-length camera arm would then stay pinned for the rest of the flight. The camera retries from the downhill side of the disguise using a narrower probe and sweeps toward the same target. The smoothed height offset gives the direction even when prediction briefly corrects a single frame in the opposite direction.

On a descending lift the rendered deck can lag behind the predicted rider. If the camera starts inside its supporting brush, the camera retries from just above the deck within one step of the original probe. The rest of the sweep still checks for walls and ceilings.

Run `lua tests/camera_stairs.lua` for 96 simulated soda-can runs and 64 more with interpolated steps, plus height corrections and a 30 FPS sprint over two risers in one frame. Run `lua tests/camera.lua` for lift overlap, obstacle recovery, jumps, drops and landings at several frame rates.

Earlier server-side tests on frozen blocks with a 20-unit tread and an 8-unit rise found no repeated camera extension at 65 units per second after the distance hold was added. The [client checks](#phase-2-client-verification) reproduced a separate problem on steeper stairs between floors.

For tall disguises, a vertical camera sweep that starts inside a landing gets a second try one probe radius higher, still inside the disguise. The second sweep checks for ceilings. If it also starts blocked, the camera stays retracted. On a vending machine, clean landings were smooth with both versions. Simulating a two-unit floor overlap for one frame reproduced the rebound with the old code. The revised camera recorded no upward rebound at 65 or 245 units per second in either normal or orbit view.

## Free camera orbit

As a living Prop, **right-click once** to orbit your disguise with the mouse. Click again to return to your aim. The toggle follows your Secondary Attack binding. The on-screen hint shows the exit control while the crosshair is hidden.

The camera stays centered on the disguise and uses the same obstacle checks as the normal view. Movement and Use (E) still follow your original aim. Exit orbit before trying to copy an object you spotted while looking around. Reload (R) controls rotation lock independently. Changing disguise keeps orbit active. Death, spectating, changing teams or starting a new life clears it.

Run `lua tests/camera.lua` for the input and camera checks and `lua tests/hulls.lua` for the spawn reset. In-game, test with rotation locked and unlocked. Hold the first click while looking around, release it, walk forward, then click again. Verify the camera stays in orbit until the second press and the Prop keeps its heading.

## Phase 2 client verification

One rendered Garry's Mod client joined an isolated dedicated server with a copy of the LAN map and one bot. The [test harness](../tests/support/phase2.md) drove the client and recorded camera samples, server state and screenshots. The latency test added delay on the same PC. Two-player testing with friends is tracked separately.

| Check | In-game result |
| --- | --- |
| Stair camera | A soda can walked at 65 units/s and ran at 270 units/s, up and down three flights between floors in normal and orbit views. Camera collapses fell from 20 of 24 passes to zero. Across 2,557 frames between steps, the final run recorded no repeated zoom-out or vertical reversal to 0.01 units. |
| Doors and lift | Use left a locked map door at 0° and opened an unlocked one to 90°. A temporary brush lift carried the can 72 units up and back down in each view. The camera stayed 80 units back. |
| Map hazards | A temporary damage volume reduced barrel health. Switching to a watermelon preserved the percentage. The map's train trap killed the last Prop and then the last Hunter. Each death produced one visible notice, one scoreboard death and one win for the opposing team, with no kill credit. |
| Prop Selector | With a 262-entry catalog and a 71 ms median round trip, cards appeared in 206 ms and reopened in 106 ms. The grid and details panel snapped together and moved together. The shortcut respected search focus and selecting a card spent one change. |
| Unstuck | A frozen block trapped a barrel. Both chat replies went only to the requesting player. The barrel moved about 8 units, kept its health and recovered the same camera offset at full distance. |

## Repeat the diagnostic

Copy [tests/disguises.lua](../tests/disguises.lua) into `garrysmod/lua/autorun/server/` on an empty disposable dedicated server with the original gamemode add-on and default settings. Launch with these arguments.

```text
-game garrysmod -console -condebug -ip 127.0.0.1 -port 27184 -strictportbind +sv_lan 1 +hostname PH-Disguise-Test +maxplayers 8 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_construct
```

Two bots start a round. Look for `[PH21] DONE` in the console. A size difference over half a unit on any axis or a failed behavior check prints `REVIEW`. Stop the disposable server after the run.
