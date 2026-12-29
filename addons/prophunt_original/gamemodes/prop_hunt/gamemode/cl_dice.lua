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
    if not IsValid(pl) or not playing(pl:Team()) then return "Join a team to roll." end
    if not GetGlobalBool("InRound", false) or GetGlobalBool("IsEndOfGame", false) then
        return "Wait for the next round."
    end
    if not pl:Alive() or pl:IsObserver() then return "You can roll when you respawn." end
    local release = GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME
    local now = CurTime()
    local nextRoll = gm.PHDiceState and gm.PHDiceState.nextRoll or 0
    if release > now and release >= nextRoll then
        return "Hunters released in " .. util.ToMinutesSeconds(math.ceil(release - now))
    end
    if nextRoll > now then
        local effect, seconds = gm:ActiveDiceEffect(pl)
        local active = effect and (effect.name .. " (" .. seconds .. "s left)     ") or ""
        return active .. "Next roll in " .. util.ToMinutesSeconds(math.ceil(nextRoll - now))
    end
    return "Ready to roll.", true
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
    panel.title:SetText(playing(side) and (#indices .. " possible rolls for " .. team.GetName(side)) or "Roll the Dice")
    panel.empty:SetText(playing(side) and "No rolls are enabled for your team."
        or "Choose Hunters or Props to see the effects for your team.")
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
        row.name = label(row, effect.name, true)
        row.role = label(row, (effect.role == "props" and "Props") or (effect.role == "hunters" and "Hunters") or "Both")
        row.detail = label(row, effect.description)
        function row:PerformLayout(w)
            place(self.icon, 8, 6, 16, 16)
            place(self.name, 32, 0, 140, 28)
            place(self.role, 176, 0, 56, 28)
            place(self.detail, 236, 0, w-244, 28)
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
    panel.shortcuts = label(panel, "Type !rtd or !roll in chat.")
    panel.shortcuts:SetContentAlignment(6)
    panel.timing = label(panel, "Roll every " .. dice.cooldown .. " seconds. Timed effects last up to " ..
        dice.duration .. " seconds.")
    panel.list = vgui.Create("DScrollPanel", panel)
    panel.empty = label(panel, "")
    panel.empty:SetContentAlignment(5)
    panel.status = label(panel, "", true)
    panel.roll = vgui.Create("DButton", panel)
    panel.roll:SetText("Roll the Dice")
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
        self.status:SetText(ready and #self.rows == 0 and "Rolling unavailable." or note)
        self.roll:SetEnabled(ready == true and #self.rows > 0)
    end
    function panel.roll:DoClick()
        if frame ~= GAMEMODE.PHMainMenu or not GAMEMODE:FeatureEnabled("dice") then return end
        panel:RefreshDice(LocalPlayer())
        if not self:IsEnabled() then return end
        frame:Close()
        RunConsoleCommand("ph_rtd")
    end
    panel.tab = frame.tabs:AddSheet("Roll the Dice", panel, dieFace).Tab
    if IsValid(panel.tab.Image) then panel.tab.Image.PaintOver = paintPips end
end
