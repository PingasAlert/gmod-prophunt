-- Create new class
local CLASS = {}


-- Some settings for the class
CLASS.DisplayName			= "Prop"
CLASS.StartHealth			= 100
CLASS.MaxHealth				= 100
CLASS.WalkSpeed 			= 250
CLASS.CrouchedWalkSpeed 	= 0.2
CLASS.RunSpeed				= 270
CLASS.DuckSpeed				= 0.2
CLASS.DrawTeamRing			= false


-- Called by spawn and sets loadout
function CLASS:Loadout(pl)
	-- Props don't get anything
end


-- Called when player spawns with this class
function CLASS:OnSpawn(pl)
	pl:SetColor( Color(255, 255, 255, 0))
	
	pl.ph_prop = ents.Create("ph_prop")
	-- A preference change must not change the current life on selector reset.
	pl.ph_prop.PHDefaultModel = GAMEMODE:ChooseDefaultPropModel(pl)
	pl.ph_prop:SetPos(pl:GetPos())
	pl.ph_prop:SetAngles(pl:GetAngles())
	pl.ph_prop:Spawn()
	pl.ph_prop:SetSolid(SOLID_BBOX)
	pl.ph_prop:SetOwner(pl)
	
	pl.ph_prop.max_health = 100
	GAMEMODE:ProtectPropOwner(pl, pl.ph_prop)
	GAMEMODE:SetupPropRotation(pl)
end


-- Register
player_class.Register("Prop", CLASS)
