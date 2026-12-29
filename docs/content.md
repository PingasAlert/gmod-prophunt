# Manage server content

Open **F1 → Server settings → Manage content** as a listen-server host or superadmin. Select a category, then search by name, ID, status, source or details. **Add** opens a form for the selected category. Select a row to disable, enable, remove or restore it. **Reload** fetches the live list. If another admin changes the list during an edit, review the new list before submitting again.

The editor covers all five [Points Shop categories](shop.md), [Moving Sprays](../README.md#moving-sprays) and [Roll the Dice](dice.md). Use [Taunt access](../README.md#taunt-access) for audio.

## What happens to purchases

| Action | What players see | What happens when the item returns |
| --- | --- | --- |
| Disable | The item disappears from the shop and stops displaying. | Enable it to restore access. Owners keep it. |
| Remove, keep ownership | The item disappears. The editor lists it as removed. | Restore it to give owners access again. |
| Remove and refund | The server clears ownership and equipment and credits owners. | Restoring the listing leaves refunds in place. Players can buy it again. |

Disabling or removing without a refund preserves the equipped choice unless the player switches to another item. Refunds return the recorded purchase price. For older purchases without a price record, the server uses the price at removal. Connected accounts settle immediately. Offline accounts settle on their next successful load, even if the listing has already returned. The account saves the balance, items and refund progress together so retries cannot credit the same purchase twice. Refunds are final. Sprays and rolls have no purchase to refund.

## Console and ULX

Use `ph_content` from the server console, or as a host or superadmin in the game console. With ULX installed, use **Cmds → Prop Hunt → phcontent** or `ulx phcontent`. The separate `ulx phcontent` permission defaults to superadmins and includes the ability to refund purchases. Grant it only to trusted staff. Granting `ulx phcvar` alone gives no item editing rights.

```text
ph_content badge list
ph_content badge list 2
ph_content badge disable 1
ph_content badge enable 1
ulx phcontent badge remove 1
ulx phcontent badge restore 1
ph_content rtd list
ulx phcontent rtd disable 1
```

Use `list [page]` to see six entries at a time, including removed entries. The actions `disable`, `enable`, `remove`, `restore` and `refund` take an ID. **Choose one removal action.** `remove` keeps ownership. `refund` removes the listing and repays owners in one operation. Shop IDs are permanent. Look up spray and roll IDs on the current map before acting. The server stores spray choices by file key and rolls by name.

### Add entries

Put the details in quotes in the console and separate fields with `|`. Omit optional fields at the end, or use two adjacent separators to leave an earlier field blank. The following examples use stock templates. The spray example requires the file described below.

```text
ph_content badge add "1|25|Scout Ace|icon16/star.png"
ph_content trail add "7|30|Mint Beam|80,255,165|7|trails/laser"
ph_content death add "11|35|Party Time|20,130,240"
ph_content hat add "15|40|Tiny Melon||0.4|7"
ph_content tag add "17|20|Tracker|100,150,240"
ph_content spray add "extras/bird.png"
ulx phcontent rtd add "both|speed|15|Quick Lap|Slow Lap"
```

- **Shop** entries begin with a built-in template ID from the same category, a whole price from 1 to 99,999 and a unique name. Append an icon path for badges, RGB for tags and particle effects, RGB, width and material for trails, or model path, scale and height for hats. The editor also has an optional icon field for every shop category. See [template IDs, names and asset limits](shop.md#add-server-cosmetics). Distribute custom models and materials with their dependencies.
- **Sprays** use a mounted file such as `garrysmod/materials/prop_hunt/sprays/extras/bird.png`. Enter only `extras/bird.png`. Use one subfolder, letters, numbers, underscores or hyphens, and a lowercase `.png` or `.vmt` extension. Keep the relative path within 64 characters. A matching VTF is registered with a VMT. Clients may need to reconnect for downloads. The 64 extra slots are separate from the 64 files automatically discovered directly in the sprays folder. A missing extra file stays out of the gallery until remounted and reloaded.
- **Rolls** take team, effect, percent, benefit name and drawback name. Choose `both`, `props` or `hunters` with `speed`, `jump` or `health`. Use `props` for `incoming` or `gravity` and `hunters` for `outgoing`. Choose 5–30 percent and two unique names up to 16 characters. Once added, each outcome can be controlled separately.

## Whole categories

Use the [feature switches](../README.md#feature-toggles) in the server console or through `ulx phcvar`. For example, `ulx phcvar ph_trails_enabled 0` turns off all trails without changing ownership or individual settings. Use `1` to enable them again. The parent `ph_cosmetics_enabled` switch also controls trails, hats and death effects. Use `ph_config_save_map` to retain switch changes for the map.

## Storage and recovery

Live edits apply across maps. The server writes `garrysmod/data/prop_hunt/content.json` and saves the previous version as `content_previous.json`. Keep the file and the player database together in backups, especially after refunds. Rolling back only the content file can lose pending refunds. If the file is damaged or manually changed, check the server console and correct it before restarting or changing maps.

The server loads existing `shop.json` and `dice.json` packs first. Editor additions share their limits of 20 custom items per shop category (16 KiB total) and 16 custom roll pairs (4 KiB total). Removed definitions remain reserved so restoring them is safe. Do not reuse IDs for unrelated items or rename a roll whose state must persist.

## Isolated check

Use a clean disposable dedicated server with this addon, ULib and ULX. Copy `tests/support/content_server.lua` to `garrysmod/lua/autorun/server/`, put a PNG at `garrysmod/materials/prop_hunt/sprays/extras/test.png` and write `run` without a newline to `garrysmod/data/prop_hunt_content_test.txt`. Keep the server empty.

```text
-game garrysmod -console -condebug -ip 127.0.0.1 -port 27196 -strictportbind -nohltv -noworkshop -insecure +sv_lan 1 +hostname PH-Content-Test +maxplayers 8 +sv_hibernate_think 1 +gamemode prop_hunt +map gm_construct
```

Check for `[PHContent] DONE` after the change to `gm_flatgrass`. Run `lua tests/content_editor.lua` and `lua tests/shop.lua` from the repository root for form, permission and refund checks.
