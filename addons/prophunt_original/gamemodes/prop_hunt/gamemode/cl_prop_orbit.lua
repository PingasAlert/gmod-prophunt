-- Orbit changes only the local camera. Movement, Use and the disguise keep
-- the player's actual aim, including any rotation lock set with Reload.
local yawScale = GetConVar("m_yaw")
local pitchScale = GetConVar("m_pitch")
local wasDown = false

local function canOrbit(pl)
    return IsValid(pl) and pl:Team() == TEAM_PROPS and pl:Alive() and not pl:IsObserver()
end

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

local background = Color(0, 0, 0, 90)
local foreground = Color(255, 220, 0, 220)
hook.Add("HUDPaint", "PH_OrbitHint", function()
    local pl = LocalPlayer()
    if not canOrbit(pl) or not pl.PHOrbit or GAMEMODE.ScoreboardVisible then return end
    local key = input.LookupBinding("+attack2") or "secondary attack"
    local action = string.lower(key) == "mouse2" and "Right-click" or string.upper(key)
    local hint = action .. " to exit orbit"
    surface.SetFont("HudSelectionText")
    local width, height = surface.GetTextSize(hint)
    local x, y = math.floor(ScrW()/2), ScrH() - 106
    draw.RoundedBox(6, x-math.ceil(width/2)-10, y-math.ceil(height/2)-6, width+20, height+12, background)
    draw.SimpleText(hint, "HudSelectionText", x, y, foreground, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)
