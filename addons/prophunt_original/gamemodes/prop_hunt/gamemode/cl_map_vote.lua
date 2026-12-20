-- Map names, totals and the local player's choice all come from the server.
local function sync()
    net.Start("PH_MapVoteSync")
    net.SendToServer()
end

hook.Add("InitPostEntity", "PH_MapVote", sync)
hook.Add("OnReloaded", "PH_MapVote", function()
    if GetGlobalBool("InGamemodeVote", false) then sync() end
end)

local function label(parent, bright, align)
    local text = vgui.Create("DLabel", parent)
    text:SetMouseInputEnabled(false)
    text:SetFont("DermaDefaultBold")
    text:SetContentAlignment(align or 4)
    if bright then text:SetBright(true) else text:SetDark(true) end
    return text
end

local rowHeight = 54

-- Use the same local previews as the New Game browser. Resolve only when
-- building the list so updating the vote totals never reloads an image.
local function mapIcon(row, map)
    local image = vgui.Create("DImage", row)
    image:SetMouseInputEnabled(false)
    image:SetKeepAspect(true)
    image:Dock(LEFT)
    image:DockMargin(6, 3, 0, 3)
    image:SetWide(rowHeight-6)
    for _, path in ipairs({"maps/thumb/" .. map .. ".png", "maps/" .. map .. ".png"}) do
        if file.Exists(path, "GAME") then
            local mat = Material(path, "smooth")
            if mat and not mat:IsError() then
                image:SetMaterial(mat)
                return image
            end
        end
    end
    -- The stock placeholder is just stripes. Keep the map symbol at native size.
    local placeholder = Material("maps/thumb/noicon.png", "smooth")
    if placeholder and not placeholder:IsError() then image:SetMaterial(placeholder) end
    local symbol = vgui.Create("DImage", image)
    symbol:SetMouseInputEnabled(false)
    symbol:SetImage("icon16/map.png")
    symbol:SetSize(16, 16)
    symbol:SetPos(16, 16)
    return image
end

local function addMap(frame, index, map)
    local row = vgui.Create("DButton", frame.list)
    frame.rows[index] = row
    row:SetZPos(index)
    row:Dock(TOP)
    row:DockMargin(0, 0, 0, 2)
    row:SetTall(rowHeight)
    row:SetText("")
    row.icon = mapIcon(row, map)
    -- Short names already fit. Avoid obscuring the winner with a second name.
    if #map > 32 then row:SetTooltip(map) end
    row.count = label(row, false, 6)
    row.count:Dock(RIGHT)
    row.count:DockMargin(0, 0, 12, 0)
    row.count:SetWide(84)
    row.count:SetFont("DermaDefault")
    row.mark = label(row, false, 6)
    row.mark:Dock(RIGHT)
    row.mark:SetWide(88)
    row.name = label(row, false)
    row.name:Dock(FILL)
    row.name:DockMargin(12, 0, 8, 0)
    row.name:SetText(map:lower() == game.GetMap():lower() and map .. "   (Replay)" or map)
    function row:DoClick()
        if not IsValid(frame) or not frame:IsVisible() or frame.winner ~= 0 or frame.choice == index then return end
        local now = RealTime()
        if CurTime() >= frame.deadline or now < (frame.nextCast or 0) then return end
        frame.nextCast = now + 0.25
        net.Start("PH_MapVoteCast")
        net.WriteUInt(frame.id, 32)
        net.WriteUInt(index, 8)
        net.SendToServer()
    end
end

local function layout(frame)
    local sw, sh = ScrW(), ScrH()
    frame.screenW, frame.screenH = sw, sh
    local w = math.min(640, sw-24)
    local visible = math.min(#frame.rows, math.max(1, math.floor((sh-200)/(rowHeight+2))))
    local h = 100 + (rowHeight+2)*visible
    frame:SetSize(w, h)
    frame:SetPos(math.floor((sw-w)/2), math.min(math.floor((sh-h)/2), sh-h-88))
    frame.heading:SetPos(12, 28)
    frame.heading:SetSize(w-176, 28)
    frame.clock:SetPos(w-156, 28)
    frame.clock:SetSize(144, 28)
    frame.list:SetPos(8, 58)
    frame.list:SetSize(w-16, h-100)
    frame.status:SetPos(12, h-36)
    frame.status:SetSize(w-116, 28)
    frame.dismiss:SetPos(w-96, h-36)
    frame.dismiss:SetSize(88, 28)
end

local function remaining(frame)
    return math.max(0, math.ceil(frame.deadline - CurTime()))
end

local function update(frame)
    local seconds = remaining(frame)
    local won = frame.winner ~= 0
    local closed = won or seconds == 0
    frame.seconds = seconds
    frame.clock:SetText((won and "Changing in " or "Voting ends in ") .. util.ToMinutesSeconds(seconds))
    frame.heading:SetText(won and "Next map: " .. frame.maps[frame.winner] or "Choose the next map")
    if won then
        frame.status:SetText("Voting has ended.")
    elseif closed then
        frame.status:SetText("Waiting for the result...")
    elseif frame.choice ~= 0 then
        frame.status:SetText("Vote recorded. Click another map to change your vote.")
    else
        frame.status:SetText("Click a map to vote. You can change your vote until time runs out.")
    end
    for index, row in ipairs(frame.rows) do
        local selected = index == frame.choice
        row:SetEnabled(not closed and not selected)
        row.mark:SetText(index == frame.winner and "Winner" or selected and "Your vote" or "")
    end
end

local function create(gm, id, maps)
    if IsValid(gm.PHMainMenu) then
        gm.PHMainMenu.skipPicker = true
        gm.PHMainMenu:Close()
    end
    if IsValid(gm.PHTeamPicker) then gm.PHTeamPicker:Close() end
    if IsValid(gm.PHTauntMenu) then gm.PHTauntMenu:Close() end
    if PHDevMenu and IsValid(PHDevMenu.frame) then PHDevMenu.frame:Close() end
    gm:ScoreboardHide()

    local frame = vgui.Create("DFrame")
    gm.PHMapVote = frame
    frame.id, frame.maps, frame.rows = id, maps, {}
    frame:SetSkin("Default")
    frame:SetTitle("Map Vote")
    frame:SetIcon("icon16/map.png")
    frame:SetScreenLock(true)
    frame:SetDeleteOnClose(false)
    frame.heading = label(frame, true)
    frame.clock = label(frame, true, 6)
    frame.list = vgui.Create("DScrollPanel", frame)
    for i, map in ipairs(maps) do addMap(frame, i, map) end
    frame.status = label(frame, true)
    frame.status:SetFont("DermaDefault")
    frame.dismiss = vgui.Create("DButton", frame)
    frame.dismiss:SetText("Close")
    frame.dismiss.DoClick = function() frame:Close() end
    local baseThink = frame.Think
    function frame:Think()
        baseThink(self)
        if self.screenW ~= ScrW() or self.screenH ~= ScrH() then layout(self) end
        if self.seconds ~= remaining(self) then update(self) end
    end
    return frame
end

function GM:ShowMapVote()
    local frame = self.PHMapVote
    if not IsValid(frame) then
        if GetGlobalBool("InGamemodeVote", false) then sync() end
        return false
    end
    if frame.screenW ~= ScrW() or frame.screenH ~= ScrH() then layout(frame) end
    update(frame)
    frame:SetVisible(true)
    frame:MakePopup()
    return true
end

net.Receive("PH_MapVoteState", function()
    local id, deadline = net.ReadUInt(32), net.ReadFloat()
    local choice, winner, size = net.ReadUInt(8), net.ReadUInt(8), net.ReadUInt(8)
    if size < 1 or size > 12 or choice > size or winner > size then return end
    local maps, counts = {}, {}
    for i = 1, size do
        maps[i], counts[i] = net.ReadString(), net.ReadUInt(16)
    end

    -- A ballot has a fixed order. Keep the same rows, scroll and focus on tally changes.
    local gm = GAMEMODE
    local frame = gm.PHMapVote
    local fresh = not IsValid(frame) or frame.id ~= id
    if fresh then
        if IsValid(frame) then frame:Remove() end
        frame = create(gm, id, maps)
    else
        if #frame.maps ~= size or (frame.winner ~= 0 and winner ~= frame.winner) then return end
        for i, name in ipairs(maps) do
            if frame.maps[i] ~= name then return end
        end
    end
    local reveal = fresh or (frame.winner == 0 and winner ~= 0)
    frame.deadline, frame.choice, frame.winner = deadline, choice, winner
    for i, count in ipairs(counts) do
        frame.rows[i].count:SetText(count .. (count == 1 and " vote" or " votes"))
    end
    if reveal then
        gm:ShowMapVote()
        if winner ~= 0 then frame.list:ScrollToChild(frame.rows[winner]) end
    else
        update(frame)
    end
end)

hook.Add("HUDPaint", "PH_MapVote", function()
    local frame = GAMEMODE.PHMapVote
    if not IsValid(frame) or frame:IsVisible() then return end
    local key = input.LookupBinding("gm_showhelp")
    local reopen = key and "Press " .. key:upper() or "Run gm_showhelp"
    local title = frame.winner ~= 0 and "Next map: " .. frame.maps[frame.winner] or "Map vote"
    local hint = title .. "   " .. util.ToMinutesSeconds(remaining(frame)) .. "   " .. reopen .. " to reopen"
    draw.SimpleTextOutlined(hint, "DermaDefaultBold", ScrW()/2, 32, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
end)
