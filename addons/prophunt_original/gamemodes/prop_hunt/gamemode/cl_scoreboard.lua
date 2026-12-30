-- TAB stays a passive HUD panel until a click requests player controls.
local keys, ui = GM.PHKeys, GM.PHDerma
local T, teamName, fontFor = GM.PHText, GM.PHTeamName, GM.PHFont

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
    control:SetFont(fontFor(font or "DermaDefault"))
    control:SetContentAlignment(align or 4)
    control:SetText(text)
    return control
end

local function icon(parent, name)
    local image = vgui.Create("DImage", parent)
    image:SetImage("icon16/" .. name .. ".png")
    return image
end

local function human(pl)
    return IsValid(pl) and not pl:IsBot()
end

-- Keep the selected player independent of the row. A point or a disconnect
-- can reorder the board between pressing and releasing the mouse.
local function updateCard(card, pl)
    card:SetVisible(human(pl))
    if not human(pl) then return end
    if card.player ~= pl then
        card.player = pl
        card.avatar:SetPlayer(pl, 184)
        card.mute:SetVisible(pl ~= LocalPlayer())
    end
    setText(card.name, pl:Name())
    if pl ~= LocalPlayer() then
        local muted = pl:IsMuted()
        if card.muted ~= muted then
            card.muted = muted
            card.mute:SetImage(muted and "icon16/sound_mute.png" or "icon16/sound.png")
            setText(card.mute, T(muted and "round.unmute" or "round.mute"))
        end
    end
end

local function newCard(parent)
    local card = vgui.Create("DPanel", parent)
    card:SetVisible(false)
    card.avatar = vgui.Create("AvatarImage", card)
    place(card.avatar, 6, 6, 72, 72)
    card.name = label(card, "", 4, "DermaDefaultBold")
    place(card.name, 88, 8, 242, 28)
    card.profile = vgui.Create("DButton", card)
    card.profile:SetImage("icon16/user.png")
    card.profile:SetText(T("round.profile"))
    place(card.profile, 88, 44, 118, 28)
    card.profile.DoClick = function()
        if not human(card.player) then return end
        ui.Sound("click")
        card.player:ShowProfile()
    end
    card.mute = vgui.Create("DButton", card)
    place(card.mute, 212, 44, 118, 28)
    card.mute.DoClick = function()
        local pl = card.player
        if not human(pl) or pl == LocalPlayer() then return end
        ui.Sound("click")
        pl:SetMuted(not pl:IsMuted())
        updateCard(card, pl)
    end
    GAMEMODE.PHApplyFonts(card)
    return card
end

local function highlight(button, w, h)
    if not button:IsHovered() then return end
    surface.SetDrawColor(40, 110, 180, 45)
    surface.DrawRect(0, 0, w, h)
end

local function playerButton(board, pl, x, y, w, h)
    local controls = board.controls
    if not controls or not human(pl) or w <= 0 then return end
    local button = controls.buttons[pl]
    if not button then
        button = vgui.Create("DButton", controls)
        controls.buttons[pl] = button
        button:SetText("")
        button.Paint = highlight
        button.DoClick = function()
            if not human(pl) then return end
            ui.Sound("click")
            updateCard(controls.card, pl)
        end
    end
    button.revision = controls.revision
    place(button, board.phX+x, board.phY+y, w, h)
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
    row.name = label(row, heading and T("round.name") or "", 4, font)
    row.kills = label(row, heading and T("round.kills") or "", 5, font)
    row.deaths = label(row, heading and T("round.deaths") or "", 5, font)
    row.ping = label(row, heading and T("round.ping") or "", 5, font)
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
    local kills, deaths, ping = board.killsWidth, board.deathsWidth, board.pingWidth
    local first = w - kills - deaths - ping - 4
    place(row.kills, first, 0, kills, h)
    place(row.deaths, first+kills, 0, deaths, h)
    place(row.ping, first+kills+deaths, 0, ping, h)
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
    side.empty = label(side, T("round.empty"), 5)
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
    local title = T(count == 1 and "round.player" or "round.players", teamName(side.id), count)
    setText(side.title, title)
    setText(side.score, T("round.score", team.GetScore(side.id)))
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
        playerButton(board, pl, x, board.banner+row.phY, w, h)
    end
    for i = shown+1, #side.rows do side.rows[i]:SetVisible(false) end
end

-- Pack the non-playing groups into one line per group. Long lists follow
-- the same page keys as the playing teams.
local function groupPages(id, width, interactive)
    local players = team.GetPlayers(id)
    if #players == 0 then return {} end
    surface.SetFont(fontFor("DermaDefault"))
    local title = id == TEAM_CONNECTING and T("round.connecting")
        or id == TEAM_UNASSIGNED and T("round.unassigned") or teamName(id)
    local prefix = title .. "   "
    local page = {text = prefix}
    local pages = {page}
    for _, pl in ipairs(players) do
        local name = pl:Name()
        local left = page.text == prefix and prefix or page.text .. ", "
        if left ~= prefix and surface.GetTextSize(left .. name) > width then
            page, left = {}, prefix
            pages[#pages+1] = page
        end
        page.text = left .. name
        if interactive then
            local x = surface.GetTextSize(left)
            page[#page+1] = {player=pl, x=x, w=math.min(width-x, (surface.GetTextSize(name)))}
        end
    end
    return pages
end

local function refresh(board)
    local sw, sh = ScrW(), ScrH()
    local controls = board.controls
    board.screenW, board.screenH = sw, sh
    local w = math.min(1024, sw-16)
    local top, pad = sh < 600 and 12 or 25, 8
    local half = math.floor((w-3*pad)/2)
    local compact = half < 400 or sh < 600
    if board.compact ~= compact then
        board.host:SetFont(fontFor(compact and "DermaDefaultBold" or "DermaLarge"))
        -- Measure localized headings once per layout, not once per player.
        surface.SetFont(fontFor("DermaDefaultBold"))
        board.killsWidth = math.max(compact and 36 or 56, surface.GetTextSize(T("round.kills")) + 1)
        board.deathsWidth = math.max(compact and 42 or 66, surface.GetTextSize(T("round.deaths")) + 1)
        board.pingWidth = math.max(compact and 36 or 56, surface.GetTextSize(T("round.ping")) + 1)
    end
    board.compact = compact
    board.banner = compact and 46 or 64

    local hunters = team.GetPlayers(TEAM_HUNTERS)
    local props = team.GetPlayers(TEAM_PROPS)
    local longest = math.max(1, #hunters, #props)
    local fixed = board.banner + (compact and 48 or 52) + pad
    local pages = 1
    for _, group in ipairs(board.groups) do
        group.pages = groupPages(group.id, w-4*pad, controls)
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
    local sideWidth = math.floor(w/2)-122
    place(board.mode, 14, board.banner-23, sideWidth, 16)
    setText(board.hint, T(controls and "round.select_player" or "round.player_options"))
    place(board.hint, math.floor(w/2)-88, board.banner-23, 176, 16)
    local mapWidth = math.min(sideWidth-8, board.mapTextWidth)
    place(board.map, w-mapWidth-14, board.banner-23, mapWidth, 16)
    place(board.mapIcon, w-mapWidth-35, board.banner-23, 16, 16)
    if controls then controls.revision = controls.revision+1 end
    updateTeam(board.hunters, pad, half, hunters, board)
    updateTeam(board.props, w-half-pad, half, props, board)

    local y = height-pad-(paginate and 24 or 0)
    for _, group in ipairs(board.groups) do
        if #group.pages > 0 then
            y = y-24
            local page = group.pages[math.min(board.page, #group.pages)]
            setText(group, page.text)
            place(group, 2*pad, y, w-4*pad, 24)
            for _, entry in ipairs(page) do
                playerButton(board, entry.player, group.phX+entry.x, y, entry.w, 24)
            end
        end
    end
    board.paging:SetVisible(paginate)
    if paginate then
        setText(board.paging, keys.Label("previous") .. "     " .. board.page .. " / " .. pages
            .. "     " .. keys.Label("next"))
        place(board.paging, pad, height-pad-24, w-2*pad, 24)
    end
    if controls then
        local card = controls.card
        place(controls, 0, 0, sw, sh)
        place(card, math.floor((sw-338)/2), top+height+6, 338, 84)
        for pl, button in pairs(controls.buttons) do
            if button.revision ~= controls.revision then
                controls.buttons[pl] = nil
                button:Remove()
            end
        end
        if card.player and not controls.buttons[card.player] then card.player = nil end
        updateCard(card, card.player)
    end
    board.nextUpdate = RealTime()+0.25
end

local function visible(panel)
    return IsValid(panel) and panel:IsVisible()
end

local function menuOpen()
    return gui.IsGameUIVisible() or gui.IsConsoleVisible() or (chat.IsOpen and chat.IsOpen())
        or GetGlobalBool("InGamemodeVote", false) or visible(GAMEMODE.PHMainMenu)
        or visible(GAMEMODE.PHTeamPicker) or (PHDevMenu and visible(PHDevMenu.frame))
end

local function closeControls(board)
    if IsValid(board.controls) then
        board.controls:SetVisible(false)
        board.controls:Remove()
    end
    board.controls = nil
end

-- ParentToHUD disables input. A separate popup lets us take only the mouse
-- and release it without switching off another menu's cursor.
local function interact(board)
    if board.controls or vgui.CursorVisible() or menuOpen() then return end
    local controls = vgui.Create("EditablePanel")
    board.controls = controls
    controls:SetSkin("Default")
    controls.buttons, controls.revision = {}, 0
    controls.card = newCard(controls)
    refresh(board)
    controls:MakePopup()
    controls:SetKeyboardInputEnabled(false)
end

-- Consume the first click before Fretta redirects it to spec_next.
hook.Add("PlayerBindPress", "PH_Scoreboard", function(_, bind, pressed, code)
    if not pressed or not visible(g_ScoreBoard) then return end
    if code == MOUSE_LEFT or (not code and bind == "+attack") then
        interact(g_ScoreBoard)
        if g_ScoreBoard.controls then return true end
    end
end)

-- Also filter the actual user command so clicking cannot shoot or copy.
local held = false
hook.Add("CreateMove", "PH_Scoreboard", function(cmd)
    if not held and not (IsValid(g_ScoreBoard) and g_ScoreBoard.controls) then return end
    if cmd:CommandNumber() == 0 then return end
    held = cmd:KeyDown(IN_ATTACK)
    if held then cmd:RemoveKey(IN_ATTACK) end
end)

local function think(board)
    if not board:IsVisible() then return end
    if board.controls then
        if menuOpen() then GAMEMODE:ScoreboardHide() return end
    else
        -- An unbound left mouse button does not send PlayerBindPress.
        local down = input.IsMouseDown(MOUSE_LEFT)
        if down and not board.mouseDown then interact(board) end
        board.mouseDown = down
    end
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
    board.hint = label(board, "", 5)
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
    board.OnRemove = closeControls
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
    board.mouseDown = input.IsMouseDown(MOUSE_LEFT)
    refresh(board)
    board:SetVisible(true)
end

function GM:ScoreboardHide()
    if not IsValid(g_ScoreBoard) then return end
    closeControls(g_ScoreBoard)
    g_ScoreBoard:SetVisible(false)
end

hook.Add("PHLanguageChanged", "PH_Scoreboard", function()
    if not IsValid(g_ScoreBoard) then return end
    local shown = g_ScoreBoard:IsVisible()
    g_ScoreBoard:Remove()
    g_ScoreBoard = nil
    if shown then GAMEMODE:ScoreboardShow() end
end)
