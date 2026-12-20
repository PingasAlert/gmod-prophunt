-- Include needed files
include("shared.lua")


-- Predict translation only. Turns and rotation locks still use the server's yaw.
local function predictedOrigin(prop, pl)
	local feet = pl:GetPos()
	-- Starting player models share a foot origin. Only copied props have a
	-- resized hull and need the bottom-centre offset.
	if not pl.PHHullHeight then return feet end
	local offset = prop:OBBCenter()
	offset.z = prop:OBBMins().z
	offset:Rotate(Angle(0, prop:GetAngles().y, 0))
	return feet - offset
end

local function playing(pl)
	return IsValid(pl) and pl:Team() == TEAM_PROPS and pl:Alive() and not pl:IsObserver()
end

local owned, prepared, lastOrigin
local function clearOrigin()
	if IsValid(prepared) then prepared:SetRenderOrigin(nil) end
	prepared = nil
end

-- Source positions the ground shadow before ENT:Draw. Give both passes the
-- same origin, then release it even if the model was culled this frame.
hook.Add("PreRender", "PH_DisguiseOrigin", function()
	if prepared then clearOrigin() end
	local pl = LocalPlayer()
	if not playing(pl) then
		owned, lastOrigin = nil, nil
		return
	end
	if not IsValid(owned) or owned:GetOwner() ~= pl then
		owned, lastOrigin = nil, nil
		for _, prop in ipairs(ents.FindByClass("ph_prop")) do
			if prop:GetOwner() == pl then
				owned = prop
				break
			end
		end
		if not owned then return end
	end

	prepared = owned
	local origin = predictedOrigin(owned, pl)
	owned:SetRenderOrigin(origin)
	owned:SetupBones()
	if origin ~= lastOrigin then
		owned:UpdateShadow()
		lastOrigin = origin
	end
end)
hook.Add("PostRender", "PH_DisguiseOrigin", clearOrigin)

function ENT:Draw(flags)
	local pl = LocalPlayer()
	local owner = self:GetOwner()
	local predicted = owner == pl and playing(pl)
	if prepared == self and not predicted then clearOrigin() end
	-- In first person the spectator's camera is inside this player's disguise.
	if IsValid(pl) and pl:GetObserverMode() == OBS_MODE_IN_EYE and IsValid(owner)
		and pl:GetObserverTarget() == owner then return end
	if not predicted then
		self:DrawModel(flags)
		return
	end

	local lit = pl:FlashlightIsOn()
	-- The stock light starts at the owner's eyes, often inside the disguise.
	-- Leave depth draws from other light sources alone.
	local shadow = flags and bit.band(flags, STUDIO_SHADOWDEPTHTEXTURE) ~= 0
	if lit and shadow and EyePos():DistToSqr(pl:EyePos()) < 32 * 32 then return end

	-- A draw outside the main render pass still needs a temporary override.
	local temporary = prepared ~= self
	if temporary then
		self:SetRenderOrigin(predictedOrigin(self, pl))
		self:SetupBones()
	end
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
	if temporary then self:SetRenderOrigin(nil) end
end
