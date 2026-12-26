# Roll the Dice

After Hunter release, living players can use **F1 → Roll the Dice**, **!roll** or **!rtd**. Each player's shuffle contains the shared rolls plus the rolls for their current team. F1 shows who can draw each effect. Only the roller receives the result and cooldown.

## Packaged rolls

| Team | Benefit | Drawback |
| --- | --- | --- |
| Both | **Quick Feet** increases walk and run speed by 20%. | **Heavy Boots** reduces both by 20%. |
| Both | **Spring Step** raises jump power by 20%. | **Short Hop** lowers it by 20%. |
| Both | **Second Wind** restores 15% of maximum HP. | **Winded** takes 15% of maximum HP without killing the player. |
| Hunters | **Free Pass** waives the next wrong-prop penalty. | **Double Trouble** doubles the next penalty. |
| Hunters | **Hot Shot** deals 20% more damage to Props. | **Dud Rounds** deals 20% less damage to Props. |
| Props | **Padded Shell** reduces damage from Hunters by 25%. | **Fragile** increases that damage by 25%. |
| Props | **Featherweight** reduces gravity by 15%. | **Ballast** increases gravity by 15%. |

Each role normally has ten rolls. Turning off wrong-prop penalties removes Free Pass and Double Trouble from the Hunter shuffle. Each eligible result appears once before the next shuffle.

HP changes take effect immediately. Hunters use their configured starting HP. Props use the exact capacity of their current disguise and retain the resulting health fraction when changing models. Healing stops at the cap and a loss leaves at least 1 HP. If the player's HP is already full or already at or below 1 HP, the corresponding blocked heal or loss becomes a 15% speed boost or slowdown instead.

Timed effects last up to 12 seconds. The Hunter and Prop damage multipliers combine once per hit. Hot Shot against Padded Shell turns a 10-damage shot into 9 damage. Map hazards bypass both modifiers. Death, team changes and round end clear timed effects. The 60-second wait starts on every roll, including an instant health change.

## Add custom pairs

Put a JSON array in `garrysmod/data/prop_hunt/dice.json` on the server. Change the map or restart the server to load it. The game sends the extra pairs to joining clients and keeps all packaged rolls available.

```json
[
  {"role":"hunters", "effect":"outgoing", "percent":10, "benefit":"Sharpshooter", "drawback":"Blanks"},
  {"role":"props", "effect":"gravity", "percent":10, "benefit":"Cloud Nine", "drawback":"Lead Weight"},
  {"role":"both", "effect":"health", "percent":5, "benefit":"Bandage", "drawback":"Bruise"}
]
```

| Field | Accepted values |
| --- | --- |
| `role` | `both`, `props` or `hunters` |
| `effect` | `speed`, `jump` and `health` for any role. `incoming` and `gravity` for Props only. `outgoing` for Hunters only. |
| `percent` | A whole number from 5 to 30 for both outcomes. Health rolls also use this percentage for the speed fallback. |
| `benefit`, `drawback` | Unique names, including against the packaged names. Use 1 to 16 letters, digits, spaces, underscores or hyphens. Start with a letter or digit and omit trailing spaces. |

Each pair adds one positive and one negative outcome. The game generates descriptions and uses existing effect handlers. The profile accepts up to 16 pairs and 4,096 bytes. Invalid profiles log a `[PH Dice]` warning and leave the packaged list in place. Remove the file to restore the defaults.

Run `lua tests/dice.lua`, `lua tests/dice_effects.lua` and `lua tests/hunter_reward.lua` from the repository root to check role shuffles, custom definitions, health limits, gravity restoration and combined damage. The [dedicated test](../tests/dice_server.lua) exercises the effects with two bots on a disposable server.
