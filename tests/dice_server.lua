-- Disposable dedicated server only. See the exact launch conditions below.
-- Seed garrysmod/data/prop_hunt_dice_test.txt with phase-5-5-qa, no newline.
if not SERVER or not game.IsDedicated() then return end

local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and game.GetMap() == "gm_flatgrass"
        and GetHostName() == "PH-Dice-Test" and GetConVar("sv_lan"):GetBool()
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27184
        and #player.GetHumans() == 0 and file.Read("prop_hunt_dice_test.txt", "DATA") == "phase-5-5-qa"
end

local function check(ok, label)
    assert(ok, label)
    print("[PH55] PASS " .. label)
end

local function inspect(gm)
    local h, p = team.GetPlayers(TEAM_HUNTERS)[1], team.GetPlayers(TEAM_PROPS)[1]
    assert(IsValid(h) and IsValid(p) and h:IsBot() and p:IsBot() and h:Alive() and p:Alive(), "bot roster")
    assert(not h.PHHunterHiding and not h:IsFrozen() and gm:HasLiveDisguise(p), "round not ready")
    check(not gm:RollDice(h) and not gm:RollDice(p), "bots cannot roll")

    -- Seed fixed outcomes only for these bots. Use the production handlers
    -- for applying, consuming and clearing each effect.
    local function apply(pl, index)
        assert(not gm.PHDiceActive[pl], "previous effect still active")
        local effect = gm.PHDice.effects[index]
        gm.PHDiceActive[pl] = {
            round=gm.PHRoundGeneration, team=pl:Team(), index=index, deadline=CurTime()+12,
            restore=gm:ApplyDiceMovement(pl, effect)
        }
        assert(gm:GetDiceEffect(pl) == effect, "inactive " .. effect.name)
    end

    local function movement(pl, index, speed, power)
        local walk, run, jump = pl:GetWalkSpeed(), pl:GetRunSpeed(), pl:GetJumpPower()
        apply(pl, index)
        local scaled = math.abs(pl:GetWalkSpeed() - walk*speed) < 0.01
            and math.abs(pl:GetRunSpeed() - run*speed) < 0.01
            and math.abs(pl:GetJumpPower() - jump*power) < 0.01
        gm:ClearDiceEffect(pl)
        check(scaled and pl:GetWalkSpeed() == walk and pl:GetRunSpeed() == run
            and pl:GetJumpPower() == jump, gm.PHDice.effects[index].name .. " applies and restores")
    end
    movement(h, 1, 1.2, 1)
    movement(p, 2, 0.8, 1)
    movement(p, 3, 1, 1.2)
    movement(h, 4, 1, 0.8)

    local up, down = gm.PHDice.effects[9].health, gm.PHDice.effects[10].health
    local hp = h:Health()
    check(gm:ApplyDiceHealth(h, down) and h:Health() == hp-15
        and gm:ApplyDiceHealth(h, up) and h:Health() == hp and not gm:ApplyDiceHealth(h, up),
        "Hunter HP changes instantly and respects the cap")
    hp = p.ph_prop.health
    check(gm:ApplyDiceHealth(p, down) and p.ph_prop.health == hp-15 and p:Health() == hp-15
        and gm:ApplyDiceHealth(p, up) and p.ph_prop.health == hp and p:Health() == hp,
        "Prop HP changes the disguise and owner together")
    for _,index in ipairs({13,14}) do
        local previous = p:GetGravity()
        local expected = (previous == 0 and 1 or previous) * gm.PHDice.effects[index].gravity
        apply(p, index)
        local scaled = math.abs(p:GetGravity()-expected) < 0.0001
        gm:ClearDiceEffect(p)
        check(scaled and p:GetGravity() == previous, gm.PHDice.effects[index].name .. " applies and restores")
    end

    local function damage(index, amount)
        local before = p.ph_prop.health
        apply(p, index)
        p.ph_prop:TakeDamage(8, h, h)
        check(p.ph_prop.health == before-amount and p:Health() == math.ceil(before-amount)
            and gm:GetDiceEffect(p), gm.PHDice.effects[index].name .. " scales a Hunter hit")
        gm:ClearDiceEffect(p)
    end
    damage(5, 6)
    damage(6, 10)
    for _,index in ipairs({11,12}) do
        local before = p.ph_prop.health
        apply(h, index)
        p.ph_prop:TakeDamage(10, h, h)
        local amount = index == 11 and 12 or 8
        check(math.abs(p.ph_prop.health-(before-amount)) < 0.0001 and gm:GetDiceEffect(h),
            gm.PHDice.effects[index].name .. " scales Hunter damage")
        gm:ClearDiceEffect(h)
    end
    local combined = p.ph_prop.health
    apply(p, 5)
    apply(h, 11)
    p.ph_prop:TakeDamage(10, h, h)
    check(p.ph_prop.health == combined-9 and p:Health() == combined-9, "Hunter and Prop modifiers multiply once")
    gm:ResetDiceEffects()

    local barrel = ents.Create("prop_physics")
    barrel:SetModel("models/props_c17/oildrum001.mdl")
    barrel:SetPos(Vector(350, 600, -11740))
    barrel:Spawn()
    barrel:Activate()
    barrel:GetPhysicsObject():EnableMotion(false)
    local function shot(cost, label)
        local before, hits = h:Health(), 0
        h:FireBullets({
            Src=barrel:WorldSpaceCenter()-Vector(120,0,0), Dir=Vector(1,0,0), Spread=vector_origin,
            Num=8, Damage=2, Force=1, Tracer=0,
            Callback=function(_, tr) if tr.Entity == barrel then hits=hits+1 end end
        })
        check(hits == 8 and h:Health() == before-cost and not gm.PHDiceActive[h], label)
    end
    apply(h, 7)
    local before = p:Health()
    p.ph_prop:TakeDamage(4, h, h)
    check(p:Health() == before-4 and gm:GetDiceEffect(h), "a real disguise preserves Free Pass")
    shot(0, "Free Pass waives all pellets on one target")
    shot(5, "next shell pays one normal penalty")
    apply(h, 8)
    shot(10, "Double Trouble doubles one penalty")
    shot(5, "following shell pays one normal penalty")
    barrel:Remove()

    local walk, power = h:GetWalkSpeed(), p:GetJumpPower()
    apply(h, 1)
    apply(p, 3)
    gm.PHDiceActive[h].deadline = CurTime()-1
    check(not gm:GetDiceEffect(h) and h:GetWalkSpeed() == walk and gm:GetDiceEffect(p),
        "expired roll restores only its owner")
    gm:ResetDiceEffects()
    check(not gm:GetDiceEffect(p) and p:GetJumpPower() == power, "round reset restores remaining rolls")
end

hook.Add("InitPostEntity", "PH55Test", function()
    if not isolated() or #player.GetAll() > 0 then return end
    local gm, cfg = GAMEMODE, GAMEMODE.PHConfig
    local draft = table.Copy(cfg.values)
    draft.hide, draft.pause, draft.penalty, draft.hunterHealth = 3, 3, 5, 100
    assert(cfg.apply(draft, cfg.version))
    timer.Simple(1, function()
        if not isolated() or #player.GetAll() > 0 then return end
        player.CreateNextBot("DiceA")
        player.CreateNextBot("DiceB")
    end)
    local timeout = CurTime() + 45
    timer.Create("PH55Ready", 0.25, 0, function()
        if not isolated() then timer.Remove("PH55Ready") return end
        if CurTime() > timeout then
            timer.Remove("PH55Ready")
            print("[PH55] FAIL waiting for bots and Hunter release")
            return
        end
        if not gm:InRound() or not timer.Exists("RoundEndTimer")
            or CurTime() - GetGlobalFloat("RoundStartTime") < 3.5 then return end
        timer.Remove("PH55Ready")
        local ok, err = pcall(inspect, gm)
        if not ok then gm:ResetDiceEffects() end
        print(ok and "[PH55] DONE" or "[PH55] FAIL " .. tostring(err))
    end)
end)
