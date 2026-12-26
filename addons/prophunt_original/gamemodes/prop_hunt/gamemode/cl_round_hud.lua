-- These notices are independent of Fretta's bottom info bar.
local noticeHeight = 32
local function makeNotice()
    local panel = vgui.Create("DPanel")
    panel:SetSkin("Default")
    panel:ParentToHUD()
    panel:SetMouseInputEnabled(false)
    panel:SetKeyboardInputEnabled(false)
    panel:SetVisible(false)

    panel.icon = vgui.Create("DImage", panel)
    panel.icon:SetSize(16, 16)
    panel.icon:SetPos(12, (noticeHeight - 16) / 2)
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

-- Check the round when drawing since deadlines can arrive before RoundNumber.
net.Receive("PH_TauntClock", function()
    local round = net.ReadUInt(16)
    local auto, manual = net.ReadFloat(), net.ReadFloat()
    GAMEMODE.PHTauntClock = {round=round, auto=auto, manual=manual}
end)

local function setup()
    local previous = GAMEMODE.PHHUDNotices
    if previous then
        for _, panel in pairs(previous) do
            if IsValid(panel) then panel:Remove() end
        end
    end
    GAMEMODE.PHHUDNotices = {
        release=makeNotice(), orbit=makeNotice(), auto=makeNotice(), manual=makeNotice(), dice=makeNotice()
    }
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
        panel.label:SetTall(noticeHeight)
        panel:SetSize(panel.label:GetWide() + 48, noticeHeight)
    end
    if x == "right" then x = ScrW() - panel:GetWide() - 20 end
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

local function updateDice(panel, pl, release)
    local effect, seconds = GAMEMODE:ActiveDiceEffect(pl)
    if not effect then hide(panel) return end
    if panel.effect ~= effect or panel.seconds ~= seconds then
        panel.effect, panel.seconds = effect, seconds
        panel.countdown = effect.name .. "   " .. util.ToMinutesSeconds(seconds)
    end
    local y = release:IsVisible() and 20 + noticeHeight + 6 or 20
    show(panel, effect.good and "icon16/add.png" or "icon16/delete.png", panel.countdown, 20, y)
end

local function updateOrbit(panel, pl)
    if not GAMEMODE:FeatureEnabled("orbit") or pl:Team() ~= TEAM_PROPS or not pl.PHOrbit or not pl:Alive() or pl:IsObserver() then
        hide(panel)
        return
    end
    local key = input.LookupBinding("+attack2") or "secondary attack"
    if panel.binding ~= key then
        panel.binding = key
        local action = string.lower(key) == "mouse2" and "Right-click" or string.upper(key)
        panel.hint = action .. " to exit orbit"
    end
    show(panel, "icon16/arrow_rotate_clockwise.png", panel.hint, nil, ScrH() - 106 - noticeHeight / 2)
end

local function tauntCountdown(panel, deadline, icon, prefix, y)
    local seconds = math.ceil(deadline - CurTime())
    if seconds <= 0 then
        hide(panel)
        return y
    end
    if panel.seconds ~= seconds then
        panel.seconds = seconds
        panel.countdown = prefix .. util.ToMinutesSeconds(seconds)
    end
    show(panel, icon, panel.countdown, "right", y)
    return y - noticeHeight - 6
end

local function updateTaunts(notices, pl)
    local clock = GAMEMODE.PHTauntClock
    if not GAMEMODE:FeatureEnabled("taunts") or not clock or clock.round ~= GetGlobalInt("RoundNumber", 0)
        or pl:Team() ~= TEAM_PROPS or not pl:Alive() or pl:IsObserver() then
        hide(notices.auto)
        hide(notices.manual)
        return
    end
    -- Keep both rows above the orbit hint even at 640x480.
    local y = tauntCountdown(notices.manual, clock.manual, "icon16/sound.png", "Manual taunt in ", ScrH() - 160)
    tauntCountdown(notices.auto, clock.auto, "icon16/time.png", "Auto taunt in ", y)
end

hook.Add("Think", "PH_HUDNotices", function()
    local notices = GAMEMODE.PHHUDNotices
    if not notices or not IsValid(notices.release) or not IsValid(notices.orbit)
        or not IsValid(notices.auto) or not IsValid(notices.manual) or not IsValid(notices.dice) then return end
    local pl = LocalPlayer()
    if not IsValid(pl) or not GetGlobalBool("InRound", false) or GAMEMODE.ScoreboardVisible
        or (IsValid(g_ScoreBoard) and g_ScoreBoard:IsVisible()) then
        hide(notices.release)
        hide(notices.orbit)
        hide(notices.auto)
        hide(notices.manual)
        hide(notices.dice)
        return
    end
    updateRelease(notices.release)
    updateDice(notices.dice, pl, notices.release)
    updateOrbit(notices.orbit, pl)
    updateTaunts(notices, pl)
end)
