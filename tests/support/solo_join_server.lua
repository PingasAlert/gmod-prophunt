-- Disposable gm_flatgrass server only. Set DATA/prop_hunt_solo_join_test.txt to run.
if not SERVER or not game.IsDedicated() or game.GetMap() ~= "gm_flatgrass"
    or file.Read("prop_hunt_solo_join_test.txt", "DATA") ~= "run" then return end

local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and GetHostName() == "PH-SoloJoin-Test"
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27193
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 0
end

local function after(delay, fn)
    timer.Simple(delay, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PHSoloJoin] FAIL " .. tostring(err)) end
    end)
end

local function check(ok, label)
    assert(ok, label)
    print("[PHSoloJoin] PASS " .. label)
end

-- Put each bot through the human first-spawn path so it can wait in the picker.
-- Restore AutoTeam before requesting a side, even if creating the bot fails.
local function picker(gm, name)
    local auto = gm.AutoTeam
    gm.AutoTeam = gm.PlayerSpawnAsSpectator
    local ok, pl = pcall(player.CreateNextBot, name)
    gm.AutoTeam = auto
    assert(ok and IsValid(pl) and pl:IsBot() and pl:Team() == TEAM_UNASSIGNED, "create " .. name)
    return pl
end

hook.Add("InitPostEntity", "PHSoloJoin", function()
    if not isolated() or player.GetCount() ~= 0 or game.MaxPlayers() < 3 then return end
    local gm, H, P = GAMEMODE, TEAM_HUNTERS, TEAM_PROPS
    after(1, function()
        assert(player.GetCount() == 0, "expected an empty server")
        local prop = picker(gm, "FirstProp")
        gm:PlayerRequestTeam(prop, P)
        local hunter = picker(gm, "WaitingHunter")
        local late = picker(gm, "Spectator")
        gm:PlayerRequestTeam(late, TEAM_SPECTATOR)
        check(prop:Team() == P and prop:IsObserver() and late:Team() == TEAM_SPECTATOR,
            "one assigned Prop waits with an undecided player and a spectator")

        -- Fretta first checks after three seconds. Outwait the old ten-second grace period.
        after(15, function()
            check(not gm:InRound() and not gm.PHRoundRoster and GetGlobalInt("RoundNumber", 0) == 0
                and not timer.Exists("RoundEndTimer"), "no solo round after the picker timeout")
            check(GetGlobalBool("PH_WaitingForPlayers", false), "waiting notice active")
            check(prop:IsObserver() and not IsValid(prop.ph_prop) and hunter:Team() == TEAM_UNASSIGNED
                and late:IsObserver(), "waiting players stay out of play")
            gm:PlayerRequestTeam(hunter, H)
            after(4, function()
                local roster = gm.PHRoundRoster
                check(gm:InRound() and timer.Exists("RoundEndTimer") and GetGlobalInt("RoundNumber") == 1
                    and roster and not GetGlobalBool("PH_WaitingForPlayers"), "the second team choice starts round one")
                check(#roster[P] == 1 and roster[P][1] == prop and #roster[H] == 1 and roster[H][1] == hunter
                    and prop:Alive() and not prop:IsObserver() and IsValid(prop.ph_prop)
                    and hunter:Alive() and not hunter:IsObserver(), "both players spawn on their chosen sides")
                check(team.GetScore(H) == 0 and team.GetScore(P) == 0 and GetGlobalInt("RoundResult") == 0,
                    "no free win or draw")
                gm:PlayerRequestTeam(late, P)
                after(1.5, function()
                    check(gm:InRound() and gm.PHRoundRoster == roster and #roster[P] == 1
                        and late:Team() == P and late:IsObserver(), "late Prop waits for the next round")
                    late:Kick("Test late departure")
                    hunter:Kick("Test last Hunter departure")
                    after(gm.RoundPostLength + 2, function()
                        check(not gm:InRound() and GetGlobalBool("PH_WaitingForPlayers")
                            and GetGlobalInt("RoundNumber") == 1 and team.GetScore(P) == 1,
                            "last Hunter leaving awards one win and returns to waiting")
                        check(prop:Team() == P and prop:IsObserver() and not IsValid(prop.ph_prop),
                            "surviving Prop waits without a disguise")
                        local replacement = picker(gm, "NewHunter")
                        gm:PlayerRequestTeam(replacement, H)
                        after(3, function()
                            check(gm:InRound() and GetGlobalInt("RoundNumber") == 2
                                and not GetGlobalBool("PH_WaitingForPlayers") and prop:Alive()
                                and replacement:Alive() and not prop:IsObserver() and not replacement:IsObserver()
                                and replacement:Team() ~= prop:Team(), "new player resumes a balanced round two")
                            print("[PHSoloJoin] DONE")
                        end)
                    end)
                end)
            end)
        end)
    end)
end)
