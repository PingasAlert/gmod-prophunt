-- Map names, totals and the local player's choice all come from the server.
local T, ui, fontFor = GM.PHText, GM.PHDerma, GM.PHFont
local nextRepair = 0
local function sync()
    nextRepair = RealTime() + 1
    net.Start(util.NetworkStringToID("PH_MapVoteTally") ~= 0 and "PH_MapVoteTally" or "PH_MapVoteSync")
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

local rowHeight = 70
local previewSize = rowHeight - 6

-- Prefer a host's thumbnail, then the map browser's artwork. Source maps
-- can put browser images under maps/ or materials/maps/.
local function localPreview(map)
    for _, stem in ipairs({"prop_hunt/maps/" .. map:lower(), "maps/thumb/" .. map, "maps/" .. map}) do
        for _, ext in ipairs({".png", ".jpg"}) do
            local path = stem .. ext
            if file.Exists("materials/" .. path, "GAME") or file.Exists(path, "GAME") then
                local mat = Material(path, "smooth")
                if mat and not mat:IsError() then return mat end
            end
        end
    end
end

-- A Workshop map can ship just a BSP. Use the mounted addon's search
-- path to identify its maps, never a title or filename similarity match.
local function workshopMaps()
    local sources = {}
    for _, addon in ipairs(engine.GetAddons()) do
        if addon.mounted and addon.title and addon.title ~= "" then
            local id = tostring(addon.wsid or "0")
            if id == "0" and addon.file then
                -- Server downloads can be mounted as floating GMAs.
                id = addon.file:gsub("\\", "/"):match("^cache/workshop/(%d+)%.gma$") or "0"
            end
            if id:match("^[1-9]%d*$") then
                for _, name in ipairs(file.Find("maps/*.bsp", addon.title) or {}) do
                    sources[name:lower()] = id
                end
            end
        end
    end
    return sources
end

local function workshopPreview(frame, map, image, symbol)
    if not (steamworks and steamworks.FileInfo and steamworks.Download and AddonMaterial
        and engine and engine.GetAddons and file.Find) then return end
    local bsp = map .. ".bsp"
    if not file.Exists("maps/" .. bsp, "WORKSHOP") then return end
    if not frame.workshopMaps then
        local ok, sources = pcall(workshopMaps)
        frame.workshopMaps = ok and sources or {}
    end
    local id = frame.workshopMaps[bsp:lower()]
    if not id then return end
    local function current()
        return GAMEMODE.PHMapVote == frame and IsValid(frame) and IsValid(image) and IsValid(symbol)
    end
    -- Keep the map symbol until Steam supplies a usable preview. Never
    -- block voting on a metadata request or fetch the map itself.
    pcall(steamworks.FileInfo, id, function(info)
        if not current() or not info or info.banned or info.disabled then return end
        local preview = tostring(info.previewid or "")
        if not preview:match("^[1-9]%d*$") then return end
        pcall(steamworks.Download, preview, false, function(path)
            if not current() or not path or path == "" then return end
            local ok, mat = pcall(AddonMaterial, path)
            if ok and mat and not mat:IsError() then
                image:SetMaterial(mat)
                symbol:Remove()
            end
        end)
    end)
end

-- Use the same local previews as the New Game browser. Resolve only when
-- building the list so updating the vote totals never reloads an image.
local function mapIcon(row, map)
    local image = vgui.Create("DImage", row)
    image:SetMouseInputEnabled(false)
    image:SetKeepAspect(true)
    image:Dock(LEFT)
    image:DockMargin(6, 3, 0, 3)
    image:SetWide(previewSize)
    local preview = localPreview(map)
    if preview then
        image:SetMaterial(preview)
        return image
    end
    -- The stock placeholder is just stripes. Keep the map symbol at native size.
    local placeholder = Material("maps/thumb/noicon.png", "smooth")
    if placeholder and not placeholder:IsError() then image:SetMaterial(placeholder) end
    local symbol = vgui.Create("DImage", image)
    symbol:SetMouseInputEnabled(false)
    symbol:SetImage("icon16/map.png")
    symbol:SetSize(16, 16)
    local offset = (previewSize-16)/2
    symbol:SetPos(offset, offset)
    workshopPreview(GAMEMODE.PHMapVote, map, image, symbol)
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
    row.name:SetText(map:lower() == game.GetMap():lower() and T("round.replay", map) or map)
    function row:DoClick()
        if not IsValid(frame) or not frame:IsVisible() or frame.winner ~= 0 or frame.choice == index then return end
        local now = RealTime()
        if CurTime() >= frame.deadline or now < (frame.nextCast or 0) then return end
        frame.nextCast = now + 0.25
        ui.Sound("click")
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
    frame.heading:SetSize(w-212, 28)
    frame.clock:SetPos(w-192, 28)
    frame.clock:SetSize(180, 28)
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
    frame.clock:SetText(T(won and "round.changing" or "round.voting_ends", util.ToMinutesSeconds(seconds)))
    frame.heading:SetText(won and T("round.next_map", frame.maps[frame.winner]) or T("round.choose_map"))
    if won then
        frame.status:SetText(T("round.voted"))
    elseif closed then
        frame.status:SetText(T("round.wait_result"))
    elseif frame.choice ~= 0 then
        frame.status:SetText(T("round.vote_recorded"))
    else
        frame.status:SetText(T("round.vote_hint"))
    end
    for index, row in ipairs(frame.rows) do
        local selected = index == frame.choice
        row:SetEnabled(not closed and not selected)
        row.mark:SetText(index == frame.winner and T("round.winner") or selected and T("round.your_vote") or "")
    end
end

local function create(gm, id, maps)
    if IsValid(gm.PHMainMenu) then
        gm.PHMainMenu.skipPicker = true
        ui.CloseQuietly(gm.PHMainMenu)
    end
    if IsValid(gm.PHTeamPicker) then ui.CloseQuietly(gm.PHTeamPicker) end
    if IsValid(gm.PHTauntMenu) then ui.CloseQuietly(gm.PHTauntMenu) end
    if PHDevMenu and IsValid(PHDevMenu.frame) then ui.CloseQuietly(PHDevMenu.frame) end
    gm:ScoreboardHide()

    local frame = vgui.Create("DFrame")
    gm.PHMapVote = frame
    frame.id, frame.maps, frame.rows = id, maps, {}
    frame:SetSkin("Default")
    frame:SetTitle(T("round.map_vote"))
    frame:SetIcon("icon16/map.png")
    frame:SetScreenLock(true)
    frame:SetDeleteOnClose(false)
    frame.btnMinim:SetEnabled(true)
    frame.heading = label(frame, true)
    frame.clock = label(frame, true, 6)
    frame.list = vgui.Create("DScrollPanel", frame)
    for i, map in ipairs(maps) do addMap(frame, i, map) end
    frame.status = label(frame, true)
    frame.status:SetFont("DermaDefault")
    frame.dismiss = vgui.Create("DButton", frame)
    frame.dismiss:SetText(T("round.minimize"))
    frame.dismiss:SetTooltip(T("round.hide_vote"))
    frame.dismiss.DoClick = function() frame:Close() end
    frame.btnMinim.DoClick = frame.dismiss.DoClick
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
    ui.Popup(frame)
    return true
end

local function setCounts(frame, choice, counts)
    frame.choice = choice
    for i, count in ipairs(counts) do
        frame.rows[i].count:SetText(T(count == 1 and "round.vote" or "round.votes", count))
    end
end

-- Each tally replaces every count. A missed update never shifts later totals.
net.Receive("PH_MapVoteTally", function(bits)
    if bits < 48 then return end
    local id, choice, size = net.ReadUInt(32), net.ReadUInt(8), net.ReadUInt(8)
    if id == 0 or size < 1 or size > 12 or choice > size or bits ~= 48 + 16 * size then return end
    local frame = GAMEMODE.PHMapVote
    if not IsValid(frame) then
        if GetGlobalBool("InGamemodeVote", false) and RealTime() >= nextRepair then sync() end
        return
    end
    if frame.id ~= id or frame.winner ~= 0 or #frame.maps ~= size then return end
    local counts = {}
    for i = 1, size do counts[i] = net.ReadUInt(16) end
    setCounts(frame, choice, counts)
    update(frame)
end)

net.Receive("PH_MapVoteState", function()
    local id, deadline = net.ReadUInt(32), net.ReadFloat()
    local choice, winner, size = net.ReadUInt(8), net.ReadUInt(8), net.ReadUInt(8)
    if size < 1 or size > 12 or choice > size or winner > size then return end
    local maps, counts = {}, {}
    for i = 1, size do
        maps[i], counts[i] = net.ReadString(), net.ReadUInt(16)
        if #maps[i] > 63 or not maps[i]:match("^[%w_%-]+$") then return end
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
    frame.deadline, frame.winner = deadline, winner
    setCounts(frame, choice, counts)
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
    local reopen = key and T("round.reopen_vote", key:upper()) or T("round.reopen_command")
    local title = frame.winner ~= 0 and T("round.next_map", frame.maps[frame.winner]) or T("round.map_vote")
    local hint = title .. "   " .. util.ToMinutesSeconds(remaining(frame)) .. "   " .. reopen
    draw.SimpleTextOutlined(hint, fontFor("DermaDefaultBold"), ScrW()/2, 32, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
end)
