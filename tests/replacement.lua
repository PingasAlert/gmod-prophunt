-- Run alone on an empty disposable gm_flatgrass server, hostname PH-Selector-Test.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH213] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function floorAt(x)
    local tr = util.TraceLine({
        start=Vector(x,500,-11800), endpos=Vector(x,500,-12500), mask=MASK_SOLID_BRUSHONLY
    })
    assert(tr.HitWorld and tr.HitNormal.z > 0.99, "Expected flat ground")
    return tr.HitPos
end

local function place(model, x, yaw)
    local ent = ents.Create("prop_physics")
    ent:SetModel(model)
    ent:SetAngles(Angle(0,yaw,0))
    ent:SetPos(floorAt(x) + Vector(0,0,100))
    ent:Spawn()
    ent:GetPhysicsObject():EnableMotion(false)
    ent:SetPos(floorAt(x) + Vector(0,0,0.1-ent:OBBMins().z))
    return ent
end

local function inspect(gm, pl, hunter)
    local model = "models/props_c17/oildrum001.mdl"
    local target = place(model,86,90)
    local obstacle = place("models/hunter/blocks/cube05x2x025.mdl",43,0)
    local prop = pl.ph_prop
    pl:SetPos(floorAt(0) + Vector(0,0,2))
    pl:SetLocalVelocity(vector_origin)
    local buttons = 0
    local function aim()
        return (target:WorldSpaceCenter() - pl:EyePos()):Angle()
    end
    hook.Add("StartCommand","PH213Aim",function(p, cmd)
        if p ~= pl or not IsValid(target) then return end
        cmd:SetButtons(buttons)
        cmd:ClearMovement()
        cmd:SetViewAngles(aim())
        p:SetEyeAngles(aim())
    end)
    local function ready()
        return #player.GetHumans()==0 and IsValid(pl) and pl:Alive() and pl.ph_prop==prop
    end
    timer.Simple(0.5,function()
        if not ready() then return end
        assert(pl:IsOnGround() and not pl:Crouching() and not pl.lockRotation)
        pl:SetEyeAngles(aim())
        prop:TakeDamage(20,hunter,hunter)
        local uses, pos, hp = gm:SelectorUsesLeft(pl), pl:GetPos(), prop.health
        local function untouched()
            return IsValid(target) and not target:IsMarkedForDeletion() and pl:GetPos():Distance(pos)<0.5
                and not prop.PHShape and prop.health==hp and not pl.lockRotation and gm:SelectorUsesLeft(pl)==uses
        end
        check(not gm:ReplaceLookedAtProp(hunter), "Hunter rejected")
        check(not gm:ReplaceLookedAtProp(pl) and untouched(), "low obstacle blocks travel without spending a use")
        obstacle:Remove()
        timer.Simple(0.25,function()
            if not ready() then return end
            pl:SetEyeAngles(aim())
            table.insert(BANNED_PROP_MODELS,model:upper())
            local denied = not gm:ReplaceLookedAtProp(pl)
            table.remove(BANNED_PROP_MODELS)
            check(denied and untouched(), "ban leaves source, player and quota unchanged")
            target:SetName("linked_to_map_logic")
            check(not gm:ReplaceLookedAtProp(pl) and untouched(), "named objects protected")
            target:SetName("")
            local function replace(index, yaw)
                pl:SetEyeAngles(aim())
                local before = target:GetPos()
                local ok, msg
                if index == 1 then
                    -- The Hunter's near edge is 6 units off the sightline.
                    -- Only the travelling barrel overlaps, neither endpoint does.
                    local original = hunter:GetPos()
                    local crossing = floorAt(43) + Vector(0,22,0.1)
                    hunter:SetPos(crossing)
                    hunter:SetLocalVelocity(vector_origin)
                    local eye = pl:EyePos()
                    local sight = util.TraceLine({start=eye, endpos=eye + pl:EyeAngles():Forward()*160,
                        filter={pl,prop}, mask=MASK_SOLID})
                    check(hunter:Alive() and not hunter:IsObserver() and hunter:GetPos():Distance(crossing)<1
                        and sight.Entity==target, "Hunter in the barrel's path leaves the target visible")
                    ok, msg = gm:ReplaceLookedAtProp(pl)
                    check(not ok and untouched() and target:IsSolid(), "Hunter blocks travel without spending a use")
                    hunter:SetPos(original)
                end
                -- Retry the same target once clear. If the blocked attempt
                -- incorrectly succeeded, continue checking that result safely.
                if not ok then ok, msg = gm:ReplaceLookedAtProp(pl) end
                check(ok and (not IsValid(target) or target:IsMarkedForDeletion()), "target removed " .. tostring(msg))
                check(ok and prop:GetModel():lower()==model and prop:GetPos():Distance(before)<1
                    and (pl:GetPos()-prop.PHShape.offset):Distance(prop:GetPos())<0.1, "occupied target position")
                check(pl.lockRotation and math.abs(math.AngleDifference(prop:GetAngles().y,yaw))<0.1, "target yaw locked")
                check(math.abs(prop.health/prop.max_health-0.8)<0.001 and gm:SelectorUsesLeft(pl)==uses-index,
                    "health fraction and exactly one use per replacement")
            end
            replace(1,90)
            target = place(model,172,-30)
            timer.Simple(0.5,function()
                if not ready() then return end
                replace(2,-30)
                local function shortcut(i, key)
                    if not ready() then return end
                    target = place(model,86*i,0)
                    timer.Simple(0.4,function()
                        buttons = bit.bor(IN_WALK,key)
                        timer.Simple(0.15,function()
                            buttons = 0
                            check((not IsValid(target) or target:IsMarkedForDeletion())
                                and math.abs(pl:GetPos().x - 86*i)<1 and gm:SelectorUsesLeft(pl)==uses-i,
                                key==IN_USE and "Walk + Use replaces once" or "Walk + Attack replaces once")
                            if key==IN_USE then shortcut(4,IN_ATTACK) return end
                            hook.Remove("StartCommand","PH213Aim")
                            print("[PH213] DONE")
                        end)
                    end)
                end
                shortcut(3,IN_USE)
            end)
        end)
    end)
end

hook.Add("InitPostEntity","PH213Test",function()
    if GetHostName()~="PH-Selector-Test" or game.GetMap()~="gm_flatgrass" or #player.GetAll()>0 then return end
    if engine.ActiveGamemode()~="prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    gm.PHConfig.values.hide = 3
    timer.Simple(1,function()
        if #player.GetAll()>0 then return end
        player.CreateNextBot("ReplaceA")
        player.CreateNextBot("ReplaceB")
    end)
    timer.Create("PH213Ready",0.25,120,function()
        if #player.GetHumans()>0 then timer.Remove("PH213Ready") return end
        if not gm:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PH213Ready")
        timer.Simple(3.5,function()
            if #player.GetHumans()>0 then return end
            local p, h = team.GetPlayers(TEAM_PROPS)[1], team.GetPlayers(TEAM_HUNTERS)[1]
            assert(IsValid(p) and IsValid(h) and p:IsBot() and h:IsBot() and IsValid(p.ph_prop))
            inspect(gm,p,h)
        end)
    end)
end)
