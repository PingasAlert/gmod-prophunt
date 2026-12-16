-- Finds the player meta table or terminates
local meta = FindMetaTable("Player")
if !meta then return end


-- Blinds the player by setting view out into the void
function meta:Blind(bool)
	if !self:IsValid() then return end
	
	if SERVER then
		umsg.Start("SetBlind", self)
		if bool then
			umsg.Bool(true)
		else
			umsg.Bool(false)
		end
		umsg.End()
	elseif CLIENT then
		blind = bool
	end
end


-- Clear the reference even if map cleanup has already removed the entity.
function meta:RemoveProp()
	if CLIENT || !self:IsValid() then return end
	local prop = self.ph_prop
	self.ph_prop = nil
	self.lockRotation = false
	self.usesNewRotation = false
	if IsValid(prop) then prop:Remove() end
end
