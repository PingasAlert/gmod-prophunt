include("sh_init.lua")
include("sh_ulx_convars.lua")
include("sh_dice.lua")
include("cl_dice.lua")
include("sh_shop.lua")
include("cl_shop.lua")
include("cl_chat_tags.lua")
include("cl_shop_wearables.lua")
include("cl_shop_fall.lua")
include("cl_shop_death.lua")
include("sh_hulls.lua")
include("rotation_lock.lua")
include("cl_round_hud.lua")
include("cl_round_screens.lua")
include("cl_spectator.lua")
include("cl_prop_health.lua")
include("cl_prop_camera.lua")
include("cl_prop_orbit.lua")
include("cl_keybinds.lua")
include("sh_sprays.lua")
include("cl_spray_art.lua")
include("cl_sprays.lua")
include("cl_spray_menu.lua")
include("cl_selector.lua")
include("cl_scoreboard.lua")
include("cl_settings_requests.lua")
include("cl_server_settings.lua")
include("cl_taunt_access.lua")
include("cl_player_models.lua")
include("cl_main_menu.lua")
include("cl_map_vote.lua")
include("sh_taunt_acts.lua")
include("cl_taunt_animation.lua")
include("cl_taunts.lua")
include("sh_preferences.lua")
include("cl_preferences.lua")

include("prop_hunt/settings.lua").bindClient()

-- Decides where  the player view should be (forces third person for props)
function GM:CalcView(pl, origin, angles, fov)
	if pl:Team() == TEAM_PROPS and pl:Alive() and not pl:IsObserver() then
		return self:PropCameraView(pl, angles, fov)
	end
	self.PHCamera = nil
	local view = {}
	
	if blind and pl:Alive() and pl:Team() == TEAM_HUNTERS and not pl:IsObserver() then
		view.origin = Vector(20000, 0, 0)
		view.angles = Angle(0, 0, 0)
		view.fov = fov
		
		return view
	end
	
 	view.origin = origin 
 	view.angles	= angles 
 	view.fov = fov 
 	
 	-- Give the active weapon a go at changing the viewmodel position 
	local wep = pl:GetActiveWeapon()
	if IsValid(wep) then
		if wep.GetViewModelPosition then
			view.vm_origin, view.vm_angles = wep:GetViewModelPosition(origin*1, angles*1)
		end
		if wep.CalcView then
			view.origin, view.angles, view.fov = wep:CalcView(pl, origin*1, angles*1, fov)
		end
	end
	return view
end


-- Show hands!
function GM:PostDrawViewModel( vm, pl, weapon )
   if weapon.UseHands or (not weapon:IsScripted()) then
      local hands = LocalPlayer():GetHands()
      if IsValid(hands) then hands:DrawModel() end
   end
end

-- Sets the local blind variable to be used in CalcView
function SetBlind(um)
	blind = um:ReadBool()
end
usermessage.Hook("SetBlind", SetBlind)
