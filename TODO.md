# Prop Hunt to-do list

## Phase 0 — Project setup

- [x] Establish the [original Hide'n'Seek baseline](README.md#original-hidenseek), GitHub repository, backups and dedicated LAN server.
- [x] Inventory existing custom plugins and verify a two-bot round.

The maintainer confirmed completion of the two-player checks in 1.8 and 6.7 and both friends playtest follow-ups.

## Phase 1 — Foundation and round management

- [x] 1.1 Centralize configuration and initialization.
- [x] 1.2 Validate team selection and balance rosters.
- [x] 1.3 Improve player spawning and spawn-point selection.
- [x] 1.4 Modernize round management and timers.
- [x] 1.5 Review win conditions and team swapping.
- [x] 1.6 Review deaths, spectator behavior and late joins.
- [x] 1.7 Verify map cleanup and round resets.
- [x] 1.8 Test multiplayer gameplay and fix remaining bugs.
  - [x] Run three rounds with six bots and verify late joins, spectator targets, scoring, disconnects and disguise health.
  - [x] Verify the HUD, spectator camera and team changes in the [two-player LAN test](docs/phase6.md#two-player-lan-test).

## Phase 2 — Prop mechanics

[Client verification results](docs/disguises.md#phase-2-client-verification) · [Repeat the checks](tests/support/phase2.md)

- [x] 2.1 [Review the existing disguise system](docs/disguises.md).
- [x] 2.2 [Improve player collision bounds for different sizes, model origins and rotations](docs/disguises.md).
- [x] 2.3 [Compare disguise hit registration with original physics objects](docs/disguises.md#hit-registration).
- [x] Reproduce the [movement delay](docs/disguises.md#movement-delay) for the owner and a remote Prop.
- [x] Align the server disguise after movement and draw the local disguise at the owner's predicted position. Retest turns, locked rotation and moving hit registration.
- [x] Keep the owner's [disguise shadow](docs/disguises.md#disguise-shadows) aligned during movement, turns and jumps.
- [x] 2.4 [Reject transformations that would trap the player](docs/disguises.md#transformation-clearance).
- [x] 2.5 [Review health calculations across model sizes and repeated changes](docs/disguises.md#disguise-health).
- [x] 2.6 [Improve rotation locking](docs/disguises.md#rotation-lock).
- [x] 2.7 [Smooth the third-person camera and keep it clear of walls](docs/disguises.md#third-person-camera).
- [x] 2.8 [Toggle free camera orbit with secondary attack](docs/disguises.md#free-camera-orbit).
  - [x] Confirm the [small-Prop stair fix](docs/disguises.md#stair-movement) on three flights between floors. Walk and run up and down in normal and orbit views without repeated zoom or bounce.
  - [x] Fix the [large-Prop landing rebound](docs/disguises.md#stair-movement) and retest the vending machine in both camera views.
- [x] 2.9 [Fix door and moving-platform interactions](docs/disguises.md#doors-and-moving-platforms).
  - [x] Verify door cooldowns, sliding and swinging doors, blocked pushes, returning lifts and horizontal platforms on a dedicated server.
  - [x] Recheck hit registration from both directions and restore owner collision state on death.
  - [x] Check the rider camera in both views and test locked and unlocked map doors from a connected client.
- [x] 2.10 [Support Hammer map hazards](docs/disguises.md#hammer-map-hazards).
  - [x] Verify trigger and point damage, disguise health, kill credit and round results on a dedicated server.
  - [x] Check map traps, death notices and scoreboard results for both roles with a LAN client.
- [x] 2.11 [Validate prop eligibility and enforce normalized model bans](docs/disguises.md#prop-eligibility).
- [x] 2.12 [Integrate the custom Prop Selector](docs/disguises.md#prop-selector).
  - [x] Check a rendered 1920×1080 selector, search, model details, selection, reset and replacement in local Garry's Mod.
  - [x] Check snapping, keyboard focus and menu responsiveness with simulated LAN latency.
- [x] 2.13 [Replace the object the player is looking at](docs/disguises.md#replace-an-object).
- [x] 2.14 [Return to the starting model without restoring lost health](docs/disguises.md#reset-to-default).
- [x] 2.15 [Recover from stuck positions automatically or with !unstuck](docs/disguises.md#unstuck-recovery).
  - [x] Test actual collisions, blocked exits, health and rotation, manual recovery and cooldowns on a dedicated server with bots.
  - [x] Confirm private chat feedback and camera position after recovery with a connected LAN client.

## Phase 3 — Hunter mechanics

- [x] 3.1 [Review Hunter loadouts](README.md#hunter-loadout).
  - [x] Verify weapons, clips, reserve ammo and preferred weapon selection. Give each Hunter one SMG grenade directly.
  - [x] Block movement, firing and Hunter damage throughout hiding. Test release and team swaps.
- [x] 3.2 [Apply wrong-prop penalties only to confirmed physics prop damage](README.md#wrong-prop-penalties).
  - [x] Check doors, zero damage, canceled hits, shotgun pellets, multiple targets, live settings and lethal penalties.
- [x] 3.3 [Configure Hunter elimination rewards](README.md#elimination-rewards).
- [x] 3.4 [Improve Hunter-to-Prop damage registration](docs/disguises.md#hit-registration).
- [x] 3.5 [Review flashlight functionality](README.md#flashlights).
  - [x] Verify stock input, blindfolds, flashlight permissions, disguise changes, spectators, deaths and round transitions on a dedicated server.
  - [x] Verify the beam in normal and orbit views as Kleiner, a can, a barrel and a vending machine. Confirm a Hunter sees the lit disguise at full opacity on an isolated LAN client.
- [x] 3.6 [Configure Hunter health and SMG grenades](README.md#hunter-balance).
  - [x] Keep current loadouts until the next round, including on respawn. Preserve existing settings during upgrades.
  - [x] Verify health limits, grenade counts, healing and team swaps across four rounds on a dedicated server.
  - [x] Check the menu at 1280×720 in Garry's Mod. Apply 125 HP and two grenades, then verify the Hunter spawns with both.
- [x] 3.7 [Test Hunter and Prop interactions](README.md#hunter-and-prop-interactions).

## Phase 4 — Interface and menus

Use Garry's Mod's default Derma controls and skin for new interface work. Keep the original bottom info bar and native health and ammo displays.

- [x] 4.1 [Modernize HUD notices](README.md#in-game-hud).
  - [x] Center the team name, round number and timer vertically in the bottom info bar. Keep both ends equally padded and the three groups evenly spaced.
  - [x] Extend the native health HUD with a [rotation lock indicator](docs/disguises.md#rotation-lock) for living Props.
  - [x] Use default Derma for the release countdown and orbit hint. Preserve the original info bar and its 32-pixel bottom margin on both teams.
- [x] Refresh the [Prop Selector](docs/disguises.md#prop-selector) with default Derma, larger previews, material filters and sorting by name or HP.
- [x] 4.2 Redesign the [scoreboard](README.md#scoreboard) with default Derma.
  - [x] Give player names more room at 640×480 and keep the column headings readable.
  - [x] Use “1 Player” for a team with one player.
  - [x] Fit two teams of eight above chat and the original HUD. Page through larger rosters while holding TAB.
- [x] 4.3 Improve [team selection](README.md#team-selection-and-balancing) with default Derma.
  - [x] Show role previews, live roster counts and reasons for locked teams.
  - [x] Keep Auto-assign readable at 640×480 and explain when late joiners spawn.
  - [x] Recheck the roster on click and keep the original server rules and cooldown.
- [x] 4.4 Modernize the [main menu](README.md#main-menu) with default Derma.
  - [x] Share one window between the welcome screen and F1. Open the team picker when the welcome screen closes.
  - [x] Show current controls and active server rules, including live balance changes.
  - [x] Keep voting and team selection available and let living Props open the Prop Selector during a round.
- [x] 4.5 Integrate the custom [Taunt Menu](README.md#taunts) with default Derma.
  - [x] Support C, F1, chat and optional ULX targeting for living Hunters and Props.
  - [x] Load the server's custom Ogg sounds with sortable durations, pitch controls and a pinned list.
  - [x] Enforce the manual cooldown on the server and expose it in the LAN developer menu.
- [x] 4.6 Add [automatic taunt settings](README.md#automatic-taunts).
  - [x] Schedule shuffled sounds on the server for living Props and bots. Restart the timer on successful manual taunts.
  - [x] Show private countdowns above the original HUD and hide them while TAB is held.
  - [x] Set the interval live in the developer menu, with a 45-second default and 0 for Off.
- [x] 4.7 Add [taunt favorites and search](README.md#taunt-favorites-and-search).
  - [x] Keep original ULX favorites, including sounds missing from the current server.
  - [x] Filter by name or folder and combine search with Favorites only.
  - [x] Preserve sorting and cooldowns, and clear the selection when a filter hides it.
- [x] 4.8 Improve the [spectator interface](README.md#spectator-hud).
  - [x] Show the camera mode, followed player and team while keeping the original round bar.
  - [x] Show current controls in the HUD and F1. Remind waiting players when they will spawn.
  - [x] Clear stale targets after deaths and disconnects. Hide the followed disguise in first person.
- [x] 4.9 Improve [round-start and victory screens](README.md#round-starts-and-results).
  - [x] Show the assigned role, round and objective until Hunter release or four seconds, whichever comes first.
  - [x] Show both team scores for wins and draws. Skip rounds without a result.
  - [x] Keep the original info bar and hide announcements behind TAB and menus.
  - [x] Center icons and names inside each [kill feed](README.md#kill-feed) box and check stacked eliminations on small screens.
- [x] 4.10 Add configurable [keyboard shortcuts](README.md#keyboard-shortcuts) to F1 → Controls.
  - [x] Save keys for the Prop Selector, Taunt Menu and both scoreboard page directions.
  - [x] Check for conflicts, preserve existing menu preferences and allow restoring the defaults.
  - [x] Update menu hints and the scoreboard footer when keys change. Ignore shortcuts while typing.
- [x] 4.11 Support different [resolutions and aspect ratios](README.md#resolution-and-aspect-ratio).
  - [x] Keep F1 actions, the Prop Selector, prop details and developer settings accessible after resizing.
  - [x] Keep kill notices clear of round announcements and spectator controls.
  - [x] Test menus, the scoreboard and the original HUD from 640×480 through 4K, including ultrawide.

## Phase 5 — Customization and administration

- [x] 5.1 Built-in [server settings in F1](README.md#server-settings-in-f1).
  - [x] Let hosts and superadmins edit all nine settings without ULX or the LAN developer add-on.
  - [x] Validate revisions and permissions on the server. Keep shared profile changes in the server console.
  - [x] Check immediate and next-round changes, stale edits and recovery after a timeout.
- [x] 5.2 [Map voting](README.md#map-voting).
  - [x] Keep the original `ph_`, `cs_` and `de_` rotation and skip the ballot with fewer than two eligible maps.
  - [x] Show each map's local preview or a stock map icon when artwork is missing.
  - [x] Take early requests through F1 and wait until the round ends. Keep Prop Hunt active after the change.
  - [x] Show live counts, allow vote changes and handle ties, disconnects and empty ballots.
- [x] 5.3 [Map-specific configurations](README.md#map-specific-settings).
  - [x] Load map overrides after shared settings and keep other values inherited.
  - [x] Separate temporary edits from **Save for map** in F1. Keep shared saves in the server console.
  - [x] Back up changed profiles and verify reloads, queued values and two level changes.
- [x] 5.4 [Custom taunt support](README.md#taunt-access).
  - [x] Load PCM WAV files alongside Ogg Vorbis and keep existing favorites.
  - [x] Let hosts and superadmins set Hunter, Prop and automatic playback independently in F1.
  - [x] Apply changes live, save permissions across maps and reject outdated selections.
  - [x] Add direct MP3 playback, favorites and access controls alongside WAV and OGG.
  - [x] [Import FLAC, M4A, AAC, Opus and OGG](README.md#importing-other-audio-formats) into a sound pack without overwriting existing files.
  - [x] Verify 12 clips through the in-game menu and check automatic MP3 playback.
- [x] 5.5 [Roll the Dice](README.md#roll-the-dice).
  - [x] Replace the old effects with four shared outcomes and two more for each team.
  - [x] Offer private rolls through F1 and chat after Hunter release, with 60 seconds between rolls.
  - [x] Test all eight effects, the countdown and cleanup across deaths, team changes and rounds.
- [x] 5.6 [Points Shop](README.md#points-shop).
  - [x] Save round earnings for both teams. The [friends playtest update](#friends-playtest-update) replaces the original completion bonus.
  - [x] Sell six scoreboard badges in F1 with purchase confirmation and free switching.
  - [x] Save balances, ownership and equipped badges by Steam account on the server.
- [x] 5.7 [Cosmetics and trails](README.md#cosmetics-and-trails).
  - [x] Give badges, trails, death effects and Hunter accessories independent slots and preserve Phase 5.6 purchases.
  - [x] Show Hunter trails and accessories after release. Keep Prop trails visible only to their owner.
  - [x] Check purchases, previews, free switching, respawns and real eliminations on an isolated game.
- [x] Add [player model selection](README.md#player-models) to F1 and let Props use their Hunter model in a T-pose on spawn and reset.
  - [x] Align the arms and wrists with palms down and check bone rotation as well as reach.
- [x] 5.8 [Moving sprays](README.md#moving-sprays).
  - [x] Offer the player's own GMod spray, 15 stock logos and a separate gallery for server artwork.
  - [x] Let players choose any RGB tint and adjust opacity with a live preview.
  - [x] Anchor sprays to clear wall and floor surfaces and show them to everyone until the round ends.
  - [x] Check placement, replacement, cooldowns, late sync and cleanup in local Garry's Mod.
  - [x] Preview and save seven motion choices and keep each animation inside its placement square.
- [x] 5.9 [Chat tags](README.md#chat-tags).
  - [x] Preview and buy five cosmetic tags with GPoints. Save one equipped tag independently of other cosmetics.
  - [x] Show Admin and Superadmin tags automatically using current permissions. Keep staff tags out of the shop.
  - [x] Verify tag switching, changes in staff roles and private team chat in a local game.
- [x] 5.10 [Player preferences](README.md#player-preferences).
  - [x] Save the selector filter and sort order, taunt stars and options, and last Points Shop category per Steam account on this server.
  - [x] Restore Hunter and Prop model choices, spray design, color, opacity and motion. Keep keybinds and personal spray files local.
  - [x] Check separate accounts in Lua and verify the menus and starting Prop model in a local game after clearing the test client's settings.
- [x] 5.11 [Server ConVars and optional ULX integration](README.md#server-convars-and-ulx).
  - [x] Expose the nine server settings as ConVars and show their names in F1.
  - [x] Add `ulx phcvar` for queries and edits through ULX or XGUI. Default access to superadmins.
  - [x] Verify permissions, validation, queued settings and map changes on isolated servers with and without ULX.
- [x] 5.12 [Feature toggles](README.md#feature-toggles).
  - [x] Expose twelve switches in the server console, `ulx phcvar` and XGUI. Support shared defaults and map overrides.
  - [x] Update live menus and gameplay without clearing saved preferences, purchases or unrelated F1 edits.
  - [x] Verify permissions, live changes, late joins and map inheritance with Lua tests, isolated dedicated servers with and without ULX, and a local XGUI client.

## Phase 6 — Optimization and release

- [x] 6.1 [Optimize networking](docs/phase6.md#networking). Send exact compact hull dimensions and reuse unchanged taunt and player model lists.
- [x] 6.2 [Optimize server performance](docs/phase6.md#server-and-client-work). Reduce class lookups and share round checks across the unstuck scan.
- [x] 6.3 [Optimize client performance](docs/phase6.md#server-and-client-work). Skip unchanged scoreboard writes and reuse trail colors.
- [x] 6.4 [Review server-side validation](docs/phase6.md#validation-and-lan-accounts). Check action senders, payload sizes, permissions and stale requests.
- [x] 6.5 [Fix confirmed LAN account bugs](docs/phase6.md#validation-and-lan-accounts). Separate pending players and preserve their limits after authentication.
- [x] 6.6 [Test multiple maps](docs/phase6.md#four-map-test). Run a four-bot round and 14 checks on each of four maps.
- [x] 6.7 [Test with real multiplayer sessions](docs/phase6.md#two-player-lan-test).
  - [x] Verify the deployed build with one Steam client and one practice bot, including a late join, team swap and Hunter release.
  - [x] Run a session with friends and record the [playtest feedback](#friends-playtest-feedback). The menu showed three players on `ph_office`.
  - [x] Play both roles with two human clients, compare their views and scores, and record the results for 1.8.
- [x] 6.8 [Test add-on compatibility](docs/phase6.md#add-on-compatibility).
  - [x] Run 94 checks across seven dedicated server setups covering the standalone gamemode, developer menu, ULib, ULX and mounted content.
  - [x] Preserve an existing `ulx tauntmenu` command and handle delayed ULX loading.
- [x] 6.9 [Create gamemode branding and icons](docs/branding/README.md).
  - [x] Use original in-game screenshots with a minimal Derma title for GitHub and the Steam Workshop.
  - [x] Check the chase logo and running crate icon on light and dark backgrounds. Verify the 32px picker icon in Garry's Mod and check the 24px server browser size separately.
  - [x] Stage [32 rotating menu backgrounds on eight Prop Hunt maps](docs/branding/README.md#menu-backgrounds) and load each one in the Garry's Mod menu from the extracted test package.
- [x] Finish the starter content before packaging.
  - [x] Offer 16 Classic and 16 GMod [taunts](README.md#taunts) and allow servers to select custom clips by filename.
  - [x] Review the 120 LAN clips and [verify the private selection](docs/phase6.md#starter-content-checks). Keep 47 alongside the 32 starter sounds.
  - [x] Install the reviewed `taunt_pack.json` on LAN. Verify 79 sounds for Hunters, Props and automatic taunts.
  - [x] Use 19 stock game sound paths in v1.0. Exclude all 13 Classic recordings and 47 private clips. Require redistribution permission before adding any of those recordings to a release.
  - [x] Keep the 15 stock Garry's Mod logos and personal spray. Refresh the picker when a personal spray finishes loading. Keep [server artwork](README.md#server-artwork) optional.
  - [x] Test [14 rolls](docs/dice.md) with team effects, shared health gains and nonlethal losses. Allow servers to add paired rolls.
  - [x] [Review the 21 original cosmetics and round rewards](docs/shop.md) and support custom items in all five categories. The three [playtest additions](#optional-playtest-ideas) bring the catalog to 24 without changing existing prices.
  - [x] Verify the defaults and a mixed pack on an [isolated server](docs/phase6.md#starter-content-checks).
- [x] Complete [documentation](README.md) and [credits](CREDITS.md).
- [x] Build the [Steam Workshop package](README.md#steam-workshop-build) and verify its extracted contents.
  - [x] Remove the inherited Workshop ID so a server running this build no longer requests the original gamemode on join.
  - [x] Reserve a private listing for this project and put its ID in the packaged manifest only. Keep loose installs independent of Steam subscriptions.
- [x] Release version 1.0 on GitHub as `v1.0` with the Steam Workshop item initially set to private.

## Phase 7 — Performance and size

- [x] 7.1 [Record repeatable baselines](docs/phase7.md#71-baseline). Measure the package, client frame times, menu traffic, selector work and server movement hooks.
- [x] 7.2 [Reduce redundant disguise updates](docs/phase7.md#72-prop-movement-and-rotation). Keep late movement, rotation locks, hit detection and blocked turns working.
- [x] 7.3 [Optimize Prop Selector search and sorting](docs/phase7.md#73-prop-selector). Reuse titles and sort order within an offer. Verify filtered IDs and recycled previews in Garry's Mod.
- [x] 7.4 [Profile HUD and cosmetic rendering](docs/phase7.md#74-hud-and-cosmetics). Skip unchanged layouts and empty cosmetic slots. Verify the round bar, trails and hat placement in Garry's Mod.
- [x] 7.5 [Review server work and network traffic under load](docs/phase7.md#75-server-work-and-network-traffic). Check class callbacks, taunt scheduling, selector offers and map votes with up to 32 bots and a local client.
- [x] 7.6 [Consolidate duplicated Lua](docs/phase7.md#76-lua-consolidation). Share client file registration, Derma controls, countdowns and selector rules. Verify one HUD refresh per frame and one reconnect record per disconnect.
- [x] 7.7 [Compare package sizes and image quality](docs/phase7.md#77-package-size-and-image-quality). Keep all 32 original backgrounds after timing GMod menu changes.
- [x] 7.8 [Repeat the benchmarks and gameplay checks on the release candidate](docs/phase7.md#78-release-candidate-checks).

## Phase 8 — [Language support](docs/phase8.md)

- [x] 8.1 Use the player's GMod language for English, Spanish (Spain), German, French, Russian and Brazilian Portuguese. Include an English fallback when resource downloads are blocked.
- [x] 8.2 Translate F1, team selection, HUD, scoreboard, map voting, spectating and gameplay notifications. Keep server commands and player names intact.
- [x] 8.3 Translate the Prop Selector, all 413 model descriptions, 39 fallback lines, taunt labels, sprays, shop, dice and F1 administration. Preserve custom content and ownership.
- [x] 8.4 Validate translation keys, substitutions, source content, fallback and GMA packaging.
- [ ] 8.5 Review the translations with native speakers and check a mixed-language round with friends.
- [x] 8.6 Add the remaining 26 GMod languages in four batches. Cover all 1,506 phrases per language, multilingual search and Hebrew text layout.
- [x] 8.7 Add Arabic and Hindi, a local language picker on the welcome screen and F1, and a single refresh for rapid language changes.

## Friends playtest feedback

### Gameplay fixes

- [x] Reserve a grounded, clear start for each player before spawning anyone. Recheck displaced Hunters while they are still blind.
- [x] Let automatic and manual unstuck recover a player caught in a ceiling when the path down and the full landing are clear.
- [x] Keep a grounded Hunter in place at release. Recover only Hunters who are blocked or lack support.
- [x] Reject multiplayer starts without living players on both teams and retry without scoring, advancing the round or swapping twice.
- [x] Prevent dead Props returning to the death location as Hunters. Freeze input immediately and let the new position settle before locking it.
- [x] Repeat the [dedicated server checks](docs/phase6.md#friends-playtest-follow-up) with friends, including the original ceiling location if it can be identified.

### F1 menu and Prop Selector

- [x] Give Player Model its own F1 tab and move the picker out of Controls.
- [x] Prevent the 3D model preview from appearing over Controls during a tab switch.
- [x] Give Moving Sprays its own F1 tab and keep quick access outside F1.
- [x] Use a five-pip die on the Roll the Dice tab and button with the stock Derma bevel.
- [x] Match Prop details titles to their cards and remove the redundant physics line for map props. Verify the flavor text, stats and model path on Kitchen Stove002a.

### Moving Sprays

- [x] Use a horizontal Derma scrollbar and mouse wheel in the F1 and standalone spray galleries.
- [x] Remove the arrows and page counter from both galleries.
- [x] Keep the Hunter release countdown on the HUD and the placement lock in the picker.
- [x] Show “Spray again in…” beside **Place spray** or **Replace spray**.
- [x] Add the approved Sandbox Paint decals Eye, Smile and Noughts and Crosses alongside the existing logos, personal spray and server artwork.
- [x] Add the 37 approved GMod designs from the second preview. Preserve transparency and proportions for game graphics, impact marks, prop icons and graffiti across all seven motions.

### Map voting

- [x] Label the F1 request “Vote to start map vote” and show “Vote requested” once it is accepted.
- [x] Put the request button and map icon beside the current map name.
- [x] Show “Map vote imminent” only during the wait for a scheduled ballot.
- [x] Look up previews for every map on the roster, including new maps and Replay. Fall back to the map icon when artwork is unavailable. Verify `ph_office` and `ph_smallhouse` in-game.
- [x] Change Close to Minimize. Reopen with F1 and change a recorded vote before time runs out.

### Taunt Menu

- [x] Keep the sound picker under Audio and add an Animation tab for `act dance` and other supported gestures. Only released Hunters can perform them.
- [x] Let both teams preview each gesture on a separate player model without moving the player or their disguise.

### Points Shop

- [x] Replace the category buttons and active check mark with standard Derma tabs.
- [x] Refresh from server updates automatically and show Retry only if the account cannot be loaded.
- [x] Rename Accessories to Cosmetics. Keep the existing hat slot and add subcategories if other wearable types are introduced.
- [x] Preview hats on the Hunter model before purchase or equip.
- [x] Extend death effects and [check their visibility from another player's screen](docs/phase6.md#points-shop-checks).

### Optional playtest ideas

- [x] Add Block Fall with a red tint, a 90-degree fall and a burst of blocky particles.
- [x] Add Last Fart as a purchasable death effect with a private sound preview.
- [x] Verify the spelling against the [*Elliot Goes to School* credits](https://www.youtube.com/watch?v=qlPnzq3wWn4) and add the `[MR HIGGLESWORTH]` chat tag.

## Friends playtest update

- [x] Wait for two multiplayer team choices before the first round. Leave solo practice available in single-player. Test an idle picker, a spectator, the last Hunter leaving and the next player joining.
- [x] Add all eight stock GMod trails, nine more when TF2 is mounted and a trail using the wearer's personal spray.
- [x] Add 24 wearable props and check all 27 Hunter previews in GMod.
- [x] Hold TAB and left-click for an interactive scoreboard with Steam avatars, profile access and local voice mute.
- [x] Open every shop category in price order, including chat tags. Check both sort directions on the Cosmetics GPoints header.
- [x] [Rebalance GPoints](README.md#gpoints-scoring) with +1 per Prop kill, −1 per death, +5 per win and −5 per loss. Settle once, then clamp the balance at zero. Verify all four settings through the server console and ULX.
- [x] [Retest with friends](docs/phase6.md#run-with-two-people) for two-client round starts, remote profiles, voice mute, spray visibility and GPoints after swapping roles.

## Shop, Roll the Dice and admin controls

- [x] Expand the [Points Shop](docs/shop.md) to 154 items across five categories, including nine optional TF2 trails. Preserve existing IDs, prices and purchases.
- [x] Expand [Roll the Dice](docs/dice.md) to 36 outcomes and verify each team's draw pool, effect cleanup and cooldowns.
- [x] Add [F1, ULX and console controls](docs/content.md) for individual shop items, Moving Sprays and rolls. Keep the existing taunt manager.
- [x] Add separate badge, trail, death effect and hat switches. Verify 29 ConVars and 16 feature switches with ULX across a map change.
- [x] Keep ownership when disabling. Test removal with and without a refund, including offline settlement, retries and repurchase.
