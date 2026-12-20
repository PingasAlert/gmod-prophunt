-- Fretta owns the camera, target selection and key presses. Only describe
-- the current view here, including the gap while a lost target is replaced.
local modes = {
    [OBS_MODE_CHASE] = "Chase camera",
    [OBS_MODE_IN_EYE] = "First person",
    [OBS_MODE_ROAMING] = "Free roam",
    [OBS_MODE_DEATHCAM] = "Death camera",
    [OBS_MODE_FREEZECAM] = "Freeze camera"
}

local function observer(pl)
    if not IsValid(pl) or not pl:IsObserver() then return false end
    local id = pl:Team()
    return id == TEAM_HUNTERS or id == TEAM_PROPS or id == TEAM_SPECTATOR
end

local function canFollow(pl, target)
    if not IsValid(target) or target == pl or not target:IsPlayer()
        or not target:Alive() or target:IsObserver() then return false end
    local id = target:Team()
    return (id == TEAM_HUNTERS or id == TEAM_PROPS)
        and (pl:Team() == TEAM_SPECTATOR or not GAMEMODE.CanOnlySpectateOwnTeam or pl:Team() == id)
end

local function hasTarget(pl)
    for _, other in ipairs(player.GetAll()) do
        if canFollow(pl, other) then return true end
    end
    return false
end

local function label(parent, x, y, w, h, alignment, bold)
    local item = vgui.Create("DLabel", parent)
    item:SetDark(true)
    item:SetFont(bold and "DermaDefaultBold" or "DermaDefault")
    item:SetContentAlignment(alignment)
    item:SetPos(x, y)
    item:SetSize(w, h)
    return item
end

local function createPanel()
    local panel = vgui.Create("DPanel", g_FrettaHUD)
    panel:SetSkin("Default")
    panel:SetMouseInputEnabled(false)
    panel:SetKeyboardInputEnabled(false)
    local w = 384
    panel:SetSize(w, 60)
    panel.header = vgui.Create("DPanel", panel)
    panel.header:SetSize(w, 22)
    local icon = vgui.Create("DImage", panel.header)
    icon:SetImage("icon16/eye.png")
    icon:SetSize(16, 16)
    icon:SetPos(10, 3)
    panel.title = label(panel.header, 34, 0, w-124, 22, 4, true)
    panel.team = label(panel.header, w-88, 0, 76, 22, 6, true)
    panel.mode = label(panel, 12, 23, 130, 17, 4, true)
    panel.status = label(panel, 144, 23, w-156, 17, 6)
    panel.controls = label(panel, 6, 40, w-12, 17, 5)
    return panel
end

local function key(action)
    local bind = input.LookupBinding(action)
    if not bind then return "Unbound" end
    if bind:lower() == "mouse1" then return "Left click" end
    if bind:lower() == "mouse2" then return "Right click" end
    return bind:upper()
end

local function update(panel, pl, mode, target, side)
    local spectator = pl:Team() == TEAM_SPECTATOR
    local roam = mode == OBS_MODE_ROAMING
    if panel.side ~= side then
        panel.side = side
        local col = side and team.GetColor(side) or Color(220, 220, 220)
        panel.header:SetBackgroundColor(Color(102+0.6*col.r, 102+0.6*col.g, 102+0.6*col.b))
    end
    panel.title:SetText(target and ("Watching " .. target:Nick()) or "Spectating")
    panel.team:SetText(side and team.GetName(side) or "")
    panel.mode:SetText(modes[mode])
    local choose = input.LookupBinding("gm_showteam")
    local status = spectator and (choose and (choose:upper() .. " to choose a team") or "Choose a team in the main menu")
        or "You'll play next round"
    local controls = "Change view [" .. key("+jump") .. "]"
    if target or (roam and hasTarget(pl)) then
        controls = "Next [" .. key("+attack") .. "]     Previous [" .. key("+attack2") .. "]     " .. controls
    elseif roam then
        controls = spectator and "No players to follow" or "No living teammates to follow"
    end
    panel.status:SetText(status)
    panel.controls:SetText(controls)
end

local function visible(panel)
    return IsValid(panel) and panel:IsVisible()
end

local function refresh()
    local gm = GAMEMODE
    local panel = gm.PHSpectatorHUD
    if not IsValid(panel) then return end
    local pl = LocalPlayer()
    local mode = observer(pl) and pl:GetObserverMode()
    if not modes[mode] or not GetGlobalBool("InRound", false) or gm:InGamemodeVote()
        or GetGlobalInt("RoundResult", 0) ~= 0 or IsValid(GetGlobalEntity("RoundWinner"))
        or gm.ScoreboardVisible or visible(g_ScoreBoard) or visible(gm.PHMainMenu)
        or visible(gm.PHTeamPicker) or (PHDevMenu and visible(PHDevMenu.frame)) then
        panel:SetVisible(false)
        return
    end

    -- Fretta insets the HUD by 32 pixels. On narrow screens sit below
    -- the release notice and leave space for the elimination feed.
    local x = math.floor((ScrW() - 64 - panel:GetWide()) / 2)
    local y = x < 256 and 28 or 0
    if IsValid(g_DeathNotify) then
        for _, item in ipairs(g_DeathNotify:GetItems()) do
            if IsValid(item) and item.x < x + 32 + panel:GetWide() then
                y = math.max(y, g_DeathNotify.y + item.y + item:GetTall() + 6 - 32)
            end
        end
        y = math.min(y, math.floor(ScrH() / 2) - panel:GetTall() - 32 - 6)
    end
    if panel.x ~= x or panel.y ~= y then panel:SetPos(x, y) end
    local target
    if mode == OBS_MODE_CHASE or mode == OBS_MODE_IN_EYE then
        local candidate = pl:GetObserverTarget()
        if canFollow(pl, candidate) then target = candidate end
    end
    local side = target and target:Team()
    if not panel:IsVisible() or target ~= panel.target or side ~= panel.side or mode ~= panel.view
        or RealTime() >= (panel.nextUpdate or 0) then
        panel.target, panel.view = target, mode
        panel.nextUpdate = RealTime() + 0.25
        update(panel, pl, mode, target, side)
        panel:SetVisible(true)
    end
end

-- Hidden panels do not Think. Resume as soon as the scoreboard or menu closes.
hook.Add("Think", "PH_SpectatorHUD", refresh)

function GM:UpdateHUD_Observer(waiting, inRound)
    if not inRound or not observer(LocalPlayer()) then
        return self:UpdateHUD_Dead(waiting, inRound)
    end
    -- Reuse the original bar and let Fretta remove both on the next HUD change.
    self:UpdateHUD_Alive(true)
    self.PHSpectatorHUD = createPanel()
    g_FrettaHUD.TracksObserverView = true
    refresh()
end
