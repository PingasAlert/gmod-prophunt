-- These notices are independent of Fretta's bottom info bar.
local T, fontFor = GM.PHText, GM.PHFont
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
    panel.label:SetFont(fontFor("DermaDefaultBold"))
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
hook.Add("PHLanguageChanged", "PH_HUDNotices", setup)

local function show(panel, image, message, x, y, align)
    if panel.image ~= image then
        panel.icon:SetImage(image)
        panel.image = image
    end
    -- A Lua refresh can leave a live notice from before widths were cached.
    if panel.message ~= message or not panel.noticeWidth then
        panel.message = message
        panel.label:SetText(message)
        panel.label:SizeToContentsX()
        panel.label:SetTall(noticeHeight)
        panel.noticeWidth = panel.label:GetWide() + 48
        panel:SetSize(panel.noticeWidth, noticeHeight)
    end
    if align == "right" then x = x - panel.noticeWidth end
    if align == "center" then x = math.floor(x - panel.noticeWidth / 2) end
    if panel.x ~= x or panel.y ~= y then panel:SetPos(x, y) end
    if not panel:IsVisible() then panel:SetVisible(true) end
end

local function hide(panel)
    if panel:IsVisible() then panel:SetVisible(false) end
end

local function updateRelease(panel, now)
    local remaining = GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME - now
    if remaining > 0 then
        local seconds = math.ceil(remaining)
        if panel.seconds ~= seconds then
            panel.seconds = seconds
            panel.countdown = T("round.release", util.ToMinutesSeconds(seconds))
        end
        show(panel, "icon16/time.png", panel.countdown, 20, 20)
    elseif remaining > -7 then
        show(panel, "icon16/flag_green.png", T("round.ready"), 20, 20)
    else
        hide(panel)
    end
end

local function updateDice(panel, pl, release)
    local effect, seconds = GAMEMODE:ActiveDiceEffect(pl)
    if not effect then hide(panel) return end
    if panel.effect ~= effect or panel.seconds ~= seconds then
        panel.effect, panel.seconds = effect, seconds
        panel.countdown = GAMEMODE.PHDiceName(effect) .. "   " .. util.ToMinutesSeconds(seconds)
    end
    local y = release:IsVisible() and 20 + noticeHeight + 6 or 20
    show(panel, effect.good and "icon16/add.png" or "icon16/delete.png", panel.countdown, 20, y)
end

local function showOrbit(panel, w, h)
    local key = input.LookupBinding("+attack2") or false
    if panel.binding ~= key then
        panel.binding = key
        local action = not key and T("round.secondary") or key:lower() == "mouse2" and T("round.right_click") or key:upper()
        panel.hint = T("round.orbit", action)
    end
    show(panel, "icon16/arrow_rotate_clockwise.png", panel.hint, w / 2, h - 106 - noticeHeight / 2, "center")
end

local function tauntCountdown(panel, remaining, icon, key, x, y)
    local seconds = math.ceil(remaining)
    if seconds <= 0 then
        hide(panel)
        return y
    end
    if panel.seconds ~= seconds then
        panel.seconds = seconds
        panel.countdown = T(key, util.ToMinutesSeconds(seconds))
    end
    show(panel, icon, panel.countdown, x, y, "right")
    return y - noticeHeight - 6
end

local function updatePropNotices(notices, pl, now)
    local orbit = pl.PHOrbit and GAMEMODE:FeatureEnabled("orbit")
    local clock = GAMEMODE.PHTauntClock
    -- Skip expired clocks without discarding packets for a future round.
    if clock and ((clock.auto <= now and clock.manual <= now)
        or not GAMEMODE:FeatureEnabled("taunts") or clock.round ~= GetGlobalInt("RoundNumber", 0)) then
        clock = nil
    end
    if (not orbit and not clock)
        or pl:Team() ~= TEAM_PROPS or not pl:Alive() or pl:IsObserver() then
        hide(notices.orbit)
        hide(notices.auto)
        hide(notices.manual)
        return
    end
    local w, h = ScrW(), ScrH()
    if orbit then showOrbit(notices.orbit, w, h) else hide(notices.orbit) end
    if not clock then
        hide(notices.auto)
        hide(notices.manual)
        return
    end
    -- Keep both rows above the orbit hint even at 640x480.
    local y = tauntCountdown(notices.manual, clock.manual - now, "icon16/sound.png", "round.manual", w - 20, h - 160)
    tauntCountdown(notices.auto, clock.auto - now, "icon16/time.png", "round.automatic", w - 20, y)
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
    local now = CurTime()
    updateRelease(notices.release, now)
    updateDice(notices.dice, pl, notices.release)
    updatePropNotices(notices, pl, now)
end)
