# Prop Hunt for Garry's Mod

![Prop Hunt Hide'n'Seek. A Combine Elite chases a wooden crate in boots through the ph_office hallway.](docs/branding/readme.png)

## Features

These features are in the [development build](https://github.com/PingasAlert/gmod-prophunt/tree/codex/phase-6-9-menu-artwork#readme). Select a banner to view it at full size.

<p align="center">
  <a href="docs/branding/features/01-improved-prop-collision.png"><img src="docs/branding/features/01-improved-prop-collision.png" width="49%" alt="Improved Prop Collision. Hide in tighter spaces. A Combine Elite studies the collision hull around a soda can."></a>
  <a href="docs/branding/features/02-prop-selector.png"><img src="docs/branding/features/02-prop-selector.png" width="49%" alt="Prop Selector. Preview your next disguise. Kleiner stands in his in-game T-pose beside six disguises in the Prop Selector."></a>
</p>

<p align="center">
  <a href="docs/branding/features/03-free-camera.png"><img src="docs/branding/features/03-free-camera.png" width="49%" alt="Free Camera. Look around without turning. A camera orbits a wooden crate."></a>
  <a href="docs/branding/features/04-hit-registration.png"><img src="docs/branding/features/04-hit-registration.png" width="49%" alt="Hit Registration. Shoot through the gaps. A crosshair finds a garden gnome under a chair."></a>
</p>

<p align="center">
  <a href="docs/branding/features/05-moving-sprays.png"><img src="docs/branding/features/05-moving-sprays.png" width="49%" alt="Moving Sprays. Pick a color and a motion. An officer inspects three sprays on a brick wall."></a>
  <a href="docs/branding/features/06-points-shop.png"><img src="docs/branding/features/06-points-shop.png" width="49%" alt="Points Shop. Spend GPoints on cosmetics. A Hunter wearing a traffic cone compares a melon and a box."></a>
</p>

<p align="center">
  <a href="docs/branding/features/07-roll-the-dice.png"><img src="docs/branding/features/07-roll-the-dice.png" width="49%" alt="Roll the Dice. Try your luck this round. Two Hunters react to a pair of dice by the fireplace."></a>
  <a href="docs/branding/features/08-taunt-menu.png"><img src="docs/branding/features/08-taunt-menu.png" width="49%" alt="Taunt Menu. Play a sound. Bust a move. An officer dances to a tabletop radio."></a>
</p>

<p align="center">
  <a href="docs/branding/features/09-map-voting.png"><img src="docs/branding/features/09-map-voting.png" width="49%" alt="Map Voting. Choose the next map. Two Hunters inspect pinned photos of ph_office and ph_backyard."></a>
  <a href="docs/branding/features/10-player-models.png"><img src="docs/branding/features/10-player-models.png" width="49%" alt="Player Models. Choose your Hunter model. Three Hunter models stand shoulder to shoulder."></a>
</p>

<p align="center">
  <a href="docs/branding/features/11-cosmetics-and-trails.png"><img src="docs/branding/features/11-cosmetics-and-trails.png" width="49%" alt="Cosmetics &amp; Trails. Leave a trail as a Hunter. Two Hunters run past a staircase with plasma and electric trails."></a>
  <a href="docs/branding/features/12-in-game-hud.png"><img src="docs/branding/features/12-in-game-hud.png" width="49%" alt="In-Game HUD. Track health, time and rounds. The HUD shows 200 health and the remaining round time."></a>
</p>

<p align="center">
  <a href="docs/branding/features/13-spectator-mode.png"><img src="docs/branding/features/13-spectator-mode.png" width="49%" alt="Spectator Mode. Switch players and views. A spectator follows a Hunter tracking a watermelon."></a>
  <a href="docs/branding/features/14-server-tools.png"><img src="docs/branding/features/14-server-tools.png" width="49%" alt="Server Tools. Save settings for each map. A CRT displays the server’s round settings."></a>
</p>

## Original Hide'n'Seek

Development starts from [Kowalski7cc's original release source at b4fef29](https://github.com/kowalski7cc/prophunt-hidenseek-original/commit/b4fef293ac9c83058ffe814cd1fae521630d8fd1). The [original add-on](addons/prophunt_original) contains [Prop Hunt](addons/prophunt_original/gamemodes/prop_hunt), its [Fretta base](addons/prophunt_original/gamemodes/fretta), [credits](addons/prophunt_original/README.md), and the [upstream license](addons/prophunt_original/COPYNG). The import preserves all 103 distributed files. Only the upstream Git settings were omitted.

The server loads `prop_hunt` from `garrysmod/addons/prophunt_original`. The developer menu lives in a separate add-on. The standalone prototype below is archived for reference.

### Sync the LAN server

Run the first command from the repository root to preview changes. Run the second to apply them. Replace the example path with the folder containing `garrysmod`.

```powershell
py -3 tools/sync_lan.py "D:\GMod-PropHunt"
py -3 tools/sync_lan.py "D:\GMod-PropHunt" --apply
```

The script reads the working copies of tracked files in both add-ons, including uncommitted edits. It backs up files it replaces under the server's `backups` folder and verifies each copy. Server-only files stay in place. Sync runs on demand and leaves the server running.

The annotated tag `original-hidenseek-b4fef29` points to the untouched upstream commit. Its root corresponds to `addons/prophunt_original` in this project. This command exports the 103 original files with their original line endings, even on Windows. The developer menu stays separate.

```powershell
git -c core.autocrlf=false -c core.eol=lf archive --format=zip -o ../original-hidenseek.zip original-hidenseek-b4fef29 gamemodes addon.json README.md COPYNG
```

## LAN developer menu

The [developer add-on](addons/ph_dev_menu) runs alongside [PropHunt (Hide'n'Seek) – Original](https://steamcommunity.com/sharedfiles/filedetails/?id=135509255) and its bundled Fretta base. It leaves the original files intact.

Copy `addons/ph_dev_menu` to the server's `garrysmod/addons/` folder and restart the LAN server once. Join as a superadmin or listen-server host and type **`!phdev`** in chat or **`phdev`** in the game console. To assign a key, use `bind F6 phdev` only if that key is free.

| Control | When it takes effect |
| --- | --- |
| −30 s or +30 s | Immediately changes the current round clock. At least five seconds must remain for hunting. |
| Wrong prop penalty and taunt cooldown | On **Apply** |
| Total round time and hiding time | Next round after **Apply**. The hiding period counts toward the total. |
| Between rounds | Next break after **Apply** |
| Movement bounds | Local preview of your own prop's movement hull. Toggle it off in the same menu. |

**Revert** discards unsaved edits. **Defaults** stages the starting settings for this map. Press **Apply** to use them. Settings reset on map load. The server rejects invalid or outdated edits and denies access when `sv_lan` is off.

For a temporary tester, run `phdev_grant` in the **server console** to list connected players. Run `phdev_grant <user ID>` to open the menu for that player or `phdev_revoke <user ID>` to withdraw temporary access. Access ends on disconnect or map load. These commands do not change ULX groups.

Run `lua tests/phdev.lua` with Lua 5.4 from the repository root for simulated client and server checks.

## Standalone prototype

A standalone hide-and-seek gamemode built on Garry's Mod's built-in `base` gamemode. It has no dependency on Prop Hunt: Enhanced, X2Z, Fretta, or ULX.

**Development status** — The project has a menu entry and loads shared Lua on both the server and client. Teams, rounds, and disguises are still to come.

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

The first playable milestone is a two-player round where a prop can disguise itself, a hunter can find it, and the teams swap after the result.
