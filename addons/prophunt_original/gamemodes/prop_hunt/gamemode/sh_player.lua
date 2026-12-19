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


-- The movement hull stays protected for the entire Prop life, including Kleiner.
function meta:RestorePropCollision()
	if CLIENT || !self:IsValid() then return end
	-- A live refresh can leave a Phase 2.8 disguise active until respawn.
	if self.PHPreviousCollisionGroup then
		if self:GetCollisionGroup() == COLLISION_GROUP_IN_VEHICLE then
			self:SetCollisionGroup(self.PHPreviousCollisionGroup)
		end
		self.PHPreviousCollisionGroup = nil
	end
	local collision = self.PHOwnerCollision
	if collision then
		-- A disguise created before a live update has no saved ray flag.
		if collision.customRay == false then self:RemoveSolidFlags(FSOLID_CUSTOMRAYTEST) end
		if not collision.customBox then self:RemoveSolidFlags(FSOLID_CUSTOMBOXTEST) end
		self:ManipulateBoneScale(0, collision.scale)
		self:ManipulateBonePosition(0, collision.position)
		self.PHOwnerCollision = nil
	end
end

-- Clear the reference even if map cleanup has already removed the entity.
function meta:RemoveProp()
	if CLIENT || !self:IsValid() then return end
	local prop = self.ph_prop
	self:RestorePropCollision()
	self.ph_prop = nil
	self.lockRotation = false
	local hadRotation = self.usesNewRotation
	self.usesNewRotation = false
	if hadRotation then GAMEMODE:SyncRotationHUD(self) end
	if IsValid(prop) then prop:Remove() end
end
