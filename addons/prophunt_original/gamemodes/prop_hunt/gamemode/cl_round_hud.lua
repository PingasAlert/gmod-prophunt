-- Fretta owns the original DHudBar. Only raise it if the native health or
-- secondary ammo strip would intersect it. Source uses a 480-unit HUD.
function GM:GetRoundBarOffset(width)
    local units = LocalPlayer():Team() == TEAM_HUNTERS and 250 or 118
    local side = math.ceil(units * ScrH() / 480)
    if (ScrW() - width) / 2 >= side + 8 then return 0 end
    return math.max(0, math.ceil(ScrH() / 10) + 6 - 32)
end

local function makeNotice()
    local panel = vgui.Create("DPanel")
    panel:SetSkin("Default")
    panel:ParentToHUD()
    panel:SetMouseInputEnabled(false)
    panel:SetKeyboardInputEnabled(false)
    panel:SetVisible(false)

    panel.icon = vgui.Create("DImage", panel)
    panel.icon:SetSize(16, 16)
    panel.icon:SetPos(12, 8)
    panel.label = vgui.Create("DLabel", panel)
    panel.label:SetDark(true)
    panel.label:SetFont("DermaDefaultBold")
    panel.label:SetContentAlignment(4)
    panel.label:SetPos(36, 0)
    return panel
end

-- When Lua refreshes over the original HUD, retire the two old draw hooks.
hook.Remove("HUDPaint", "PH_HUDPaint")
hook.Remove("HUDPaint", "PH_OrbitHint")

local function setup()
    local previous = GAMEMODE.PHHUDNotices
    if previous then
        if IsValid(previous.release) then previous.release:Remove() end
        if IsValid(previous.orbit) then previous.orbit:Remove() end
    end
    GAMEMODE.PHHUDNotices = {release=makeNotice(), orbit=makeNotice()}
end
hook.Add("InitPostEntity", "PH_HUDNotices", setup)
hook.Add("OnReloaded", "PH_HUDNotices", setup)

local function show(panel, image, message, x, y)
    if panel.image ~= image then
        panel.icon:SetImage(image)
        panel.image = image
    end
    if panel.message ~= message then
        panel.message = message
        panel.label:SetText(message)
        panel.label:SizeToContentsX()
        panel.label:SetTall(32)
        panel:SetSize(panel.label:GetWide() + 48, 32)
    end
    x = x or math.floor((ScrW() - panel:GetWide()) / 2)
    if panel.x ~= x or panel.y ~= y then panel:SetPos(x, y) end
    if not panel:IsVisible() then panel:SetVisible(true) end
end

local function hide(panel)
    if panel:IsVisible() then panel:SetVisible(false) end
end

local function updateRelease(panel)
    local remaining = GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME - CurTime()
    if remaining > 0 then
        local seconds = math.ceil(remaining)
        if panel.seconds ~= seconds then
            panel.seconds = seconds
            panel.countdown = "Hunters released in " .. util.ToMinutesSeconds(seconds)
        end
        show(panel, "icon16/time.png", panel.countdown, 20, 20)
    elseif remaining > -7 then
        show(panel, "icon16/flag_green.png", "Ready or not, here we come!", 20, 20)
    else
        hide(panel)
    end
end

local function updateOrbit(panel, pl)
    if pl:Team() ~= TEAM_PROPS or not pl.PHOrbit or not pl:Alive() or pl:IsObserver() then
        hide(panel)
        return
    end
    local key = input.LookupBinding("+attack2") or "secondary attack"
    if panel.binding ~= key then
        panel.binding = key
        local action = string.lower(key) == "mouse2" and "Right-click" or string.upper(key)
        panel.hint = action .. " to exit orbit"
    end
    local bottom = IsValid(g_FrettaHUD) and g_FrettaHUD.BottomSpace or 0
    show(panel, "icon16/arrow_rotate_clockwise.png", panel.hint, nil, ScrH() - math.max(121, bottom + 42))
end

hook.Add("Think", "PH_HUDNotices", function()
    local notices = GAMEMODE.PHHUDNotices
    if not notices or not IsValid(notices.release) or not IsValid(notices.orbit) then return end
    local pl = LocalPlayer()
    if not IsValid(pl) or not GetGlobalBool("InRound", false) or GAMEMODE.ScoreboardVisible
        or (IsValid(g_ScoreBoard) and g_ScoreBoard:IsVisible()) then
        hide(notices.release)
        hide(notices.orbit)
        return
    end
    updateRelease(notices.release)
    updateOrbit(notices.orbit, pl)
end)
