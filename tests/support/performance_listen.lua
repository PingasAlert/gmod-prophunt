-- Copy to lua/autorun/ only on the disposable listen server in docs/phase6.md.
-- Measure net payloads after the message name, before transport overhead.
if (SERVER and game.IsDedicated()) or game.GetMap() ~= "gm_construct"
    or file.Read("prop_hunt_client_test.txt", "DATA") ~= "run" then return end
if SERVER then AddCSLuaFile() end

local function isolated()
    if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Client-Test" then return false end
    if CLIENT then return IsValid(LocalPlayer()) and LocalPlayer():IsListenServerHost() end
    return GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27185
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() <= 1
end

local function check(ok, label)
    assert(ok, label)
    print("[PH6QA] PASS " .. label)
end

local function at(delay, fn)
    timer.Simple(delay, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PH6QA] FAIL " .. tostring(err)) end
    end)
end

if SERVER then
    hook.Add("PlayerSpawn", "PH6QA", function(pl)
        if not isolated() or not pl:IsListenServerHost() or pl:Team() ~= TEAM_PROPS then return end
        at(1, function()
            local gm = GAMEMODE
            if not IsValid(pl) or not gm:HasLiveDisguise(pl) then return end
            check(pl.PHCompactHull, "client negotiated compact hulls")
            local model = "models/props_junk/popcan01a.mdl"
            local info = assert(gm:SelectorModelInfo(model))
            check(gm:ApplyDisguiseShape(pl, model, 0, info.mins, info.maxs, info.volume), "server resized pop can")
            local _, high = pl:GetHull()
            print("[PH6QA] server hull", high)
        end)
    end)
    return
end

hook.Add("InitPostEntity", "PH6QA", function()
    if not isolated() then return end
    local gm, stats, handlers = GAMEMODE, {}, {}
    -- Measure presentation intervals separately from the network checks.
    -- Let the menu or world settle before each window. SysTime is unscaled.
    local function sample(label, start, stop, visible)
        local frames, last = {}
        at(start, function()
            assert(visible(), "wrong view for " .. label)
            hook.Add("PostRender", "PH_FrameSample", function()
                local now = SysTime()
                if last then frames[#frames + 1] = (now - last) * 1000 end
                last = now
            end)
        end)
        timer.Simple(stop, function()
            hook.Remove("PostRender", "PH_FrameSample")
            if not isolated() then return end
            if #frames == 0 or not visible() then
                print("[PH6QA] FAIL invalid frame sample for " .. label)
                return
            end
            table.sort(frames)
            print(("[PH7] %s %dx%d frames=%d median=%.3f ms p95=%.3f ms"):format(
                label, ScrW(), ScrH(), #frames, frames[math.ceil(#frames * 0.5)], frames[math.ceil(#frames * 0.95)]))
        end)
    end
    sample("Prop", 5, 7.8, function()
        local pl = LocalPlayer()
        return pl:Team() == TEAM_PROPS and pl:Alive() and pl.PHHullHeight and pl.PHHullHeight < 12
            and not (IsValid(gm.PHMainMenu) and gm.PHMainMenu:IsVisible())
    end)
    sample("Player Model", 13, 15.8, function()
        local frame = gm.PHMainMenu
        return IsValid(frame) and frame:IsVisible() and IsValid(frame.models)
            and frame.tabs:GetActiveTab() == frame.models.tab
    end)
    local function count(name)
        local receiver = assert(net.Receivers[name:lower()])
        handlers[name] = receiver
        local record = {messages=0, bits=0}
        stats[name] = record
        net.Receive(name, function(bits, ...)
            record.messages = record.messages + 1
            record.bits = record.bits + bits
            record.last = bits
            return receiver(bits, ...)
        end)
    end
    for _, name in ipairs({"PH_PlayerHull","PH_TauntList","PH_TauntReuse","PH_PlayerModels"}) do count(name) end
    print("[PH6QA] START")
    at(1.5, function() gm.PHMainMenu.teams:DoClick() end)
    at(2.2, function() gm.PHTeamPicker.choices[TEAM_PROPS].button:DoClick() end)
    at(8, function()
        local _, high = LocalPlayer():GetHull()
        print("[PH6QA] client hull", high)
        check(stats.PH_PlayerHull.last == 31 and high.z < 12 and high.z == LocalPlayer().PHHullHeight,
            "owner received compact hull")
        gm:ScoreboardShow()
    end)
    at(9, function()
        local board = gm:GetScoreboard()
        check(board:IsVisible() and board.props.rows[1].name:GetText() == LocalPlayer():Nick()
            and board:GetY() + board:GetTall() < ScrH() - 48, "live scoreboard and HUD clearance")
        gm:ScoreboardHide()
        gm:ShowHelp()
        gm.PHMainMenu.taunts:DoClick()
    end)
    local token, rows, batches
    at(10.5, function()
        local frame = gm.PHTauntMenu
        token, rows = frame.token, #frame.list:GetLines()
        check(rows > 0 and stats.PH_TauntList.messages == 1, "initial taunt list")
        frame:Close()
        gm:RequestTauntMenu()
    end)
    at(12, function()
        local frame = gm.PHTauntMenu
        check(frame.token ~= token and #frame.list:GetLines() == rows and stats.PH_TauntReuse.bits == 48
            and stats.PH_TauntList.messages == 1, "fresh taunt token without a second list")
        print("[PH6QA] taunt rows, full and repeat bits", rows, stats.PH_TauntList.bits, stats.PH_TauntReuse.bits)
        frame:Close()
        gm:OpenPlayerModels()
    end)
    at(16, function()
        batches = stats.PH_PlayerModels.messages
        check(batches > 0 and #gm.PHMainMenu.models.catalog > 1, "model list complete")
        gm.PHMainMenu:Close()
        gm:OpenPlayerModels()
    end)
    at(18, function()
        local panel = gm.PHMainMenu.models
        check(panel.catalog and panel.catalog == gm.PHModelCatalog and stats.PH_PlayerModels.messages == batches,
            "second model panel used the same list")
        panel.reload:DoClick()
    end)
    at(22, function()
        for name, receiver in pairs(handlers) do net.Receive(name, receiver) end
        check(gm.PHMainMenu.models.catalog and stats.PH_PlayerModels.messages == batches * 2,
            "manual reload fetched exactly one fresh catalog")
        print("[PH6QA] model batches, bits per list", batches, stats.PH_PlayerModels.bits / 2)
        gm.PHMainMenu:Close()
        print("[PH6QA] DONE")
    end)
end)
