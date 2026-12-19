-- Four bots on an empty disposable loopback server. No saved profile.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH37] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function later(delay, fn)
    timer.Simple(delay, function()
        if #player.GetHumans() == 0 then fn() end
    end)
end

local function shot(hunter, target)
    local hit
    hunter:FireBullets({
        Src=target:WorldSpaceCenter()-Vector(120,0,0), Dir=Vector(1,0,0),
        Spread=vector_origin, Num=1, Damage=10, Force=1, Tracer=0,
        Callback=function(_, tr) hit=tr.Entity end
    })
    assert(hit == target, "missed the " .. target:GetClass())
end

local function hunt(gm, a, b, p, q)
    local floor = util.TraceLine({start=Vector(2000,2000,-9000), endpos=Vector(2000,2000,-15000),
        mask=MASK_SOLID_BRUSHONLY})
    assert(floor.HitWorld)
    p:SetPos(floor.HitPos + Vector(0,0,1))
    p:SetLocalVelocity(vector_origin)
    local barrel = ents.Create("prop_physics")
    barrel:SetModel("models/props_c17/oildrum001.mdl")
    barrel:SetPos(floor.HitPos + Vector(0,150,35))
    barrel:Spawn()
    barrel:GetPhysicsObject():EnableMotion(false)

    local model = p.ph_prop
    check(a.PHHunterHiding and a:IsFrozen() and b.PHHunterHiding and b:IsFrozen(),
        "both Hunters start blindfolded")
    assert(gm:TryPropDisguise(p, barrel))
    local full = model.max_health
    model:TakeDamage(500, a, a)
    barrel:TakeDamage(10, b, b)
    check(p:Alive() and model.health == full and a:Health() == 125 and b:Health() == 125,
        "during hiding, copying works and neither hits nor penalties apply")

    later(3.4, function()
        check(not a.PHHunterHiding and not b.PHHunterHiding and not a:IsFrozen() and not b:IsFrozen(),
            "both Hunters released")
        local ak, bk, deaths = a:Frags(), b:Frags(), p:Deaths()
        b:TakeDamage(10, a, a)
        model:TakeDamage(10, q, q)
        p:TakeDamage(10, a, a)
        check(b:Health() == 125 and p:Health() == math.ceil(full) and model.health == full,
            "friendly fire and direct owner hits do no damage")
        p:GodEnable()
        model:TakeDamage(500, a, a)
        p:GodDisable()
        check(p:Alive() and model.health == full, "owner protection covers the disguise")

        shot(a, barrel)
        check(a:Health() == 120 and b:Health() == 125 and model.health == full,
            "only the shooter pays for the ordinary barrel")
        shot(a, model)
        check(math.abs(model.health - (full - 10)) < 0.001 and a:Health() == 120 and q:Health() == 100,
            "a bullet through the matching disguise damages only its owner")
        local fraction = model.health / full
        p:RemoveFlags(FL_DUCKING)
        assert(gm:ResetDefaultProp(p))
        check(math.abs(model.health - fraction * 100) < 0.001 and p:Health() == math.ceil(model.health),
            "the first Hunter's damage survives a reset")
        b:SetHealth(118)
        model:TakeDamage(500, b, b)
        later(0.6, function()
            check(gm:InRound() and not p:Alive() and q:Alive() and not IsValid(model),
                "first elimination removes one disguise and keeps the round running")
            check(p:Deaths() == deaths + 1 and b:Frags() == bk + 1 and b:Health() == 125
                and a:Frags() == ak and a:Health() == 120, "only the finishing Hunter gets credit and capped healing")
            check(#gm:GetSpectatorTargets(p) == 1 and gm:IsValidSpectatorTarget(p, q)
                and not gm:IsValidSpectatorTarget(p, a), "eliminated Prop sees only the surviving teammate")
            q.ph_prop:TakeDamage(500, a, a)
            later(0.5, function()
                check(not gm:InRound() and team.GetScore(TEAM_HUNTERS) == 1 and team.GetScore(TEAM_PROPS) == 0
                    and a:Frags() == ak + 1 and a:Health() == 125, "second Hunter finishes the round for one win")
                shot(a, barrel)
                check(a:Health() == 125, "post-round decoy hits cost nothing")
            end)
        end)
    end)
end

-- End round two before release. Its unlock timer will fire during round three.
local function leaveDuringHiding(gm, a, b, p, q)
    check(a.PHHunterHiding and b.PHHunterHiding and a:Health() == 125 and b:Health() == 125
        and a:GetAmmoCount("SMG1_Grenade") == 2 and b:GetAmmoCount("SMG1_Grenade") == 2,
        "former Props start as fully equipped, locked Hunters")
    check(p:Health() == 100 and q:Health() == 100 and IsValid(p.ph_prop) and IsValid(q.ph_prop)
        and p:GetAmmoCount("SMG1_Grenade") == 0 and q:GetAmmoCount("SMG1_Grenade") == 0,
        "former Hunters start as healthy Props without grenades")
    local cfg = gm.PHConfig
    local draft = table.Copy(cfg.values)
    draft.hunterHealth, draft.hunterGrenades = 80, 0
    assert(cfg.apply(draft, cfg.version))
    local pd, qd = p:Deaths(), q:Deaths()
    gm:PlayerJoinTeam(p, TEAM_SPECTATOR)
    later(0.4, function()
        check(gm:InRound() and a.PHHunterHiding and b.PHHunterHiding and q:Alive(),
            "one departure keeps the hiding phase active")
        gm:PlayerJoinTeam(q, TEAM_SPECTATOR)
        later(0.5, function()
            check(not gm:InRound() and team.GetScore(TEAM_HUNTERS) == 2 and team.GetScore(TEAM_PROPS) == 0,
                "last Prop leaving before release awards one Hunter win")
            check(not a.PHHunterHiding and not b.PHHunterHiding and not a:IsFrozen() and not b:IsFrozen(),
                "early round end clears both blindfolds")
            check(p:Deaths() == pd and q:Deaths() == qd and not IsValid(p.ph_prop) and not IsValid(q.ph_prop),
                "spectating clears both disguises without a death")
        end)
    end)
end

hook.Add("InitPostEntity", "PH37Test", function()
    if GetHostName() ~= "PH-Interactions-Test" or game.GetMap() ~= "gm_flatgrass" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm, cfg = GAMEMODE, GAMEMODE.PHConfig
    local draft = table.Copy(cfg.values)
    draft.hide, draft.pause, draft.reward, draft.penalty = 3, 3, 17, 5
    draft.hunterHealth, draft.hunterGrenades = 125, 2
    assert(cfg.apply(draft, cfg.version))
    later(1, function()
        if #player.GetAll() > 0 then return end
        for i = 1, 4 do player.CreateNextBot("Interaction" .. i) end
    end)
    local seen, original, unlock = 0
    timer.Create("PH37Ready", 0.1, 500, function()
        if #player.GetHumans() > 0 then timer.Remove("PH37Ready") return end
        local round = GetGlobalInt("RoundNumber")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") or round == seen then return end
        assert(round == seen + 1)
        seen = round
        local h, p = team.GetPlayers(TEAM_HUNTERS), team.GetPlayers(TEAM_PROPS)
        if round == 1 then
            assert(#h == 2 and #p == 2)
            original = h
            hunt(gm, h[1], h[2], p[1], p[2])
            draft.hide = 6
            assert(cfg.apply(draft, cfg.version))
        elseif round == 2 then
            assert(#h == 2 and #p == 2 and table.HasValue(original, p[1]) and table.HasValue(original, p[2]))
            unlock = GetGlobalFloat("RoundStartTime") + HUNTER_BLINDLOCK_TIME
            leaveDuringHiding(gm, h[1], h[2], p[1], p[2])
        else
            timer.Remove("PH37Ready")
            assert(#h == 1 and #p == 1 and #team.GetPlayers(TEAM_SPECTATOR) == 2)
            local hunter = h[1]
            check(hunter:Health() == 80 and hunter:GetAmmoCount("SMG1_Grenade") == 0 and IsValid(p[1].ph_prop),
                "only the rebalanced pair spawn with the queued loadout")
            assert(unlock > CurTime(), "expected the previous timer during this round")
            later(unlock - CurTime() + 0.4, function()
                check(hunter.PHHunterHiding and hunter:IsFrozen(), "old timer cannot release the new Hunter early")
            end)
            later(HUNTER_BLINDLOCK_TIME + 0.4, function()
                check(gm:InRound() and not hunter.PHHunterHiding and not hunter:IsFrozen(),
                    "current round releases on schedule")
                print("[PH37] DONE")
            end)
        end
    end)
end)
