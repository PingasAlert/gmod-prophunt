-- Prop Hunt's welcome screen and F1 menu share the same stock Derma controls.
local keys = GM.PHKeys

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
    local sheet = tabs:AddSheet(name, scroll, "icon16/" .. icon .. ".png")
    return scroll, sheet.Tab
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
    return panel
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

local function updateBindings(frame)
    for id, binder in pairs(frame.binders) do
        if not binder.Trapping then
            local text, code = keys.Label(id)
            binder.savedCode = code
            if binder:GetValue() ~= code then
                -- DBinder also calls OnChange when updated from a saved preference.
                binder.syncing = true
                binder:SetValue(code)
                binder.syncing = false
            end
            if binder:GetText() ~= text then binder:SetText(text) end
        end
    end
end

local function addShortcuts(frame, controls)
    frame.binders = {}
    local header = heading(controls, "Prop Hunt shortcuts")
    local feedback
    local help = "Click a key to change it. Press Esc to cancel. Right-click for options."
    local function message(text)
        feedback:SetText(text or help)
        feedback:SetFont(text and "DermaDefaultBold" or "DermaDefault")
        feedback:SetTextColor(text and Color(96, 12, 8) or Color(28, 28, 28))
    end
    local reset = button(header, "Restore defaults", "arrow_refresh", function()
        keys.Reset()
        updateBindings(frame)
        message()
    end)
    reset:Dock(RIGHT)
    reset:DockMargin(0, 2, 8, 2)
    reset:SetWide(132)
    frame.resetKeys = reset
    local function shortcut(id, hint)
        local line = vgui.Create("Panel", controls)
        line:Dock(TOP)
        line:DockMargin(12, 4, 12, 0)
        line:SetTall(24)
        local binder = vgui.Create("DBinder", line)
        binder:Dock(RIGHT)
        binder:SetWide(124)
        binder:SetDefaultNumber(keys.Default(id))
        frame.binders[id] = binder
        -- Validate before writing anything. SetConVar would save a conflicting key first.
        function binder:OnChange(code)
            if self.syncing then return end
            -- Escape sends the previous value, including zero for a key in conflict.
            if self.Trapping and code == self.savedCode then
                message()
            else
                local _, problem = keys.Set(id, code)
                message(problem)
            end
            self.Trapping = false
            updateBindings(frame)
        end
        local fallback = label(line, hint, "DermaDefault", 6)
        fallback:Dock(RIGHT)
        fallback:DockMargin(0, 0, 14, 0)
        fallback:SetWide(160)
        label(line, keys.Title(id)):Dock(FILL)
    end
    if GAMEMODE:FeatureEnabled("selector") then shortcut("selector", "!propselector") end
    if GAMEMODE:FeatureEnabled("taunts") then shortcut("taunts", "!tauntmenu") end
    if GAMEMODE:FeatureEnabled("sprays") then shortcut("sprays", "!mspray") end
    shortcut("previous", "Hold " .. bind("+showscores"))
    shortcut("next", "Hold " .. bind("+showscores"))
    feedback = label(controls, "")
    feedback:Dock(TOP)
    feedback:DockMargin(12, 2, 12, 0)
    feedback:SetTall(24)
    frame.keyHelp = feedback
    message()
end

local function addControls(frame, tabs, gm)
    local controls, tab = page(tabs, "Controls", "keyboard")
    if not frame.joining and gm:FeatureEnabled("models") then gm:AddPlayerModels(frame, controls, tab) end
    local function control(title, key)
        row(controls, title, 20):SetText(key)
    end
    addShortcuts(frame, controls)
    heading(controls, "Everyone")
    control("Main menu", bind("gm_showhelp"))
    control("Change team", bind("gm_showteam"))
    control("Hold for scoreboard", bind("+showscores"))
    if gm:FeatureEnabled("flashlight") then control("Toggle flashlight", bind("impulse 100")) end
    if gm:FeatureEnabled("unstuck") then control("Request an unstuck check in chat", "!unstuck") end
    heading(controls, "Props", TEAM_PROPS)
    if not gm:FeatureEnabled("flashlight") then control("Toggle flashlight", bind("impulse 100")) end
    control("Copy the object in your sights", bind("+use"))
    control("Lock or unlock rotation", bind("+reload"))
    if gm:FeatureEnabled("orbit") then control("Toggle orbit camera", bind("+attack2")) end
    if gm:FeatureEnabled("selector") then
        control("Replace the object in your sights", bind("+walk") .. " + " .. bind("+use"))
    end
    heading(controls, "Spectating")
    control("Cycle camera mode", bind("+jump"))
    control("Next player", bind("+attack"))
    control("Previous player", bind("+attack2"))
end

local function addPages(frame, gm, previous)
    local tabs = vgui.Create("DPropertySheet", frame)
    frame.tabs = tabs
    local guide = page(tabs, "How to play", "book_open")
    heading(guide, "Hunters", TEAM_HUNTERS)
    frame.hunters = paragraph(guide, "")
    heading(guide, "Props", TEAM_PROPS)
    frame.props = paragraph(guide, "")
    heading(guide, "Flashlight")
    frame.light = paragraph(guide, "")

    addControls(frame, tabs, gm)
    local rules, rulesTab = page(tabs, "Server rules", "server")
    frame.rulesTab = rulesTab
    heading(rules, "Round timing")
    frame.duration = row(rules, "Total round time", 20)
    frame.hide = row(rules, "Hiding time", 20)
    frame.pause = row(rules, "Between rounds", 20)
    if gm:FeatureEnabled("taunts") then
        frame.manualDelay = row(rules, "Manual taunt cooldown", 20)
        frame.autoDelay = row(rules, "Auto taunt interval for Props", 20)
    end
    heading(rules, "Disguises", TEAM_PROPS)
    paragraph(rules, gm:FeatureEnabled("selector")
        and "You get five selector changes per round. Choosing a prop, replacing an object or resetting to your starting model uses one change. Copying an object with Use is free."
        or "Aim at an object and press Use to copy it. The Prop Selector is disabled.")
    heading(rules, "Credits")
    paragraph(rules, gm.Name .. " by " .. gm.Author)
    if not frame.joining then
        if gm:FeatureEnabled("dice") then gm:AddDiceTab(frame) end
        if gm:FeatureEnabled("shop") then gm:AddShopTab(frame) end
    end
    if not frame.joining and gm:CanEditServerSettings() then
        -- A visited admin tab already requested its data. Keep its live
        -- controls and pending request when the public tabs change.
        local function retain(key, name, icon)
            local panel = previous and previous[key]
            if not panel or not panel.requested then return false end
            local active = previous.tabs:GetActiveTab() == panel.tab
            frame[key] = panel
            panel:SetParent(tabs)
            panel.tab = tabs:AddSheet(name, panel, "icon16/" .. icon .. ".png").Tab
            if active then tabs:SetActiveTab(panel.tab) end
            return true
        end
        if not retain("settings", "Server settings", "cog") then gm:AddServerSettingsTab(frame) end
        if not retain("tauntAccess", "Taunt access", "sound") then gm:AddTauntAccessTab(frame) end
    end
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
        if frame.manualDelay then
            frame.manualDelay:SetText(secondsText(TAUNT_DELAY))
            frame.autoDelay:SetText(AUTO_TAUNT_DELAY == 0 and "Off" or secondsText(AUTO_TAUNT_DELAY))
        end
    end
    updateBindings(frame)
end

local function timeLeft(gm)
    if GetGlobalBool("IsEndOfGame", false) then return "Game over" end
    if gm:GetTimeLimit() < 0 then return "No time limit" end
    local remaining = gm:GetGameTimeLeft()
    if remaining <= 0 then return gm.RoundBased and "Ends after this round" or "Game over" end
    return util.ToMinutesSeconds(math.ceil(remaining)) .. " left"
end

local function canChooseProp(pl)
    return GAMEMODE:FeatureEnabled("selector") and IsValid(pl) and pl:Team() == TEAM_PROPS and pl:Alive() and not pl:IsObserver()
        and GetGlobalBool("InRound", false)
end

local function canTaunt(pl)
    return GAMEMODE:FeatureEnabled("taunts") and IsValid(pl) and (pl:Team() == TEAM_PROPS or pl:Team() == TEAM_HUNTERS)
        and pl:Alive() and not pl:IsObserver() and GetGlobalBool("InRound", false)
end

local function hasClasses(gm, pl)
    if not gm.SelectClass or not IsValid(pl) then return false end
    local classes = team.GetClass(pl:Team())
    return classes ~= nil and #classes > 1
end

local function canVote(pl)
    return IsValid(pl) and GetGlobalBool("PH_MapVoteAvailable", false)
        and GetConVar("fretta_voting_enabled"):GetBool() and GetConVar("fretta_voting_gamemode"):GetBool()
        and not GetGlobalBool("IsEndOfGame", false)
end

local function addActions(frame, gm)
    if not frame.joining and gm:FeatureEnabled("sprays") then
        frame.spraysButton = button(frame, "Moving Sprays", "paintcan", function()
            if gm.PHMainMenu ~= frame or not gm:FeatureEnabled("sprays") then return end
            frame:Close()
            gm:OpenSprays()
        end)
    end
    if frame.models then
        frame.modelsButton = button(frame, "Player model", "user_suit", function()
            if gm.PHMainMenu == frame then gm:OpenPlayerModels() end
        end)
    end
    frame.teams = button(frame, frame.joining and "Choose Team" or "Change Team", "group", function()
        frame:Close()
        if not frame.joining then gm:ShowTeam() end
    end)
    frame.cancel = button(frame, "Close", "cross", function() frame:Close() end)
    frame.vote = button(frame, "Vote for map", "tick", function()
        local pl = LocalPlayer()
        if frame.joining or not canVote(pl) or pl:GetNWBool("WantsVote", false) then return end
        frame:Close()
        RunConsoleCommand("voteforchange")
    end)
    frame.vote:SetTooltip("Request a map vote after this round.")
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
    local right = w-12
    if frame.modelsButton then
        place(frame.modelsButton, right-124, 30, 124, 28)
        right = right-130
    end
    if frame.spraysButton then
        place(frame.spraysButton, right-132, 30, 132, 28)
        right = right-138
    end
    place(frame.host, 14, 27, right-18, 34)
    place(frame.mapIcon, 14, 66, 16, 16)
    place(frame.map, 36, 64, w-344, 20)
    place(frame.playerIcon, w-295, 66, 16, 16)
    place(frame.players, w-273, 64, 110, 20)
    place(frame.timeIcon, w-153, 66, 16, 16)
    place(frame.clock, w-131, 64, 124, 20)
    place(frame.tabs, 8, 94, w-16, h-138)
    -- Hosts and superadmins have two extra tabs. Keep all seven visible
    -- on narrow screens without shortening the public menu for everyone.
    if frame.settings then
        local compact = w < 680
        frame.rulesTab:SetText(compact and "Rules" or "Server rules")
        frame.rulesTab:SetTooltip("Server rules")
        frame.settings.tab:SetText(compact and "Settings" or "Server settings")
        frame.settings.tab:SetTooltip("Server settings")
    end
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
    if frame.dice then frame.dice:RefreshDice(pl) end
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
    frame.vote:SetText(compact and "Vote" or "Vote for map")
    frame.classButton:SetText(compact and "Class" or "Change Class")
    action(frame.vote, canVote(pl), compact and 80 or 132)
    frame.vote:SetEnabled(IsValid(pl) and not pl:GetNWBool("WantsVote", false))
    action(frame.classButton, hasClasses(gm, pl), compact and 80 or 118)
    action(frame.selector, canChooseProp(pl), 118)
    action(frame.taunts, canTaunt(pl), 88)
    frame.nextUpdate = RealTime() + 0.25
end

local function open(gm, joining, previous)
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
    addPages(frame, gm, previous)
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
        if self.featuresChanged and gm.PHMainMenu == self then
            -- Replace the contents once per profile update. Closing a
            -- welcome frame normally would also open the team picker.
            gm.PHMainMenu = nil
            open(gm, self.joining, self)
            self:Remove()
            return
        end
        if GetGlobalBool("InGamemodeVote", false) or (self.settings and not gm:CanEditServerSettings()) then
            self.skipPicker = true
            self:Close()
            return
        end
        local resized = self.screenW ~= ScrW() or self.screenH ~= ScrH()
        if resized then layout(self) end
        if resized or RealTime() >= self.nextUpdate then refresh(self, gm) end
    end
    layout(frame)
    refresh(frame, gm)
    frame:MakePopup()
end

local affectsLayout = {selector=true, shop=true, dice=true, taunts=true, models=true,
    sprays=true, unstuck=true, orbit=true, flashlight=true}
hook.Add("PHFeatureChanged", "PH_MainMenu", function(key)
    local frame = GAMEMODE.PHMainMenu
    if affectsLayout[key] and IsValid(frame) then frame.featuresChanged = true end
end)

-- Fretta normally opens the team picker underneath the splash. Defer it
-- until the welcome window closes so only one popup owns input.
function GM:InitPostEntity()
    self:ShowSplash()
end

function GM:ShowSplash()
    open(self, true)
end

function GM:ShowHelp()
    if GetGlobalBool("InGamemodeVote", false) then return self:ShowMapVote() end
    self:WhenMenuPreferencesReady(function() open(self, false) end)
end
