-- Prop Hunt's welcome screen and F1 menu share the same stock Derma controls.
local T, fontFor, isRTL = GM.PHText, GM.PHFont, GM.PHIsRTL
local keys, ui = GM.PHKeys, GM.PHDerma
local button, place = ui.Button, ui.Place
-- A server-supplied gamemode can lose FCVAR_ARCHIVE. Use the same local
-- preference store as taunt favorites, including edits from the console.
local soundKey = "ph_menu_sounds"
ui.MenuSounds = CreateClientConVar(soundKey, "1", false, false,
    "Play local sounds for Prop Hunt menus and controls.", 0, 1)
local savedSounds = cookie.GetString(soundKey)
if savedSounds == "0" or savedSounds == "1" then ui.MenuSounds:SetBool(savedSounds == "1") end
cvars.AddChangeCallback(soundKey, function()
    cookie.Set(soundKey, ui.MenuSounds:GetBool() and "1" or "0")
end, "PH_MenuSounds")

local function label(parent, text, font, alignment)
    local lbl = ui.Label(parent, text, font or "DermaDefault")
    lbl:SetContentAlignment(alignment or 4)
    return lbl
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
    local text = label(panel, title, "DermaDefaultBold", isRTL(title) and 6 or 4)
    text:Dock(FILL)
    text:DockMargin(10, 0, 10, 0)
    return panel
end

local function paragraph(parent, text)
    local lbl = label(parent, text)
    lbl:Dock(TOP)
    lbl:DockMargin(12, 6, 12, 8)
    ui.WrapLabel(lbl)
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
    if not key then return T("menu.unbind") end
    if key:lower() == "mouse1" then return T("menu.left_click") end
    if key:lower() == "mouse2" then return T("menu.right_click") end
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
    local header = heading(controls, T("menu.shortcuts"))
    local feedback
    local help = T("menu.key_help")
    local function message(text)
        feedback:SetText(text or help)
        feedback:SetFont(fontFor(text and "DermaDefaultBold" or "DermaDefault"))
        feedback:SetTextColor(text and Color(96, 12, 8) or Color(28, 28, 28))
    end
    local reset = button(header, T("menu.reset"), "arrow_refresh", function()
        keys.Reset()
        updateBindings(frame)
        message()
    end)
    reset:Dock(RIGHT)
    reset:DockMargin(0, 2, 8, 2)
    reset:SetWide(150)
    frame.resetKeys = reset
    local function shortcut(id, hint)
        local line = vgui.Create("Panel", controls)
        line:Dock(TOP)
        line:DockMargin(12, 4, 12, 0)
        line:SetTall(24)
        local binder = ui.Control("DBinder", line)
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
    local hold = T("menu.hold", bind("+showscores"))
    shortcut("previous", hold)
    shortcut("next", hold)
    feedback = label(controls, "")
    feedback:Dock(TOP)
    feedback:DockMargin(12, 2, 12, 0)
    ui.WrapLabel(feedback)
    frame.keyHelp = feedback
    message()
end

local function addControls(frame, tabs, gm)
    local controls = page(tabs, T("common.controls"), "keyboard")
    local sounds = vgui.Create("DCheckBoxLabel", controls)
    frame.menuSounds = sounds
    sounds:SetText(T("menu.sounds"))
    sounds:SetDark(true)
    sounds:Dock(TOP)
    sounds:DockMargin(12, 6, 12, 4)
    function sounds:OnChange(enabled)
        ui.MenuSounds:SetBool(enabled)
        if enabled then ui.Sound("click") end
    end
    local function control(title, key)
        row(controls, title, 20):SetText(key)
    end
    addShortcuts(frame, controls)
    heading(controls, T("menu.everyone"))
    control(T("menu.main"), bind("gm_showhelp"))
    control(T("menu.team"), bind("gm_showteam"))
    control(T("menu.scoreboard"), bind("+showscores"))
    if gm:FeatureEnabled("flashlight") then control(T("menu.toggle_light"), bind("impulse 100")) end
    if gm:FeatureEnabled("unstuck") then control(T("menu.unstuck"), "!unstuck") end
    heading(controls, T("common.props"), TEAM_PROPS)
    if not gm:FeatureEnabled("flashlight") then control(T("menu.toggle_light"), bind("impulse 100")) end
    control(T("menu.copy"), bind("+use"))
    control(T("menu.lock"), bind("+reload"))
    if gm:FeatureEnabled("orbit") then control(T("menu.orbit"), bind("+attack2")) end
    if gm:FeatureEnabled("selector") then
        control(T("menu.replace"), bind("+walk") .. " + " .. bind("+use"))
    end
    heading(controls, T("menu.spectating"))
    control(T("menu.camera"), bind("+jump"))
    control(T("menu.next_player"), bind("+attack"))
    control(T("menu.prev_player"), bind("+attack2"))
end

local function addPages(frame, gm, previous)
    local tabs = ui.Control("DPropertySheet", frame)
    -- DModelPanel draws the 3D preview at its own alpha during a tab fade.
    -- Switch pages atomically so the preview cannot cover another page.
    tabs:SetFadeTime(0)
    frame.tabs = tabs
    local guide = page(tabs, T("common.guide"), "book_open")
    heading(guide, T("common.hunters"), TEAM_HUNTERS)
    frame.hunters = paragraph(guide, "")
    heading(guide, T("common.props"), TEAM_PROPS)
    frame.props = paragraph(guide, "")
    heading(guide, T("menu.light"))
    frame.light = paragraph(guide, "")

    addControls(frame, tabs, gm)
    local rules = page(tabs, T("common.rules"), "server")
    heading(rules, T("menu.timing"))
    frame.duration = row(rules, T("menu.total"), 20)
    frame.hide = row(rules, T("menu.hide"), 20)
    frame.pause = row(rules, T("menu.pause"), 20)
    if gm:FeatureEnabled("taunts") then
        frame.manualDelay = row(rules, T("menu.taunt_delay"), 20)
        frame.autoDelay = row(rules, T("menu.auto_delay"), 20)
    end
    heading(rules, T("menu.disguises"), TEAM_PROPS)
    paragraph(rules, gm:FeatureEnabled("selector")
        and T("menu.selector_enabled")
        or T("menu.selector_disabled"))
    heading(rules, T("menu.credits"))
    paragraph(rules, T("menu.by", gm.Name, gm.Author))
    paragraph(rules, T("menu.source") .. "\n" .. gm.Website)
    if not frame.joining then
        if gm:FeatureEnabled("dice") then gm:AddDiceTab(frame) end
        if gm:FeatureEnabled("shop") then gm:AddShopTab(frame) end
        if gm:FeatureEnabled("models") then gm:AddPlayerModelsTab(frame) end
        if gm:FeatureEnabled("sprays") then gm:AddSpraysTab(frame) end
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
        if not retain("settings", T("common.settings"), "cog") then gm:AddServerSettingsTab(frame) end
        if not retain("tauntAccess", T("common.access"), "sound") then gm:AddTauntAccessTab(frame) end
    end
end

local function secondsText(n)
    return n == 1 and T("menu.second") or T("menu.seconds", n)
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
            frame.autoDelay:SetText(AUTO_TAUNT_DELAY == 0 and T("common.off") or secondsText(AUTO_TAUNT_DELAY))
        end
    end
    updateBindings(frame)
end

local function timeLeft(gm)
    if GetGlobalBool("IsEndOfGame", false) then return T("menu.game_over") end
    if gm:GetTimeLimit() < 0 then return T("menu.no_limit") end
    local remaining = gm:GetGameTimeLeft()
    if remaining <= 0 then return gm.RoundBased and T("menu.end_round") or T("menu.game_over") end
    return T("menu.left", util.ToMinutesSeconds(math.ceil(remaining)))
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
        and not GetGlobalBool("IsEndOfGame", false) and not GetGlobalBool("InGamemodeVote", false)
end

local function addActions(frame, gm)
    frame.teams = button(frame, frame.joining and T("menu.choose_team") or T("menu.change_team"), "group", function()
        ui.CloseQuietly(frame)
        if not frame.joining then gm:ShowTeam() end
    end)
    frame.cancel = button(frame, T("common.close"), "cross", function() frame:Close() end)
    frame.vote = button(frame, T("menu.vote"), "map", function()
        local pl = LocalPlayer()
        if frame.joining or not canVote(pl) or pl:GetNWBool("WantsVote", false) then return end
        frame:Close()
        RunConsoleCommand("voteforchange")
    end)
    frame.vote:SetTooltip(T("menu.vote_tip"))
    frame.classButton = button(frame, T("menu.class"), "user", function()
        local pl = LocalPlayer()
        if frame.joining or not hasClasses(gm, pl) then return end
        frame:Close()
        gm:ShowClassChooser(pl:Team())
    end)
    frame.selector = button(frame, T("common.selector"), "box", function()
        if frame.joining or not canChooseProp(LocalPlayer()) then return end
        frame:Close()
        gm:RequestPropSelector()
    end)
    frame.taunts = button(frame, T("common.taunts"), "sound", function()
        if frame.joining or not canTaunt(LocalPlayer()) then return end
        frame:Close()
        gm:RequestTauntMenu()
    end)
end

local function fitTabs(tabs)
    local shortNames = {
        [T("common.guide")] = T("menu.short.guide"),
        [T("common.controls")] = T("menu.short.controls"),
        [T("common.rules")] = T("menu.short.rules"),
        [T("common.dice")] = T("menu.short.dice"),
        [T("common.shop")] = T("menu.short.shop"),
        [T("common.models")] = T("menu.short.models"),
        [T("common.sprays")] = T("menu.short.sprays"),
        [T("common.settings")] = T("menu.short.settings"),
        [T("common.access")] = T("menu.short.access")
    }
    -- Account for the enabled features and the two extra admin tabs.
    local items = tabs:GetItems()
    local width = 11 -- 3px margins and no overlap after the last tab
    surface.SetFont(fontFor("DermaDefault"))
    for _, item in ipairs(items) do
        -- Stock DTab uses a 16px icon, 20px padding and 5px overlap.
        width = width + surface.GetTextSize(item.Name) + 31
    end
    local compact = width > tabs:GetWide()
    for _, item in ipairs(items) do
        item.Tab:SetText(compact and shortNames[item.Name] or item.Name)
        item.Tab:SetTooltip(item.Name)
    end
end

local function layout(frame)
    frame.screenW, frame.screenH = ScrW(), ScrH()
    local w = math.min(frame.joining and 720 or 960, frame.screenW-16)
    local h = math.min(frame.joining and 458 or 640, frame.screenH-20)
    frame:SetSize(w, h)
    frame:Center()
    local hostWidth = w-28
    if frame.language then
        local pickerWidth = math.min(172, math.floor(hostWidth/3))
        place(frame.language, w-14-pickerWidth, 32, pickerWidth, 24)
        hostWidth = hostWidth-pickerWidth-10
    end
    place(frame.host, 14, 27, hostWidth, 34)
    place(frame.mapIcon, 14, 66, 16, 16)
    place(frame.playerIcon, w-323, 66, 16, 16)
    place(frame.players, w-301, 64, 124, 20)
    place(frame.timeIcon, w-167, 66, 16, 16)
    place(frame.clock, w-145, 64, 138, 20)
    place(frame.tabs, 8, 94, w-16, h-138)
    fitTabs(frame.tabs)
    -- Leave enough room for translated actions and their 16px icons. An
    -- optional class chooser shares this row on servers with extra classes.
    local function buttonWidth(control, minimum)
        return math.max(minimum, 34 + surface.GetTextSize(control:GetText()))
    end
    local cancel = buttonWidth(frame.cancel, 84)
    local teams = buttonWidth(frame.teams, frame.joining and 154 or 124)
    local x = w-8-teams-(frame.joining and 0 or cancel+6)
    place(frame.shortcut, 12, h-36, x-26, 28)
    place(frame.cancel, w-8-cancel, h-36, cancel, 28)
    place(frame.teams, x, h-36, teams, 28)
    frame.selectorWidth = buttonWidth(frame.selector, 118)
    frame.tauntWidth = buttonWidth(frame.taunts, 88)
    frame.classButton:SetText(T("menu.class"))
    frame.classWidth = buttonWidth(frame.classButton, 118)
    if frame.classWidth + frame.selectorWidth + frame.tauntWidth + 26 > x then
        frame.classButton:SetText(T("menu.short.class"))
        frame.classButton:SetTooltip(T("menu.class"))
        frame.classWidth = buttonWidth(frame.classButton, 70)
    end
end

local function refreshMap(frame, pl)
    -- The request button supplies the map icon when voting is available.
    local show = not frame.joining and canVote(pl)
    frame.mapIcon:SetVisible(not show)
    frame.vote:SetVisible(show)
    local x = show and 14 or 36
    local available = frame.playerIcon:GetX()-12-x
    if show then
        local requested = pl:GetNWBool("WantsVote", false)
        frame.vote:SetEnabled(not requested)
        frame.vote:SetText(requested and T("menu.vote_sent") or T("menu.vote"))
        -- Keep the button still when a request is acknowledged.
        available = available-frame.voteWidth-10
    end
    local wide = math.min(available, frame.mapWidth)
    place(frame.map, x, 64, wide, 20)
    frame.map:SetMouseInputEnabled(wide < frame.mapWidth)
    if show then place(frame.vote, x+wide+10, 62, frame.voteWidth, 24) end
end

local function refresh(frame, gm)
    local pl = LocalPlayer()
    frame.menuSounds:SetChecked(ui.MenuSounds:GetBool())
    local host = GetHostName()
    if not frame.hostWidth or frame.host:GetText() ~= host then
        frame.host:SetText(host)
        frame.host:SetTooltip(host)
        surface.SetFont(frame.host:GetFont())
        frame.hostWidth = surface.GetTextSize(host)+2
    end
    frame.host:SetMouseInputEnabled(frame.host:GetWide() < frame.hostWidth)
    frame.players:SetText(T("menu.players", player.GetCount(), game.MaxPlayers()))
    frame.clock:SetText(timeLeft(gm))
    refreshMap(frame, pl)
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
    action(frame.classButton, hasClasses(gm, pl), frame.classWidth)
    action(frame.selector, canChooseProp(pl), frame.selectorWidth)
    action(frame.taunts, canTaunt(pl), frame.tauntWidth)
    frame.nextUpdate = RealTime() + 0.25
end

local function open(gm, joining, previous)
    if GetGlobalBool("InGamemodeVote", false) then return end
    local frame = gm.PHMainMenu
    if not previous and IsValid(frame) then
        refresh(frame, gm)
        frame:MakePopup()
        return
    end
    if IsValid(gm.PHTeamPicker) then ui.CloseQuietly(gm.PHTeamPicker) end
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
    if gm.CreatePHLanguagePicker then frame.language = gm:CreatePHLanguagePicker(frame) end
    frame.mapIcon, frame.map = info("map")
    frame.map:SetText(game.GetMap())
    frame.map:SetTooltip(game.GetMap())
    surface.SetFont(fontFor("DermaDefault"))
    frame.mapWidth = surface.GetTextSize(game.GetMap())+2
    frame.voteWidth = math.max(surface.GetTextSize(T("menu.vote")), (surface.GetTextSize(T("menu.vote_sent"))))+36
    frame.playerIcon, frame.players = info("group")
    frame.timeIcon, frame.clock = info("clock")
    local key = input.LookupBinding("gm_showhelp")
    frame.shortcut = label(frame, key and T("menu.reopen", key:upper()) or "")
    frame.shortcut:SetBright(true)
    addPages(frame, gm, previous)
    addActions(frame, gm)
    function frame:OnClose()
        if gm.PHMainMenu ~= self then return end
        gm.PHMainMenu = nil
        if self.joining then
            RunConsoleCommand("seensplash")
            if not self.skipPicker then gm:ShowTeam() end
        end
    end
    local baseThink = frame.Think
    function frame:Think()
        if gm.PHMainMenu ~= self then return end
        baseThink(self)
        if GetGlobalBool("InGamemodeVote", false) or (self.settings and not gm:CanEditServerSettings()) then
            self.skipPicker = true
            self:Close()
            return
        end
        if self.featuresChanged then
            open(gm, self.joining, self)
            return
        end
        local resized = self.screenW ~= ScrW() or self.screenH ~= ScrH()
        if resized then layout(self) end
        if resized or RealTime() >= self.nextUpdate then refresh(self, gm) end
    end
    layout(frame)
    refresh(frame, gm)
    -- Retain live admin panels before removing the old window. Closing a
    -- welcome frame normally would also open the team picker.
    if previous then previous:Remove() end
    ui.Popup(frame, previous ~= nil)
end

local affectsLayout = {selector=true, shop=true, dice=true, taunts=true, models=true,
    sprays=true, unstuck=true, orbit=true, flashlight=true}
hook.Add("PHFeatureChanged", "PH_MainMenu", function(key)
    local frame = GAMEMODE.PHMainMenu
    if affectsLayout[key] and IsValid(frame) then frame.featuresChanged = true end
end)
hook.Add("PHLanguageChanged", "PH_MainMenu", function()
    local frame = GAMEMODE.PHMainMenu
    -- The new guide and phrases are ready. VGUI Think may be suspended
    -- while the player is changing language in the game menu.
    if IsValid(frame) then open(GAMEMODE, frame.joining, frame) end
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
