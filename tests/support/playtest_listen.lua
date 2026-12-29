-- Only the isolated PH-Client-Test listen server. This fixture adds its own
-- opponent after checking the wait, and never opens Steam or spends GPoints.
if game.IsDedicated() or game.SinglePlayer() or game.GetMap() ~= "gm_construct"
    or file.Read("prop_hunt_playtest_test.txt", "DATA") ~= "run" then return end
if SERVER then AddCSLuaFile() end

local function isolated()
    if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Client-Test" then return false end
    if CLIENT then return IsValid(LocalPlayer()) and LocalPlayer():IsListenServerHost() end
    return GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27185
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 1
end

local function after(delay, fn)
    timer.Simple(delay, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PHFriends] FAIL " .. tostring(err)) end
    end)
end

local function check(ok, label)
    assert(ok, label)
    print("[PHFriends] PASS " .. label)
end

if SERVER then
    concommand.Add("ph_test_second_player", function(pl)
        if not isolated() or not pl:IsListenServerHost() or pl:Team() ~= TEAM_PROPS
            or player.GetCount() ~= 1 or GAMEMODE:InRound() then return end
        local bot = player.CreateNextBot("Test Hunter")
        check(IsValid(bot) and bot:Team() == TEAM_HUNTERS, "second player joins Hunters")
    end)
    return
end

local function hats(panel, index)
    local row = panel.rows[index]
    if not row then
        check(index == 48, "all 47 wearable models loaded in the Hunter preview")
        GAMEMODE.PHMainMenu:Close()
        print("[PHFriends] DONE")
        return
    end
    panel.list:SelectItem(row)
    after(0.35, function()
        local preview, item = panel.page.preview, row.item
        assert(preview.item == item and IsValid(preview.hat) and preview.head
            and preview.hat:GetModel():lower() == item.model:lower(),
            "preview " .. item.name)
        assert(file.Exists("materials/" .. item.icon, "GAME"), "icon " .. item.icon)
        hats(panel, index+1)
    end)
end

local function prices(panel)
    local list = panel.list
    check(list.Sorted[1].item.price == 10, "cosmetics open cheapest first")
    for _, direction in ipairs({-1, 1}) do
        list.Columns[2].Header:DoClick()
        for i = 2, #list.Sorted do
            local change = list.Sorted[i].item.price - list.Sorted[i-1].item.price
            assert(change * direction >= 0, "incorrect price order at row " .. i)
        end
        check(list.Sorted[1].item.price == (direction == 1 and 10 or 80),
            direction == 1 and "lowest price first" or "highest price first")
    end
    hats(panel, 1)
end

local function shop()
    local panel = GAMEMODE.PHMainMenu.shop
    check(panel.state and #GAMEMODE.PHShop.ordered == 154, "expanded shop receives an account snapshot")
    for _, item in ipairs(GAMEMODE.PHShop.ordered) do
        assert(file.Exists("materials/" .. item.icon, "GAME"), "icon " .. item.icon)
    end
    panel.sheet:SetActiveTab(panel.categories[2])
    after(0.6, function()
        local stock, personal = 0, false
        for _, row in ipairs(panel.rows) do
            local item = row.item
            if item.personal then
                personal = row:IsVisible() and row.swatch.PaintOver ~= nil
            elseif item.missing then
                assert(item.tf2 and not row:IsVisible(), "unmounted trail " .. item.name)
            else
                assert(row:IsVisible() and not Material(item.material):IsError(), item.material)
                if not item.tf2 then stock = stock + 1 end
            end
        end
        check(stock == 23 and personal, "23 native trails and personal spray swatch")
        check(panel.status:GetText():find("Prop kill +1    Death -1    Win +5    Loss -5",1,true),
            "shop shows the four default round rates")
        panel.sheet:SetActiveTab(panel.categories[5])
        after(0.5, function()
            local y, price = -1, 0
            for i, row in ipairs(panel.rows) do
                assert(row.item.price >= price and row:GetY() > y, "chat tag order " .. i)
                y, price = row:GetY(), row.item.price
            end
            check(#panel.rows == 27 and panel.rows[27].item.id == 254, "chat tags open in price order")
            panel.sheet:SetActiveTab(panel.categories[4])
            after(0.5, function() prices(panel) end)
        end)
    end)
end

local function interact()
    local board, me = GAMEMODE:GetScoreboard(), LocalPlayer()
    local controls = board.controls
    check(IsValid(controls) and vgui.CursorVisible() and not controls:IsKeyboardInputEnabled(),
        "scoreboard captures only the mouse")
    check(IsValid(controls.buttons[me]) and not controls.buttons[player.GetBots()[1]], "only humans are selectable")
    local x, y = board.props.rows[1]:LocalToScreen(0,0)
    local bx, by = controls.buttons[me]:LocalToScreen(0,0)
    check(bx == x and by == y, "click target aligned to the player row")
    controls.buttons[me]:DoClick()
    local card = controls.card
    check(card:IsVisible() and IsValid(card.avatar) and card.profile:IsVisible() and not card.mute:IsVisible(),
        "own avatar and profile without self mute")
    after(0.5, function()
        GAMEMODE:ScoreboardHide()
        after(0.3, function()
            check(not IsValid(controls) and not vgui.CursorVisible(), "release TAB restores game input")
            GAMEMODE:OpenPointsShop()
            after(1, shop)
        end)
    end)
end

hook.Add("InitPostEntity", "PHFriends", function()
    after(1.5, function() GAMEMODE.PHMainMenu.teams:DoClick() end)
    after(2.2, function() GAMEMODE.PHTeamPicker.choices[TEAM_PROPS].button:DoClick() end)
    after(5, function()
        local notice = g_FrettaHUD.Items[1]
        check(GetGlobalBool("PH_WaitingForPlayers") and IsValid(notice) and notice:IsVisible()
            and notice:GetText() == "Waiting for players to join", "lone player's waiting HUD")
        RunConsoleCommand("ph_test_second_player")
        after(3, function()
            check(GetGlobalBool("InRound") and not GetGlobalBool("PH_WaitingForPlayers")
                and not IsValid(notice) and not LocalPlayer():IsObserver(), "round replaces the waiting HUD")
            GAMEMODE:ScoreboardShow()
            check(hook.Run("PlayerBindPress", LocalPlayer(), "+attack", true, MOUSE_LEFT), "scoreboard eats first click")
            after(0.25, interact)
        end)
    end)
end)
