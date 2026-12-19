-- Disposable LAN server only. Exercise the normal flashlight input and engine state.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH35] " .. (ok and "PASS " or "FAIL ") .. label)
end

-- Check the permission as well as the light. The engine can independently
-- discard input from a frozen or dead player.
local function denied(pl)
    pl:Flashlight(true)
    local blocked = not pl:FlashlightIsOn() and hook.Run("PlayerSwitchFlashlight", pl, true) == false
    pl:Flashlight(false)
    return blocked and hook.Run("PlayerSwitchFlashlight", pl, false)
end

hook.Add("InitPostEntity", "PH35Test", function()
    if GetHostName() ~= "PH-Flashlight-Test" or game.GetMap() ~= "gm_flatgrass" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    gm.PHConfig.values.hide, gm.PHConfig.values.pause = 3, 3
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("LightA")
        player.CreateNextBot("LightB")
    end)

    local pending, seen, previousHunter = {}, 0
    hook.Add("StartCommand", "PH35Input", function(pl, cmd)
        if not pl:IsBot() or #player.GetHumans() > 0 then return end
        cmd:SetImpulse(pending[pl] and 100 or 0)
        pending[pl] = nil
    end)
    timer.Create("PH35Ready", 0.1, 600, function()
        if #player.GetHumans() > 0 then
            timer.Remove("PH35Ready")
            hook.Remove("StartCommand", "PH35Input")
            return
        end
        local round = GetGlobalInt("RoundNumber")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") or seen == round then return end
        seen = round
        local h, p = team.GetPlayers(TEAM_HUNTERS)[1], team.GetPlayers(TEAM_PROPS)[1]
        assert(IsValid(h) and IsValid(p) and h:IsBot() and p:IsBot() and h:Alive() and p:Alive())
        local function after(delay, run)
            timer.Simple(delay, function()
                if #player.GetHumans() > 0 or not gm:InRound() or GetGlobalInt("RoundNumber") ~= round then return end
                if IsValid(h) and IsValid(p) then run() end
            end)
        end
        check(not h:FlashlightIsOn() and not p:FlashlightIsOn(), "both roles start dark in round " .. round)
        check(h.PHHunterHiding and h:IsFrozen() and denied(h), "blindfolded Hunter blocked in round " .. round)
        if round == 1 then
            previousHunter = h
            local late = player.CreateNextBot("LightLate")
            check(late:IsObserver() and denied(late), "late joiner waiting on a team cannot light")
            gm:PlayerJoinTeam(late, TEAM_SPECTATOR)
            check(late:Team() == TEAM_SPECTATOR and denied(late), "spectator cannot light")
            pending[p] = true
            after(0.6, function()
                check(p:FlashlightIsOn() and h.PHHunterHiding, "Prop toggles on while hiding")
                local can = ents.Create("prop_physics")
                can:SetModel("models/props_junk/PopCan01a.mdl")
                can:SetPos(p:GetPos() + Vector(0,0,140))
                can:Spawn()
                check(gm:TryPropDisguise(p, can) and p:FlashlightIsOn(), "light stays on when copying a can")
                can:Remove()
                pending[p] = true
            end)
            after(1.2, function()
                check(not pending[p] and not p:FlashlightIsOn(), "disguised Prop toggles off")
                -- Bots can spawn crouched. The selector requires a standing player.
                p:RemoveFlags(FL_DUCKING)
                local reset, reason = gm:ResetDefaultProp(p)
                assert(reset, reason)
                check(not p:FlashlightIsOn(), "returning to Kleiner leaves the light off")
            end)
            after(3.3, function()
                h:Flashlight(true)
                local lit = h:FlashlightIsOn()
                h:AllowFlashlight(false)
                h:Flashlight(false)
                check(lit and not h:FlashlightIsOn(), "Hunter can still switch off after losing permission")
                check(not h.PHHunterHiding and denied(h), "disabled Hunter cannot turn on")
                h:AllowFlashlight(true)
                pending[h] = true
            end)
            after(3.9, function()
                check(h:FlashlightIsOn() and not p:FlashlightIsOn(), "released Hunter toggles on independently")
                pending[h] = true
            end)
            after(4.5, function()
                check(not pending[h] and not h:FlashlightIsOn(), "Hunter toggles off")
                h:Flashlight(true)
                p:Flashlight(true)
                check(h:FlashlightIsOn() and p:FlashlightIsOn(), "both lights on before round end")
                gm:RoundEnd()
                check(not h:FlashlightIsOn() and not p:FlashlightIsOn(), "round end turns both lights off")
                check(denied(h) and denied(p), "both roles blocked between rounds")
            end)
        else
            timer.Remove("PH35Ready")
            hook.Remove("StartCommand", "PH35Input")
            check(p == previousHunter, "teams swapped")
            after(3.3, function()
                h:Flashlight(true)
                p:Flashlight(true)
                check(h:FlashlightIsOn() and p:FlashlightIsOn(), "both roles can light after swapping")
                h:KillSilent()
                check(not h:Alive() and not h:FlashlightIsOn() and denied(h), "dead Hunter stays dark")
                check(p:FlashlightIsOn(), "other player's light unaffected by death")
                p:KillSilent()
                check(not p:Alive() and not p:FlashlightIsOn() and denied(p), "dead Prop stays dark")
                print("[PH35] DONE")
            end)
        end
    end)
end)
