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

-- The client receives the same switches as the server when it joins.
-- Older snapshots have every feature enabled.
function GM:FeatureEnabled(key)
    return not self.PHFeatures or self.PHFeatures[key] ~= false
end

-- Keep the legacy help string and the main menu on the same active rules.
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
    local guide = {
        hunters = ("Your blindfold lifts after %d seconds. Find every Prop before time runs out. "):format(HUNTER_BLINDLOCK_TIME)
            .. loadout .. " " .. penalty .. " " .. reward,
        props = ("You have %d seconds to hide before the Hunters can see. "):format(HUNTER_BLINDLOCK_TIME)
            .. "Aim at an object and press Use to copy it. Larger props have more health. "
            .. "Changing disguise keeps your remaining health percentage. Stay hidden until time runs out.",
        light = self:FeatureEnabled("flashlight")
            and "Props can use their flashlight while hiding. Hunters can turn theirs on after the blindfold lifts."
            or "Only Props can use a flashlight on this server."
    }
    self.PHGuide = guide
    self.Help = table.concat({
        "Prop Hunt is a twist on the classic backyard game Hide and Seek.",
        "Props\n" .. guide.props .. " The default Use key is [E].",
        "Hunters\n" .. guide.hunters,
        "Use your flashlight key (default [F]) to toggle the light. " .. guide.light,
        "Props can press [R] to lock their rotation." .. (self:FeatureEnabled("orbit")
            and " Right-click to orbit your Prop without turning it. Right-click again to return to your aim." or "")
    }, "\n\n")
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
