-- Run alone on an empty disposable gm_flatgrass server named PH-Unstuck-Test.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH215] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function place(model, pos)
    local e = ents.Create("prop_physics")
    e:SetModel("models/" .. model .. ".mdl")
    e:SetPos(pos)
    e:Spawn()
    e:GetPhysicsObject():EnableMotion(false)
    return e
end

local function inspect(gm, pl, hunter)
    local floor = util.TraceLine({start=Vector(0,500,-11800), endpos=Vector(0,500,-12500), mask=MASK_SOLID_BRUSHONLY})
    assert(floor.HitWorld and floor.HitNormal.z > 0.99)
    local pos = floor.HitPos + Vector(0,0,0.1)
    local prop = pl.ph_prop
    local function move(p, at)
        p:SetPos(at)
        p:SetLocalVelocity(vector_origin)
    end
    move(pl, pos)
    move(hunter, pos + Vector(300,0,0))
    pl:SetEyeAngles(angle_zero)
    local function reset(p)
        p.PHStuck, p.PHNextRecovery, p.PHNextUnstuckRequest = nil, nil, nil
    end
    local function remove(e)
        e:SetNotSolid(true)
        e:Remove()
    end
    local function hit(p, at)
        local a, b = p:GetHull()
        at = at or p:GetPos()
        local t = util.TraceHull({start=at, endpos=at, mins=a, maxs=b,
            mask=MASK_PLAYERSOLID, collisiongroup=COLLISION_GROUP_PLAYER_MOVEMENT, filter={p,p.ph_prop}})
        return t.StartSolid or t.AllSolid
    end
    local function obstruct(p, depth)
        local _, b = p:GetHull()
        local e = place("hunter/blocks/cube1x1x1", p:GetPos()+Vector(120,0,24))
        e:SetPos(p:GetPos()+Vector(b.x - e:OBBMins().x - depth,0,23))
        return e
    end
    -- Age only the sample in the geometry cases. The last two tests use
    -- the real clock and the installed periodic callback.
    local function attempt(p)
        reset(p)
        assert(not gm:CheckUnstuck(p) and p.PHStuck, "expected an obstruction")
        p.PHStuck.since = CurTime()-3
        return gm:CheckUnstuck(p)
    end
    local function disguised(model)
        reset(pl)
        move(pl, pos)
        local source = place(model,pos + Vector(160,100,50))
        assert(gm:TryPropDisguise(pl,source), model)
        remove(source)
        pl.lockRotation = true
    end

    check(not gm:CheckUnstuck(pl,true) and not pl.PHStuck and pl:GetPos()==pos, "standing still is safe")
    move(hunter, pos)
    check(not gm:CheckUnstuck(pl) and not pl.PHStuck, "a passable player alone cannot expose a hidden Prop")
    move(hunter, pos+Vector(300,0,0))
    move(pl, pos-Vector(0,0,2))
    check(attempt(pl) and pl:GetPos():Distance(pos)<0.5 and not hit(pl), "shallow world floor clip")

    -- Simulate a released Hunter lodged in the ceiling. The plate spans
    -- every horizontal exit, leaving only the floor underneath.
    local ground = hunter:GetPos()
    local above = ground + Vector(0,0,64)
    local ceiling = place("hunter/plates/plate2x2", ground+Vector(0,0,120))
    move(hunter, above)
    move(pl, ground)
    check(not attempt(hunter) and hunter:GetPos()==above and not hunter.PHNextRecovery,
        "ceiling recovery cannot land on a player")
    move(pl, pos)
    check(attempt(hunter) and hunter:GetPos():Distance(ground)<0.5 and not hit(hunter),
        "Hunter clears a ceiling clip by dropping onto the floor below")
    ceiling:SetPos(ground+Vector(0,0,67))
    local tight = ground+Vector(0,0,20)
    move(hunter, tight)
    check(not attempt(hunter) and hunter:GetPos()==tight and not hunter.PHNextRecovery,
        "ceiling recovery requires full standing headroom")
    remove(ceiling)
    move(hunter, ground)
    reset(hunter)
    move(pl, pos)
    prop:TakeDamage(25,hunter,hunter)

    for _, model in ipairs({"props_junk/PopCan01a", "props_interiors/VendingMachineSoda01a"}) do
        disguised(model)
        local shape = prop.PHShape
        local depth = math.min(6.5,shape.high.x*0.55)
        local e = obstruct(pl,depth)
        local moved = attempt(pl)
        local delta = pl:GetPos()-pos
        -- The physics surface can differ slightly from the block's OBB.
        -- Check actual movement clearance, including the next closer ring.
        local closer = math.max(0, -delta.x - (depth > 2 and 2 or 1))
        check(moved and delta.x < 0 and delta:Length() <= depth+2 and not hit(pl)
            and hit(pl, pos - Vector(closer,0,0)), model.." nearest clear exit")
        check(prop.PHShape==shape and pl.lockRotation and pl:GetPos():Distance(prop:GetPos()+shape.offset)<0.1,
            "preserved pose "..model)
        remove(e)
    end

    disguised("props_c17/oildrum001")
    local shape = prop.PHShape
    local hp, fraction = pl:Health(), prop.health
    local uses = gm:SelectorUsesLeft(pl)
    local face = obstruct(pl,-0.5)
    check(not gm:CheckUnstuck(pl,true) and not pl.PHStuck, "standing next to a wall is not penetration")
    remove(face)
    local sealed = place("hunter/blocks/cube1x1x1",pos+Vector(0,0,23))
    check(not attempt(pl) and pl:GetPos()==pos, "cannot escape through a solid containing the center")
    remove(sealed)
    local e = obstruct(pl,7)
    local wall = place("hunter/plates/plate2x2", pos+Vector(-100,0,30))
    wall:SetAngles(Angle(90,0,0))
    wall:SetPos(pos+Vector(-shape.high.x-wall:OBBMaxs().z-1,0,30))
    check(not hit(pl,pos-Vector(48,0,0)) and not attempt(pl) and pl:GetPos()==pos
        and not pl.PHNextRecovery, "no skipping through a thin wall to an open landing")
    remove(wall)
    move(hunter, pos - Vector(shape.high.x+17,0,0))
    check(not attempt(pl) and pl:GetPos()==pos, "nearby player blocks the only exit")
    move(hunter, pos + Vector(300,0,0))
    local midair = pos + Vector(0,0,96)
    move(pl,midair)
    e:SetPos(e:GetPos()+Vector(0,0,96))
    check(not attempt(pl) and pl:GetPos()==midair, "no midair destinations")
    remove(e)
    move(pl,pos)
    reset(pl)
    e = obstruct(pl,7)
    check(not gm:CheckUnstuck(pl) and pl.PHStuck~=nil, "auto recovery waits for a persistent obstruction")

    local function ready()
        return #player.GetHumans()==0 and IsValid(pl) and IsValid(hunter) and pl.ph_prop==prop and IsValid(prop)
    end
    timer.Simple(2.6,function()
        if not ready() then return end
        local delta = pl:GetPos()-pos
        check(pl.PHNextRecovery and delta.x < -6.9 and delta:Length()<8.5 and not hit(pl), "automatic exit into nearest clear ring")
        check(pl:Health()==hp and prop.health==fraction and prop.PHShape==shape and pl.lockRotation
            and gm:SelectorUsesLeft(pl)==uses and pl:GetPos():Distance(prop:GetPos()+shape.offset)<0.1,
            "health, disguise, rotation, selector uses and pose preserved")
        move(pl,pos)
        check(not gm:CheckUnstuck(pl,true) and pl:GetPos()==pos and not pl.PHStuck, "cooldown shared with manual recovery")
        remove(e)
        local hunterPos = hunter:GetPos()
        local block = obstruct(hunter,7)
        local chat = hook.GetTable().PlayerSay.PH_Unstuck
        check(chat(hunter,"!Unstuck")=="" and hunter.PHStuck and hunter.PHStuck.requested, "private Hunter request")
        timer.Simple(1,function()
            if not ready() then return end
            check(hunter.PHNextRecovery and hunter:GetPos().x < hunterPos.x - 6.9 and not hit(hunter),
                "Hunter recovered through the chat shortcut")
            remove(block)
            hook.Remove("StartCommand","PH215Stay")
            print("[PH215] DONE")
        end)
    end)
end

hook.Add("InitPostEntity","PH215Test",function()
    if GetHostName()~="PH-Unstuck-Test" or game.GetMap()~="gm_flatgrass" or #player.GetAll()>0 then return end
    if engine.ActiveGamemode()~="prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    gm.PHConfig.values.hide = 3
    hook.Add("StartCommand","PH215Stay",function(p, cmd)
        if not p:IsBot() then return end
        cmd:ClearButtons()
        cmd:ClearMovement()
        cmd:SetViewAngles(angle_zero)
    end)
    timer.Simple(1,function()
        if #player.GetAll()>0 then return end
        player.CreateNextBot("StuckA")
        player.CreateNextBot("StuckB")
    end)
    timer.Create("PH215Ready",0.25,160,function()
        if #player.GetHumans()>0 then timer.Remove("PH215Ready") return end
        if not gm:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PH215Ready")
        timer.Simple(3.5,function()
            if #player.GetHumans()>0 then return end
            local pl, hunter = team.GetPlayers(TEAM_PROPS)[1], team.GetPlayers(TEAM_HUNTERS)[1]
            assert(IsValid(pl) and IsValid(hunter) and pl:IsBot() and hunter:IsBot() and IsValid(pl.ph_prop))
            inspect(gm, pl, hunter)
        end)
    end)
end)
