# Prop Hunt for Garry's Mod

A standalone hide-and-seek gamemode built on Garry's Mod's built-in `base` gamemode. It has no dependency on Prop Hunt: Enhanced, X2Z, Fretta, or ULX.

**Development status** — The project has a menu entry and loads shared Lua on both the server and client. Teams, rounds, and disguises are still to come.

## Try the development build

1. Close Garry's Mod and copy [`gamemodes/ph_standalone`](gamemodes/ph_standalone) into your game's `garrysmod/gamemodes/` directory.
2. Start Garry's Mod and select **Prop Hunt Standalone** in the gamemode menu.
3. Start a local game on `gm_construct`. Look for `[Prop Hunt Standalone] Client loaded` in the developer console.

For a dedicated server, use `+gamemode ph_standalone +map gm_construct` in the launch options. Individual maps may require extra content.

## Project layout

| File | Purpose |
| --- | --- |
| [ph_standalone.txt](gamemodes/ph_standalone/ph_standalone.txt) | Gamemode identifier, base, and menu settings |
| [init.lua](gamemodes/ph_standalone/gamemode/init.lua) | Server entry point and files sent to clients |
| [cl_init.lua](gamemodes/ph_standalone/gamemode/cl_init.lua) | Client entry point |
| [shared.lua](gamemodes/ph_standalone/gamemode/shared.lua) | Definitions used on both sides |

The first playable milestone is a two-player round where a prop can disguise itself, a hunter can find it, and the teams swap after the result.
