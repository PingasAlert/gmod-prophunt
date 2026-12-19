-- Empty, disposable gm_flatgrass server only. Changes ph_rotation_support temporarily.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH2] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function inspect(gm, pl, hunter)
    local prop = pl.ph_prop
    local model = prop:GetModel()
    local low, high = pl:GetHull()
    local duckLow, duckHigh = pl:GetHullDuck()
    local bone = pl:GetManipulateBoneScale(0)
    local pose = pl:GetManipulateBonePosition(0)
    local function block(name, height)
        local e = ents.Create("prop_physics")
        e:SetModel("models/"..name..".mdl")
        e:SetPos(pl:GetPos()+Vector(0,0,height))
        e:Spawn()
        e:GetPhysicsObject():EnableMotion(false)
        return e
    end
    local can = block("props_junk/PopCan01a", 140)
    check(not gm:SelectedObjectFits(can), "small objects remain E-only")
    check(not gm:ResetDefaultProp(hunter) and not gm:ResetDefaultProp(pl)
        and gm:SelectorUsesLeft(pl)==5, "Hunter and already-default reset refused")
    prop:TakeDamage(25, hunter, hunter)
    pl:SetEyeAngles(Angle(0,63,0))
    assert(gm:TryPropDisguise(pl, can))
    pl.lockRotation = true
    local yaw = prop.PHShape.yaw
    pl:SetEyeAngles(angle_zero)
    local ceiling = block("hunter/plates/plate2x2", 45)
    local shape = prop.PHShape
    pl.PHOrbit = Angle(0,90,0)
    check(not gm:ResetDefaultProp(pl) and prop.PHShape==shape and pl.PHOrbit
        and pl.PHHullHeight<10 and pl:Health()==1 and gm:SelectorUsesLeft(pl)==5, "blocked by ceiling without mutation")
    ceiling:Remove()
    timer.Simple(0.25,function()
        if #player.GetHumans()>0 or not IsValid(pl) then return end
        local hpos = hunter:GetPos()
        hunter:SetPos(pl:GetPos()+Vector(28,0,0))
        check(not gm:ResetDefaultProp(pl) and prop.PHShape==shape and gm:SelectorUsesLeft(pl)==5,
            "blocked by another player")
        hunter:SetPos(hpos)
        local ok, msg = gm:ResetDefaultProp(pl)
        check(ok and gm:SelectorUsesLeft(pl)==4, "one use on success " .. tostring(msg))
        check(pl.ph_prop==prop and prop:GetOwner()==pl and prop:GetModel():lower()==model:lower()
            and prop:GetSkin()==0 and prop:GetSolid()==SOLID_BBOX and not prop.PHShape, "original Kleiner entity")
        check(prop.max_health==100 and pl:Health()==75 and prop.health==75, "one-HP disguise keeps exact percentage")
        local a,b = pl:GetHull()
        local c,d = pl:GetHullDuck()
        check(a==low and b==high and c==duckLow and d==duckHigh, "standing and ducking hulls restored")
        check(not pl.PHHullHeight and not pl.PHOrbit and pl.PHOwnerCollision and prop:IsLagCompensated()
            and pl:GetManipulateBoneScale(0)==bone and pl:GetManipulateBonePosition(0)==pose, "orbit, collision and bone state restored")
        check(pl.lockRotation and math.abs(math.AngleDifference(prop:GetAngles().y,yaw))<0.1, "locked yaw retained")
        check(not gm:ResetDefaultProp(pl) and gm:SelectorUsesLeft(pl)==4, "no duplicate reset")
        check(gm:TryPropDisguise(pl,can) and pl.PHHullHeight<10 and prop.health==0.75, "can copy again")
        local support = GetConVar("ph_rotation_support")
        local saved = support:GetInt()
        support:SetInt(0)
        gm:SetupPropRotation(pl)
        check(gm:ResetDefaultProp(pl) and prop:GetParent()==pl and not prop:IsLagCompensated() and not pl.lockRotation,
            "default parenting restored with lock support disabled")
        support:SetInt(saved)
        gm:SetupPropRotation(pl)
        can:Remove()
        timer.Simple(0.2, function()
            if #player.GetHumans()>0 or not IsValid(pl) or not IsValid(prop) then return end
            local at = pl:GetPos() + Vector(0,0,28)
            local tr = util.TraceLine({start=at-Vector(80,0,0), endpos=at+Vector(80,0,0),
                mask=MASK_SHOT, ignoreworld=true, filter=function(e) return e==pl or e==prop end})
            check(tr.Entity==prop and prop:IsLagCompensated(), "Kleiner lower body registers after reset")
            prop:TakeDamage(75,hunter,hunter)
            check(not pl:Alive() and not IsValid(pl.ph_prop) and not gm:ResetDefaultProp(pl), "lethal damage and dead reset")
        end)
    end)
end

hook.Add("InitPostEntity", "PHSelectorTest", function()
    if GetHostName() ~= "PH-Selector-Test" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    gm.PHConfig.values.hide = 3
    gm.PHConfig.values.pause = 3
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("PropA")
        player.CreateNextBot("PropB")
    end)
    local seen = 0
    timer.Create("PHSelectorReady", 0.25, 240, function()
        if #player.GetHumans() > 0 then timer.Remove("PHSelectorReady") return end
        local round = GetGlobalInt("RoundNumber")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") or round == seen then return end
        seen = round
        timer.Simple(3.5, function()
            if #player.GetHumans() > 0 then return end
            local p, h = team.GetPlayers(TEAM_PROPS)[1], team.GetPlayers(TEAM_HUNTERS)[1]
            assert(IsValid(p) and IsValid(h) and p:IsBot() and h:IsBot() and IsValid(p.ph_prop))
            p:RemoveFlags(FL_DUCKING)
            if round == 1 then
                inspect(gm, p, h)
            else
                timer.Remove("PHSelectorReady")
                check(gm:SelectorUsesLeft(h) == 5 and gm:SelectorUsesLeft(p) == 5, "new round restores uses")
                print("[PH2] DONE")
            end
        end)
    end)
end)
