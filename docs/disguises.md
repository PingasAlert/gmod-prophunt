# Phase 2.1 — Disguise review

## What happens when a Prop changes shape

1. [The Prop class](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/player_class/class_prop.lua) hides the player model and creates one owned `ph_prop` with 100 HP.
2. [PlayerUse](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/init.lua) checks the player's state, the target's class, model and physics, and the banned model list. It copies the model and skin onto the existing disguise. It scales health by volume and preserves the fraction remaining.
3. The server sets the standing and crouched movement boxes. Its `SetHull` message sends a single horizontal half-width, a height and the displayed HP. [The client](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_init.lua) rebuilds a square footprint and uses the height for the third-person view.
4. With rotation support enabled, [the rotation hook](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/rotation_lock.lua) positions the disguise at the player's feet and follows view yaw until locked. Turning leaves the movement box unchanged.
5. [The disguise entity](../addons/prophunt_original/gamemodes/prop_hunt/entities/entities/ph_prop/init.lua) handles damage and keeps fractional health. Death, disconnect and respawn call [RemoveProp](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_player.lua) to clear the entity and rotation state.

## Measurements on gm_construct

The diagnostic compares the source object's unrotated bounding box with the player's standing hull. Dimensions are X × Y × Z in Source units. These measurements describe movement and do not establish where hits register.

| Object | Model bounds | Player hull |
| --- | --- | --- |
| Can | 3.84 × 4.35 × 7.36 | 4 × 4 × 4 |
| Barrel | 29.00 × 29.00 × 45.56 | 30 × 30 × 45 |
| Couch | 45.32 × 77.37 × 32.95 | 78 × 78 × 16 |

Standing and crouched hulls matched for all three. The couch and can were about half their expected height because the code uses the top coordinate alone. The square footprint also added about 33 units along the couch's narrow axis.

The test placed a fixed obstacle above the can. A server hull trace confirmed the can fit and the barrel would overlap the obstacle. The server still applied the barrel transformation and changed the player's hull and health.

## Next changes to test

- **2.2** Start with the full height, `maxs.z - mins.z`, and independent horizontal extents. Account for the model origin and yaw. [Player:SetHull](https://wiki.facepunch.com/gmod/Player:SetHull) uses a world-aligned box, so the footprint required at 90° can differ from the one at 0°. Send matching dimensions to the client and check the camera height.
- **2.3** Test hit registration separately. Include objects with empty space between their legs, a rotated couch and a round barrel.
- **2.4** Check the proposed hull with a server-side [util.TraceHull](https://wiki.facepunch.com/gmod/util.TraceHull) before applying any change that expands the box. If there is no room, keep the previous model, position, health and collision bounds. Repeat against walls, ceilings and other players.

## Repeat the diagnostic

Copy [tests/disguises.lua](../tests/disguises.lua) into `garrysmod/lua/autorun/server/` on an empty disposable dedicated server with the original gamemode add-on and default settings. Launch with these arguments.

```text
-game garrysmod -console -condebug -ip 127.0.0.1 -port 27184 -strictportbind +sv_lan 1 +hostname PH-Disguise-Test +maxplayers 8 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_construct
```

Two bots start a round. Look for `[PH21] DONE` in the console. A size difference over one unit on any axis or a failed behavior check prints `REVIEW`. The one-unit tolerance is a diagnostic aid for rounding. Stop the disposable server after the run.
