-- Run only on a disposable, empty gm_flatgrass server. No changes are saved.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH32] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function spawn(class, model, y)
    local ent = ents.Create(class)
    ent:SetModel("models/" .. model .. ".mdl")
    ent:SetPos(Vector(350,y,-11740))
    ent:Spawn()
    ent:Activate()
    if IsValid(ent:GetPhysicsObject()) then ent:GetPhysicsObject():EnableMotion(false) end
    return ent
end

local function inspect(gm, h, p, barrel)
    if #player.GetHumans()>0 or not IsValid(h) or not IsValid(p) then return end
    assert(h:IsBot() and p:IsBot() and h:Alive() and p:Alive() and not h:IsFrozen())
    local other=spawn("prop_physics_multiplayer","props_c17/oildrum001",665)
    local door=spawn("prop_door_rotating","props_c17/door01_left",900)
    assert(other:GetClass()=="prop_physics_multiplayer")
    local function penalty(n)
        local config=gm.PHConfig
        local values=table.Copy(config.values)
        values.penalty=n
        assert(config.apply(values,config.version))
    end
    local function cost(label, expected, fn)
        local before=h:Health()
        fn()
        local lost=before-h:Health()
        check(lost==expected, label.." ("..lost.." HP)")
    end
    local function fire(center,count,spread)
        local hits={}
        h:FireBullets({
            Src=center-Vector(120,0,0), Dir=Vector(1,0,0), Spread=spread or vector_origin,
            Num=count, Damage=2, Force=1, Tracer=0,
            Callback=function(_,tr)
                if IsValid(tr.Entity) then hits[tr.Entity]=(hits[tr.Entity] or 0)+1 end
            end
        })
        return hits
    end
    local function shot(ent)
        assert(fire(ent:WorldSpaceCenter(),1)[ent]==1,"expected to hit "..ent:GetClass())
    end

    cost("rotating door",0,function() shot(door) end)
    cost("zero damage",0,function() barrel:TakeDamage(0,h,h) end)
    cost("cancelled damage",0,function()
        hook.Add("EntityTakeDamage","PH32Cancel",function(ent) if ent==barrel then return true end end)
        shot(barrel)
        hook.Remove("EntityTakeDamage","PH32Cancel")
    end)
    barrel:SetNoDraw(true)
    cost("hidden object",0,function() shot(barrel) end)
    barrel:SetNoDraw(false)
    cost("normal barrel",5,function() shot(barrel) end)
    cost("multiplayer barrel",5,function() shot(other) end)
    cost("eight pellets on one target",5,function()
        assert(fire(barrel:WorldSpaceCenter(),8)[barrel]==8)
    end)
    -- A wide pattern alternates between the barrels, yielding multiple
    -- damage reports per object. Both this and the next shot run in one tick.
    cost("spread across two targets",10,function()
        local hits=fire(barrel:WorldSpaceCenter()+Vector(0,32,0),64,Vector(0.55,0.05,0))
        assert((hits[barrel] or 0)>1 and (hits[other] or 0)>1,"spread must hit both targets repeatedly")
    end)
    cost("independent follow-up shot",5,function() shot(barrel) end)
    cost("blast covering both barrels",10,function()
        util.BlastDamage(h,h,Vector(305,633,-11720),110,30)
    end)
    cost("genuine disguise",0,function()
        local before=p:Health()
        p.ph_prop:TakeDamage(1,h,h)
        assert(p:Health()==before-1,"disguise must take damage")
    end)
    penalty(0)
    cost("disabled penalty",0,function() shot(barrel) end)
    check(gm.Help:find("penalty is disabled",1,true),"help shows disabled penalty")
    penalty(9)
    cost("live penalty change",9,function() barrel:TakeDamage(1,h,h) end)
    check(gm.Help:find("9 HP",1,true),"help shows live amount")
    penalty(5)
    local deaths,frags=h:Deaths(),h:Frags()
    local hs,ps=team.GetScore(TEAM_HUNTERS),team.GetScore(TEAM_PROPS)
    h:SetHealth(4)
    util.BlastDamage(h,h,Vector(305,633,-11720),110,30)
    check(not h:Alive() and h:Deaths()==deaths+1 and h:Frags()==frags-1,"one lethal self-kill")
    timer.Simple(0.5,function()
        if #player.GetHumans()>0 or not IsValid(h) then return end
        check(not gm:InRound() and team.GetScore(TEAM_HUNTERS)==hs and team.GetScore(TEAM_PROPS)==ps+1,
            "last Hunter death awards one Prop win")
        print("[PH32] DONE")
    end)
end

-- Exercise the actual weapon as well as the controlled FireBullets patterns.
local function shotgun(gm,h,p,barrel)
    if #player.GetHumans()>0 or not IsValid(h) or not h:Alive() then return end
    local floor=util.TraceLine({start=Vector(0,500,-11800),endpos=Vector(0,500,-12500),mask=MASK_SOLID_BRUSHONLY})
    assert(floor.HitWorld)
    h:SetPos(floor.HitPos+Vector(0,0,1))
    h:SetLocalVelocity(vector_origin)
    local target=spawn("prop_physics","props_c17/oildrum001",1200)
    target:SetPos(floor.HitPos+Vector(95,0,42))
    local gun=h:GetWeapon("weapon_shotgun")
    local hp,clip,start=h:Health(),gun:Clip1(),CurTime()
    hook.Add("StartCommand","PH32Shot",function(w,cmd)
        if w~=h or #player.GetHumans()>0 then return end
        cmd:ClearMovement()
        cmd:ClearButtons()
        cmd:SetViewAngles(angle_zero)
        h:SetEyeAngles(angle_zero)
        if h:GetActiveWeapon()~=gun then cmd:SelectWeapon(gun) end
        if CurTime()-start>1.25 and gun:Clip1()==clip then cmd:SetButtons(IN_ATTACK) end
    end)
    timer.Simple(2,function()
        hook.Remove("StartCommand","PH32Shot")
        if #player.GetHumans()>0 or not IsValid(h) or not IsValid(gun) then return end
        check(gun:Clip1()==clip-1 and h:Health()==hp-5,"one shotgun shell costs one penalty")
        inspect(gm,h,p,barrel)
    end)
end

hook.Add("InitPostEntity","PH32Test",function()
    if GetHostName()~="PH-Penalty-Test" or game.GetMap()~="gm_flatgrass" or #player.GetAll()>0 then return end
    if engine.ActiveGamemode()~="prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm=GAMEMODE
    gm.PHConfig.values.hide=3
    gm.PHConfig.values.pause=3
    gm.PHConfig.values.penalty=5
    timer.Simple(1,function()
        if #player.GetAll()>0 then return end
        player.CreateNextBot("PenaltyA")
        player.CreateNextBot("PenaltyB")
    end)
    timer.Create("PH32Ready",0.1,600,function()
        if #player.GetHumans()>0 then timer.Remove("PH32Ready") return end
        if not gm:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PH32Ready")
        local h,p=team.GetPlayers(TEAM_HUNTERS)[1],team.GetPlayers(TEAM_PROPS)[1]
        assert(IsValid(h) and IsValid(p) and h:IsBot() and p:IsBot())
        local barrel=spawn("prop_physics","props_c17/oildrum001",600)
        local before=h:Health()
        barrel:TakeDamage(1,h,h)
        check(h:IsFrozen() and h:Health()==before,"no charge during hiding")
        timer.Simple(3.5,function() shotgun(gm,h,p,barrel) end)
    end)
end)
