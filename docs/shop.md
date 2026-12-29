# Points Shop review

The [built-in catalog](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_shop.lua) has 145 items plus nine trails for players with Team Fortress 2 mounted. Each tab opens cheapest first, including server additions. Equal prices use permanent item ID order. Existing prices, item IDs and ownership stay the same.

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
| 14 | Cosmetic | Traffic Cone | 40 | 8 | 7 |
| 15 | Cosmetic | Watermelon | 60 | 12 | 10 |
| 16 | Cosmetic | Box Hat | 80 | 16 | 14 |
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
| 29 | Trail | My GMod spray | 75 | 15 | 13 |
| 30 | Trail (TF2) | BLU Tube | 50 | 10 | 9 |
| 31 | Trail (TF2) | RED Tube | 50 | 10 | 9 |
| 32 | Trail (TF2) | White Tube | 50 | 10 | 9 |
| 33 | Trail (TF2) | BLU Arrow Trail | 50 | 10 | 9 |
| 34 | Trail (TF2) | RED Arrow Trail | 50 | 10 | 9 |
| 35 | Trail (TF2) | BLU Wave | 50 | 10 | 9 |
| 36 | Trail (TF2) | RED Wave | 50 | 10 | 9 |
| 37 | Trail (TF2) | Australium | 50 | 10 | 9 |
| 38 | Trail (TF2) | Generic | 50 | 10 | 9 |
| 39 | Cosmetic | Pop Can | 10 | 2 | 2 |
| 40 | Cosmetic | Coffee Break | 15 | 3 | 3 |
| 41 | Cosmetic | Old Boot | 20 | 4 | 4 |
| 42 | Cosmetic | Takeout | 20 | 4 | 4 |
| 43 | Cosmetic | Milk Jug | 25 | 5 | 5 |
| 44 | Cosmetic | Paint Can | 25 | 5 | 5 |
| 45 | Cosmetic | Mini Crate | 30 | 6 | 5 |
| 46 | Cosmetic | Potted Cactus | 30 | 6 | 5 |
| 47 | Cosmetic | Hat Trick | 35 | 7 | 6 |
| 48 | Cosmetic | Lampshade | 35 | 7 | 6 |
| 49 | Cosmetic | Bucket Helm | 40 | 8 | 7 |
| 50 | Cosmetic | Chef Hat | 40 | 8 | 7 |
| 51 | Cosmetic | Checkmate | 45 | 9 | 8 |
| 52 | Cosmetic | Fire Hazard | 45 | 9 | 8 |
| 53 | Cosmetic | Channel 17 | 50 | 10 | 9 |
| 54 | Cosmetic | World Tour | 50 | 10 | 9 |
| 55 | Cosmetic | Propeller | 55 | 11 | 10 |
| 56 | Cosmetic | Rebel Radio | 55 | 11 | 10 |
| 57 | Cosmetic | Rollermine | 60 | 12 | 10 |
| 58 | Cosmetic | Spin Cycle | 60 | 12 | 10 |
| 59 | Cosmetic | Cash Register | 65 | 13 | 11 |
| 60 | Cosmetic | Soda Machine | 70 | 14 | 12 |
| 61 | Cosmetic | Breen Bust | 75 | 15 | 13 |
| 62 | Cosmetic | GMod Logo | 80 | 16 | 14 |
| 63 | Badge | Lucky 8 | 10 | 2 | 2 |
| 64 | Badge | Cheeky Monkey | 10 | 2 | 2 |
| 65 | Badge | Door Camper | 15 | 3 | 3 |
| 66 | Badge | Brick Wall | 15 | 3 | 3 |
| 67 | Badge | Sneaky Wink | 20 | 4 | 4 |
| 68 | Badge | Night Shift | 20 | 4 | 4 |
| 69 | Badge | Party Animal | 25 | 5 | 5 |
| 70 | Badge | Backseat Pro | 30 | 6 | 5 |
| 71 | Badge | Last Second | 35 | 7 | 6 |
| 72 | Badge | Spy Camera | 35 | 7 | 6 |
| 73 | Badge | Sharp Eye | 40 | 8 | 7 |
| 74 | Badge | Panic Button | 40 | 8 | 7 |
| 75 | Badge | Pirate Radio | 45 | 9 | 8 |
| 76 | Badge | Prop Painter | 50 | 10 | 9 |
| 77 | Badge | Explorer | 55 | 11 | 10 |
| 78 | Badge | Master Key | 60 | 12 | 10 |
| 79 | Badge | Hot Streak | 65 | 13 | 11 |
| 80 | Badge | Formal Penguin | 70 | 14 | 12 |
| 81 | Badge | High Roller | 75 | 15 | 13 |
| 82 | Badge | Illusionist | 85 | 17 | 15 |
| 83 | Badge | World Champ | 100 | 20 | 17 |
| 84 | Badge | Full Spectrum | 125 | 25 | 21 |
| 85 | Trail | Chalk Dust | 15 | 3 | 3 |
| 86 | Trail | Bubblegum | 20 | 4 | 4 |
| 87 | Trail | Lime Dots | 20 | 4 | 4 |
| 88 | Trail | Frostbite | 25 | 5 | 5 |
| 89 | Trail | Sea Spray | 30 | 6 | 5 |
| 90 | Trail | Paint Roller | 35 | 7 | 6 |
| 91 | Trail | Sunbeam | 40 | 8 | 7 |
| 92 | Trail | Comet Tail | 45 | 9 | 8 |
| 93 | Trail | Moon Slice | 50 | 10 | 9 |
| 94 | Trail | Hot Coals | 55 | 11 | 10 |
| 95 | Trail | Gold Links | 60 | 12 | 10 |
| 96 | Trail | Fairy Dust | 65 | 13 | 11 |
| 97 | Trail | Jet Stream | 75 | 15 | 13 |
| 98 | Trail | Solar Flare | 85 | 17 | 15 |
| 99 | Trail | Sonic Ripple | 100 | 20 | 17 |
| 200 | Death effect | Snow Day | 15 | 3 | 3 |
| 201 | Death effect | Fireflies | 20 | 4 | 4 |
| 202 | Death effect | Fountain | 25 | 5 | 5 |
| 203 | Death effect | Petal Dance | 30 | 6 | 5 |
| 204 | Death effect | Campfire | 35 | 7 | 6 |
| 205 | Death effect | Sonar | 40 | 8 | 7 |
| 206 | Death effect | Meteor Shower | 45 | 9 | 8 |
| 207 | Death effect | Pinwheel | 50 | 10 | 9 |
| 208 | Death effect | Whirlpool | 55 | 11 | 10 |
| 209 | Death effect | Rainbow Arch | 60 | 12 | 10 |
| 210 | Death effect | Double Helix | 65 | 13 | 11 |
| 211 | Death effect | Curtain Call | 70 | 14 | 12 |
| 212 | Death effect | Stargazer | 80 | 16 | 14 |
| 213 | Death effect | Parting Gift | 90 | 18 | 15 |
| 214 | Cosmetic | Good Egg | 10 | 2 | 2 |
| 215 | Cosmetic | Hot Potato | 15 | 3 | 3 |
| 216 | Cosmetic | Pet Rock | 15 | 3 | 3 |
| 217 | Cosmetic | Morning Paper | 20 | 4 | 4 |
| 218 | Cosmetic | Burger Stack | 20 | 4 | 4 |
| 219 | Cosmetic | Hot Dog | 25 | 5 | 5 |
| 220 | Cosmetic | Key Masher | 25 | 5 | 5 |
| 221 | Cosmetic | Pot Luck | 30 | 6 | 5 |
| 222 | Cosmetic | Clay Crown | 30 | 6 | 5 |
| 223 | Cosmetic | Business Trip | 35 | 7 | 6 |
| 224 | Cosmetic | Headcam | 35 | 7 | 6 |
| 225 | Cosmetic | Desk Lamp | 40 | 8 | 7 |
| 226 | Cosmetic | Balloon Dog | 45 | 9 | 8 |
| 227 | Cosmetic | Bath Time | 45 | 9 | 8 |
| 228 | Cosmetic | Couch Surfer | 50 | 10 | 9 |
| 229 | Cosmetic | Red Light | 55 | 11 | 10 |
| 230 | Cosmetic | Night Knight | 60 | 12 | 10 |
| 231 | Cosmetic | Hatchback | 65 | 13 | 11 |
| 232 | Cosmetic | Bike Rack | 70 | 14 | 12 |
| 233 | Cosmetic | Balloon Star | 80 | 16 | 14 |
| 234 | Chat tag | Just A Can | 10 | 2 | 2 |
| 235 | Chat tag | Boxed In | 10 | 2 | 2 |
| 236 | Chat tag | Totally Real | 15 | 3 | 3 |
| 237 | Chat tag | Lamp Fan | 15 | 3 | 3 |
| 238 | Chat tag | Hot Mic | 20 | 4 | 4 |
| 239 | Chat tag | Sneak | 20 | 4 | 4 |
| 240 | Chat tag | Wrong Room | 25 | 5 | 5 |
| 241 | Chat tag | Prop Scout | 30 | 6 | 5 |
| 242 | Chat tag | Bait | 30 | 6 | 5 |
| 243 | Chat tag | Melon Main | 35 | 7 | 6 |
| 244 | Chat tag | On The Run | 40 | 8 | 7 |
| 245 | Chat tag | False Alarm | 45 | 9 | 8 |
| 246 | Chat tag | Taunt Pro | 50 | 10 | 9 |
| 247 | Chat tag | High Ground | 55 | 11 | 10 |
| 248 | Chat tag | Prop Pilot | 60 | 12 | 10 |
| 249 | Chat tag | Speed Demon | 65 | 13 | 11 |
| 250 | Chat tag | Eagle Eye | 70 | 14 | 12 |
| 251 | Chat tag | Vanished | 75 | 15 | 13 |
| 252 | Chat tag | Last Alive | 80 | 16 | 14 |
| 253 | Chat tag | Untouchable | 90 | 18 | 15 |
| 254 | Chat tag | Prop Legend | 100 | 20 | 17 |

**First purchase.** Two wins at +5 buy the Cardboard Box badge, the Pop Can hat or the Decoy tag. A badge is visible on TAB even if the player never chats. Admin and Superadmin labels depend on permissions and are never for sale.

**One item per slot.** The cheapest combination costs 60 GPoints, or 12 wins at +5 and 10 at +6. The most expensive costs 520, or 104 and 87 wins respectively. Equipping, removing and switching owned items are free.

**Full catalog.** The 145 standard items cost 6,805 GPoints (1,361 wins at +5 or 1,135 at +6). Including the nine TF2 trails brings the total to 7,255 (1,451 or 1,210 wins).

Other players see a Hunter's trail and hat only after release. A Prop sees only their own trail. Hats stay out of first person. The **Cosmetics** tab uses the existing `hat` slot, so saved items, equipped hats and category preferences carry over.

Death effects fade out near the elimination. Each particle has a randomized lifetime. Confetti lasts 2.25–2.75 seconds, Sparks 1.5–1.9 seconds and Bubbles 2–2.5 seconds. Only clients in the potentially visible set and within 2,048 units render them.

Block Fall uses a temporary copy of the visible model in place of the usual ragdoll. The copy turns red and falls 90° before breaking into cubes. Missing models still produce the burst. Last Fart is a 0.6-second sound generated on the client. Players can preview it privately, and only nearby players hear it on elimination. Both purchases use the death effect slot.

The orange chat tag uses the playtest spelling `[MR HIGGLESWORTH]`. The [original episode credits](https://www.youtube.com/watch?v=qlPnzq3wWn4) list the character as Mr. Higglesworth.

For the next multiplayer test, compare a hat in the preview with its appearance to a teammate. Check that the personal trail uses each wearer's own spray and respects the viewer's spray settings. A player without TF2 mounted can still remove an equipped TF2 trail.

## Add server cosmetics

For live changes, use the [F1 editor, ULX or console](content.md). The editor assigns IDs and keeps a record of removed items. The editor and the file below share the same 20 IDs in each category. Back up `content.json` alongside your shop file and player database.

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
| Badge | 100–119 | 1–6, 63–84 | Icon |
| Trail | 120–139 | 7–10, 25–28, 85–99 | RGB, width from 2 to 24, material |
| Death effect | 140–159 | 11–13, 22, 23, 200–213 | RGB for particles or the Block Fall burst. Last Fart uses a fixed sound and takes no RGB value. |
| Cosmetics (Hunter hats) | 160–179 | 14–16, 39–62, 214–233 | Model, scale from 0.05 to 1, height from −6 to 24 units |
| Chat tag | 180–199 | 17–21, 24, 234–254 | RGB for the tag text |

- `id`, `base`, `name` and `price` are required. Choose a base in the same slot. Omitted visual fields inherit its values. The server uses the configured price and accepts whole numbers from 1 to 99,999.
- Use unique names up to 14 characters, or 12 for tags. Start with an ASCII letter or digit and use letters, digits, spaces or hyphens. Avoid staff titles. Each RGB channel is an integer from 0 to 255.
- All items can specify an `icon` under `icon16/` or `prop_hunt/shop/` ending in `.png`. A trail `material` uses `trails/` or `prop_hunt/shop/` without the `.vmt` extension. An accessory `model` uses `models/...mdl`. Use compact models that leave the Hunter's aim and silhouette clear.
- Mount additional assets and their dependencies on the server and clients, for example through a Workshop content pack. The JSON file supplies definitions only. A client missing the specified file can remove an equipped cosmetic but cannot buy it through the menu.
- Keep the file at or below 16 KiB. Invalid entries or duplicates disable the optional list for that map. Check the console for the failing row. The built-in catalog remains available.
- Never reuse an ID for a different item. Removing a definition hides it and preserves its ownership in player data. Restoring the same ID restores access without a new charge. If the player equipped a replacement in that slot, the replacement stays equipped.

Run `lua tests/shop.lua`, `lua tests/shop_client.lua`, `lua tests/shop_rewards.lua`, `lua tests/shop_trails.lua`, `lua tests/shop_wearables.lua` and `lua tests/shop_death.lua` from the repository root to verify purchases, account upgrades, pack changes, missing assets, scoring, visibility and particles.
