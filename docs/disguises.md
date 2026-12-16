# Disguise mechanics and movement bounds

## What happens when a Prop changes shape

1. [The Prop class](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/player_class/class_prop.lua) hides the player model and creates one owned `ph_prop` with 100 HP.
2. [PlayerUse](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/init.lua) checks the player's state, the target's class, model and physics, and the banned model list. It copies the model and skin onto the existing disguise. It scales health by volume and preserves the fraction remaining.
3. [The hull code](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_hulls.lua) checks clearance before changing the model or health. It centers the model over the player's feet and sets matching standing and crouched boxes. The server sends both horizontal half-extents and the height to the owner. [The client](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_init.lua) also uses the height for the third-person view.
4. With rotation support enabled, [the rotation hook](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/rotation_lock.lua) follows view yaw until locked. With support disabled the box follows body yaw. If the new footprint would overlap a solid obstacle, the disguise keeps the previous angle.
5. [The disguise entity](../addons/prophunt_original/gamemodes/prop_hunt/entities/entities/ph_prop/init.lua) handles damage and keeps fractional health. Death, disconnect and respawn call [RemoveProp](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_player.lua) to clear the entity and rotation state.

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

Phase 2.3 uses the copied model's physics shape for line traces. During a disguise, the server excludes the invisible owner from traces using the in-vehicle collision group and restores the previous group on removal. The movement hull stays separate. This group also affects other interactions, so check map triggers, moving platforms and third-party player traces during live testing.

On `gm_flatgrass`, the [hit registration test](../tests/hit_registration.lua) compared each disguise with a stationary physics object of the same model and angle. Each case samples three 13 × 13 grids. The six cases cover a can, barrel, couch at 0° and 45°, a table at 90° and a change back to the can. All 3,042 samples agreed on hits and misses, with no owner interceptions or depth differences over half a unit. The reference is the object's physics mesh. Fine visual details can differ, and the test does not simulate network latency.

To repeat, use the disposable server setup below with `tests/hit_registration.lua` instead of `tests/disguises.lua`, hostname `PH-Hit-Test` and map `gm_flatgrass`. Expect seven `[PH23] PASS` lines followed by `[PH23] DONE`. The final check covers movement and collision group restoration after death.

## Next changes to test

- **2.4** Extend the existing [clearance check](https://wiki.facepunch.com/gmod/util.TraceHull) tests to other players, moving obstacles, slopes and tight doorways. Check movement and camera behavior with a human client.

## Repeat the diagnostic

Copy [tests/disguises.lua](../tests/disguises.lua) into `garrysmod/lua/autorun/server/` on an empty disposable dedicated server with the original gamemode add-on and default settings. Launch with these arguments.

```text
-game garrysmod -console -condebug -ip 127.0.0.1 -port 27184 -strictportbind +sv_lan 1 +hostname PH-Disguise-Test +maxplayers 8 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_construct
```

Two bots start a round. Look for `[PH21] DONE` in the console. A size difference over half a unit on any axis or a failed behavior check prints `REVIEW`. Stop the disposable server after the run.
