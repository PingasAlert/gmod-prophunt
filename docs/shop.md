# Points Shop review

The [built-in catalog](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_shop.lua) has 53 items plus nine trails for players with Team Fortress 2 mounted. Each tab opens cheapest first, including server additions. Equal prices use permanent item ID order. Existing prices, item IDs and ownership stay the same.

## Round scoring

A Prop kill earns 1 GPoint. Dying costs 1. Both teams earn 5 per player for a win and lose 5 per player for a loss. Draws settle kills and deaths only. The server adds the combined change once at round end and floors the resulting balance at zero. For example, a player starting with 0 who dies and wins finishes with 4. A Hunter starting with 3 who gets a kill and loses finishes with 0.

Only players who start on a team and stay on it through the result qualify. Solo practice, cancelled rounds, late joiners, spectators and bot accounts get no adjustment. See [GPoints scoring](../README.md#gpoints-scoring) for console and ULX controls.

## What players can afford

The examples assume the default rates, a starting balance of zero and no other purchases. Both columns count consecutive wins without dying. The first assumes no kills. The second assumes a Hunter gets one Prop kill per win. Losses and deaths can lengthen the time needed to save.

| ID | Slot | Item | GPoints | Wins at +5 | Hunter wins at +6 |
| ---: | --- | --- | ---: | ---: | ---: |
| 1 | Badge | Cardboard Box | 10 | 2 | 2 |
| 2 | Badge | Detective | 25 | 5 | 5 |
| 3 | Badge | Mechanic | 50 | 10 | 9 |
| 4 | Badge | Lightning | 75 | 15 | 13 |
| 5 | Badge | Ruby | 100 | 20 | 17 |
| 6 | Badge | Gold Star | 150 | 30 | 25 |
| 7 | Trail | Smoke | 30 | 6 | 5 |
| 8 | Trail | Laser | 50 | 10 | 9 |
| 9 | Trail | Plasma | 75 | 15 | 13 |
| 10 | Trail | Electric | 100 | 20 | 17 |
| 11 | Death effect | Confetti | 25 | 5 | 5 |
| 12 | Death effect | Sparks | 50 | 10 | 9 |
| 13 | Death effect | Bubbles | 75 | 15 | 13 |
| 14 | Cosmetics | Traffic Cone | 40 | 8 | 7 |
| 15 | Cosmetics | Watermelon | 60 | 12 | 10 |
| 16 | Cosmetics | Box Hat | 80 | 16 | 14 |
| 17 | Chat tag | Decoy | 10 | 2 | 2 |
| 18 | Chat tag | Sleuth | 25 | 5 | 5 |
| 19 | Chat tag | Mimic | 40 | 8 | 7 |
| 20 | Chat tag | Trickster | 60 | 12 | 10 |
| 21 | Chat tag | Mastermind | 100 | 20 | 17 |
| 22 | Death effect | Block Fall | 75 | 15 | 13 |
| 23 | Death effect | Last Fart | 25 | 5 | 5 |
| 24 | Chat tag | MR HIGGLESWORTH | 50 | 10 | 9 |
| 25 | Trail | Tube | 30 | 6 | 5 |
| 26 | Trail | Physics Beam | 50 | 10 | 9 |
| 27 | Trail | Hearts | 50 | 10 | 9 |
| 28 | Trail | LOL | 50 | 10 | 9 |
| 30 | Trail (TF2) | BLU Tube | 50 | 10 | 9 |
| 31 | Trail (TF2) | RED Tube | 50 | 10 | 9 |
| 32 | Trail (TF2) | White Tube | 50 | 10 | 9 |
| 33 | Trail (TF2) | BLU Arrow Trail | 50 | 10 | 9 |
| 34 | Trail (TF2) | RED Arrow Trail | 50 | 10 | 9 |
| 35 | Trail (TF2) | BLU Wave | 50 | 10 | 9 |
| 36 | Trail (TF2) | RED Wave | 50 | 10 | 9 |
| 37 | Trail (TF2) | Australium | 50 | 10 | 9 |
| 38 | Trail (TF2) | Generic | 50 | 10 | 9 |
| 29 | Trail | My GMod spray | 75 | 15 | 13 |
| 39 | Cosmetics | Pop Can | 10 | 2 | 2 |
| 40 | Cosmetics | Coffee Break | 15 | 3 | 3 |
| 41 | Cosmetics | Old Boot | 20 | 4 | 4 |
| 42 | Cosmetics | Takeout | 20 | 4 | 4 |
| 43 | Cosmetics | Milk Jug | 25 | 5 | 5 |
| 44 | Cosmetics | Paint Can | 25 | 5 | 5 |
| 45 | Cosmetics | Mini Crate | 30 | 6 | 5 |
| 46 | Cosmetics | Potted Cactus | 30 | 6 | 5 |
| 47 | Cosmetics | Hat Trick | 35 | 7 | 6 |
| 48 | Cosmetics | Lampshade | 35 | 7 | 6 |
| 49 | Cosmetics | Bucket Helm | 40 | 8 | 7 |
| 50 | Cosmetics | Chef Hat | 40 | 8 | 7 |
| 51 | Cosmetics | Checkmate | 45 | 9 | 8 |
| 52 | Cosmetics | Fire Hazard | 45 | 9 | 8 |
| 53 | Cosmetics | Channel 17 | 50 | 10 | 9 |
| 54 | Cosmetics | World Tour | 50 | 10 | 9 |
| 55 | Cosmetics | Propeller | 55 | 11 | 10 |
| 56 | Cosmetics | Rebel Radio | 55 | 11 | 10 |
| 57 | Cosmetics | Rollermine | 60 | 12 | 10 |
| 58 | Cosmetics | Spin Cycle | 60 | 12 | 10 |
| 59 | Cosmetics | Cash Register | 65 | 13 | 11 |
| 60 | Cosmetics | Soda Machine | 70 | 14 | 12 |
| 61 | Cosmetics | Breen Bust | 75 | 15 | 13 |
| 62 | Cosmetics | GMod Logo | 80 | 16 | 14 |

**First purchase.** Two wins at +5 buy the Cardboard Box badge, the Pop Can hat or the Decoy tag. A badge is visible on TAB even if the player never chats. Admin and Superadmin labels depend on permissions and are never for sale.

**One item per slot.** The cheapest combination costs 85 GPoints, or 17 wins at +5 and 15 at +6. The most expensive costs 505, or 101 and 85 wins respectively. Equipping, removing and switching owned items are free.

**Full catalog.** The 53 standard items cost 2,670 GPoints (534 wins at +5 or 445 at +6). Including the nine TF2 trails brings the total to 3,120 (624 or 520 wins).

Other players see a Hunter's trail and hat only after release. A Prop sees only their own trail. Hats stay out of first person. The **Cosmetics** tab uses the existing `hat` slot, so saved items, equipped hats and category preferences carry over.

Death effects fade out near the elimination. Each particle has a randomized lifetime. Confetti lasts 2.25–2.75 seconds, Sparks 1.5–1.9 seconds and Bubbles 2–2.5 seconds. Only clients in the potentially visible set and within 2,048 units render them.

Block Fall uses a temporary copy of the visible model in place of the usual ragdoll. The copy turns red and falls 90° before breaking into cubes. Missing models still produce the burst. Last Fart is a 0.6-second sound generated on the client. Players can preview it privately, and only nearby players hear it on elimination. Both purchases use the death effect slot.

The orange chat tag uses the playtest spelling `[MR HIGGLESWORTH]`. The [original episode credits](https://www.youtube.com/watch?v=qlPnzq3wWn4) list the character as Mr. Higglesworth.

For the next multiplayer test, compare a hat in the preview with its appearance to a teammate. Check that the personal trail uses each wearer's own spray and respects the viewer's spray settings. A player without TF2 mounted can still remove an equipped TF2 trail.

## Add server cosmetics

Create `garrysmod/data/prop_hunt/shop.json` on the server. The following optional example adds one item per slot using stock assets. It leaves the base catalog intact.

```json
[
  {"id":100, "base":1, "name":"Scout", "price":20, "icon":"icon16/flag_blue.png"},
  {"id":120, "base":9, "name":"Mint Plasma", "price":40, "rgb":[80,255,165], "width":12},
  {"id":140, "base":13, "name":"Sea Foam", "price":35, "rgb":[115,255,210]},
  {"id":160, "base":15, "name":"Tiny Melon", "price":40, "scale":0.4, "height":7},
  {"id":180, "base":17, "name":"Tracker", "price":35, "rgb":[85,200,255]}
]
```

Change maps or restart to load the file. Check the server console for `[PH Shop] 5 custom items.` and review each category in **F1 → Points Shop**. The server sends the catalog even to players who never open F1, so equipped badges, tags and accessories can appear on other screens.

| Slot | Permanent custom IDs | Built-in base IDs | Optional changes |
| --- | --- | --- | --- |
| Badge | 100–119 | 1–6 | Icon |
| Trail | 120–139 | 7–10, 25–28 | RGB, width from 2 to 24, material |
| Death effect | 140–159 | 11–13, 22, 23 | RGB for particles or the Block Fall burst. Last Fart uses a fixed sound and takes no RGB value. |
| Cosmetics (Hunter hats) | 160–179 | 14–16, 39–62 | Model, scale from 0.05 to 1, height from 0 to 24 units |
| Chat tag | 180–199 | 17–21, 24 | RGB for the tag text |

- `id`, `base`, `name` and `price` are required. Choose a base in the same slot. Omitted visual fields inherit its values. The server uses the configured price and accepts whole numbers from 1 to 99,999.
- Use unique names up to 14 characters, or 12 for tags. Start with an ASCII letter or digit and use letters, digits, spaces or hyphens. Avoid staff titles. Each RGB channel is an integer from 0 to 255.
- All items can specify an `icon` under `icon16/` or `prop_hunt/shop/` ending in `.png`. A trail `material` uses `trails/` or `prop_hunt/shop/` without the `.vmt` extension. An accessory `model` uses `models/...mdl`. Use compact models that leave the Hunter's aim and silhouette clear.
- Mount additional assets and their dependencies on the server and clients, for example through a Workshop content pack. The JSON file supplies definitions only. A client missing the specified file can remove an equipped cosmetic but cannot buy it through the menu.
- Keep the file at or below 16 KiB. Invalid entries or duplicates disable the optional list for that map. Check the console for the failing row. The built-in catalog remains available.
- Never reuse an ID for a different item. Removing a definition hides it and preserves its ownership in player data. Restoring the same ID restores access without a new charge. If the player equipped a replacement in that slot, the replacement stays equipped.

Run `lua tests/shop.lua`, `lua tests/shop_client.lua`, `lua tests/shop_rewards.lua`, `lua tests/shop_trails.lua`, `lua tests/shop_wearables.lua` and `lua tests/shop_death.lua` from the repository root to verify purchases, account upgrades, pack changes, missing assets, scoring, visibility and particles.
