-- Prop Hunt's team menu. The shared rules decide what we can offer, and the
-- server still validates each request, including Fretta's switch cooldown.
local function label(parent, bold, align)
    local text = vgui.Create("DLabel", parent)
    text:SetDark(true)
    text:SetFont(bold and "DermaDefaultBold" or "DermaDefault")
    text:SetContentAlignment(align or 4)
    return text
end

local function place(panel, x, y, w, h)
    panel:SetPos(x, y)
    panel:SetSize(w, h)
end

local function preview(parent, hunter)
    local model = vgui.Create("DModelPanel", parent)
    model:SetMouseInputEnabled(false)
    model:SetKeyboardInputEnabled(false)
    model:SetFOV(32)
    if hunter then
        model:SetModel(player_manager.TranslatePlayerModel("combine"))
        model:SetLookAt(Vector(0, 0, 36))
        model:SetCamPos(Vector(128, -55, 43))
        local ent = model:GetEntity()
        if IsValid(ent) then ent:ResetSequence("idle_all_01") end
    else
        model:SetModel("models/props_junk/wood_crate001a.mdl")
        model:SetLookAt(Vector(0, 0, 0))
        model:SetCamPos(Vector(96, 76, 56))
    end
    -- Keep the role previews still while the player compares the two sides.
    function model:LayoutEntity() end
    return model
end

local function canChoose(gm, id)
    local pl = LocalPlayer()
    if id ~= "auto" then return gm:PropHuntTeamChoice(pl, id) end
    if not gm.AllowAutoTeam or not IsValid(pl) then return false end
    if pl:Team() == TEAM_HUNTERS or pl:Team() == TEAM_PROPS then return false end
    return gm:PropHuntTeamChoice(pl, TEAM_HUNTERS) or gm:PropHuntTeamChoice(pl, TEAM_PROPS)
end

local function update(frame, gm)
    local pl = LocalPlayer()
    local current = IsValid(pl) and pl:Team()
    local playing = current == TEAM_HUNTERS or current == TEAM_PROPS
    local inRound = GetGlobalBool("InRound", false)
    for id, choice in pairs(frame.choices) do
        local allowed, reason = canChoose(gm, id)
        choice.button:SetEnabled(allowed)
        if id == "auto" then
            choice.hint:SetText(playing and "You are already on a team." or choice.description)
        else
            local count = team.NumPlayers(id)
            choice.title:SetText(team.GetName(id) .. " (" .. count .. (count == 1 and " Player)" or " Players)"))
            local here = current == id
            local selected = id == TEAM_SPECTATOR and "Spectating" or "Current team"
            choice.button:SetText(here and selected or choice.action)
            if not allowed and not here and playing and not inRound and gm:TeamHasEnoughPlayers(id, pl) then
                reason = "Switching would unbalance the teams."
            end
            choice.hint:SetText((not here and reason) or choice.description)
        end
    end
    if inRound and not playing then
        frame.status:SetText("Round in progress. Join now to spawn next round.")
    else
        frame.status:SetText(frame.shortcut)
    end
    frame.nextUpdate = RealTime() + 0.2
end

local function addChoice(frame, gm, id, action, description, icon)
    local row = vgui.Create("DPanel", frame)
    frame.choices[id] = row
    row.action = action
    row.description = description
    row.button = vgui.Create("DButton", row)
    row.button:SetText(action)
    if icon then row.button:SetIcon("icon16/" .. icon .. ".png") end
    function row.button:DoClick()
        -- The roster can change between the last update and this click.
        if not canChoose(gm, id) then update(frame, gm) return end
        if id == "auto" then
            RunConsoleCommand("autoteam")
        else
            RunConsoleCommand("changeteam", tostring(id))
        end
        surface.PlaySound("buttons/lightswitch2.wav")
        frame:Close()
    end
    if id == TEAM_HUNTERS or id == TEAM_PROPS then
        local color = team.GetColor(id)
        row.header = vgui.Create("DPanel", row)
        row.header:SetBackgroundColor(Color(56+color.r*0.78, 56+color.g*0.78, 56+color.b*0.78))
        row.title = label(row.header, true, 5)
        row.preview = preview(row, id == TEAM_HUNTERS)
        row.hint = label(row, false, 5)
    else
        if id == TEAM_SPECTATOR then row.title = label(row, true) end
        row.hint = label(row)
    end
    row.hint:SetText(description)
end

local function layout(frame)
    local choices = frame.choices
    local w = math.min(664, ScrW()-24)
    local rows = (choices.auto and 48 or 0) + (choices[TEAM_SPECTATOR] and 58 or 0)
    local cardH = math.min(268, ScrH()-rows-106)
    local half = math.floor((w-24)/2)
    local y = 32
    for i, id in ipairs({TEAM_HUNTERS, TEAM_PROPS}) do
        local card = choices[id]
        place(card, i == 1 and 8 or w-8-half, y, half, cardH)
        place(card.header, 0, 0, half, 30)
        place(card.title, 4, 0, half-8, 30)
        local size = cardH-108
        place(card.preview, math.floor((half-size)/2), 36, size, size)
        place(card.hint, 6, cardH-66, half-12, 22)
        place(card.button, 10, cardH-38, half-20, 28)
    end
    y = y + cardH + 8
    for _, id in ipairs({"auto", TEAM_SPECTATOR}) do
        local row = choices[id]
        if row then
            local h = row.title and 50 or 40
            place(row, 8, y, w-16, h)
            if row.title then place(row.title, 12, 6, w-196, 18) end
            place(row.hint, 12, row.title and 24 or 0, w-196, row.title and 18 or h)
            place(row.button, w-166, (h-28)/2, 142, 28)
            y = y + h + 8
        end
    end
    place(frame.status, 12, y, w-136, 26)
    place(frame.cancel, w-108, y, 100, 26)
    frame:SetSize(w, y+34)
    frame:Center()
    frame.screenW, frame.screenH = ScrW(), ScrH()
end

function GM:ShowTeam()
    if GetGlobalBool("InGamemodeVote", false) then return end
    -- F2 can arrive while the welcome screen or F1 menu is open.
    if IsValid(self.PHMainMenu) then
        self.PHMainMenu.skipPicker = true
        self.PHMainMenu:Close()
    end
    local frame = self.PHTeamPicker
    if IsValid(frame) then
        update(frame, self)
        frame:MakePopup()
        return
    end
    frame = vgui.Create("DFrame")
    self.PHTeamPicker = frame
    frame:SetSkin("Default")
    frame:SetIcon("icon16/group.png")
    frame:SetTitle("Choose Team")
    frame:SetScreenLock(true)
    frame.choices = {}
    addChoice(frame, self, TEAM_HUNTERS, "Join Hunters", "Find and eliminate the disguised Props.")
    addChoice(frame, self, TEAM_PROPS, "Join Props", "Hide as a prop and survive until time runs out.")
    if self.AllowAutoTeam then
        addChoice(frame, self, "auto", "Auto-assign", "Join the smaller team. Ties are decided at random.", "arrow_switch")
    end
    if self.AllowSpectating then
        addChoice(frame, self, TEAM_SPECTATOR, "Spectate", "Watch without joining either team.", "eye")
    end
    frame.status = vgui.Create("DLabel", frame)
    local bind = input.LookupBinding("gm_showteam")
    frame.shortcut = bind and ("Press " .. bind:upper() .. " to reopen team selection.") or ""
    frame.cancel = vgui.Create("DButton", frame)
    frame.cancel:SetText("Close")
    frame.cancel.DoClick = function() frame:Close() end

    local baseThink = frame.Think
    frame.Think = function(panel)
        baseThink(panel)
        if panel.screenW ~= ScrW() or panel.screenH ~= ScrH() then layout(panel) end
        if RealTime() >= panel.nextUpdate then update(panel, self) end
    end
    layout(frame)
    update(frame, self)
    frame:MakePopup()
end
