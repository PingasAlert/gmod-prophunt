-- Manual controls from the custom ULX Taunt Menu, using stock Derma.
local keys = GM.PHKeys
local nextOpen = 0
local cached

local function eligible(pl)
    if not GAMEMODE:FeatureEnabled("taunts") then return false end
    if not IsValid(pl) or not pl:Alive() or pl:IsObserver() then return false end
    return (pl:Team() == TEAM_PROPS or pl:Team() == TEAM_HUNTERS) and GetGlobalBool("InRound", false)
end

local function current(frame)
    if not IsValid(frame) or frame ~= GAMEMODE.PHTauntMenu then return false end
    local pl = LocalPlayer()
    return eligible(pl) and pl:Team() == frame.side and GetGlobalInt("RoundNumber", 0) == frame.round
end

local function lengthText(tenths)
    if tenths <= 0 then return "--" end
    if tenths < 10 then return ("%.1fs"):format(tenths / 10) end
    local seconds = math.floor(tenths / 10 + 0.5)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function updateShortcut(frame)
    local key = keys.Name("taunts")
    if frame.shortcutName ~= key then
        frame.shortcutName = key
        frame.shortcut:SetText("Open this menu with " .. key)
        frame.pin:SetTooltip("Return to play with the list visible. Press " .. key .. " to use it again.")
    end
    frame:SetTitle(frame.pinned and "Taunt Menu  -  Press " .. key .. " to return" or "Taunt Menu")
end

local function setPinned(frame, pinned)
    frame.pinned = pinned
    frame:SetMouseInputEnabled(not pinned)
    frame:SetKeyboardInputEnabled(not pinned)
    frame:SetZPos(pinned and 32767 or 0)
    updateShortcut(frame)
    if not pinned then frame:MakePopup() end
end

local function animationState(frame)
    local index = frame.animation.selected
    if not index then return false, "No animations available for this model." end
    local allowed, reason = GAMEMODE:CanPerformTauntAct(LocalPlayer(), index)
    if not allowed then return false, reason end
    if CurTime() < (frame.actPendingUntil or 0) then return false, "Starting animation..." end
    return true, "Ready to perform"
end

local function update(frame)
    frame.pin:SetEnabled(keys.Enabled("taunts"))
    if frame.showAnimation then
        local ready, status = animationState(frame)
        frame.play:SetEnabled(ready and not frame.pinned)
        frame.status:SetText(status)
        return
    end
    local remaining = math.ceil(frame.readyAt - CurTime())
    local ready = remaining <= 0 and CurTime() >= frame.pendingUntil
    local selected = IsValid(frame.selected) and frame.selected:IsVisible()
    frame.play:SetEnabled(selected and ready and not frame.pinned)
    local status
    if frame.empty then
        status = "No taunts available for your team."
    elseif remaining > 0 then
        status = "Next taunt in " .. remaining .. "s"
    elseif not ready then
        status = "Playing..."
    elseif frame.noResults:IsVisible() then
        status = "No matching taunts."
    elseif selected then
        status = "Ready to play"
    else
        status = "Select a taunt or double-click to play."
    end
    frame.status:SetText(status)
end

local function pitchValue(value)
    return math.Clamp(math.floor(value + 0.5), 50, 255)
end

local function play(frame, row)
    if not IsValid(frame) or frame.loading or frame.pinned or frame.showAnimation then return end
    if not current(frame) then frame:Close() return end
    if not IsValid(row) or not row:IsVisible() or CurTime() < frame.readyAt or CurTime() < frame.pendingUntil then return end
    frame.selected = row
    frame.pendingUntil = CurTime() + 1
    net.Start("PH_TauntPlay")
    net.WriteUInt(frame.token, 16)
    net.WriteUInt(row.tauntIndex, 10)
    net.WriteUInt(pitchValue(frame.pitch:GetValue()), 8)
    net.SendToServer()
    update(frame)
end

local function previewModel(frame)
    -- A Prop's invisible player model isn't the rig shown in the world.
    if frame.side == TEAM_PROPS then return "models/player/kleiner.mdl" end
    return LocalPlayer():GetModel()
end

local function perform(frame)
    if not IsValid(frame) or frame.loading or frame.pinned or not frame.showAnimation then return end
    if not current(frame) then frame:Close() return end
    if frame.animation.modelPath ~= previewModel(frame) or not animationState(frame) then return end
    local act = GAMEMODE.PHTauntActs[frame.animation.selected]
    -- Let GMod drive the player animation. The server checks the activity
    -- again in PlayerShouldTaunt, including for console use.
    frame.actPendingUntil = CurTime() + 0.5
    RunConsoleCommand("act", act.verb)
    frame.animation:Replay()
    update(frame)
end

local function button(frame, title, icon, action)
    local b = vgui.Create("DButton", frame)
    b:SetText(title)
    b:SetIcon("icon16/" .. icon .. ".png")
    b.DoClick = action
    return b
end

-- Keep the original ULX cookie keys, including subfolders, case and extension.
-- A server's list may contain only a subset of the player's favorites.
local favoritesKey = "ulx_tauntmenu_favorites"
local function loadFavorites()
    local saved = util.JSONToTable(cookie.GetString(favoritesKey, "{}"))
    local favorites = {}
    if type(saved) == "table" then
        for path, value in pairs(saved) do
            local ext = type(path) == "string" and path:sub(-4):lower()
            if value == true and (ext == ".ogg" or ext == ".wav" or ext == ".mp3")
                and not path:find("..", 1, true) and not path:find("\\", 1, true) then
                favorites[path] = true
            end
        end
    end
    return favorites
end

-- Hide rows in place. Derma keeps its sort order and each row keeps its
-- original server index, even when two files have the same display name.
local function filter(frame, resetScroll)
    local list = frame.list
    local text = frame.search:GetText()
    local query = text:lower():match("^%s*(.-)%s*$")
    query = query:match("^prop_hunt/taunts/(.+)$") or query:gsub("^phe_taunts/", "")
    local favoritesOnly = frame.favorites:GetChecked()
    local matches, starred = 0, 0
    for _, row in ipairs(list.Lines) do
        local favorite = frame.saved[row.fileName]
        if favorite then starred = starred + 1 end
        local visible = (not favoritesOnly or favorite == true)
            and (query == "" or row.searchText:find(query, 1, true) ~= nil)
        row:SetVisible(visible)
        if visible then matches = matches + 1 end
    end
    if IsValid(frame.selected) and not frame.selected:IsVisible() then
        list:ClearSelection()
        frame.selected = nil
    end
    local count = #list.Lines
    frame.nameColumn:SetName("Taunts (" .. matches .. (matches == count and "" or " of " .. count) .. ")")
    frame.favorites:SetText("Favorites only (" .. starred .. ")")
    frame.clear:SetEnabled(text ~= "")
    frame.noResults:SetVisible(matches == 0)
    if matches == 0 then
        local hint = "No matches. Try a different search."
        if frame.empty then
            hint = "No taunts are available for " .. (frame.side == TEAM_PROPS and "Props." or "Hunters.")
        elseif favoritesOnly and starred == 0 then
            hint = "Turn off Favorites only and click a star to add a taunt."
        elseif favoritesOnly then
            hint = "No matching favorites. Clear the search or show all taunts."
        end
        frame.noResults:SetText(hint)
    end
    if resetScroll then list.VBar:SetScroll(0) end
    list:SetDirty(true)
    list:InvalidateLayout()
    update(frame)
end

local gold, dim = Color(255, 255, 255), Color(120, 120, 120, 95)
local function addStar(frame, row)
    local star = vgui.Create("DImageButton", row)
    row.star = star
    star:SetImage("icon16/star.png")
    star:SetStretchToFit(false)
    row:SetColumnText(3, star)
    local function refresh()
        local saved = frame.saved[row.fileName]
        star:SetColor(saved and gold or dim)
        star:SetTooltip(saved and "Remove from favorites" or "Add to favorites")
        row:SetSortValue(3, (saved and "0" or "1") .. row.fileName:lower())
    end
    function star:DoClick()
        if not current(frame) or not row:IsVisible() then return end
        local saved = frame.saved
        saved[row.fileName] = not saved[row.fileName] or nil
        -- Mirror only the explicit click. A server's saved choices must
        -- never overwrite local stars from other servers or sound packs.
        local legacy = loadFavorites()
        legacy[row.fileName] = saved[row.fileName]
        cookie.Set(favoritesKey, util.TableToJSON(legacy))
        GAMEMODE:SetTauntStar(row.fileName, saved[row.fileName] == true)
        refresh()
        if frame.list.sortColumn == 3 then frame.list:SortByColumn(3, frame.list.descending) end
        filter(frame, false)
    end
    refresh()
end

local function addFilters(frame)
    local page = frame.audio
    frame.search = vgui.Create("DTextEntry", page)
    frame.search:SetPlaceholderText("Search taunts by name or folder")
    frame.search:SetUpdateOnType(true)
    frame.search.OnValueChange = function() filter(frame, true) end
    frame.clear = button(page, "Clear", "cross", function()
        frame.search:SetText("")
        filter(frame, true)
    end)
    frame.favorites = vgui.Create("DCheckBoxLabel", page)
    frame.favorites:SetDark(true)
    frame.noResults = vgui.Create("DLabel", page)
    frame.noResults:SetDark(true)
    frame.noResults:SetContentAlignment(5)
end

-- Apply saved values before attaching callbacks. Opening a menu or refreshing
-- its list must never save defaults over the player's actual choices.
local function preferences(frame, names)
    local list = frame.list
    frame.saved = GAMEMODE:GetTauntStars(names, loadFavorites())
    for _, row in ipairs(list.Lines) do addStar(frame, row) end

    local pitch = GAMEMODE:GetMenuPreference("tauntPitch", 100)
    frame.pitch:SetValue(pitch)
    function frame.pitch:OnValueChanged(value)
        if not current(frame) then return end
        local nextPitch = pitchValue(value)
        if nextPitch == pitch then return end
        pitch = nextPitch
        GAMEMODE:SetMenuPreference("tauntPitch", pitch)
    end

    -- A different team or sound pack may have none of the player's stars.
    if GAMEMODE:GetMenuPreference("tauntFavoritesOnly", false) then
        for _, row in ipairs(list.Lines) do
            if frame.saved[row.fileName] then
                frame.favorites:SetChecked(true)
                break
            end
        end
    end
    function frame.favorites:OnChange(value)
        if not current(frame) then return end
        GAMEMODE:SetMenuPreference("tauntFavoritesOnly", value)
        filter(frame, true)
    end

    local order = GAMEMODE:GetMenuPreference("tauntSort", 0)
    if order ~= 0 then
        list.sortColumn, list.descending = math.abs(order), order < 0
        list:SortByColumn(list.sortColumn, list.descending)
        -- Derma stores the direction to use on the *next* header click.
        list.Columns[list.sortColumn]:SetDescending(not list.descending)
    end
    local sort = list.SortByColumn
    function list:SortByColumn(column, descending)
        if not current(frame) then return end
        self.sortColumn, self.descending = column, descending
        sort(self, column, descending)
        local nextOrder = descending and -column or column
        if nextOrder == order then return end -- re-sorting after starring a row
        order = nextOrder
        GAMEMODE:SetMenuPreference("tauntSort", order)
    end
end

local function place(p, x, y, w, h)
    p:SetPos(x, y)
    p:SetSize(w, h)
end

local function layoutAudio(frame, w, h)
    if w < 400 or h < 120 then return end
    place(frame.search, 8, 8, w-242, 24)
    place(frame.clear, w-228, 8, 80, 24)
    place(frame.favorites, w-136, 12, 128, 16)
    place(frame.list, 8, 38, w-16, h-80)
    place(frame.noResults, 16, 60, w-32, h-104)
    place(frame.pitch, 12, h-36, w-130, 28)
    place(frame.reset, w-110, h-35, 102, 25)
end

local function layout(frame)
    frame.sw, frame.sh = ScrW(), ScrH()
    local w, h = math.min(620, frame.sw - 16), math.min(544, frame.sh - 144)
    frame:SetSize(w, h)
    frame:Center()
    place(frame.tabs, 8, 30, w-16, h-114)
    place(frame.shortcut, 12, h-76, w-184, 24)
    place(frame.pin, w-154, h-76, 146, 26)
    place(frame.status, 12, h-37, w-260, 28)
    place(frame.play, w-240, h-37, 142, 28)
    place(frame.cancel, w-92, h-37, 84, 28)
end

function GM:RequestTauntMenu()
    if not eligible(LocalPlayer()) or CurTime() < nextOpen then return end
    nextOpen = CurTime() + 0.6
    net.Start("PH_TauntOpen")
    if cached and cached.side == LocalPlayer():Team() and cached.round == GetGlobalInt("RoundNumber", 0)
        and util.NetworkStringToID("PH_TauntReuse") ~= 0 then
        net.WriteUInt(cached.token, 16)
    end
    net.SendToServer()
end

local function open(token, wait, clips)
    if not eligible(LocalPlayer()) then return end
    if IsValid(GAMEMODE.PHTauntMenu) then GAMEMODE.PHTauntMenu:Close() end
    local frame = vgui.Create("DFrame")
    GAMEMODE.PHTauntMenu = frame
    frame.loading = true
    frame:SetVisible(false)
    frame.side, frame.round = LocalPlayer():Team(), GetGlobalInt("RoundNumber", 0)
    frame.token, frame.readyAt, frame.pendingUntil = token, CurTime() + wait, 0
    frame.empty = #clips == 0
    -- Keep only immutable clip metadata. Rebuild controls and read current
    -- preferences even if the server confirms that the list is unchanged.
    cached = {token=token, side=frame.side, round=frame.round, clips=clips}
    frame:SetSkin("Default")
    frame:SetScreenLock(true)
    frame:SetIcon("icon16/sound.png")
    function frame:OnClose()
        if GAMEMODE.PHTauntMenu == self then GAMEMODE.PHTauntMenu = nil end
    end

    local tabs = vgui.Create("DPropertySheet", frame)
    tabs:SetFadeTime(0)
    frame.tabs = tabs
    frame.audio = vgui.Create("DPanel", tabs)
    frame.audioTab = tabs:AddSheet("Audio", frame.audio, "icon16/sound.png").Tab
    local list = vgui.Create("DListView", frame.audio)
    frame.list = list
    list:SetMultiSelect(false)
    list:SetDataHeight(20)
    frame.nameColumn = list:AddColumn("Taunts")
    list:AddColumn("Length"):SetFixedWidth(74)
    list:AddColumn("Favorite"):SetFixedWidth(68)
    addFilters(frame)
    local byName, names = {}, {}
    for i, clip in ipairs(clips) do
        local path, tenths = clip.path, clip.tenths
        local fileName = path:match("^prop_hunt/taunts/(.+)$") or path:gsub("^phe_taunts/", "")
        names[i] = fileName
        local name = fileName:sub(1, -5):gsub("_", " ")
        -- Show exact filenames when two clips would otherwise share a label.
        local previous = byName[name:lower()]
        if previous then
            previous:SetColumnText(1, previous.fileName)
            previous:SetSortValue(1, previous.fileName:lower())
        end
        local label = previous and fileName or name
        local row = list:AddLine(label, lengthText(tenths))
        byName[name:lower()] = row
        row.tauntIndex = i
        row.fileName = fileName
        row.searchText = fileName:lower() .. "\n" .. name:lower()
        row:SetSortValue(1, label:lower())
        row:SetSortValue(2, tenths)
        row:SetTooltip(path)
    end
    function list:OnRowSelected(_, row)
        frame.selected = row
        update(frame)
    end
    function list:DoDoubleClick(_, row) play(frame, row) end

    frame.pitch = vgui.Create("DNumSlider", frame.audio)
    frame.pitch:SetText("Pitch")
    frame.pitch:SetDark(true)
    frame.pitch:SetMin(50)
    frame.pitch:SetMax(255)
    frame.pitch:SetDecimals(0)
    frame.pitch:SetDefaultValue(100)
    frame.reset = button(frame.audio, "Reset pitch", "arrow_refresh", function() frame.pitch:SetValue(100) end)
    function frame.audio:PerformLayout(w, h) layoutAudio(frame, w, h) end

    frame.shortcut = vgui.Create("DCheckBoxLabel", frame)
    frame.shortcut:SetConVar("ulx_tauntmenu_c_bind")
    frame.pin = button(frame, "Keep on screen", "application_double", function()
        if keys.Enabled("taunts") then setPinned(frame, true) end
    end)
    frame.status = vgui.Create("DLabel", frame)
    frame.status:SetBright(true)
    frame.play = button(frame, "Play selected", "control_play_blue", function()
        if frame.showAnimation then perform(frame) else play(frame, frame.selected) end
    end)
    frame.cancel = button(frame, "Close", "cross", function() frame:Close() end)
    frame.animation = GAMEMODE:CreateTauntAnimation(tabs, function() update(frame) end)
    frame.animationTab = tabs:AddSheet("Animation", frame.animation, "icon16/user.png").Tab
    function tabs:OnActiveTabChanged(_, new)
        frame.showAnimation = new == frame.animationTab
        if frame.showAnimation then
            if vgui.GetKeyboardFocus() == frame.search then frame.search:KillFocus() end
            frame.animation:RefreshModel(previewModel(frame))
        end
        frame.play:SetText(frame.showAnimation and "Perform animation" or "Play selected")
        update(frame)
    end
    layout(frame)
    -- Consume the full offer above, even if its preferences are still in
    -- flight. A replaced offer, role change or reset cancels the callback.
    GAMEMODE:WhenMenuPreferencesReady(function()
        if not current(frame) or not frame.loading then return end
        frame.loading = nil
        preferences(frame, names)
        filter(frame, true)
        frame:SetVisible(true)
        setPinned(frame, false)
    end)
end

net.Receive("PH_TauntList", function()
    local token, wait, count = net.ReadUInt(16), net.ReadFloat(), net.ReadUInt(10)
    cached = nil
    local clips = {}
    for i = 1, count do
        clips[i] = {path=net.ReadString(), tenths=net.ReadUInt(16)}
    end
    open(token, wait, clips)
end)

net.Receive("PH_TauntReuse", function()
    if not cached or cached.side ~= LocalPlayer():Team() or cached.round ~= GetGlobalInt("RoundNumber", 0) then return end
    open(net.ReadUInt(16), net.ReadFloat(), cached.clips)
end)

net.Receive("PH_TauntWait", function()
    local frame = GAMEMODE.PHTauntMenu
    if not IsValid(frame) or net.ReadUInt(16) ~= frame.token then return end
    frame.readyAt, frame.pendingUntil = CurTime() + net.ReadFloat(), 0
    update(frame)
end)

net.Receive("PH_TauntReset", function()
    local token = net.ReadUInt(16)
    if cached and cached.token == token then cached = nil end
    local frame = GAMEMODE.PHTauntMenu
    if not IsValid(frame) or token ~= frame.token then return end
    frame:Close()
    chat.AddText("Taunt access changed. Reopen the Taunt Menu.")
end)

hook.Add("Think", "PH_TauntKey", function()
    local pressed = keys.Pressed("taunts")
    local frame = GAMEMODE.PHTauntMenu
    if IsValid(frame) then
        if not current(frame) then frame:Close() return end
        if frame.loading then
            if pressed then frame:Close() end
            return
        end
        if frame.sw ~= ScrW() or frame.sh ~= ScrH() then layout(frame) end
        if frame.shortcutName ~= keys.Name("taunts") then updateShortcut(frame) end
        if frame.pinned then
            -- A pinned list sits above other windows. Let F1 own the screen and keyboard.
            local show = not IsValid(GAMEMODE.PHMainMenu)
            if frame:IsVisible() ~= show then frame:SetVisible(show) end
            if not keys.Enabled("taunts") then
                if not show then frame:Close() return end
                setPinned(frame, false)
            end
        end
        if CurTime() >= (frame.nextUpdate or 0) then
            if frame.showAnimation and frame.animation.modelPath ~= previewModel(frame) then
                frame.animation:RefreshModel(previewModel(frame))
            end
            update(frame)
            frame.nextUpdate = CurTime() + 0.1
        end
    end
    if not pressed or (IsValid(frame) and vgui.GetKeyboardFocus() == frame.search) then return end
    if IsValid(frame) then
        if frame.pinned then setPinned(frame, false) else frame:Close() end
    elseif not vgui.CursorVisible() then
        GAMEMODE:RequestTauntMenu()
    end
end)
