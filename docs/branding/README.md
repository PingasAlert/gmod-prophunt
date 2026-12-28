# Prop Hunt artwork

The README banner shows a Combine Elite chasing a wooden crate through `ph_office`. We staged the scene in Garry's Mod using the game's models, custom cartoon limbs and a Derma-style title in Roboto.

The main menu logo pairs the title with both characters from the banner. The gamemode icon uses the running crate alone so its pose stays visible at 24 pixels.

The main menu rotates through [32 scenes on eight Prop Hunt maps](#menu-backgrounds). The four screenshots from the [original Hide'n'Seek release](../../addons/prophunt_original/README.md) dated March 31, 2013 are archived in [sources](sources) for the social preview and Workshop thumbnail. See the [upstream license](../../addons/prophunt_original/COPYNG).

| Destination | Asset | Source |
| --- | --- | --- |
| Repository README | [1280 × 480 banner](readme.png) | Staged chase in the `ph_office` hallway |
| GitHub social preview | [1280 × 640 preview](github.png) | [Picture frame chase](sources/2013-03-31_00003.jpg) |
| Steam Workshop | [512 × 512 thumbnail](workshop.jpg) | [Doll on the barrel](sources/2013-03-31_00005.jpg) |
| Main menu | [506 × 128 logo](../../addons/prophunt_original/gamemodes/prop_hunt/logo.png) | Derma title, Combine Elite and running crate on a transparent background |
| Gamemode picker and server browser | [32 × 32 icon](../../addons/prophunt_original/gamemodes/prop_hunt/icon24.png) | Running crate on Derma blue |

The README displays the banner directly. Set the [GitHub social preview](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repositorys-social-media-preview) separately in repository settings. Use the baseline 4:2:0 JPEG for [Workshop publishing](https://wiki.facepunch.com/gmod/Workshop_Addon_Creation).

## Menu backgrounds

These 1920 × 1080 stills were staged in Garry's Mod with posed models, custom lighting and multiple camera samples for depth of field. Garry's Mod picks images from the [backgrounds folder](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds) and adds its own pan and zoom. The numbers below identify scenes for review. The game randomizes playback.

| Map | Scenes |
| --- | --- |
| `ph_office` | [01 Out of Order](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/01_out_of_order.jpg) · [02 Paper Jam](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/02_paper_jam.jpg) · [03 Spin Cycle](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/03_spin_cycle.jpg) · [04 One of the Lamps](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/04_one_of_the_lamps.jpg) · [05 The Board Meeting](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/05_the_board_meeting.jpg) |
| `ph_smallhouse` | [06 Breakfast of Champions](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/06_breakfast_of_champions.jpg) · [07 Melon Bath](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/07_melon_bath.jpg) · [08 The Last Soda](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/08_the_last_soda.jpg) · [09 Traffic School](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/09_traffic_school.jpg) · [10 Liftoff](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/10_liftoff.jpg) |
| `ph_backyard` | [11 Fragile](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/11_fragile.jpg) · [12 Offside](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/12_offside.jpg) · [13 Fresh Produce](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/13_fresh_produce.jpg) · [14 Taking Out the Trash](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/14_taking_out_the_trash.jpg) · [15 Catch of the Day](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/15_catch_of_the_day.jpg) |
| `ph_house_7337` | [16 Spare Parts](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/16_spare_parts.jpg) · [17 School Crossing](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/17_school_crossing.jpg) · [18 Barrel Barbecue](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/18_barrel_barbecue.jpg) · [19 Garage Band](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/19_garage_band.jpg) |
| `ph_clue_v2` | [20 Mind the Stairs](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/20_mind_the_stairs.jpg) · [21 Checkmate](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/21_checkmate.jpg) · [22 Cellar Service](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/22_cellar_service.jpg) · [23 The Wrong Briefcase](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/23_the_wrong_briefcase.jpg) |
| `ph_dirtydiner` | [24 Fast Food](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/24_fast_food.jpg) · [25 The House Special](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/25_the_house_special.jpg) · [26 Just a Small Coffee](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/26_just_a_small_coffee.jpg) |
| `ph_motel_blacke_v3` | [27 Checking In](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/27_checking_in.jpg) · [28 Skeleton Crew](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/28_skeleton_crew.jpg) · [29 Do Not Disturb](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/29_do_not_disturb.jpg) |
| `ph_theater` | [30 Box Office](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/30_box_office.jpg) · [31 Curtain Call](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/31_curtain_call.jpg) · [32 The Prop Strikes Back](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/32_the_prop_strikes_back.jpg) |

## Rebuild the exports

The [renderer](../../tools/render_branding.cjs) copies the finished README banner unchanged and rebuilds the social preview, Workshop thumbnail, logo and icon. The menu backgrounds are finished stills. Run these commands from the repository root with Node.js 20 and the path to your local `garrysmod` folder.

```powershell
npm install --prefix build/branding --no-save --ignore-scripts @napi-rs/canvas@0.1.80
node tools/render_branding.cjs "C:\Program Files (x86)\Steam\steamapps\common\GarrysMod\garrysmod"
```

The cutout paths use the 1280 × 480 banner's coordinates. If the scene changes, update the paths in the renderer. Review the five files under `build/branding/` before copying them to the destinations above. Check the title against light and dark scenes and the icon at both 24 and 32 pixels.
