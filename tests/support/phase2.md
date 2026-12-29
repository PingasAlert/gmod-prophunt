# Phase 2 client verification

Use **two disposable Garry's Mod installs on the same PC** with matching copies of the add-on and map. This harness drives the real client with scripted inputs, spawns one bot and changes test accounts, round state and map entities. Keep both installs separate from live games and saved player data.

## Setup

1. In both installs, copy [phase2.lua](phase2.lua) to `garrysmod/lua/autorun/ph2_checks.lua`. Copy the six `phase2_*.lua` modules into `garrysmod/lua/phase2/`. Write exactly `run` without a newline to `garrysmod/data/ph2_test.txt` in each install.
2. Set a short hide period and round pause on the server. The test used 3 seconds of hiding, a 5-second pause and a 900-second round. Disable any join popup that would cover the game. Leave team swapping on.
3. Supply the server with `garrysmod/data/ph2_stairs.txt`, a JSON array of flights that climb along positive X. Each object needs the X coordinates of the first and last risers (`low`, `high`), the lane center (`y`) and the two landing heights (`bottom`, `top`). Allow 42 units of approach at both ends. For example, a flight of eight 8-unit steps with 16-unit treads could use `[{"low":0,"high":112,"y":0,"bottom":0,"top":64}]`.
4. Start the server after substituting the installed map name for `MAP`. Use separate loopback addresses because the engine can route packets to its own process on the default address. The cheat and local script flags are for latency simulation and local test code only.

```text
srcds_console_win64.exe -game garrysmod -console -condebug -port 27196 -strictportbind -nohltv -noworkshop -insecure -ip 127.0.0.3 +sv_allowcslua 1 +sv_cheats 1 +sv_hibernate_think 1 +sv_lan 1 +hostname PH-Phase2-Test +maxplayers 8 +gamemode prop_hunt +map MAP
gmod_win64.exe -game garrysmod -port 27185 -nohltv -ip 127.0.0.2 -strictportbind -insecure -condebug -windowed -w 1280 -h 720 -nojoy -noworkshop -novid -nosound +fps_max 70 +connect 127.0.0.3:27196
```

## Run

The client joins Props through the menu. The server adds a Hunter bot. After release, enter one command at a time on the dedicated server console. Wait for `[PH2 …] PASS` in its `garrysmod/console.log` before continuing. Inspect client timings and UI checks in the client log and corresponding `garrysmod/data/ph2_*.jpg` captures. Use `ph2_test cancel` to abort a case.

| Command | Requirements and checks |
| --- | --- |
| `ph2_test selector` | At least one small prop in the catalog. The test measures three echo times per latency setting, checks the active delay, drives Derma snapping and keyboard focus, and confirms exactly one change is spent. |
| `ph2_test unstuck` | Clear floor near a spawn. A frozen block traps a barrel. Both private replies must reach its owner and the rendered camera must recover its previous offset within one unit. |
| `ph2_test stairs` | For each supplied flight, a soda can walks and runs both ways in normal and orbit views. Check for any collapse over the entire pass, plus cumulative zoom-out and backward vertical travel between steps. |
| `ph2_test movers` | The map needs a locked and an unlocked rotating door and a flat breakable brush for the temporary lift. Check Use input, 72 units of travel each way and camera stability in normal and orbit views. |
| `ph2_test hazards` | Run last. A temporary damage volume checks health carryover. A lethal map `trigger_hurt` must eliminate each role in turn. Check the client kill feed and scoreboard as well as server credit and round results. |

Quit both disposable instances and remove or disable both marker files after testing. The fixtures live outside the shipped add-on.
