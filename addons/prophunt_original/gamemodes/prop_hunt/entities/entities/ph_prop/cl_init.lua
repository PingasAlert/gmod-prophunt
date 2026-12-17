-- Include needed files
include("shared.lua")


-- Only the owner moves on the predicted timeline. Other players see the
-- server pose, including its clearance checks and rotation lock.
function ENT:Draw()
	local pl = LocalPlayer()
	if not IsValid(pl) or self:GetOwner() ~= pl or not pl:Alive() or pl:IsObserver() then
		self:DrawModel()
		return
	end

	local origin = pl:GetPos()
	if self:GetModel() ~= "models/player/kleiner.mdl" then
		local offset = self:OBBCenter()
		offset.z = self:OBBMins().z
		offset:Rotate(Angle(0, self:GetAngles().y, 0))
		origin = origin - offset
	end
	self:SetRenderOrigin(origin)
	self:SetupBones()
	self:DrawModel()
	self:SetRenderOrigin(nil)
end
