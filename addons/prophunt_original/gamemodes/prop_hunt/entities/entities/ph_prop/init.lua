-- Send required files to client
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")


-- Include needed files
include("shared.lua")


function ENT:SetDefaultModel()
	self:SetModel("models/player/kleiner.mdl")
	-- Sequence zero is a ragdoll. Wait for the model change before putting
	-- the server's hitboxes in the standing pose, including after a reset.
	timer.Simple(0, function()
		if not IsValid(self) or self.PHShape then return end
		self:ResetSequence("idle_all_01")
		self:SetCycle(0)
	end)
end

function ENT:Initialize()
	self:SetDefaultModel()
	self.health = 100
end


-- The disguise owns its health. Only the current owner's live disguise
-- can record an elimination, and only during the round.
function ENT:OnTakeDamage(dmg)
	local pl = self:GetOwner()
	local attacker = dmg:GetAttacker()
	if not GAMEMODE:InRound() or GAMEMODE.NoPlayerDamage or dmg:GetDamage() <= 0 then return end
	if not IsValid(pl) or not pl:IsPlayer() or pl:Team() ~= TEAM_PROPS
		or not pl:Alive() or pl:IsObserver() or pl:HasGodMode() or pl.ph_prop ~= self then return end
	if not IsValid(attacker) or not attacker:IsPlayer() or attacker:Team() ~= TEAM_HUNTERS
		or not attacker:Alive() or attacker:IsObserver() or attacker.PHHunterHiding then return end

	self:ApplyPropDamage(dmg, attacker)
end

-- Both Hunter hits and map hazards use the same fractional health pool.
-- Only an actual Hunter hit carries a player reward.
function ENT:ApplyPropDamage(dmg, attacker)
	local pl = self:GetOwner()
	-- Only validated Hunter hits pass an attacker. Leave map hazards and
	-- the original damage event unchanged, including for fractional damage.
	local effect = attacker and GAMEMODE.GetDiceEffect and GAMEMODE:GetDiceEffect(pl)
	self.health = self.health - dmg:GetDamage() * (effect and effect.incoming or 1)
	self.healthFraction = nil
	if self.health > 0 then
		pl:SetHealth(math.ceil(self.health))
		return
	end

	-- PostPlayerDeath removes the disguise even for silent deaths. Capture
	-- the notice first so nothing below relies on a removed entity.
	local cause = dmg:GetAttacker():GetClass()
	if attacker then
		local inflictor = dmg:GetInflictor()
		if inflictor == attacker then inflictor = attacker:GetActiveWeapon() end
		if IsValid(inflictor) then cause = inflictor:GetClass() end
	end
	pl:KillSilent()
	if pl:Alive() then return end

	pl:AddDeaths(1)
	if not attacker then
		GAMEMODE:AnnounceHazardDeath(pl, cause)
		return
	end
	attacker:AddFrags(1)
	-- A kill can restore missing health, never take away bonus health.
	local hp = attacker:Health()
	local cap = HUNTER_START_HEALTH or 100
	if HUNTER_KILL_BONUS > 0 and hp > 0 and hp < cap and attacker:Alive() then
		attacker:SetHealth(math.min(cap, hp + HUNTER_KILL_BONUS))
	end

	net.Start("PlayerKilledByPlayer")
		net.WriteEntity(pl)
		net.WriteString(cause)
		net.WriteEntity(attacker)
	net.Broadcast()
	MsgAll(attacker:Name() .. " found and killed " .. pl:Name() .. "\n")
end
