-- Orbit changes only the local camera. Movement, Use and the disguise keep
-- the player's actual aim, including any rotation lock set with Reload.
local yawScale = GetConVar("m_yaw")
local pitchScale = GetConVar("m_pitch")
local wasDown = false

local function canOrbit(pl)
    return IsValid(pl) and pl:Team() == TEAM_PROPS and pl:Alive() and not pl:IsObserver()
        and GAMEMODE:FeatureEnabled("orbit")
end

hook.Add("PHFeatureChanged", "PH_OrbitToggle", function(key, enabled)
    if key ~= "orbit" or enabled then return end
    local pl = LocalPlayer()
    -- Keep tracking the button edge. Re-enabling while held must not toggle.
    if IsValid(pl) then pl.PHOrbit = nil end
end)

hook.Add("CreateMove", "PH_OrbitToggle", function(cmd)
    -- Extra mouse samples can have no buttons. Only real commands set edges.
    if cmd:CommandNumber() == 0 then return end
    local pl = LocalPlayer()
    local down = cmd:KeyDown(IN_ATTACK2)
    local pressed = down and not wasDown
    wasDown = down
    if not canOrbit(pl) then
        if IsValid(pl) then pl.PHOrbit = nil end
        return
    end
    if not pressed or vgui.CursorVisible() or gui.IsGameUIVisible() then return end
    if pl.PHOrbit then
        pl.PHOrbit = nil
    else
        local aim = cmd:GetViewAngles()
        pl.PHOrbit = Angle(aim.p, aim.y, 0)
    end
end)

hook.Add("InputMouseApply", "PH_OrbitMouse", function(cmd, x, y)
    local pl = LocalPlayer()
    if not canOrbit(pl) or not pl.PHOrbit then return end
    local orbit = pl.PHOrbit
    orbit.y = math.NormalizeAngle(orbit.y - x * yawScale:GetFloat())
    orbit.p = math.Clamp(orbit.p + y * pitchScale:GetFloat(), -89, 89)
    cmd:SetMouseX(0)
    cmd:SetMouseY(0)
    return true
end)

-- The old crosshair would suggest that Use targets the orbit view.
hook.Add("HUDShouldDraw", "PH_OrbitCrosshair", function(name)
    if name ~= "CHudCrosshair" then return end
    local pl = LocalPlayer()
    if canOrbit(pl) and pl.PHOrbit then return false end
end)
