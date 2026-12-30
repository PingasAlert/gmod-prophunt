-- Send the entry point, its manifest and the files included indirectly.
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("sh_client_files.lua")
AddCSLuaFile("sh_config.lua")
AddCSLuaFile("sh_player.lua")
AddCSLuaFile("sh_teams.lua")
AddCSLuaFile("cl_team_picker.lua")
AddCSLuaFile("prop_hunt/settings.lua")
include("sh_client_files.lua")

-- Loose multiplayer installs have no Workshop dependency. Only send our
-- catalogues, never other add-ons' strings in the shared resource folder.
if resource then
    local languages = {
        "en", "bg", "cs", "da", "de", "el", "en-pt", "es-es",
        "et", "fi", "fr", "he", "hr", "hu", "it", "ja",
        "ko", "lt", "nl", "no", "pl", "pt-br", "pt-pt", "ru",
        "sk", "sv-se", "th", "tr", "uk", "vi", "zh-cn", "zh-tw",
        "ar", "hi",
    }
    for _, code in ipairs(languages) do
        local folder = "resource/localization/" .. code .. "/"
        for _, name in ipairs(file.Find(folder .. "prophunt_*.properties", "GAME")) do
            resource.AddSingleFile(folder .. name)
        end
    end
end


-- If there is a mapfile send it to the client (sometimes servers want to change settings for certain maps)
if file.Exists("../gamemodes/prop_hunt/gamemode/maps/"..game.GetMap()..".lua", "LUA") then
	AddCSLuaFile("maps/"..game.GetMap()..".lua")
end


-- Include the required lua files
include("sh_init.lua")
include("sv_notices.lua")
include("sv_accounts.lua")
include("sv_player_models.lua")
include("sh_dice.lua")
include("sv_dice_effects.lua")
include("sv_dice.lua")
include("sh_shop.lua")
include("sv_shop.lua")
include("sv_shop_rewards.lua")
include("sv_shop_death.lua")
include("sh_sprays.lua")
include("sv_sprays.lua")
include("sh_hulls.lua")
include("sv_config.lua")
include("sv_convars.lua")
include("sh_ulx_convars.lua")
include("sh_content.lua")
include("sv_content.lua")
include("sv_server_settings.lua")
include("sv_map_ballot.lua")
include("sv_map_vote.lua")
include("sv_spawns.lua")
include("sv_unstuck.lua")
include("sv_hazards.lua")
include("sv_selector.lua")
include("sv_selector_catalog.lua")
include("sh_taunt_acts.lua")
include("sv_taunts.lua")
include("sh_preferences.lua")
include("sv_preferences.lua")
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

function GM:PlayerSetModel(pl)
    -- Only the visible ph_prop gets a starting model. Its hidden owner
    -- keeps the tiny model used by the disguise collision code.
    local model = "models/Gibs/Antlion_gib_small_3.mdl"
    if pl:Team() == TEAM_HUNTERS then model = self:ChooseHunterModel(pl) end
    util.PrecacheModel(model)
    pl:SetModel(model)
end
	
-- Called when a player tries to use an object
function GM:PlayerUse(pl, ent)
	if !IsValid(ent) || ent:IsMarkedForDeletion() then return false end
	if !pl:Alive() || pl:IsObserver() || pl:Team() == TEAM_SPECTATOR then return false end
	if pl:Team() == TEAM_PROPS && !IsValid(pl.ph_prop) then return false end
	-- Reserve Walk + Use only when the selector handles replacement.
	-- Otherwise, walking should not prevent an ordinary disguise copy.
	if pl:Team() == TEAM_PROPS && pl:KeyDown(IN_WALK) && self:FeatureEnabled("selector")
		&& table.HasValue(USABLE_PROP_ENTITIES, ent:GetClass()) then
		return false
	end
	
	if pl:Team() == TEAM_PROPS && pl:IsOnGround() && !pl:Crouching()
		&& table.HasValue(USABLE_PROP_ENTITIES, ent:GetClass()) && pl.ph_prop:GetModel() != ent:GetModel() then
		local copied, reason = self:TryPropDisguise(pl, ent)
		if not copied then
			if reason && CurTime() >= (pl.PHNextCopyHint or 0) then
				self.PHPropNotice(pl, reason)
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
	if side == TEAM_HUNTERS and not self:FeatureEnabled("flashlight") then return false end
	return (side == TEAM_HUNTERS or side == TEAM_PROPS)
		and self:InRound() and pl:Alive() and not pl:IsObserver()
		and not pl.PHHunterHiding and pl:CanUseFlashlight()
end

local function flashlightOff(pl)
	if pl:FlashlightIsOn() then pl:Flashlight(false) end
end
hook.Add("PostPlayerDeath", "PH_FlashlightOff", flashlightOff)
hook.Add("OnPlayerChangedTeam", "PH_FlashlightOff", flashlightOff)
hook.Add("PHFeatureChanged", "PH_FlashlightOff", function(key, enabled)
	if key ~= "flashlight" or enabled then return end
	for _, pl in ipairs(team.GetPlayers(TEAM_HUNTERS)) do flashlightOff(pl) end
end)

-- Called when a player leaves
function PlayerDisconnected(pl)
	pl:RemoveProp()
end
hook.Add("PlayerDisconnected", "PH_PlayerDisconnected", PlayerDisconnected)


function GM:ReleaseHunter(pl)
	-- A callback from this spawn must never release a later one.
	pl.PHHunterSpawnGeneration = (pl.PHHunterSpawnGeneration or 0) + 1
	-- UnLock alone has no effect if setup aborts before the delayed Lock.
	if pl.PHHunterHiding then
		pl:Freeze(false)
		pl:GodDisable()
	end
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

	-- Fretta calls SetupHands after PlayerSetModel, using the selected model.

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
	self:ResetSprays()
	self:ResetDiceEffects()
	self:AwardShopRound()
	self.PHRoundRoster = nil
	for _, pl in ipairs(player.GetAll()) do
		flashlightOff(pl)
		if pl:Team() == TEAM_HUNTERS then self:ReleaseHunter(pl) end
	end
end


-- A survivor can still be in play after the last opponent leaves. Keep the
-- chosen team, but use the same observer state as someone joining the lobby.
function GM:OnWaitingForPlayers()
	for _, pl in ipairs(player.GetAll()) do
		local side = pl:Team()
		if side == TEAM_HUNTERS then self:ReleaseHunter(pl) end
		if (side == TEAM_HUNTERS or side == TEAM_PROPS) and pl:Alive() and not pl:IsObserver() then
			pl:StripWeapons()
			pl:RemoveProp()
			if side == TEAM_PROPS then self:ResetPropHull(pl) end
			self:BecomeObserver(pl)
		end
	end
end

-- Called before start of round
function GM:OnPreRoundStart(num)
	self:ResetSprays()
	self:ResetDiceEffects()
	self.PHSelectorUses = {}
	self.PHConfig.startRound(self)
	game.CleanUpMap()
	self:PreparePropHuntTeams(num)

	UTIL_StripAllPlayers()
	if self:SpawnPropHuntPlayers() == false or not self:RecordPropHuntRoster() then
		-- A failed attempt can leave survivors on new teams or a partially
		-- spawned roster. Keep them out of play until the retry.
		self.PHRoundRoster = nil
		self:OnWaitingForPlayers()
		print("[Prop Hunt] Incomplete spawn. Retrying round " .. num .. " after the break.")
		return false
	end
	UTIL_FreezeAllPlayers()
end
