-- Prop Hunt's welcome screen and F1 menu share the same stock Derma controls.
local function label(parent, text, font, alignment)
    local lbl = vgui.Create("DLabel", parent)
    lbl:SetDark(true)
    lbl:SetFont(font or "DermaDefault")
    lbl:SetContentAlignment(alignment or 4)
    lbl:SetText(text)
    return lbl
end

local function button(frame, text, icon, action)
    local b = vgui.Create("DButton", frame)
    b:SetText(text)
    b:SetIcon("icon16/" .. icon .. ".png")
    b.DoClick = action
    return b
end

local function page(tabs, name, icon)
    local scroll = vgui.Create("DScrollPanel", tabs)
    tabs:AddSheet(name, scroll, "icon16/" .. icon .. ".png")
    return scroll
end

local function heading(parent, title, id)
    local panel = vgui.Create("DPanel", parent)
    panel:Dock(TOP)
    panel:DockMargin(2, 4, 4, 0)
    panel:SetTall(26)
    if id then
        local c = team.GetColor(id)
        panel:SetBackgroundColor(Color(56+0.78*c.r, 56+0.78*c.g, 56+0.78*c.b))
    end
    local text = label(panel, title, "DermaDefaultBold")
    text:Dock(FILL)
    text:DockMargin(10, 0, 10, 0)
end

local function paragraph(parent, text)
    local lbl = label(parent, text)
    lbl:Dock(TOP)
    lbl:DockMargin(12, 6, 12, 8)
    lbl:SetWrap(true)
    lbl:SetAutoStretchVertical(true)
    return lbl
end

local function row(parent, title, height)
    local line = vgui.Create("Panel", parent)
    line:Dock(TOP)
    line:DockMargin(12, 0, 12, 0)
    line:SetTall(height or 24)
    label(line, title):Dock(FILL)
    local value = label(line, "", "DermaDefaultBold", 6)
    value:Dock(RIGHT)
    value:SetWide(210)
    return value
end

local function bind(command)
    local key = input.LookupBinding(command)
    if not key then return "Unbound" end
    if key:lower() == "mouse1" then return "Left click" end
    if key:lower() == "mouse2" then return "Right click" end
    return key:upper()
end

local function addControls(tabs)
    local controls = page(tabs, "Controls", "keyboard")
    local function control(title, key)
        local value = row(controls, title, 20)
        if key then value:SetText(key) end
        return value
    end
    heading(controls, "Everyone")
    control("Main menu", bind("gm_showhelp"))
    control("Change team", bind("gm_showteam"))
    control("Hold for scoreboard", bind("+showscores"))
    control("Toggle flashlight", bind("impulse 100"))
    local tauntKey = control("Open the Taunt Menu")
    control("Request an unstuck check in chat", "!unstuck")
    heading(controls, "Props", TEAM_PROPS)
    control("Copy the object in your sights", bind("+use"))
    control("Lock or unlock rotation", bind("+reload"))
    control("Toggle orbit camera", bind("+attack2"))
    control("Replace the object in your sights", bind("+walk") .. " + " .. bind("+use"))
    local selectorKey = control("Open the Prop Selector")
    heading(controls, "Spectating")
    control("Cycle camera mode", bind("+jump"))
    control("Next player", bind("+attack"))
    control("Previous player", bind("+attack2"))
    return selectorKey, tauntKey
end

local function addPages(frame, gm)
    local tabs = vgui.Create("DPropertySheet", frame)
    frame.tabs = tabs
    local guide = page(tabs, "How to play", "book_open")
    heading(guide, "Hunters", TEAM_HUNTERS)
    frame.hunters = paragraph(guide, "")
    heading(guide, "Props", TEAM_PROPS)
    frame.props = paragraph(guide, "")
    heading(guide, "Flashlight")
    frame.light = paragraph(guide, "")

    frame.selectorKey, frame.tauntKey = addControls(tabs)
    local rules = page(tabs, "Server rules", "server")
    heading(rules, "Round timing and taunts")
    frame.duration = row(rules, "Total round time", 20)
    frame.hide = row(rules, "Hiding time", 20)
    frame.pause = row(rules, "Between rounds", 20)
    frame.manualDelay = row(rules, "Manual taunt cooldown", 20)
    frame.autoDelay = row(rules, "Auto taunt interval for Props", 20)
    heading(rules, "Disguises", TEAM_PROPS)
    paragraph(rules, "You get five selector changes per round. Choosing a prop, replacing an object or resetting to Kleiner uses one change. Copying an object with Use is free.")
    heading(rules, "Credits")
    paragraph(rules, gm.Name .. " by " .. gm.Author)
end

local function secondsText(n)
    return n == 1 and "1 second" or n .. " seconds"
end

local function updateGuide(frame, gm)
    if frame.guide ~= gm.PHGuide then
        local guide = gm.PHGuide
        frame.guide = guide
        frame.hunters:SetText(guide.hunters)
        frame.props:SetText(guide.props)
        frame.light:SetText(guide.light)
        frame.duration:SetText(util.ToMinutesSeconds(gm.RoundLength))
        frame.hide:SetText(secondsText(HUNTER_BLINDLOCK_TIME))
        frame.pause:SetText(secondsText(gm.RoundPostLength))
        frame.manualDelay:SetText(secondsText(TAUNT_DELAY))
        frame.autoDelay:SetText(AUTO_TAUNT_DELAY == 0 and "Off" or secondsText(AUTO_TAUNT_DELAY))
    end
    local key = GetConVar("ph_propselector_p_bind")
    frame.selectorKey:SetText(key and key:GetBool() and "P or !propselector" or "!propselector")
    local shortcut = GetConVar("ulx_tauntmenu_c_bind")
    frame.tauntKey:SetText(shortcut and shortcut:GetBool() and "C or !tauntmenu" or "!tauntmenu")
end

local function timeLeft(gm)
    if GetGlobalBool("IsEndOfGame", false) then return "Game over" end
    if gm:GetTimeLimit() < 0 then return "No time limit" end
    local remaining = gm:GetGameTimeLeft()
    if remaining <= 0 then return gm.RoundBased and "Ends after this round" or "Game over" end
    return util.ToMinutesSeconds(math.ceil(remaining)) .. " left"
end

local function canChooseProp(pl)
    return IsValid(pl) and pl:Team() == TEAM_PROPS and pl:Alive() and not pl:IsObserver()
        and GetGlobalBool("InRound", false)
end

local function canTaunt(pl)
    return IsValid(pl) and (pl:Team() == TEAM_PROPS or pl:Team() == TEAM_HUNTERS)
        and pl:Alive() and not pl:IsObserver() and GetGlobalBool("InRound", false)
end

local function hasClasses(gm, pl)
    if not gm.SelectClass or not IsValid(pl) then return false end
    local classes = team.GetClass(pl:Team())
    return classes ~= nil and #classes > 1
end

local function canVote(pl)
    local voting = GetConVar("fretta_voting_gamemode")
    return IsValid(pl) and voting ~= nil and voting:GetBool() and not GetGlobalBool("IsEndOfGame", false)
end

local function addActions(frame, gm)
    frame.teams = button(frame, frame.joining and "Choose Team" or "Change Team", "group", function()
        frame:Close()
        if not frame.joining then gm:ShowTeam() end
    end)
    frame.cancel = button(frame, "Close", "cross", function() frame:Close() end)
    frame.vote = button(frame, "Vote for Change", "tick", function()
        local pl = LocalPlayer()
        if frame.joining or not canVote(pl) or pl:GetNWBool("WantsVote", false) then return end
        frame:Close()
        RunConsoleCommand("voteforchange")
    end)
    frame.classButton = button(frame, "Change Class", "user", function()
        local pl = LocalPlayer()
        if frame.joining or not hasClasses(gm, pl) then return end
        frame:Close()
        gm:ShowClassChooser(pl:Team())
    end)
    frame.selector = button(frame, "Prop Selector", "box", function()
        if frame.joining or not canChooseProp(LocalPlayer()) then return end
        frame:Close()
        RunConsoleCommand("ph_propselector")
    end)
    frame.taunts = button(frame, "Taunts", "sound", function()
        if frame.joining or not canTaunt(LocalPlayer()) then return end
        frame:Close()
        RunConsoleCommand("ph_tauntmenu")
    end)
end

local function place(panel, x, y, w, h)
    panel:SetPos(x, y)
    panel:SetSize(w, h)
end

local function layout(frame)
    frame.screenW, frame.screenH = ScrW(), ScrH()
    local w = math.min(720, frame.screenW-16)
    local h = math.min(458, frame.screenH-20)
    frame:SetSize(w, h)
    frame:Center()
    place(frame.host, 14, 27, w-28, 34)
    place(frame.mapIcon, 14, 66, 16, 16)
    place(frame.map, 36, 64, w-344, 20)
    place(frame.playerIcon, w-295, 66, 16, 16)
    place(frame.players, w-273, 64, 110, 20)
    place(frame.timeIcon, w-153, 66, 16, 16)
    place(frame.clock, w-131, 64, 124, 20)
    place(frame.tabs, 8, 94, w-16, h-138)
    place(frame.shortcut, 12, h-36, w-188, 28)
    place(frame.cancel, w-92, h-36, 84, 28)
    place(frame.teams, frame.joining and w-162 or w-222, h-36, frame.joining and 154 or 124, 28)
end

local function refresh(frame, gm)
    local pl = LocalPlayer()
    frame.host:SetText(GetHostName())
    frame.players:SetText(player.GetCount() .. " / " .. game.MaxPlayers() .. " players")
    frame.clock:SetText(timeLeft(gm))
    updateGuide(frame, gm)
    frame.cancel:SetVisible(not frame.joining)
    frame.shortcut:SetVisible(frame.joining)
    local x = 8
    local function action(control, show, width)
        control:SetVisible(not frame.joining and show)
        if show and not frame.joining then
            place(control, x, frame:GetTall()-36, width, 28)
            x = x + width + 6
        end
    end
    -- Servers with multiple player classes may need to fit all four actions.
    local compact = frame:GetWide() < 710 and hasClasses(gm, pl) and canChooseProp(pl) and canVote(pl)
    frame.vote:SetText(compact and "Vote" or "Vote for Change")
    frame.classButton:SetText(compact and "Class" or "Change Class")
    action(frame.vote, canVote(pl), compact and 80 or 132)
    frame.vote:SetEnabled(IsValid(pl) and not pl:GetNWBool("WantsVote", false))
    action(frame.classButton, hasClasses(gm, pl), compact and 80 or 118)
    action(frame.selector, canChooseProp(pl), 118)
    action(frame.taunts, canTaunt(pl), 88)
    frame.nextUpdate = RealTime() + 0.25
end

local function open(gm, joining)
    if GetGlobalBool("InGamemodeVote", false) then return end
    local frame = gm.PHMainMenu
    if IsValid(frame) then
        refresh(frame, gm)
        frame:MakePopup()
        return
    end
    if IsValid(gm.PHTeamPicker) then gm.PHTeamPicker:Close() end
    frame = vgui.Create("DFrame")
    gm.PHMainMenu = frame
    frame.joining = joining
    frame:SetSkin("Default")
    frame:SetTitle(gm.Name)
    frame:SetIcon("icon16/controller.png")
    frame:SetScreenLock(true)
    local function info(icon)
        local image = vgui.Create("DImage", frame)
        image:SetImage("icon16/" .. icon .. ".png")
        local text = label(frame, "")
        text:SetBright(true)
        return image, text
    end
    frame.host = label(frame, "", "DermaLarge")
    frame.host:SetBright(true)
    frame.mapIcon, frame.map = info("map")
    frame.map:SetText(game.GetMap())
    frame.playerIcon, frame.players = info("group")
    frame.timeIcon, frame.clock = info("clock")
    local key = input.LookupBinding("gm_showhelp")
    frame.shortcut = label(frame, key and ("Press " .. key:upper() .. " to reopen this menu.") or "")
    frame.shortcut:SetBright(true)
    addPages(frame, gm)
    addActions(frame, gm)
    function frame:OnClose()
        gm.PHMainMenu = nil
        if self.joining then
            RunConsoleCommand("seensplash")
            if not self.skipPicker then gm:ShowTeam() end
        end
    end
    local baseThink = frame.Think
    function frame:Think()
        baseThink(self)
        if GetGlobalBool("InGamemodeVote", false) then
            self.skipPicker = true
            self:Close()
            return
        end
        if self.screenW ~= ScrW() or self.screenH ~= ScrH() then layout(self) end
        if RealTime() >= self.nextUpdate then refresh(self, gm) end
    end
    layout(frame)
    refresh(frame, gm)
    frame:MakePopup()
end

-- Fretta normally opens the team picker underneath the splash. Defer it
-- until the welcome window closes so only one popup owns input.
function GM:InitPostEntity()
    self:ShowSplash()
end

function GM:ShowSplash()
    open(self, true)
end

function GM:ShowHelp()
    open(self, false)
end
