# Prop Hunt artwork

The README banner shows a Combine Elite chasing a wooden crate through `ph_office`. We staged the scene in Garry's Mod using the game's models, custom cartoon limbs and a Derma-style title in Roboto.

The social preview, Workshop thumbnail and Hunter icon use screenshots from the [original Hide'n'Seek release](../../addons/prophunt_original/README.md) dated March 31, 2013. See the [upstream license](../../addons/prophunt_original/COPYNG).

| Destination | Asset | Source |
| --- | --- | --- |
| Repository README | [1280 × 480 banner](readme.png) | Staged chase in the `ph_office` hallway |
| GitHub social preview | [1280 × 640 preview](github.png) | [Picture frame chase](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/2013-03-31_00003.jpg) |
| Steam Workshop | [512 × 512 thumbnail](workshop.jpg) | [Doll on the barrel](../../addons/prophunt_original/gamemodes/prop_hunt/backgrounds/2013-03-31_00005.jpg) |
| Main menu | [346 × 128 logo](../../addons/prophunt_original/gamemodes/prop_hunt/logo.png) | Title on a transparent background |
| Gamemode picker and server browser | [32 × 32 icon](../../addons/prophunt_original/gamemodes/prop_hunt/icon24.png) | Hunter's helmet from the picture frame chase |

The README displays the banner directly. Set the [GitHub social preview](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repositorys-social-media-preview) separately in repository settings. Use the baseline 4:2:0 JPEG for [Workshop publishing](https://wiki.facepunch.com/gmod/Workshop_Addon_Creation). Only the logo and icon belong in the [gamemode folder](https://wiki.facepunch.com/gmod/Gamemode_Creation).

## Rebuild the exports

The [renderer](../../tools/render_branding.cjs) copies the finished README banner unchanged and rebuilds the other four images. Run these commands from the repository root with Node.js 20 and the path to your local `garrysmod` folder.

```powershell
npm install --prefix build/branding --no-save --ignore-scripts @napi-rs/canvas@0.1.80
node tools/render_branding.cjs "C:\Program Files (x86)\Steam\steamapps\common\GarrysMod\garrysmod"
```

Review the five files under `build/branding/` before copying them to the destinations above. Check the title against light and dark scenes and the icon at both 24 and 32 pixels.
