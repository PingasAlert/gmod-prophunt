-- Empty disposable server only. Changes last for this map, with no profile writes.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH33] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function inspect(gm, round)
    if #player.GetHumans() > 0 then return end
    local hunters, props = team.GetPlayers(TEAM_HUNTERS), team.GetPlayers(TEAM_PROPS)
    local h, cfg = hunters[1], gm.PHConfig
    assert(#hunters == 3 and #props == 3 and h:IsBot() and h:Alive() and not h:IsFrozen())

    local function reward(n)
        local draft = table.Copy(cfg.values)
        draft.reward = n
        assert(cfg.apply(draft, cfg.version))
        local published = util.JSONToTable(GetGlobalString("PHConfig.Active"))
        local help = n == 0 and "gives no health" or ("restores up to " .. n .. " HP")
        check(HUNTER_KILL_BONUS == n and published.reward == n and gm.Help:find(help, 1, true),
            "live reward, replicated settings and help agree at " .. n .. " HP")
    end

    local function eliminate(p, hp, expected)
        assert(p:IsBot() and p:Alive() and IsValid(p.ph_prop))
        local kills, deaths = h:Frags(), p:Deaths()
        h:SetHealth(hp)
        p.ph_prop:TakeDamage(500, h, h)
        check(not p:Alive() and h:Frags() == kills + 1 and p:Deaths() == deaths + 1,
            "one kill and one death at reward " .. HUNTER_KILL_BONUS)
        check(h:Health() == expected,
            ("reward %d, started at %d HP, expected %d, got %d"):format(HUNTER_KILL_BONUS, hp, expected, h:Health()))
    end

    if round == 1 then
        local kills = h:Frags()
        h:SetHealth(20)
        props[1].ph_prop:TakeDamage(5, h, h)
        check(props[1]:Health() == 95 and h:Health() == 20 and h:Frags() == kills, "no reward for a nonlethal hit")
        reward(0)
        eliminate(props[1], 20, 20)
        reward(17)
        eliminate(props[2], 20, 37)
        eliminate(props[3], 95, 100)
    else
        check(team.GetScore(TEAM_HUNTERS) == 1 and team.GetScore(TEAM_PROPS) == 0, "one round win after three eliminations")
        check(HUNTER_KILL_BONUS == 17, "reward survives the team swap")
        eliminate(props[1], 125, 125)
        reward(0)
        eliminate(props[2], 125, 125)
        reward(100)
        eliminate(props[3], 1, 100)
        print("[PH33] DONE")
    end
end

hook.Add("InitPostEntity", "PH33Test", function()
    if GetHostName() ~= "PH-Reward-Test" or game.GetMap() ~= "gm_flatgrass" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    gm.PHConfig.values.hide, gm.PHConfig.values.pause = 3, 3
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        for i = 1, 6 do player.CreateNextBot("Reward" .. i) end
    end)
    local seen = 0
    timer.Create("PH33Ready", 0.2, 300, function()
        if #player.GetHumans() > 0 then timer.Remove("PH33Ready") return end
        local round = GetGlobalInt("RoundNumber")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") or round == seen then return end
        seen = round
        if round == 2 then timer.Remove("PH33Ready") end
        timer.Simple(3.5, function() inspect(gm, round) end)
    end)
end)
