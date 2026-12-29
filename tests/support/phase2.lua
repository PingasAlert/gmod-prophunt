-- Copy to lua/autorun in BOTH disposable installs only. Copy the scenarios
-- into lua/phase2. Server console: ph2_test selector|unstuck|stairs|movers|hazards.
if not (SERVER or CLIENT) or file.Read("ph2_test.txt", "DATA") ~= "run" then return end
local channel = "PH2Test"
local cases = { selector=true, unstuck=true, stairs=true, movers=true, hazards=true }
local serial = 0
local function isolated()
    if engine.ActiveGamemode() ~= "prop_hunt" then return false end
    if CLIENT then return game.GetIPAddress() == "127.0.0.3:27196" end
    return game.IsDedicated() and GetConVar("sv_lan"):GetBool()
        and GetConVar("hostport"):GetInt() == 27196 and GetHostName() == "PH-Phase2-Test"
        and #player.GetHumans() <= 1
end

local function start(name, pl, id)
    local t, cleanup, events = {}, {}, {}
    PH2 = t
    serial = id
    function t.Log(msg) print("[PH2 " .. name .. "] " .. tostring(msg)) end
    function t.Cleanup(fn) table.insert(cleanup, fn) end
    function t.Close()
        if PH2 ~= t then return end
        PH2 = nil
        for i = #cleanup, 1, -1 do
            local ok, err = pcall(cleanup[i])
            if not ok then t.Log("Cleanup failed " .. tostring(err)) end
        end
    end
    function t.On(event, fn) events[event] = fn end
    function t.Send(event, data)
        if PH2 ~= t or not IsValid(pl) then return end
        net.Start(channel)
        net.WriteUInt(id, 16)
        net.WriteString(event)
        net.WriteTable(data or {})
        if SERVER then net.Send(pl) else net.SendToServer() end
    end
    function t.Fail(reason)
        if PH2 ~= t then return end
        t.Log("FAIL " .. tostring(reason))
        t.Send(SERVER and "__end" or "__fail", {reason=tostring(reason)})
        t.Close()
    end
    function t.Call(fn, ...)
        if PH2 ~= t then return end
        local ok, err = pcall(fn, ...)
        if not ok then t.Fail(err) end
    end
    function t.Receive(event, data)
        if events[event] then t.Call(events[event], data, pl) end
    end
    function t.Check(pass, label)
        if not pass then error(tostring(label), 2) end
        t.Log("OK " .. tostring(label))
    end
    function t.After(delay, fn) timer.Simple(delay, function() t.Call(fn) end) end
    if SERVER then
        t.Stairs = util.JSONToTable(file.Read("ph2_stairs.txt", "DATA") or "[]")
        function t.Case(key, fn)
            if name == key then t.On("__ready", function()
                events.__ready = nil
                fn(pl)
            end) end
        end
        function t.Done()
            if PH2 ~= t then return end
            t.Send("__end")
            t.Close()
            t.Log("PASS")
        end
        t.On("__fail", function(data) t.Fail(data.reason) end)
        t.After(180, function() t.Fail("timeout") end)
    else
        t.On("__end", t.Close)
        function t.Shot(label)
            local key = "PH2_shot_" .. label
            hook.Add("PostRender", key, function()
                hook.Remove("PostRender", key)
                local jpg = render.Capture({format="jpeg",quality=94,x=0,y=0,w=ScrW(),h=ScrH()})
                if jpg then file.Write("ph2_" .. label .. ".jpg", jpg) end
            end)
        end
    end
    t.Log("start " .. id)
    t.Call(function()
        include("phase2/phase2_" .. name .. ".lua")
        if SERVER then
            t.Check(events.__ready, "case loaded")
            t.Send("__begin", {name=name})
        else
            t.Send("__ready")
        end
    end)
end

if SERVER then util.AddNetworkString(channel) end
net.Receive(channel, function(_, pl)
    if not isolated() or (SERVER and pl ~= player.GetHumans()[1]) then return end
    local id, event, data = net.ReadUInt(16), net.ReadString(), net.ReadTable()
    if CLIENT and event == "__begin" and cases[data.name] then
        if PH2 then PH2.Close() end
        start(data.name, LocalPlayer(), id)
    elseif PH2 and id == serial then
        PH2.Receive(event, data)
    end
end)

if SERVER then
    timer.Create("PH2Opponent", 1, 0, function()
        if not isolated() then return end
        local pl = player.GetHumans()[1]
        if IsValid(pl) and pl:Team() == TEAM_PROPS and player.GetCount() == 1 then
            player.CreateNextBot("Test Hunter")
        end
    end)
    concommand.Add("ph2_test", function(caller, _, args)
        if IsValid(caller) or not isolated() then return end
        local pl = player.GetHumans()[1]
        if args[1] == "cancel" and PH2 then PH2.Fail("cancelled") return end
        if not cases[args[1]] or PH2 or not IsValid(pl) or not pl:Alive()
            or pl:Team() ~= TEAM_PROPS or not GAMEMODE:InRound() then
            print("[PH2] busy", PH2 ~= nil, "in round", GAMEMODE:InRound())
            for _, p in ipairs(player.GetAll()) do print("[PH2]", p:Team(), p:Alive(), p:GetPos()) end
            return
        end
        start(args[1], pl, serial+1)
    end)
else
    hook.Add("InitPostEntity", "PH2Join", function()
        if not isolated() then return end
        print("[PH2] joining Props")
        timer.Simple(1.5, function() GAMEMODE.PHMainMenu.teams:DoClick() end)
        timer.Simple(2.2, function() GAMEMODE.PHTeamPicker.choices[TEAM_PROPS].button:DoClick() end)
    end)
end
