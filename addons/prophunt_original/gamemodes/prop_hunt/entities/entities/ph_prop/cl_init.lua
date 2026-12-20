-- Include needed files
include("shared.lua")


-- Only the owner moves on the predicted timeline. Other players see the
-- server pose, including its clearance checks and rotation lock.
function ENT:Draw(flags)
	local pl = LocalPlayer()
	local owner = self:GetOwner()
	-- In first person the spectator's camera is inside this player's disguise.
	if IsValid(pl) and pl:GetObserverMode() == OBS_MODE_IN_EYE and IsValid(owner)
		and pl:GetObserverTarget() == owner then return end
	if not IsValid(pl) or owner ~= pl or not pl:Alive() or pl:IsObserver() then
		self:DrawModel(flags)
		return
	end

	local lit = pl:FlashlightIsOn()
	-- The stock light starts at the owner's eyes, often inside the disguise.
	-- Leave depth draws from other light sources alone.
	local shadow = flags and bit.band(flags, STUDIO_SHADOWDEPTHTEXTURE) ~= 0
	if lit and shadow and EyePos():DistToSqr(pl:EyePos()) < 32 * 32 then return end

	local origin = pl:GetPos()
	if self:GetModel() ~= "models/player/kleiner.mdl" then
		local offset = self:OBBCenter()
		offset.z = self:OBBMins().z
		offset:Rotate(Angle(0, self:GetAngles().y, 0))
		origin = origin - offset
	end
	self:SetRenderOrigin(origin)
	self:SetupBones()
	-- A tall disguise can fill the space between the third-person camera
	-- and the lit wall. Fade just this draw, never the networked model.
	local depth = shadow or (flags and bit.band(flags, STUDIO_SSAODEPTHTEXTURE) ~= 0)
	if lit and not depth and (pl.PHHullHeight or 72) > 16 then
		local blend = render.GetBlend()
		render.SetBlend(blend * 0.28)
		self:DrawModel(flags)
		render.SetBlend(blend)
	else
		self:DrawModel(flags)
	end
	self:SetRenderOrigin(nil)
end
