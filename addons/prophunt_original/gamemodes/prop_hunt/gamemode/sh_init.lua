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
GM.Website	= "https://github.com/PingasAlert/gmod-prophunt"

-- The client receives the same switches as the server when it joins.
-- Older snapshots have every feature enabled.
function GM:FeatureEnabled(key)
    return not self.PHFeatures or self.PHFeatures[key] ~= false
end

-- Keep the legacy help string and the main menu on the same active rules.
function GM:RefreshPropHuntHelp()
    -- Fretta also reads GM.Help on the server, where the client language API
    -- is unavailable. Keep that copy in English and share the rule checks.
    local T = self.PHText
    local function help(key, english, ...)
        if T then return T(key, ...) end
        return string.format(english, ...)
    end
    local penalty = HUNTER_FIRE_PENALTY > 0
        and help("menu.help.penalty", "You lose %d HP for each ordinary prop you damage. A shotgun blast counts once per prop.", HUNTER_FIRE_PENALTY)
        or help("menu.help.no_penalty", "The wrong-prop penalty is disabled.")
    local reward = HUNTER_KILL_BONUS > 0
        and help("menu.help.reward", "Eliminating a Prop restores up to %d HP.", HUNTER_KILL_BONUS)
        or help("menu.help.no_reward", "Eliminating a Prop gives no health.")
    local grenades = HUNTER_SMG_GRENADES or 1
    local health = HUNTER_START_HEALTH or 100
    local loadout = grenades == 1
        and help("menu.help.loadout_one", "You start with %d HP and %d SMG grenade.", health, grenades)
        or help("menu.help.loadout", "You start with %d HP and %d SMG grenades.", health, grenades)
    local hunters = help("menu.help.hunters", "Your blindfold lifts after %d seconds. Find every Prop before time runs out.", HUNTER_BLINDLOCK_TIME)
    -- Each translated sentence is already in display order.
    local rtl = self.PHIsRTL and self.PHIsRTL(hunters)
    local function pair(first, second)
        if not second then return first end
        if rtl then return second .. " " .. first end
        return first .. " " .. second
    end
    local guide = {
        hunters = rtl and table.concat({reward, penalty, loadout, hunters}, " ")
            or table.concat({hunters, loadout, penalty, reward}, " "),
        props = help("menu.help.props", "You have %d seconds to hide before the Hunters can see. "
            .. "Aim at an object and press Use to copy it. Larger props have more health. "
            .. "Changing disguise keeps your remaining health percentage. Stay hidden until time runs out.", HUNTER_BLINDLOCK_TIME),
        light = self:FeatureEnabled("flashlight")
            and help("menu.help.light", "Props can use their flashlight while hiding. Hunters can turn theirs on after the blindfold lifts.")
            or help("menu.help.prop_light", "Only Props can use a flashlight on this server.")
    }
    self.PHGuide = guide
    self.Help = table.concat({
        help("menu.help.intro", "Prop Hunt is a twist on the classic backyard game Hide and Seek."),
        help("common.props", "Props") .. "\n" .. pair(guide.props, help("menu.help.use", "The default Use key is [E].")),
        help("common.hunters", "Hunters") .. "\n" .. guide.hunters,
        pair(help("menu.help.flashlight", "Use your flashlight key (default [F]) to toggle the light."), guide.light),
        pair(help("menu.help.lock", "Props can press [R] to lock their rotation."), self:FeatureEnabled("orbit")
            and help("menu.help.orbit", "Right-click to orbit your Prop without turning it. Right-click again to return to your aim."))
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
