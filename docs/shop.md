# Points Shop review

The [built-in catalog](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_shop.lua) includes 21 cosmetics in five slots. They use assets that come with Garry's Mod. All prices and rewards are unchanged.

Hunters and Props earn 10 GPoints for completing a scored round, plus 5 for winning. A draw pays 10. Eliminated players still earn their reward if they stay on the same team. Late joiners, spectators and bots earn nothing. Solo practice and cancelled rounds pay nothing. See [Points Shop](../README.md#points-shop) for controls and account storage.

## What players can afford

Starting from zero, the first column of round counts assumes every eligible round is a win. The second assumes every eligible round is a loss or draw. Both assume the player saves for that one item.

| ID | Slot | Item | GPoints | All wins | No wins |
| ---: | --- | --- | ---: | ---: | ---: |
| 1 | Badge | Cardboard Box | 10 | 1 | 1 |
| 2 | Badge | Detective | 25 | 2 | 3 |
| 3 | Badge | Mechanic | 50 | 4 | 5 |
| 4 | Badge | Lightning | 75 | 5 | 8 |
| 5 | Badge | Ruby | 100 | 7 | 10 |
| 6 | Badge | Gold Star | 150 | 10 | 15 |
| 7 | Trail | Smoke | 30 | 2 | 3 |
| 8 | Trail | Laser | 50 | 4 | 5 |
| 9 | Trail | Plasma | 75 | 5 | 8 |
| 10 | Trail | Electric | 100 | 7 | 10 |
| 11 | Death effect | Confetti | 25 | 2 | 3 |
| 12 | Death effect | Sparks | 50 | 4 | 5 |
| 13 | Death effect | Bubbles | 75 | 5 | 8 |
| 14 | Accessory | Traffic Cone | 40 | 3 | 4 |
| 15 | Accessory | Watermelon | 60 | 4 | 6 |
| 16 | Accessory | Box Hat | 80 | 6 | 8 |
| 17 | Chat tag | Decoy | 10 | 1 | 1 |
| 18 | Chat tag | Sleuth | 25 | 2 | 3 |
| 19 | Chat tag | Mimic | 40 | 3 | 4 |
| 20 | Chat tag | Trickster | 60 | 4 | 6 |
| 21 | Chat tag | Mastermind | 100 | 7 | 10 |

**First purchase.** Everyone who earns a first reward can buy the Cardboard Box badge or the Decoy tag. Both are visible to other players. A badge is visible on TAB even if the player never chats. Admin and Superadmin labels depend on permissions and are never for sale.

**One item per slot.** The cheapest combination costs 115 GPoints, or 8–12 scored rounds. The most expensive costs 505, or 34–51 rounds. Buying every item costs 1,230, or 82–123 rounds. Equipping, removing and switching owned items are free.

**Where value varies.** Other players see a Hunter's trail only after release. A Prop sees only their own trail. Accessories appear on living Hunters after release and stay out of first person. A death effect lasts at most a second and is only visible near the elimination. The most expensive item, Gold Star, costs twice as much as the most expensive effect. None of these purchases affects damage, health, movement or collision.

**Recommendation.** Keep the prices for the next multiplayer test. Have each tester pick a first purchase and a second goal. Check whether the Prop expects others to see the trail and whether a Hunter can judge a hat from the shop preview. If players regret a purchase because they couldn't see it in play, try a death-effect preview and a worn accessory preview first. If both testers prefer an accessory but lose interest during the 3–4 rounds needed for Traffic Cone, consider a cheaper entry-level hat before changing the whole earning rate.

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
| Trail | 120–139 | 7–10 | RGB, width from 2 to 24, material |
| Death effect | 140–159 | 11–13 | RGB for the existing particle burst |
| Hunter accessory | 160–179 | 14–16 | Model, scale from 0.05 to 1, height from 0 to 24 units |
| Chat tag | 180–199 | 17–21 | RGB for the tag text |

- `id`, `base`, `name` and `price` are required. Choose a base in the same slot. Omitted visual fields inherit its values. The server uses the configured price and accepts whole numbers from 1 to 99,999.
- Use unique names up to 14 characters, or 12 for tags. Start with an ASCII letter or digit and use letters, digits, spaces or hyphens. Avoid staff titles. Each RGB channel is an integer from 0 to 255.
- All items can specify an `icon` under `icon16/` or `prop_hunt/shop/` ending in `.png`. A trail `material` uses `trails/` or `prop_hunt/shop/` without the `.vmt` extension. An accessory `model` uses `models/...mdl`. Use compact models that leave the Hunter's aim and silhouette clear.
- Mount additional assets and their dependencies on the server and clients, for example through a Workshop content pack. The JSON file supplies definitions only. A client missing the specified file can remove an equipped cosmetic but cannot buy it through the menu.
- Keep the file at or below 16 KiB. Invalid entries or duplicates disable the optional list for that map. Check the console for the failing row. The 21 built-in items remain available.
- Never reuse an ID for a different item. Removing a definition hides it and preserves its ownership in player data. Restoring the same ID restores access without a new charge. If the player equipped a replacement in that slot, the replacement stays equipped.

Run `lua tests/shop.lua`, `lua tests/shop_client.lua`, `lua tests/shop_rewards.lua`, `lua tests/shop_wearables.lua` and `lua tests/shop_death.lua` from the repository root to verify purchases, account upgrades, pack changes, missing assets, rewards, visibility and particles.
