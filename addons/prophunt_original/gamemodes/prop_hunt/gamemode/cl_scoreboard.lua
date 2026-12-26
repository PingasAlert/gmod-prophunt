-- The Fretta HUD watches g_ScoreBoard. Keep TAB read-only so the player can
-- still move and the native HUD and original round bar remain visible.
local keys = GM.PHKeys

-- These panels are placed manually. Keep polling live scores, but don't
-- invalidate Derma layout on every quarter-second refresh.
local function place(panel, x, y, w, h)
    if panel.phX ~= x or panel.phY ~= y then
        panel.phX, panel.phY = x, y
        panel:SetPos(x, y)
    end
    if panel.phW ~= w or panel.phH ~= h then
        panel.phW, panel.phH = w, h
        panel:SetSize(w, h)
    end
end

local function setText(panel, value)
    if panel.phValue == value then return end
    panel.phValue = value
    panel:SetText(tostring(value))
end

local function label(parent, text, align, font)
    local control = vgui.Create("DLabel", parent)
    control:SetDark(true)
    control:SetFont(font or "DermaDefault")
    control:SetContentAlignment(align or 4)
    control:SetText(text)
    return control
end

local function icon(parent, name)
    local image = vgui.Create("DImage", parent)
    image:SetImage("icon16/" .. name .. ".png")
    return image
end

local function playerOrder(a, b)
    if a:Frags() ~= b:Frags() then return a:Frags() > b:Frags() end
    if a:Deaths() ~= b:Deaths() then return a:Deaths() < b:Deaths() end
    if a:Name() ~= b:Name() then return a:Name() < b:Name() end
    return a:EntIndex() < b:EntIndex()
end

local function teamTint(id, amount)
    local c = team.GetColor(id)
    return Color(255-(255-c.r)*amount, 255-(255-c.g)*amount, 255-(255-c.b)*amount)
end

local function newRow(parent, heading)
    local row = vgui.Create(heading and "Panel" or "DPanel", parent)
    local font = heading and "DermaDefaultBold" or "DermaDefault"
    row.name = label(row, "Name", 4, font)
    row.kills = label(row, "Kills", 5, font)
    row.deaths = label(row, "Deaths", 5, font)
    row.ping = label(row, "Ping", 5, font)
    if not heading then
        row.avatar = vgui.Create("AvatarImage", row)
        row.bot = icon(row, "controller")
        row.badge = vgui.Create("DImage", row)
        row.vote = icon(row, "tick")
    end
    return row
end

-- Both headings and values use the same positions. Reserve space for the
-- numbers from the right so the name gets all remaining width.
local function layoutRow(row, y, w, h, board, pl)
    place(row, 0, y, w, h)
    local avatar = board.avatarSize
    local left = avatar + 12
    local stat = board.compact and 36 or 56
    local deaths = board.compact and 42 or 66
    local first = w - 2*stat - deaths - 4
    place(row.kills, first, 0, stat, h)
    place(row.deaths, first+stat, 0, deaths, h)
    place(row.ping, first+stat+deaths, 0, stat, h)
    if pl then
        local vote = pl:GetNWBool("WantsVote", false)
        row.vote:SetVisible(vote)
        place(row.vote, first-17, (h-16)/2, 16, 16)
        if vote then first = first-18 end
        place(row.avatar, 6, (h-avatar)/2, avatar, avatar)
        place(row.bot, 6+(avatar-16)/2, (h-16)/2, 16, 16)
        local bot = pl:IsBot()
        if row.player ~= pl then
            row.player = pl
            row.bot:SetVisible(bot)
            row.avatar:SetVisible(not bot)
            if not bot then row.avatar:SetPlayer(pl, 32) end
        end
        -- Players can change badges while TAB is open. Reuse the row's image
        -- across refreshes and leave the full name column free when unequipped.
        local shop = GAMEMODE.PHShop
        local badge = shop and not bot and shop.badges[pl:GetNWInt("PH_ShopBadge", 0)]
        row.badge:SetVisible(not not badge)
        if badge then
            if row.badgeIcon ~= badge.icon then
                row.badge:SetImage(badge.icon)
                row.badgeIcon = badge.icon
            end
            place(row.badge, left-2, (h-16)/2, 16, 16)
            left = left+18
        end
        local alive = pl:Alive()
        if row.phAlive ~= alive then
            row.phAlive = alive
            row:SetAlpha(alive and 255 or 165)
        end
        setText(row.name, pl:Name())
        setText(row.kills, pl:Frags())
        setText(row.deaths, pl:Deaths())
        setText(row.ping, pl:Ping())
    end
    place(row.name, left, 0, first-left-4, h)
end

local function newTeam(parent, id)
    local side = vgui.Create("Panel", parent)
    side.id = id
    side.header = vgui.Create("DPanel", side)
    side.header:SetBackgroundColor(teamTint(id, 0.78))
    side.title = label(side.header, "", 4, "DermaDefaultBold")
    side.score = label(side.header, "", 6, "DermaDefaultBold")
    side.columns = newRow(side, true)
    side.empty = label(side, "No players", 5)
    side.highlight = teamTint(id, 0.22)
    side.rows = {}
    return side
end

local function updateTeam(side, x, w, players, board)
    local count = #players
    local header = board.compact and 26 or 30
    local top = header + 22
    local h = board.rowHeight
    place(side, x, board.banner, w, top + board.lines*h)
    place(side.header, 0, 0, w, header)
    local title = team.GetName(side.id) .. " (" .. count .. (count == 1 and " Player)" or " Players)")
    setText(side.title, title)
    setText(side.score, "Score  " .. team.GetScore(side.id))
    place(side.title, 10, 0, w-100, header)
    place(side.score, w-90, 0, 80, header)
    layoutRow(side.columns, header, w, 22, board)
    side.empty:SetVisible(count == 0)
    place(side.empty, 0, top, w, h)

    table.sort(players, playerOrder)
    local page = math.min(board.page, math.ceil(count / board.lines))
    local offset = (math.max(1, page)-1) * board.lines
    local shown = math.min(count-offset, board.lines)
    for i = 1, shown do
        local pl = players[offset+i]
        local row = side.rows[i] or newRow(side, false)
        side.rows[i] = row
        row:SetVisible(true)
        local highlight = pl == LocalPlayer()
        if row.phHighlight ~= highlight then
            row.phHighlight = highlight
            row:SetPaintBackground(highlight or i%2 == 1)
            row:SetBackgroundColor(highlight and side.highlight or color_white)
        end
        layoutRow(row, top+(i-1)*h, w, h, board, pl)
    end
    for i = shown+1, #side.rows do side.rows[i]:SetVisible(false) end
end

-- Pack the non-playing groups into one line per group. Long lists follow
-- the same page keys as the playing teams.
local function groupPages(id, width)
    local players = team.GetPlayers(id)
    if #players == 0 then return {} end
    surface.SetFont("DermaDefault")
    local prefix = team.GetName(id) .. "   "
    local pages, names = {}, ""
    for _, pl in ipairs(players) do
        local text = names == "" and pl:Name() or names .. ", " .. pl:Name()
        if names ~= "" and surface.GetTextSize(prefix .. text) > width then
            pages[#pages+1] = prefix .. names
            text = pl:Name()
        end
        names = text
    end
    pages[#pages+1] = prefix .. names
    return pages
end

local function refresh(board)
    local sw, sh = ScrW(), ScrH()
    board.screenW, board.screenH = sw, sh
    local w = math.min(1024, sw-16)
    local top, pad = sh < 600 and 12 or 25, 8
    local half = math.floor((w-3*pad)/2)
    local compact = half < 400 or sh < 600
    if board.compact ~= compact then
        board.host:SetFont(compact and "DermaDefaultBold" or "DermaLarge")
    end
    board.compact = compact
    board.banner = compact and 46 or 64

    local hunters = team.GetPlayers(TEAM_HUNTERS)
    local props = team.GetPlayers(TEAM_PROPS)
    local longest = math.max(1, #hunters, #props)
    local fixed = board.banner + (compact and 48 or 52) + pad
    local pages = 1
    for _, group in ipairs(board.groups) do
        group.pages = groupPages(group.id, w-4*pad)
        group:SetVisible(#group.pages > 0)
        if #group.pages > 0 then fixed = fixed + 24 end
        pages = math.max(pages, #group.pages)
    end

    -- Keep the default chat area and Fretta's bottom HUD clear. Fit eight
    -- per side on a 16-slot server before resorting to another page.
    local available = math.min(sh-96, math.floor(sh*0.60)) - top - fixed
    local perRow = math.floor(available / math.min(longest, 8) / 2)*2
    board.rowHeight = math.Clamp(perRow, 20, compact and 28 or 38)
    board.avatarSize = board.rowHeight >= 36 and 32 or (board.rowHeight >= 28 and 24 or 16)
    local paginate = longest*board.rowHeight > available or pages > 1
    if paginate then
        fixed = fixed + 24
        available = available - 24
    end
    board.lines = math.Clamp(math.floor(available/board.rowHeight), 1, longest)
    pages = math.max(pages, math.ceil(longest/board.lines))
    board.page = math.Clamp(board.page, 1, pages)
    local height = fixed + board.lines*board.rowHeight
    place(board, math.floor((sw-w)/2), top, w, height)

    setText(board.host, GetHostName())
    place(board.host, 14, 4, w-28, board.banner-25)
    place(board.mode, 14, board.banner-23, half, 16)
    local mapWidth = math.min(half-20, board.mapTextWidth)
    place(board.map, w-mapWidth-14, board.banner-23, mapWidth, 16)
    place(board.mapIcon, w-mapWidth-35, board.banner-23, 16, 16)
    updateTeam(board.hunters, pad, half, hunters, board)
    updateTeam(board.props, w-half-pad, half, props, board)

    local y = height-pad-(paginate and 24 or 0)
    for _, group in ipairs(board.groups) do
        if #group.pages > 0 then
            y = y-24
            setText(group, group.pages[math.min(board.page, #group.pages)])
            place(group, 2*pad, y, w-4*pad, 24)
        end
    end
    board.paging:SetVisible(paginate)
    if paginate then
        setText(board.paging, keys.Label("previous") .. "     " .. board.page .. " / " .. pages
            .. "     " .. keys.Label("next"))
        place(board.paging, pad, height-pad-24, w-2*pad, 24)
    end
    board.nextUpdate = RealTime()+0.25
end

local function think(board)
    if not board:IsVisible() then return end
    local old = board.page
    if keys.Pressed("previous") then board.page = board.page-1 end
    if keys.Pressed("next") then board.page = board.page+1 end
    if old ~= board.page or board.screenW ~= ScrW() or board.screenH ~= ScrH()
        or RealTime() >= board.nextUpdate then
        refresh(board)
    end
end

function GM:GetScoreboard()
    if IsValid(g_ScoreBoard) then
        if g_ScoreBoard.Think == think then return g_ScoreBoard end
        g_ScoreBoard:Remove()
    end
    local board = vgui.Create("DPanel")
    g_ScoreBoard = board
    board:SetSkin("Default")
    board:ParentToHUD()
    board:SetMouseInputEnabled(false)
    board:SetKeyboardInputEnabled(false)
    board.host = label(board, "")
    board.mode = label(board, GAMEMODE.Name)
    board.map = label(board, game.GetMap(), 6)
    board.map:SizeToContents()
    board.mapTextWidth = board.map:GetWide()
    board.mapIcon = icon(board, "map")
    board.hunters = newTeam(board, TEAM_HUNTERS)
    board.props = newTeam(board, TEAM_PROPS)
    board.groups = {}
    for _, id in ipairs({TEAM_CONNECTING, TEAM_UNASSIGNED, TEAM_SPECTATOR}) do
        local group = label(board, "")
        group.id = id
        board.groups[#board.groups+1] = group
    end
    board.paging = label(board, "", 5, "DermaDefaultBold")
    board.Think = think
    board:SetVisible(false)
    return board
end

function GM:ScoreboardShow()
    if GetGlobalBool("InGamemodeVote", false) then return end
    local board = self:GetScoreboard()
    -- Opening TAB with a paging key already held should still show page one.
    keys.Sync("previous")
    keys.Sync("next")
    board.page = 1
    refresh(board)
    board:SetVisible(true)
end

function GM:ScoreboardHide()
    if IsValid(g_ScoreBoard) then g_ScoreBoard:SetVisible(false) end
end
