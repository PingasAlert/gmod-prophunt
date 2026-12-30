local T, findText = GM.PHText, GM.PHFindText
-- Use the original wire IDs for display. Custom pairs follow the built-ins
-- and keep the server's names, as do the admin controls and disabled list.
local stock = {}
for index, effect in ipairs(GM.PHDice.effects) do
    if index <= GM.PHDice.defaultCount then stock[effect] = index end
end

function GM.PHDiceName(effect)
    local id = stock[effect]
    return id and findText("rolls.name." .. id) or effect.name
end

-- The server sends this snapshot only to the roller. Cooldown survives a
-- round change, while the active effect belongs to one life and round.
net.Receive("PH_DiceState", function(bits)
    local round, index = net.ReadUInt(16), net.ReadUInt(4)
    local deadline, nextRoll = net.ReadFloat(), net.ReadFloat()
    if index == 15 then
        if bits ~= 91 then return end
        index = net.ReadUInt(7)
    end
    local pl = LocalPlayer()
    GAMEMODE.PHDiceState = {
        round=round, index=index, deadline=deadline, nextRoll=nextRoll,
        team=IsValid(pl) and pl:Team()
    }
end)

hook.Add("PHContentChanged", "PH_Dice", function()
    local frame = GAMEMODE.PHMainMenu
    if not IsValid(frame) or not IsValid(frame.dice) then return end
    frame.dice.catalog = nil
    frame.dice:RefreshDice(LocalPlayer())
end)

local function playing(side)
    return side == TEAM_HUNTERS or side == TEAM_PROPS
end

function GM:ActiveDiceEffect(pl)
    if not self:FeatureEnabled("dice") then return end
    local state = self.PHDiceState
    if not state or state.index == 0 or state.deadline <= CurTime()
        or state.round ~= GetGlobalInt("RoundNumber", 0) or not GetGlobalBool("InRound", false)
        or not IsValid(pl) or not pl:Alive() or pl:IsObserver()
        or not playing(state.team) or state.team ~= pl:Team() then return end
    local effect = self.PHDice.effects[state.index]
    if not effect or self.PHDice.Disabled[effect.name] then return end
    return effect, math.ceil(state.deadline - CurTime())
end

hook.Add("EntityFireBullets", "PH_Dice", function(pl, bullet)
    if pl == LocalPlayer() then GAMEMODE.PHDice.adjustSpread(GAMEMODE:ActiveDiceEffect(pl), bullet) end
end)

hook.Add("PlayerFootstep", "PH_Dice", function(pl)
    if pl:GetNWBool("PH_DiceMuteSteps", false) then return true end
end)

-- Supply every color channel on each draw so settings from a previous
-- post-processing pass never leak into the roll. No persistent cvars.
local function filter(brightness, contrast, color)
    return {
        ["$pp_colour_addr"]=0, ["$pp_colour_addg"]=0, ["$pp_colour_addb"]=0,
        ["$pp_colour_mulr"]=0, ["$pp_colour_mulg"]=0, ["$pp_colour_mulb"]=0,
        ["$pp_colour_brightness"]=brightness, ["$pp_colour_contrast"]=contrast,
        ["$pp_colour_colour"]=color, ["$pp_colour_inv"]=0
    }
end
local filters = {bright=filter(0.1, 1.06, 1.05), haze=filter(0.03, 0.76, 0.24)}
hook.Add("RenderScreenspaceEffects", "PH_Dice", function()
    local state = GAMEMODE.PHDiceState
    local effect = state and GAMEMODE.PHDice.effects[state.index]
    if effect and effect.vision and GAMEMODE:ActiveDiceEffect(LocalPlayer()) then
        DrawColorModify(filters[effect.vision])
    end
end)

local function status(gm, pl)
    if not IsValid(pl) or not playing(pl:Team()) then return T("dice.join") end
    if not GetGlobalBool("InRound", false) or GetGlobalBool("IsEndOfGame", false) then
        return T("dice.wait")
    end
    if not pl:Alive() or pl:IsObserver() then return T("dice.respawn") end
    local release = GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME
    local now = CurTime()
    local nextRoll = gm.PHDiceState and gm.PHDiceState.nextRoll or 0
    if release > now and release >= nextRoll then
        return T("round.release", util.ToMinutesSeconds(math.ceil(release - now)))
    end
    if nextRoll > now then
        local effect, seconds = gm:ActiveDiceEffect(pl)
        local active = effect and (T("dice.active", gm.PHDiceName(effect), seconds) .. "     ") or ""
        return active .. T("dice.next", util.ToMinutesSeconds(math.ceil(nextRoll - now)))
    end
    return T("dice.ready"), true
end

local label, place = GM.PHDerma.DefaultLabel, GM.PHDerma.Place

local function choices(panel, side, dice)
    if panel.side == side and panel.penalty == HUNTER_FIRE_PENALTY and panel.catalog == dice.effects then return end
    panel.catalog = dice.effects
    panel.side, panel.penalty = side, HUNTER_FIRE_PENALTY
    for _, row in ipairs(panel.rows) do row:Remove() end
    panel.rows = {}
    panel.list:GetVBar():SetScroll(0)
    local indices = playing(side) and dice.choices(side, panel.penalty) or {}
    panel.title:SetText(playing(side) and T("dice.count", #indices, GAMEMODE.PHTeamName(side)) or T("common.dice"))
    panel.empty:SetText(T(playing(side) and "dice.none" or "dice.choose"))
    panel.empty:SetVisible(#indices == 0)
    for i, index in ipairs(indices) do
        local effect = dice.effects[index]
        local row = vgui.Create("DPanel", panel.list)
        panel.rows[i] = row
        row:Dock(TOP)
        row:DockMargin(0, 0, 0, 1)
        row:SetTall(28)
        row.icon = vgui.Create("DImage", row)
        row.icon:SetImage(effect.good and "icon16/add.png" or "icon16/delete.png")
        row.name = label(row, GAMEMODE.PHDiceName(effect), true)
        row.role = label(row, T(effect.role == "props" and "common.props" or effect.role == "hunters" and "common.hunters" or "dice.both"))
        row.detail = label(row, stock[effect] and findText("rolls.detail." .. index) or effect.description)
        row.detail:SetTooltip(row.detail:GetText())
        function row:PerformLayout(w)
            place(self.icon, 8, 6, 16, 16)
            place(self.name, 32, 0, 132, 28)
            place(self.role, 168, 0, 72, 28)
            place(self.detail, 244, 0, w-252, 28)
        end
    end
end

-- Use the stock 16px square for the die's bevel. DTab fades its DImage
-- when inactive, so draw the five pips with the same opacity.
local dieFace = "icon16/shape_square.png"
local function paintPips(self)
    surface.SetDrawColor(26, 57, 106, self:GetImageColor().a)
    surface.DrawRect(4, 4, 2, 2)
    surface.DrawRect(10, 4, 2, 2)
    surface.DrawRect(7, 7, 2, 2)
    surface.DrawRect(4, 10, 2, 2)
    surface.DrawRect(10, 10, 2, 2)
end

function GM:AddDiceTab(frame)
    local dice = self.PHDice
    local panel = vgui.Create("DPanel", frame.tabs)
    frame.dice = panel
    panel.rows = {}
    panel.title = label(panel, "", true)
    panel.shortcuts = label(panel, T("dice.chat"))
    panel.shortcuts:SetContentAlignment(6)
    panel.timing = label(panel, T("dice.timing", dice.cooldown, dice.duration))
    panel.list = vgui.Create("DScrollPanel", panel)
    panel.empty = label(panel, "")
    panel.empty:SetContentAlignment(5)
    panel.status = label(panel, "", true)
    panel.roll = vgui.Create("DButton", panel)
    panel.roll:SetText(T("common.dice"))
    panel.roll:SetIcon(dieFace)
    if IsValid(panel.roll.m_Image) then panel.roll.m_Image.PaintOver = paintPips end
    function panel:PerformLayout(w, h)
        place(self.title, 12, 4, w-218, 24)
        place(self.shortcuts, w-206, 4, 194, 24)
        place(self.timing, 12, 26, w-24, 22)
        place(self.list, 8, 54, w-16, h-98)
        place(self.empty, 8, 54, w-16, h-98)
        place(self.status, 12, h-36, w-164, 28)
        place(self.roll, w-144, h-36, 136, 28)
    end
    function panel:RefreshDice(pl)
        choices(self, IsValid(pl) and pl:Team(), dice)
        local note, ready = status(GAMEMODE, pl)
        self.status:SetText(ready and #self.rows == 0 and T("dice.disabled") or note)
        self.roll:SetEnabled(ready == true and #self.rows > 0)
    end
    function panel.roll:DoClick()
        if frame ~= GAMEMODE.PHMainMenu or not GAMEMODE:FeatureEnabled("dice") then return end
        panel:RefreshDice(LocalPlayer())
        if not self:IsEnabled() then return end
        GAMEMODE.PHDerma.Sound("click")
        frame:Close()
        RunConsoleCommand("ph_rtd")
    end
    panel.tab = frame.tabs:AddSheet(T("common.dice"), panel, dieFace).Tab
    if IsValid(panel.tab.Image) then panel.tab.Image.PaintOver = paintPips end
end
