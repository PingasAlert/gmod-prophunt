-- Create new class
local CLASS = {}


-- Some settings for the class
CLASS.DisplayName			= "Hunter"
CLASS.WalkSpeed 			= 230
CLASS.CrouchedWalkSpeed 	= 0.2
CLASS.RunSpeed				= 250
CLASS.DuckSpeed				= 0.2
CLASS.DrawTeamRing			= false


-- Fretta selects the player's preferred weapon after this callback.
function CLASS:Loadout(pl)
    pl:GiveAmmo(64, "Buckshot")
    pl:GiveAmmo(255, "SMG1")
    pl:GiveAmmo(12, "357")

    pl:Give("weapon_crowbar")
    pl:Give("weapon_shotgun")
    pl:Give("weapon_smg1")
    -- A pickup at the spawn point can be left behind or collected by a teammate.
    pl:GiveAmmo(1, "SMG1_Grenade", true)
    pl:Give("weapon_357")
end


-- Called when player spawns with this class
function CLASS:OnSpawn(pl)
	pl.PHHunterSpawnGeneration = ( pl.PHHunterSpawnGeneration or 0 ) + 1
	local spawnGeneration = pl.PHHunterSpawnGeneration
	local round = GetGlobalInt("RoundNumber", 0)
	local roundStart = GetGlobalFloat("RoundStartTime", 0)
	local unlock_time = roundStart + HUNTER_BLINDLOCK_TIME - CurTime()
	local function isCurrentHunter()
		return IsValid(pl) && pl:Alive() && pl:Team() == TEAM_HUNTERS
			&& pl.PHHunterSpawnGeneration == spawnGeneration
			&& GAMEMODE:InRound() && GetGlobalInt("RoundNumber", 0) == round
			&& GetGlobalFloat("RoundStartTime", 0) == roundStart
	end
	
	-- Fretta spawns the roster just before it marks the round active.
	if unlock_time > 0 and (GAMEMODE.PHStartingRound or GAMEMODE:InRound()) then
		pl.PHHunterHiding = true
		pl:Blind(true)
		pl:Lock()
		timer.Simple(unlock_time, function()
			if not isCurrentHunter() then return end
			GAMEMODE:CheckHunterSpawn(pl)
			GAMEMODE:ReleaseHunter(pl)
		end)
	end
end


-- Fretta creates the ragdoll once. PostPlayerDeath handles the blindfold.
function CLASS:OnDeath(pl, attacker, dmginfo)
end


-- Register
player_class.Register("Hunter", CLASS)
