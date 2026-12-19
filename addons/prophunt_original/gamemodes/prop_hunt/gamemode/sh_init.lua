-- Include the required lua files
include("sh_config.lua")
include("sh_player.lua")


-- Include the configuration for this map
if file.Exists("../gamemodes/prop_hunt/gamemode/maps/"..game.GetMap()..".lua", "LUA") || file.Exists("../lua_temp/prop_hunt/gamemode/maps/"..game.GetMap()..".lua", "LUA") then
	include("maps/"..game.GetMap()..".lua")
end


-- Fretta!
DeriveGamemode("fretta")
IncludePlayerClasses()


-- Information about the gamemode
GM.Name		= "Prop Hunt (Hide'n'Seek)"
GM.Author	= "Kowalski Dragon (kowalski7cc) - Original by AMT"
GM.Email	= "kowalski.7cc@xspacesoft.com"
GM.Website	= "https://github.com/kowalski7cc/prophunt-hidenseek-original"

-- Help info
function GM:RefreshPropHuntHelp()
local penalty = HUNTER_FIRE_PENALTY > 0
    and ("You lose " .. HUNTER_FIRE_PENALTY .. " HP for each ordinary prop you damage. A shotgun blast counts once per prop.")
    or "The wrong-prop penalty is disabled."
local reward = HUNTER_KILL_BONUS > 0
    and ("Eliminating a Prop restores up to " .. HUNTER_KILL_BONUS .. " HP.")
    or "Eliminating a Prop gives no health."
local grenades = HUNTER_SMG_GRENADES or 1
local loadout = ("You start with %d HP and %d SMG grenade%s."):format(
    HUNTER_START_HEALTH or 100, grenades, grenades == 1 and "" or "s")
self.Help = [[Prop Hunt is a twist on the classic backyard game Hide and Seek.

As a Prop you have ]]..HUNTER_BLINDLOCK_TIME..[[ seconds to replicate an existing prop on the map and then find a good hiding spot. Press [E] to replicate the prop you are looking at. Your health is scaled based on the size of the prop you replicate.

As a Hunter you will be blindfolded for the first ]]..HUNTER_BLINDLOCK_TIME..[[ seconds of the round while the Props hide. ]]..loadout..[[ When your blindfold is taken off, find and eliminate the Props. ]]..penalty..[[ ]]..reward..[[

Use your flashlight key (default [F]) to toggle the light. Props can use it while hiding. Hunters can use it once the blindfold comes off.

Props can press [R] to lock their rotation. Right-click to orbit your Prop without turning it. Right-click again to return to your aim.]]
end
GM:RefreshPropHuntHelp()


-- Fretta configuration
GM.AddFragsToTeamScore		= false -- Team totals count round wins. Frags stay on player rows.
GM.CanOnlySpectateOwnTeam 	= true
GM.ValidSpectatorModes 		= { OBS_MODE_CHASE, OBS_MODE_IN_EYE, OBS_MODE_ROAMING }
GM.Data 					= {}
GM.EnableFreezeCam			= true
GM.GameLength				= GAME_TIME
GM.NoAutomaticSpawning		= true
GM.NoNonPlayerPlayerDamage	= true
GM.NoPlayerPlayerDamage 	= true
GM.RoundBased				= true
GM.RoundLimit				= ROUNDS_PER_MAP
GM.RoundLength 				= ROUND_TIME
GM.RoundPreStartTime		= 0
GM.RoundPostLength          = ROUND_POST_TIME
GM.SelectModel				= false
GM.SuicideString			= "suicided or died mysteriously."
GM.TeamBased 				= true
GM.AutomaticTeamBalance      = false -- Fretta's periodic balancer can kill live players.
GM.ForceJoinBalancedTeams    = true

include("sh_teams.lua")


-- Called on gamemdoe initialization to create teams
function GM:CreateTeams()
	if !GAMEMODE.TeamBased then
		return
	end
	
	TEAM_HUNTERS = 1
	team.SetUp(TEAM_HUNTERS, "Hunters", Color(150, 205, 255, 255))
	team.SetSpawnPoint(TEAM_HUNTERS, {"info_player_counterterrorist", "info_player_combine", "info_player_deathmatch", "info_player_axis"})
	team.SetClass(TEAM_HUNTERS, {"Hunter"})

	TEAM_PROPS = 2
	team.SetUp(TEAM_PROPS, "Props", Color(255, 60, 60, 255))
	team.SetSpawnPoint(TEAM_PROPS, {"info_player_terrorist", "info_player_rebel", "info_player_deathmatch", "info_player_allies"})
	team.SetClass(TEAM_PROPS, {"Prop"})
end
