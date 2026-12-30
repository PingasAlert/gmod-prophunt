-- Team results come from Fretta. A round ending without a result is
-- normal in solo practice and is distinct from a simultaneous elimination.
local T, teamName, fontFor = GM.PHText, GM.PHTeamName, GM.PHFont
local DRAW = 1001
local function playing(side)
    return side == TEAM_HUNTERS or side == TEAM_PROPS
end

function GM:UpdateHUD_RoundResult(result, alive)
    -- The panel below replaces the old text for Prop Hunt outcomes only.
    if not playing(result) and result ~= DRAW then
        return self.BaseClass.UpdateHUD_RoundResult(self, result, alive)
    end
end

local width
local margin = 84
local function label(parent, x, y, w, h, font, align)
    local text = vgui.Create("DLabel", parent)
    text:SetDark(true)
    text:SetFont(fontFor(font))
    text:SetContentAlignment(align)
    text:SetPos(x, y)
    text:SetSize(w, h)
    return text
end

local function tint(side)
    local col = team.GetColor(side)
    return Color(102 + 0.6*col.r, 102 + 0.6*col.g, 102 + 0.6*col.b)
end

local function scoreBox(parent, side, x)
    local w = (width - 24) / 2
    local box = vgui.Create("DPanel", parent)
    box:SetPos(x, 44)
    box:SetSize(w, 36)
    box:SetBackgroundColor(tint(side))
    label(box, 12, 0, w-72, 36, "DermaDefaultBold", 4):SetText(teamName(side))
    box.score = label(box, w-66, 0, 54, 36, "DermaLarge", 6)
    return box
end

local function updateScore(box, side)
    local value = team.GetScore(side)
    if box.value == value then return end
    box.value = value
    box.score:SetText(tostring(value))
end

local function setup()
    local gm = GAMEMODE
    if IsValid(gm.PHRoundScreen) then gm.PHRoundScreen:Remove() end
    -- Reserve the widest translated title up front so the score boxes
    -- stay centered and the panel doesn't jump between start and result.
    surface.SetFont(fontFor("DermaLarge"))
    width = 384
    for _, key in ipairs({"round.hunter", "round.prop", "round.hunters_win", "round.props_win", "round.draw"}) do
        local pixels = surface.GetTextSize(T(key))
        width = math.max(width, 2*margin + 2*math.ceil(pixels/2) + 8)
    end
    local panel = vgui.Create("DPanel")
    gm.PHRoundScreen = panel
    panel:SetSkin("Default")
    panel:ParentToHUD()
    panel:SetMouseInputEnabled(false)
    panel:SetKeyboardInputEnabled(false)
    panel:SetVisible(false)

    panel.header = vgui.Create("DPanel", panel)
    panel.header:SetSize(width, 36)
    panel.icon = vgui.Create("DImage", panel.header)
    panel.icon:SetPos(12, 10)
    panel.icon:SetSize(16, 16)
    -- Equal space on each side keeps the title centered over the objective.
    panel.title = label(panel.header, margin, 0, width-2*margin, 36, "DermaLarge", 5)
    panel.round = label(panel.header, width-margin, 0, margin-12, 36, "DermaDefaultBold", 6)
    panel.hint = label(panel, 8, 36, width-16, 34, "DermaDefault", 5)
    panel.hunters = scoreBox(panel, TEAM_HUNTERS, 8)
    panel.props = scoreBox(panel, TEAM_PROPS, width/2+4)
end
hook.Add("InitPostEntity", "PH_RoundScreen", setup)
hook.Add("OnReloaded", "PH_RoundScreen", setup)
hook.Add("PHLanguageChanged", "PH_RoundScreen", setup)

local function content(panel, round, side, result)
    local ending = result ~= 0
    panel:SetSize(width, ending and 88 or 70)
    panel.round:SetText(T("round.number", round))
    panel.hunters:SetVisible(ending)
    panel.props:SetVisible(ending)
    panel.hint:SetVisible(not ending)
    if ending then
        local draw = result == DRAW
        panel.header:SetBackgroundColor(Color(235, 235, 235))
        panel.icon:SetImage(draw and "icon16/flag_yellow.png" or "icon16/award_star_gold_1.png")
        panel.title:SetText(T(draw and "round.draw" or result == TEAM_HUNTERS and "round.hunters_win" or "round.props_win"))
    elseif side == TEAM_HUNTERS then
        panel.header:SetBackgroundColor(tint(side))
        panel.icon:SetImage("icon16/magnifier.png")
        panel.title:SetText(T("round.hunter"))
        panel.hint:SetText(T("round.hunter_hint"))
    else
        panel.header:SetBackgroundColor(tint(side))
        panel.icon:SetImage("icon16/box.png")
        panel.title:SetText(T("round.prop"))
        local use = input.LookupBinding("+use")
        panel.hint:SetText(use and T("round.copy", use:upper()) or T("round.copy_unbound"))
    end
    panel.number, panel.side, panel.result = round, side, result
end

local function visible(panel)
    return IsValid(panel) and panel:IsVisible()
end

local function show(gm, pl, round, result)
    if round <= 0 or not IsValid(pl) then return false end
    if GetGlobalBool("InRound", false) then
        local start = GetGlobalFloat("RoundStartTime", -1)
        local elapsed = CurTime() - start
        if result ~= 0 or start < 0 or elapsed < 0 or elapsed >= math.min(4, HUNTER_BLINDLOCK_TIME)
            or not playing(pl:Team()) or not pl:Alive() or pl:IsObserver() then return false end
    elseif not playing(result) and result ~= DRAW then
        return false
    end
    return not gm:InGamemodeVote() and not GetGlobalBool("IsEndOfGame", false)
        and not IsValid(GetGlobalEntity("RoundWinner"))
        and not gm.ScoreboardVisible and not visible(g_ScoreBoard) and not vgui.CursorVisible()
        and not visible(gm.PHMainMenu) and not visible(gm.PHTeamPicker)
        and not visible(gm.PHTauntMenu) and not (PHDevMenu and visible(PHDevMenu.frame))
end

hook.Add("Think", "PH_RoundScreen", function()
    local gm = GAMEMODE
    local panel = gm.PHRoundScreen
    if not IsValid(panel) then return end
    local round = GetGlobalInt("RoundNumber", 0)
    local result = GetGlobalInt("RoundResult", 0)
    local pl = LocalPlayer()
    if not show(gm, pl, round, result) then
        if panel:IsVisible() then panel:SetVisible(false) end
        return
    end

    local side = pl:Team()
    if not panel:IsVisible() or panel.number ~= round or panel.side ~= side or panel.result ~= result then
        content(panel, round, side, result)
    end
    if result ~= 0 then
        -- The score can arrive after the result. Never add the point locally.
        updateScore(panel.hunters, TEAM_HUNTERS)
        updateScore(panel.props, TEAM_PROPS)
    end
    local x = math.floor((ScrW() - width) / 2)
    local y = result ~= 0 and math.floor(ScrH() * 0.2) or (x < 280 and 60 or 32)
    -- Keep a gap below the feed and leave the crosshair clear during play.
    local bottom = result ~= 0 and ScrH() * 0.6 or ScrH() / 2 - 6
    local limit = math.floor(bottom) - panel:GetTall() - 6
    y = math.max(y, gm:DeathNoticeBottom(x + width, limit) + 6)
    if panel.x ~= x or panel.y ~= y then panel:SetPos(x, y) end
    if not panel:IsVisible() then panel:SetVisible(true) end
end)
