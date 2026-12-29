# Prop Hunt (Hide'n'Seek) v1.0 credits

PingasAlert maintains this version of Prop Hunt for Garry's Mod.
The [GitHub repository](https://github.com/PingasAlert/gmod-prophunt) contains the source, change history and linked files below. Repository access is required.

Thanks to the friends who playtested the gamemode and reported [spawn, menu and gameplay issues](TODO.md#friends-playtest-feedback). Their suggestions led to Block Fall, Last Fart and the MR HIGGLESWORTH chat tag.

## Original gamemode

The [upstream credits](addons/prophunt_original/README.md#credits) name the following contributors.

| Contributor | Contribution |
| --- | --- |
| Darkimmortal | Original Prop Hunt for Team Fortress 2 |
| AMT | First Garry's Mod port |
| LeleuDK | First Garry's Mod 13 fix |
| Kowalski7cc (Kowalski Dragon) | Fixes, development and publication of Hide'n'Seek |
| MrLuckyGamer | Fretta fix and rotation lock |

This project builds on the gamemode and Fretta base from [Kowalski7cc's release at b4fef29](https://github.com/kowalski7cc/prophunt-hidenseek-original/commit/b4fef293ac9c83058ffe814cd1fae521630d8fd1). The software is licensed under the [GNU Affero General Public License, version 3 or later](addons/prophunt_original/COPYNG). See the [upstream notice](addons/prophunt_original/README.md#license). In the Workshop package, these credits and the full license are in `gamemodes/prop_hunt/credits.txt` and `gamemodes/prop_hunt/license.txt`.

## Artwork, sounds and references

- The [32 menu backgrounds](docs/branding/README.md#menu-backgrounds) were staged in Garry's Mod on `ph_office`, `ph_smallhouse`, `ph_backyard`, `ph_house_7337`, `ph_clue_v2`, `ph_dirtydiner`, `ph_motel_blacke_v3` and `ph_theater`. The maps belong to their respective creators and are separate from the gamemode.
- The [banner, menu logo and icon](docs/branding/README.md) use a chase staged in Garry's Mod on `ph_office` with custom cartoon limbs for the crate. The title uses Garry's Mod's Roboto fonts. The [feature banners](docs/branding/features) illustrate the controls and gameplay in the README.
- The [Workshop thumbnail](docs/branding/workshop.jpg) uses the same office chase. The GitHub social preview uses a [screenshot from the original release](docs/branding/sources/2013-03-31_00003.jpg) from March 31, 2013. The two [ballot previews](addons/prophunt_original/materials/prop_hunt/maps) show `ph_office` and `ph_smallhouse`.
- Derma, player models, gestures, shop props and the 55 built-in spray designs come from mounted game content. Nine optional trails use Team Fortress 2 materials. The game draws Block Fall and [generates the Last Fart sound](addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_shop_death.lua) on the client.
- The `[MR HIGGLESWORTH]` chat tag references [*Elliot Goes to School*](https://www.youtube.com/watch?v=qlPnzq3wWn4).

## Taunt audio

The [v1.0 Workshop build](README.md#private-workshop-build) references 19 [starter sounds](addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_taunt_pack.lua) from mounted game content. It contains no audio files.

The source checkout preserves [50 upstream recordings](addons/prophunt_original/gamemodes/prop_hunt/content/sound/taunts). The Classic list uses 13 of those WAVs. The upstream credits do not identify the individual recording owners. Redistribution permissions for these recordings remain unverified.

The private LAN host added 47 clips to the source setup for [playtesting](README.md#taunts). Those clips, their selection file, players' personal sprays and server-installed artwork stay outside the repository and Workshop package.

## AI assistance

OpenAI Codex assisted with coding, testing, documentation and setting up scenes in Garry's Mod for the in-game artwork.
