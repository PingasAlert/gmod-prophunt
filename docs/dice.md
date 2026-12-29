# Roll the Dice

After the Hunters are released, use **F1 → Roll the Dice**, **!roll** or **!rtd** while alive. F1 lists the rolls available to your team. Only you see your result and countdown. Other players can hear effects such as Beacon.

You can roll once every **60 seconds**. Timed effects last up to **12 seconds** and end on death, respawn, team change or round end. The cooldown continues across rounds and reconnects on the same map.

## Packaged rolls

Of the **36 outcomes**, 16 are shared and 10 are exclusive to each team. That gives each team 13 benefits and 13 drawbacks. Each eligible result appears once before your team list reshuffles. Turning off wrong-prop penalties removes Free Pass and Double Trouble from the Hunter list, leaving 24 outcomes.

| Team | Benefit | Drawback |
| --- | --- | --- |
| Both | **Quick Feet** increases walk and run speed by 20%. | **Heavy Boots** reduces both by 20%. |
| Both | **Spring Step** raises jump power by 20%. | **Short Hop** lowers it by 20%. |
| Both | **Second Wind** restores 15% of maximum HP. | **Winded** takes 15% of maximum HP without killing the player. |
| Both | **Low Profile** raises crouched movement speed by 50%. | **Stiff Knees** lowers it by 50%. |
| Both | **Silent Steps** mutes your footsteps. | **Tin Soles** makes each step sound like a metal clank. |
| Both | **Mending** restores 3% of maximum HP every two seconds, up to five times. | **Slow Leak** drains the same amount and stops at 1 HP. |
| Both | **Night Sight** brightens dark corners. | **Gray Haze** reduces color and contrast. |
| Both | **Sonar** privately counts living opponents within 600 units at seconds 1, 5 and 9. | **Beacon** emits an audible beep at the same times. |
| Hunters | **Free Pass** waives the next wrong-prop penalty. | **Double Trouble** doubles the next penalty. |
| Hunters | **Hot Shot** deals 20% more damage to Props. | **Dud Rounds** deals 20% less damage to Props. |
| Hunters | **Ammo Cache** adds four rounds to your held SMG or one to your shotgun or .357 at seconds 3, 6 and 9. | **Leaky Mag** takes the same amount from the held gun and leaves the last round. |
| Hunters | **Tight Group** reduces bullet spread by 35%. | **Wild Aim** increases spread by 35%. |
| Hunters | **Point Blank** deals 35% more damage to Props within 256 units. | **Cold Feet** deals 35% less at the same range. |
| Props | **Padded Shell** reduces damage from Hunters by 25%. | **Fragile** increases that damage by 25%. |
| Props | **Featherweight** reduces gravity by 15%. | **Ballast** increases gravity by 15%. |
| Props | **Bubble Wrap** halves the next Hunter hit. | **Hairline Crack** increases the next Hunter hit by 50%. |
| Props | **Statue** reduces Hunter damage by 35% while you stay still. | **Sitting Duck** increases it by 35% while you stay still. |
| Props | **Quick Change** boosts walk and run speed by 30% after you switch disguise models. | **Bad Fit** slows both by 30% after a switch. |

**Health** uses the Hunter's configured starting HP or the exact capacity of the current disguise. Props keep their health fraction when changing models. Healing stops at the cap and losses leave at least 1 HP. Second Wind and Winded act immediately. At full HP, Second Wind gives 15% extra speed instead. At 1 HP or less, Winded slows you by 15%. Mending and Slow Leak have no speed fallback.

**Combat** rolls combine once per Hunter hit. Hot Shot against Padded Shell turns a 10-damage shot into 9 damage. Map hazards bypass both modifiers. A one-hit or one-penalty roll ends when it applies. Ammo rolls affect only the loaded primary clip. Reserves and SMG grenades stay unchanged.

**Disguise changes** trigger Quick Change or Bad Fit once. The speed change lasts for the remainder of the original 12 seconds. Changing again cannot stack the effect or extend it.

## Manage individual rolls

As the listen-server host or a superadmin, open **F1 → Server settings → Manage content** and choose **Roll the Dice**. Select an outcome to disable, enable, remove or restore it. You can change either half of a pair independently. Disabling an active outcome ends it immediately and preserves the cooldown. If a team has no eligible rolls, its roll button stays disabled.

For console and ULX commands, see [Manage server content](content.md).

## Add custom pairs

In **Manage content → Roll the Dice**, choose **Add...**, select the effect and team, enter a percentage and both names, then choose **Add pair**. Players receive saved changes immediately.

You can also put a JSON array in `garrysmod/data/prop_hunt/dice.json` on the server. Change the map or restart the server to load file edits.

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

The file and editor share a limit of **16 custom pairs** and 4,096 bytes of pair definitions. That allows up to 68 outcomes including the 36 packaged rolls. Disabled and removed pairs still count because they can be restored. Names must be unique regardless of capitalization. An invalid `dice.json` logs a `[PH Dice]` warning. Removing the file clears the file-defined pairs on the next map load. Editor changes are saved separately.

Run `lua tests/dice.lua`, `lua tests/dice_effects.lua` and `lua tests/hunter_reward.lua` from the repository root to check both shuffles, all 36 rolls, live edits, cleanup and combined damage. The [two-bot test](../README.md#roll-the-dice) exercises the server handlers on a disposable dedicated server. Check visual filters and audible effects in a game client.
