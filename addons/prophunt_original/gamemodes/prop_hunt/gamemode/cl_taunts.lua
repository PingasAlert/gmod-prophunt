-- Manual controls from the custom ULX Taunt Menu, using stock Derma.
local shortcut = CreateClientConVar("ulx_tauntmenu_c_bind", "1", true, false, "Open the Taunt Menu with C")
local nextOpen = 0

local function eligible(pl)
    if not IsValid(pl) or not pl:Alive() or pl:IsObserver() then return false end
    return (pl:Team() == TEAM_PROPS or pl:Team() == TEAM_HUNTERS) and GetGlobalBool("InRound", false)
end

local function current(frame)
    local pl = LocalPlayer()
    return eligible(pl) and pl:Team() == frame.side and GetGlobalInt("RoundNumber", 0) == frame.round
end

local function lengthText(tenths)
    if tenths <= 0 then return "--" end
    if tenths < 10 then return ("%.1fs"):format(tenths / 10) end
    local seconds = math.floor(tenths / 10 + 0.5)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function setPinned(frame, pinned)
    frame.pinned = pinned
    frame:SetMouseInputEnabled(not pinned)
    frame:SetKeyboardInputEnabled(not pinned)
    frame:SetZPos(pinned and 32767 or 0)
    frame:SetTitle(pinned and "Taunt Menu  -  Press C to return" or "Taunt Menu")
    if not pinned then frame:MakePopup() end
end

local function update(frame)
    local remaining = math.ceil(frame.readyAt - CurTime())
    local ready = remaining <= 0 and CurTime() >= frame.pendingUntil
    local selected = IsValid(frame.selected)
    frame.play:SetEnabled(selected and ready)
    frame.pin:SetEnabled(shortcut:GetBool())
    local status
    if frame.empty then
        status = "No taunts installed on this server."
    elseif remaining > 0 then
        status = "Next taunt in " .. remaining .. "s"
    elseif not ready then
        status = "Playing..."
    elseif selected then
        status = "Ready to play"
    else
        status = "Select a taunt or double-click to play."
    end
    frame.status:SetText(status)
end

local function play(frame, row)
    if not current(frame) then frame:Close() return end
    if not IsValid(row) or CurTime() < frame.readyAt or CurTime() < frame.pendingUntil then return end
    frame.selected = row
    frame.pendingUntil = CurTime() + 1
    net.Start("PH_TauntPlay")
    net.WriteUInt(frame.token, 16)
    net.WriteUInt(row.tauntIndex, 10)
    net.WriteUInt(math.Clamp(math.floor(frame.pitch:GetValue() + 0.5), 50, 255), 8)
    net.SendToServer()
    update(frame)
end

local function button(frame, title, icon, action)
    local b = vgui.Create("DButton", frame)
    b:SetText(title)
    b:SetIcon("icon16/" .. icon .. ".png")
    b.DoClick = action
    return b
end

local function place(p, x, y, w, h)
    p:SetPos(x, y)
    p:SetSize(w, h)
end

local function layout(frame)
    frame.sw, frame.sh = ScrW(), ScrH()
    local w, h = math.min(580, frame.sw - 16), math.min(502, frame.sh - 144)
    frame:SetSize(w, h)
    frame:Center()
    place(frame.list, 8, 32, w-16, h-148)
    place(frame.pitch, 12, h-110, w-130, 28)
    place(frame.reset, w-110, h-109, 102, 25)
    place(frame.shortcut, 12, h-76, w-184, 24)
    place(frame.pin, w-154, h-76, 146, 26)
    place(frame.status, 12, h-37, w-260, 28)
    place(frame.play, w-240, h-37, 142, 28)
    place(frame.cancel, w-92, h-37, 84, 28)
end

local function open(token, wait, count)
    if not eligible(LocalPlayer()) then return end
    if IsValid(GAMEMODE.PHTauntMenu) then GAMEMODE.PHTauntMenu:Close() end
    local frame = vgui.Create("DFrame")
    GAMEMODE.PHTauntMenu = frame
    frame.side, frame.round = LocalPlayer():Team(), GetGlobalInt("RoundNumber", 0)
    frame.token, frame.readyAt, frame.pendingUntil = token, CurTime() + wait, 0
    frame.empty = count == 0
    frame:SetSkin("Default")
    frame:SetScreenLock(true)
    frame:SetIcon("icon16/sound.png")
    function frame:OnClose()
        if GAMEMODE.PHTauntMenu == self then GAMEMODE.PHTauntMenu = nil end
    end

    local list = vgui.Create("DListView", frame)
    frame.list = list
    list:SetMultiSelect(false)
    list:AddColumn("Taunts (" .. count .. ")")
    list:AddColumn("Length"):SetFixedWidth(74)
    for i = 1, count do
        local path, tenths = net.ReadString(), net.ReadUInt(16)
        local name = path:gsub("^phe_taunts/", ""):sub(1, -5):gsub("_", " ")
        local row = list:AddLine(name, lengthText(tenths))
        row.tauntIndex = i
        row:SetSortValue(1, name:lower())
        row:SetSortValue(2, tenths)
        if #name > 55 then row:SetTooltip(path) end
    end
    function list:OnRowSelected(_, row)
        frame.selected = row
        update(frame)
    end
    function list:DoDoubleClick(_, row) play(frame, row) end

    frame.pitch = vgui.Create("DNumSlider", frame)
    frame.pitch:SetText("Pitch")
    frame.pitch:SetMin(50)
    frame.pitch:SetMax(255)
    frame.pitch:SetDecimals(0)
    frame.pitch:SetDefaultValue(100)
    frame.pitch:SetValue(100)
    frame.reset = button(frame, "Reset pitch", "arrow_refresh", function() frame.pitch:SetValue(100) end)

    frame.shortcut = vgui.Create("DCheckBoxLabel", frame)
    frame.shortcut:SetText("Open this menu with C")
    frame.shortcut:SetConVar("ulx_tauntmenu_c_bind")
    frame.pin = button(frame, "Keep on screen", "application_double", function()
        if shortcut:GetBool() then setPinned(frame, true) end
    end)
    frame.pin:SetTooltip("Return to play with the list visible. Press C to use it again.")
    frame.status = vgui.Create("DLabel", frame)
    frame.status:SetBright(true)
    frame.play = button(frame, "Play selected", "control_play_blue", function() play(frame, frame.selected) end)
    frame.cancel = button(frame, "Close", "cross", function() frame:Close() end)
    layout(frame)
    update(frame)
    setPinned(frame, false)
end

net.Receive("PH_TauntList", function()
    local token, wait, count = net.ReadUInt(16), net.ReadFloat(), net.ReadUInt(10)
    open(token, wait, count)
end)

net.Receive("PH_TauntWait", function()
    local frame = GAMEMODE.PHTauntMenu
    if not IsValid(frame) or net.ReadUInt(16) ~= frame.token then return end
    frame.readyAt, frame.pendingUntil = CurTime() + net.ReadFloat(), 0
    update(frame)
end)

local wasDown = false
hook.Add("Think", "PH_TauntKey", function()
    local down = input.IsKeyDown(KEY_C)
    local pressed = down and not wasDown
    wasDown = down
    local frame = GAMEMODE.PHTauntMenu
    if IsValid(frame) then
        if not current(frame) then frame:Close() return end
        if frame.sw ~= ScrW() or frame.sh ~= ScrH() then layout(frame) end
        if frame.pinned and not shortcut:GetBool() then setPinned(frame, false) end
        if CurTime() >= (frame.nextUpdate or 0) then
            update(frame)
            frame.nextUpdate = CurTime() + 0.1
        end
    end
    if not pressed or not shortcut:GetBool() or gui.IsGameUIVisible() or gui.IsConsoleVisible() then return end
    if chat.IsOpen and chat.IsOpen() then return end
    local focus = vgui.GetKeyboardFocus()
    if IsValid(focus) then
        local class = focus:GetClassName()
        if class == "TextEntry" or class == "DTextEntry" then return end
    end
    if IsValid(frame) then
        if frame.pinned then setPinned(frame, false) else frame:Close() end
    elseif eligible(LocalPlayer()) and not vgui.CursorVisible() and CurTime() >= nextOpen then
        nextOpen = CurTime() + 0.6
        net.Start("PH_TauntOpen")
        net.SendToServer()
    end
end)
