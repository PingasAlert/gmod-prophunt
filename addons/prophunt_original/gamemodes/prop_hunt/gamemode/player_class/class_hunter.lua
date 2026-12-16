-- Create new class
local CLASS = {}


-- Some settings for the class
CLASS.DisplayName			= "Hunter"
CLASS.WalkSpeed 			= 230
CLASS.CrouchedWalkSpeed 	= 0.2
CLASS.RunSpeed				= 250
CLASS.DuckSpeed				= 0.2
CLASS.DrawTeamRing			= false


-- Called by spawn and sets loadout
function CLASS:Loadout(pl)
    pl:GiveAmmo(64, "Buckshot")
    pl:GiveAmmo(255, "SMG1")
    pl:GiveAmmo(12, "357")
    
    pl:Give("weapon_crowbar")
    pl:Give("weapon_shotgun")
    pl:Give("weapon_smg1")
	pl:Give("item_ar2_grenade")
    pl:Give("weapon_357")
	
	local cl_defaultweapon = pl:GetInfo("cl_defaultweapon") 
 	 
 	if pl:HasWeapon(cl_defaultweapon) then 
 		pl:SelectWeapon(cl_defaultweapon)
 	end 
end


-- Called when player spawns with this class
function CLASS:OnSpawn(pl)
	pl.PHHunterSpawnGeneration = ( pl.PHHunterSpawnGeneration or 0 ) + 1
	local spawnGeneration = pl.PHHunterSpawnGeneration
	local round = GetGlobalInt("RoundNumber", 0)
	local roundStart = GetGlobalFloat("RoundStartTime", 0)
	local unlock_time = math.Clamp(HUNTER_BLINDLOCK_TIME - (CurTime() - roundStart), 0, HUNTER_BLINDLOCK_TIME)
	local function isCurrentHunter()
		return IsValid(pl) && pl:Alive() && pl:Team() == TEAM_HUNTERS
			&& pl.PHHunterSpawnGeneration == spawnGeneration
			&& GAMEMODE:InRound() && GetGlobalInt("RoundNumber", 0) == round
			&& GetGlobalFloat("RoundStartTime", 0) == roundStart
	end
	
	if unlock_time > 2 then
		pl:Blind(true)
		timer.Simple(2, function()
			if isCurrentHunter() then pl:Lock() end
		end)
		timer.Simple(unlock_time, function()
			if !isCurrentHunter() then return end
			pl:Blind(false)
			pl:UnLock()
		end)
	end
end


-- Fretta creates the ragdoll once. PostPlayerDeath handles the blindfold.
function CLASS:OnDeath(pl, attacker, dmginfo)
end


-- Register
player_class.Register("Hunter", CLASS)
