-- Send required files to client
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")


-- Include needed files
include("shared.lua")


-- Keep the standing legs and torso used by shot traces. In a ValveBiped
-- arm the local X axis runs down the limb. Align the upper arm with the
-- side of the body, then straighten each child relative to its parent.
local function poseArms(prop, pose)
	local angles = {}
	for _, side in ipairs({"L", "R"}) do
		local target = prop:GetRight() * (side == "L" and -1 or 1)
		for _, part in ipairs({"UpperArm", "Forearm", "Hand"}) do
			local bone = prop:LookupBone("ValveBiped.Bip01_" .. side .. "_" .. part)
			local matrix = bone and prop:GetBoneMatrix(bone)
			if not matrix then return end
			local original = matrix:GetAngles()
			local axis = WorldToLocal(target, angle_zero, vector_origin, original)
			local delta = axis:Angle()
			delta:Normalize()
			angles[bone] = delta
			target = original:Forward()
		end
	end
	for bone, delta in pairs(angles) do
		pose[#pose + 1] = bone
		prop:ManipulateBoneAngles(bone, delta)
	end
	-- Rebuild the shot bounds once the raised arms are in the bone cache.
	-- This covers the wrists without widening the box that blocks movement.
	timer.Simple(0.15, function()
		if IsValid(prop) and prop.PHDefaultPose == pose then
			prop:SetSurroundingBoundsType(BOUNDS_HITBOXES)
		end
	end)
end

function ENT:ClearDefaultPose()
	for _, bone in ipairs(self.PHDefaultPose) do
		self:ManipulateBoneAngles(bone, angle_zero)
	end
	self.PHDefaultPose = nil
	self:SetSurroundingBoundsType(BOUNDS_COLLISION)
	self:SetPlaybackRate(1)
end

function ENT:SetDefaultModel()
	if self.PHDefaultPose then self:ClearDefaultPose() end
	self:SetModel(self.PHDefaultModel or "models/player/kleiner.mdl")
	local pose = {}
	self.PHDefaultPose = pose
	local function current()
		return IsValid(self) and self.PHDefaultPose == pose and not self.PHShape
	end
	-- Source caches bone matrices for the tick. Allow the new model to
	-- settle, then read the frozen animation on a later simulation tick.
	timer.Simple(0, function()
		if not current() then return end
		self:ResetSequence("idle_all_01")
		self:SetCycle(0)
		self:SetPlaybackRate(0)
		timer.Simple(engine.TickInterval() * 2, function()
			if current() then poseArms(self, pose) end
		end)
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
