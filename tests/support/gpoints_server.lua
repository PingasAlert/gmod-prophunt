-- Disposable loopback server only. Write "run" without a newline to
-- garrysmod/data/prop_hunt_gpoints_test.txt and start PH-GPoints-Test.
if not SERVER or not game.IsDedicated() or game.GetMap() ~= "gm_flatgrass"
    or file.Read("prop_hunt_gpoints_test.txt", "DATA") ~= "run" then return end

local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and GetHostName() == "PH-GPoints-Test"
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27194
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 0
end

local function check(ok, label)
    assert(ok, label)
    print("[PHGPoints] PASS " .. label)
end

hook.Add("InitPostEntity", "PHGPoints", function()
    if not isolated() or player.GetCount() ~= 0 or game.MaxPlayers() < 2 then return end
    local gm, H, P = GAMEMODE, TEAM_HUNTERS, TEAM_PROPS
    local meta = FindMetaTable("Player")
    local record, award, adjust = gm.RecordShopDeath, gm.AwardShopRound, gm.AdjustGPoints
    local settings, bots, amounts = {}, {}, {}
    local round, hunter, prop = 1
    local start = CurTime()

    local function change(name, value)
        local var = assert(GetConVar(name), name)
        settings[name] = var:GetString()
        assert(gm.PHConfig.convar(name, tostring(value)))
        assert(var:GetInt() == value, name .. " did not update")
    end

    -- Use the real roster, damage, death and round resolution. Only the two
    -- synthetic participants appear human, and only inside synchronous scoring
    -- calls. Intercept the balance operation before it can touch player data.
    local function capture(_, pl, amount, reason)
        assert(bots[pl] and not gm:InRound(), "unexpected payment")
        assert(amounts[pl] == nil, "duplicate payment")
        assert(reason == (pl:Team() == GetGlobalInt("RoundResult") and "Round win" or "Round loss"),
            "payment reason does not match round result")
        amounts[pl] = amount
        return true
    end

    local function score(callback, ...)
        if not isolated() then return callback(...) end
        local isBot = meta.IsBot
        gm.AdjustGPoints = capture
        meta.IsBot = function(pl)
            if bots[pl] then return false end
            return isBot(pl)
        end
        local ok, result = pcall(callback, ...)
        meta.IsBot, gm.AdjustGPoints = isBot, adjust
        assert(ok, result)
        return result
    end

    local function stop(err)
        timer.Remove("PHGPoints")
        gm.RecordShopDeath, gm.AwardShopRound = record, award
        for name, value in pairs(settings) do gm.PHConfig.convar(name, value) end
        if err then print("[PHGPoints] FAIL " .. tostring(err))
        else print("[PHGPoints] DONE") end
    end

    local function setup()
        assert(player.GetCount() == 0 and record and award and adjust, "expected empty test server with GPoints")
        check(GetConVar("ph_gpoints_kill"):GetInt() == 1 and GetConVar("ph_gpoints_death"):GetInt() == 1
            and GetConVar("ph_gpoints_win"):GetInt() == 5 and GetConVar("ph_gpoints_loss"):GetInt() == 5,
            "defaults are one per kill or death and five per win or loss")
        change("ph_hide_time", 3)
        change("ph_round_pause", 3)
        for i = 1, 2 do
            local pl = player.CreateNextBot("Scorer" .. i)
            assert(IsValid(pl) and pl:IsBot(), "expected a bot")
            bots[pl] = true
        end
        gm.RecordShopDeath = function(...) return score(record, ...) end
        gm.AwardShopRound = function(...) return score(award, ...) end
    end

    local function step()
        assert(CurTime() - start < 45, "timed out in round " .. round)
        if not next(bots) then
            if CurTime() - start >= 1 then setup() end
            return
        end
        if not hunter then
            if not gm:InRound() or not timer.Exists("RoundEndTimer") then return end
            local h, p = team.GetPlayers(H)[1], team.GetPlayers(P)[1]
            if not h or h.PHHunterHiding then return end
            check(bots[h] and bots[p] and h:Alive() and p:Alive() and IsValid(p.ph_prop)
                and GetGlobalInt("RoundNumber") == round, "balanced live round " .. round)
            hunter, prop = h, p
            if round == 3 then
                gm:RoundTimerEnd()
            else
                local kills, deaths = h:Frags(), p:Deaths()
                p.ph_prop:TakeDamage(300, h, h)
                check(not p:Alive() and h:Frags() == kills+1 and p:Deaths() == deaths+1,
                    "round " .. round .. " recorded one Hunter kill and one Prop death")
            end
        elseif not gm:InRound() then
            local winner = round == 3 and P or H
            check(GetGlobalInt("RoundResult") == winner, "round " .. round .. " winner " .. team.GetName(winner))
            local net = ({6, 9, -7})[round]
            check(amounts[hunter] == net and amounts[prop] == -net,
                ("round %d net GPoints, Hunter %+d and Prop %+d"):format(round, net, -net))
            assert(hunter:IsBot() and prop:IsBot() and gm.AdjustGPoints == adjust, "scoring overrides leaked")
            if round == 1 then
                change("ph_gpoints_kill", 2)
                change("ph_gpoints_death", 2)
                change("ph_gpoints_win", 7)
                change("ph_gpoints_loss", 7)
                local values = gm.PHConfig.values
                check(values.pointsKill == 2 and values.pointsDeath == 2
                    and values.pointsWin == 7 and values.pointsLoss == 7,
                    "all four GPoints settings changed through the server ConVar path")
            elseif round == 3 then
                stop()
                return
            end
            round, hunter, prop, amounts = round+1, nil, nil, {}
        end
    end

    timer.Create("PHGPoints", 0.2, 0, function()
        if not isolated() then stop("server no longer isolated") return end
        local ok, err = pcall(step)
        if not ok then stop(err) end
    end)
end)
