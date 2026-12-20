-- Send the required lua files to the client
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("sh_dice.lua")
AddCSLuaFile("cl_dice.lua")
AddCSLuaFile("sh_shop.lua")
AddCSLuaFile("cl_shop.lua")
AddCSLuaFile("cl_shop_wearables.lua")
AddCSLuaFile("cl_shop_death.lua")
AddCSLuaFile("cl_round_hud.lua")
AddCSLuaFile("cl_round_screens.lua")
AddCSLuaFile("cl_spectator.lua")
AddCSLuaFile("cl_prop_camera.lua")
AddCSLuaFile("cl_prop_orbit.lua")
AddCSLuaFile("cl_keybinds.lua")
AddCSLuaFile("cl_selector.lua")
AddCSLuaFile("cl_scoreboard.lua")
AddCSLuaFile("cl_team_picker.lua")
AddCSLuaFile("cl_settings_requests.lua")
AddCSLuaFile("cl_server_settings.lua")
AddCSLuaFile("cl_taunt_access.lua")
AddCSLuaFile("cl_main_menu.lua")
AddCSLuaFile("cl_map_vote.lua")
AddCSLuaFile("cl_taunts.lua")
AddCSLuaFile("cl_prop_health.lua")
AddCSLuaFile("sh_config.lua")
AddCSLuaFile("prop_hunt/settings.lua")
AddCSLuaFile("sh_init.lua")
AddCSLuaFile("sh_hulls.lua")
AddCSLuaFile("sh_teams.lua")
AddCSLuaFile("sh_player.lua")
AddCSLuaFile("rotation_lock.lua")


-- If there is a mapfile send it to the client (sometimes servers want to change settings for certain maps)
if file.Exists("../gamemodes/prop_hunt/gamemode/maps/"..game.GetMap()..".lua", "LUA") then
	AddCSLuaFile("maps/"..game.GetMap()..".lua")
end


-- Include the required lua files
include("sh_init.lua")
include("sh_dice.lua")
include("sv_dice_effects.lua")
include("sv_dice.lua")
include("sh_shop.lua")
include("sv_shop.lua")
include("sv_shop_rewards.lua")
include("sv_shop_death.lua")
include("sh_hulls.lua")
include("sv_config.lua")
include("sv_server_settings.lua")
include("sv_map_ballot.lua")
include("sv_map_vote.lua")
include("sv_spawns.lua")
include("sv_unstuck.lua")
include("sv_hazards.lua")
include("sv_selector.lua")
include("sv_selector_catalog.lua")
include("sv_taunts.lua")
include("rotation_lock.lua")


-- Server only constants
EXPLOITABLE_DOORS = {
	"func_door",
	"prop_door_rotating", 
	"func_door_rotating"
}
USABLE_PROP_ENTITIES = {
	"prop_physics",
	"prop_physics_multiplayer"
}


-- Block even scripted Hunter attacks before damage is applied.
hook.Add("EntityTakeDamage", "PH_EntityTakeDamage", function(_, dmg)
    local attacker = dmg:GetAttacker()
    if IsValid(attacker) and attacker:IsPlayer() and attacker.PHHunterHiding then return true end
end)

-- Pellets can alternate between two props, causing multiple damage events
-- per target. A new shot starts a new set even within the same server tick.
hook.Add("EntityFireBullets", "PH_BeginShot", function(shooter, bullet)
    if not shooter:IsPlayer() then return end
    shooter.PHPenaltyShot = (bullet.Num or 1) > 1 and {tick = engine.TickCount()} or nil
end)

-- Wait for the engine's damage result. Cancelled hits and map controls are
-- free. Disguise bans affect copying, not which physical props are decoys.
hook.Add("PostEntityTakeDamage", "PH_WrongPropPenalty", function(ent, dmg, took)
    local penalty = HUNTER_FIRE_PENALTY
    if not took or penalty <= 0 or dmg:GetDamage() <= 0 or not GAMEMODE:InRound() then return end
    if not IsValid(ent) or not table.HasValue(USABLE_PROP_ENTITIES, ent:GetClass())
        or ent:GetNoDraw() or not ent:IsSolid() then return end

    local hunter = dmg:GetAttacker()
    if not IsValid(hunter) or not hunter:IsPlayer() or hunter:Team() ~= TEAM_HUNTERS
        or not hunter:Alive() or hunter:IsObserver() or hunter.PHHunterHiding then return end
    local shot = hunter.PHPenaltyShot
    if shot and shot.tick == engine.TickCount() and (dmg:IsBulletDamage() or dmg:IsDamageType(DMG_BUCKSHOT)) then
        if shot[ent] then return end
        shot[ent] = true
    end

    -- Consume the roll only after the shot has been charged for this target.
    -- A waived pellet still marks the prop so later pellets stay free.
    local effect = GAMEMODE.GetDiceEffect and GAMEMODE:GetDiceEffect(hunter)
    if effect and effect.penalty ~= nil then
        penalty = penalty * effect.penalty
        GAMEMODE:ClearDiceEffect(hunter)
        if penalty == 0 then return end
    end
    local remaining = hunter:Health() - penalty
    if remaining > 0 then
        hunter:SetHealth(remaining)
    else
        -- Let Fretta handle the death, personal score and round outcome once.
        MsgAll(hunter:Name() .. " ran out of health after hitting the wrong prop.\n")
        hunter:Kill()
    end
end)


-- Called when player tries to pickup a weapon
function GM:PlayerCanPickupWeapon(pl, ent)
 	if pl:Team() != TEAM_HUNTERS then
		return false
	end
	
	return true
end

-- Make a variable for custom 3 combines.
local playerModels = {}
local function addModel(model)
	local t = {}
	t.model = model
	table.insert(playerModels, t)
end

-- delivered from stock Gmod's player manager
addModel("combine")
addModel("combineprison")
addModel("combineelite")
addModel("police")

function GM:PlayerSetModel(pl)
	-- set antlion gib small for Prop model. Do not change into others because this might purposed as a hitbox.
	local player_model = "models/Gibs/Antlion_gib_small_3.mdl"

	-- set 3 combine models based cl_playermodel info.
	local cl_playermodel = pl:GetInfo ( "cl_playermodel" )
	
	-- make it random selection
	local customModel = table.Random(playerModels)
	cl_playermodel = customModel.model
	
	-- translate it
	local modelname = player_manager.TranslatePlayerModel( cl_playermodel )
	
	-- for Hunter only
    if pl:Team() == TEAM_HUNTERS then
				player_model = modelname
    end
	
	-- Precache it
	util.PrecacheModel(player_model)
	pl:SetModel(player_model)
end
	
-- Called when a player tries to use an object
function GM:PlayerUse(pl, ent)
	if !IsValid(ent) || ent:IsMarkedForDeletion() then return false end
	if !pl:Alive() || pl:IsObserver() || pl:Team() == TEAM_SPECTATOR then return false end
	if pl:Team() == TEAM_PROPS && !IsValid(pl.ph_prop) then return false end
	-- Walk + Use is handled once by the replacement shortcut. Never also
	-- perform a free E copy or pick up the object on a failed replacement.
	if pl:Team() == TEAM_PROPS && pl:KeyDown(IN_WALK) && table.HasValue(USABLE_PROP_ENTITIES, ent:GetClass()) then
		return false
	end
	
	if pl:Team() == TEAM_PROPS && pl:IsOnGround() && !pl:Crouching()
		&& table.HasValue(USABLE_PROP_ENTITIES, ent:GetClass()) && pl.ph_prop:GetModel() != ent:GetModel() then
		local copied, reason = self:TryPropDisguise(pl, ent)
		if not copied then
			if reason && CurTime() >= (pl.PHNextCopyHint or 0) then
				pl:ChatPrint(reason)
				pl.PHNextCopyHint = CurTime() + 1
			end
			return false
		end
	end
	
	-- Keep the anti-spam delay specific to doors. Copying a disguise or
	-- pressing a lift button must not block the next door interaction.
	if table.HasValue(EXPLOITABLE_DOORS, ent:GetClass()) then
		local now = CurTime()
		if pl.last_door_time && pl.last_door_time + 1 > now then return false end
		pl.last_door_time = now
	end
	return true
end

-- Replace the stock F3 handler even on Lua refresh. Add-on hooks can still use it.
function GM:ShowSpare1()
end

-- Keep the stock flashlight and class permissions. Cleanup must still be
-- able to switch the light off after a death or a change of permissions.
function GM:PlayerSwitchFlashlight(pl, on)
	if not on then return true end
	local side = pl:Team()
	return (side == TEAM_HUNTERS or side == TEAM_PROPS)
		and self:InRound() and pl:Alive() and not pl:IsObserver()
		and not pl.PHHunterHiding and pl:CanUseFlashlight()
end

local function flashlightOff(pl)
	if pl:FlashlightIsOn() then pl:Flashlight(false) end
end
hook.Add("PostPlayerDeath", "PH_FlashlightOff", flashlightOff)
hook.Add("OnPlayerChangedTeam", "PH_FlashlightOff", flashlightOff)

-- Called when a player leaves
function PlayerDisconnected(pl)
	pl:RemoveProp()
end
hook.Add("PlayerDisconnected", "PH_PlayerDisconnected", PlayerDisconnected)


function GM:ReleaseHunter(pl)
	-- A callback from this spawn must never release a later one.
	pl.PHHunterSpawnGeneration = (pl.PHHunterSpawnGeneration or 0) + 1
	pl.PHHunterHiding = nil
	pl:Blind(false)
	pl:UnLock()
end

-- Fretta and the base gamemode store these timestamps on the player across lives.
function PlayerSpawn(pl)
	flashlightOff(pl)
	pl.DeathTime = nil
	pl.PHPenaltyShot = nil
	pl.NextSpawnTime = nil
	pl.last_door_time = nil
	pl.PHNextCopyHint = nil
	pl:SetNWFloat("RespawnTime", 0)

	local oldhands = pl:GetHands()
	if ( IsValid( oldhands ) ) then oldhands:Remove() end

	local hands = ents.Create( "gmod_hands" )
	if ( IsValid( hands ) ) then
		pl:SetHands( hands )
		hands:SetOwner( pl )

		-- Which hands should we use?
		local cl_playermodel = pl:GetInfo( "cl_playermodel" )
		local info = player_manager.TranslatePlayerHands( cl_playermodel )
		if ( info ) then
			hands:SetModel( info.model )
			hands:SetSkin( info.skin )
			hands:SetBodyGroups( info.body )
		end

		-- Attach them to the viewmodel
		local vm = pl:GetViewModel( 0 )
		hands:AttachToViewmodel( vm )

		vm:DeleteOnRemove( hands )
		pl:DeleteOnRemove( hands )

		hands:Spawn()
 	end

	GAMEMODE:ReleaseHunter(pl)
	pl:RemoveProp()
	pl:SetColor( Color(255, 255, 255, 255))
	pl:SetRenderMode( RENDERMODE_TRANSALPHA )
	GAMEMODE:ResetPropHull(pl)
	
	pl:SetCollisionGroup(COLLISION_GROUP_PASSABLE_DOOR)
end
hook.Add("PlayerSpawn", "PH_PlayerSpawn", PlayerSpawn)


-- CleanUpMap recreates map pickups. Leave player loadouts alone.
local function removeMapPickups()
	for _, pattern in ipairs({"weapon_*", "item_*"}) do
		for _, ent in ipairs(ents.FindByClass(pattern)) do
			if ent:CreatedByMap() and not IsValid(ent:GetOwner()) then ent:Remove() end
		end
	end
end
hook.Add("InitPostEntity", "PH_RemoveWeaponsAndItems", removeMapPickups)
hook.Add("PostCleanupMap", "PH_RemoveWeaponsAndItems", removeMapPickups)


-- Fretta normally unfreezes both teams here. Keep the spawn lock in place
-- until the Hunter's own release timer expires, including short hiding times.
function GM:OnRoundStart()
	for _, pl in ipairs(player.GetAll()) do
		if not pl.PHHunterHiding and pl:Team() ~= TEAM_SPECTATOR and pl:Team() ~= TEAM_CONNECTING then
			pl:Freeze(false)
		end
	end
end

-- This also runs for silent deaths, which skip the class death callback.
hook.Add("PostPlayerDeath", "PH_ReleaseHunter", function(pl)
	if pl:Team() == TEAM_HUNTERS then GAMEMODE:ReleaseHunter(pl) end
end)

hook.Add("PostPlayerDeath", "PH_RemoveDisguise", function(pl)
	if pl:Team() != TEAM_PROPS then return end
	pl:RemoveProp()
	GAMEMODE:ResetPropHull(pl)
end)

function GM:OnRoundEnd()
	self:ResetDiceEffects()
	self:AwardShopRound()
	self.PHRoundRoster = nil
	for _, pl in ipairs(player.GetAll()) do
		flashlightOff(pl)
		if pl:Team() == TEAM_HUNTERS then self:ReleaseHunter(pl) end
	end
end


-- Called before start of round
function GM:OnPreRoundStart(num)
	self:ResetDiceEffects()
	self.PHSelectorUses = {}
	self.PHConfig.startRound(self)
	game.CleanUpMap()
	self:PreparePropHuntTeams(num)

	UTIL_StripAllPlayers()
	self:SpawnPropHuntPlayers()
	self:RecordPropHuntRoster()
	UTIL_FreezeAllPlayers()
end
