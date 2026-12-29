-- Disposable loopback server only. See docs/phase7.md.
if not SERVER or not game.IsDedicated() or game.GetMap() ~= "gm_flatgrass"
    or file.Read("prop_hunt_pose_test.txt", "DATA") ~= "run" then return end

local function measure(props)
    local gm, hooks = GAMEMODE, hook.GetTable()
    local think = assert(hooks.Think.PROPHUNTROTHOOK_Think)
    local follow = assert(hooks.PlayerPostThink.PH_FollowAfterMove)
    local players = player.GetAll()
    local model = "models/props_junk/popcan01a.mdl"
    local info = assert(gm:SelectorModelInfo(model))
    local lanes = {}
    for i, pl in ipairs(props) do
        -- Hold each lane in open space without accumulating fall velocity.
        pl:SetMoveType(MOVETYPE_NONE)
        local start = Vector(i * 80, 500, -11650)
        lanes[i] = {start, start + Vector(0, 0.125, 0)}
        pl:SetPos(start)
        pl:SetEyeAngles(Angle(0, -45, 0))
        assert(gm:ApplyDisguiseShape(pl, model, 0, info.mins, info.maxs, info.volume))
        pl.lockRotation = i % 2 == 0
    end
    local function check()
        for _, pl in ipairs(props) do
            local prop = pl.ph_prop
            assert(prop:GetPos() == pl:GetPos() - prop.PHShape.offset, "pose lag")
            local a = prop:GetAngles()
            assert(a.p == 0 and a.r == 0 and math.abs(math.AngleDifference(a.y, -45)) < 0.001, "yaw drift")
        end
    end
    local function pass()
        think()
        for _, pl in ipairs(players) do follow(pl) end
    end
    local prop = props[1].ph_prop
    prop:SetPos(prop:GetPos() + Vector(4, 0, 0))
    prop:SetAngles(Angle(15, 40, -5))
    pass()
    check()
    print("[PH7] PASS external drift corrected", #players, "players", #props, "Props")

    -- Alternate between two positions before the final movement callback.
    -- Exclude driving the bots and checking the result from the timed work.
    local idle, moving = {}, {}
    local batch = 0
    timer.Create("PH7Batches", 0.05, 55, function()
        if #player.GetHumans() > 0 then timer.Remove("PH7Batches") return end
        batch = batch + 1
        for _, pl in ipairs(props) do pl:SetEyeAngles(Angle(0, -45, 0)) end
        pass()
        local start = SysTime()
        for i = 1, 100 do pass() end
        local stationary = SysTime() - start
        check()
        local motion = 0
        for i = 1, 100 do
            start = SysTime()
            think()
            motion = motion + (SysTime() - start)
            for j, pl in ipairs(props) do pl:SetPos(lanes[j][i % 2 + 1]) end
            start = SysTime()
            for _, pl in ipairs(players) do follow(pl) end
            motion = motion + (SysTime() - start)
            if i == 1 or i == 100 then check() end
        end
        if batch <= 5 then return end
        idle[#idle + 1] = stationary * 10000
        moving[#moving + 1] = motion * 10000
        if batch == 55 then
            for _, case in ipairs({{"stationary", idle}, {"moving", moving}}) do
                local samples = case[2]
                table.sort(samples)
                print(("[PH7] %s median=%.3f us p95=%.3f us"):format(case[1], samples[25], samples[48]))
            end
            print("[PH7] DONE")
        end
    end)
end

hook.Add("InitPostEntity", "PH7Pose", function()
    if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Pose-Test"
        or GetConVar("ip"):GetString() ~= "127.0.0.1" or not GetConVar("sv_lan"):GetBool()
        or game.MaxPlayers() < 16 or #player.GetAll() > 0 then return end
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        for i = 1, 16 do player.CreateNextBot("Pose" .. i) end
    end)
    timer.Create("PH7Ready", 0.5, 80, function()
        if #player.GetHumans() > 0 then timer.Remove("PH7Ready") return end
        if not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") then return end
        local props = team.GetPlayers(TEAM_PROPS)
        if #props ~= 8 or #player.GetAll() ~= 16 then return end
        for _, pl in ipairs(props) do
            if not pl:Alive() or not IsValid(pl.ph_prop) then return end
        end
        timer.Remove("PH7Ready")
        measure(props)
    end)
end)
