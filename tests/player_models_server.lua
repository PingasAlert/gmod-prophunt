-- Disposable local dedicated server only. Seed data/prop_hunt_model_test.txt
-- with model-test-ready (no newline) and run with +sv_hibernate_think 1.
if not SERVER or not game.IsDedicated() then return end

local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and game.GetMap() == "gm_flatgrass"
        and GetHostName() == "PH-Model-Test" and GetConVar("sv_lan"):GetBool()
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27184
        and #player.GetHumans() == 0 and file.Read("prop_hunt_model_test.txt", "DATA") == "model-test-ready"
end

local models = {
    "models/player/kleiner.mdl",
    "models/player/combine_soldier.mdl",
    "models/player/group01/female_01.mdl"
}
local canModel = "models/props_junk/PopCan01a.mdl"
local function pass(label) print("[PHPM] PASS " .. label) end

local function inspect(gm, hunter, pl)
    local prop = pl.ph_prop
    local low, high = pl:GetHull()
    local armIDs = {}
    local function shot(point, label, gap)
        local axis = prop:GetForward() * 96
        local tr = util.TraceLine({start=point-axis, endpos=point+axis, mask=MASK_SHOT,
            ignoreworld=true, filter=function(ent) return ent==prop or ent==pl end})
        local expected = gap and not tr.Hit or not gap and tr.Entity==prop
        assert(expected, label .. " at " .. tostring(prop:WorldToLocal(point)) .. " hit " .. tostring(tr.Entity))
    end
    local function bone(name, arm)
        local id = assert(prop:LookupBone("ValveBiped.Bip01_"..name), "missing "..name)
        local matrix = assert(prop:GetBoneMatrix(id), "missing matrix "..name)
        if arm then
            armIDs[id]=name
            -- A twisted limb can still pass every joint position and shot test.
            local angles = matrix:GetAngles()
            local side = name:sub(1, 1) == "L" and -1 or 1
            local outward = angles:Forward():Dot(prop:GetRight()) * side
            local right = name:sub(-4) == "Hand" and -prop:GetUp() or prop:GetForward()
            local roll = angles:Right():Dot(right)
            assert(outward > 0.9 and roll > 0.9,
                ("%s orientation, outward %.3f, roll %.3f"):format(name, outward, roll))
        end
        return matrix:GetTranslation()
    end
    local function standing(path, hp)
        assert(prop:GetModel():lower()==path and prop.PHDefaultModel:lower()==path, "unexpected "..prop:GetModel())
        assert(not prop.PHShape and prop:GetSolid()==SOLID_BBOX and prop:IsLagCompensated(), "standing collision")
        local a,b = pl:GetHull()
        assert(a==low and b==high and not pl.PHHullHeight and pl.PHOwnerCollision, "standing hull")
        assert(prop.health==hp and prop.max_health==100 and pl:Health()==hp, "standing health")
        armIDs = {}
        for _, side in ipairs({"L_", "R_"}) do
            local shoulder = bone(side.."UpperArm", true)
            local elbow = bone(side.."Forearm", true)
            local wrist = bone(side.."Hand", true)
            local span = (wrist-shoulder):Dot(prop:GetRight()) * (side=="L_" and -1 or 1)
            assert(span>18 and math.abs(wrist.z-shoulder.z)<3 and math.abs(elbow.z-shoulder.z)<3,
                ("%sarm span %.2f, heights %.2f/%.2f/%.2f"):format(side,span,shoulder.z,elbow.z,wrist.z))
            local arm = (elbow+wrist)/2
            shot(arm,side.."forearm")
            shot(arm-Vector(0,0,15),side.."air below forearm",true)
            shot((bone(side.."Calf")+bone(side.."Foot"))/2,side.."calf")
        end
        shot((bone("Spine2")+bone("Spine4"))/2,"chest")
        pass(path .. " T-pose, arm gaps, legs, chest and health " .. hp)
    end

    local can = ents.Create("prop_physics")
    can:SetModel(canModel)
    can:SetPos(pl:GetPos()+Vector(0,0,160))
    can:Spawn()
    can:GetPhysicsObject():EnableMotion(false)
    local function copied()
        assert(prop.PHShape and prop:GetModel():lower()==canModel:lower(), "model changed by stale pose timer")
        assert(prop:GetSolid()==SOLID_VPHYSICS and prop.health==0.75 and pl:Health()==1, "can health or solid")
        for id, name in pairs(armIDs) do
            local a = prop:GetManipulateBoneAngles(id)
            assert(not a or a==angle_zero, name.." still rotated on can: "..tostring(a))
        end
        shot(prop:LocalToWorld(prop:OBBCenter()),"can centre")
        shot(pl:GetPos()+Vector(0,0,45),"air above can",true)
    end
    local function copy() assert(gm:TryPropDisguise(pl,can)) end
    local function reset(path)
        assert(util.IsValidModel(path), "unavailable "..path)
        prop.PHDefaultModel = path
        assert(gm:ResetDefaultProp(pl))
    end

    standing(models[1],100)
    prop:TakeDamage(25,hunter,hunter)
    assert(prop.health==75 and pl:Health()==75, "initial damage")
    copy()
    local stage = 0
    return function()
        assert(gm:HasLiveDisguise(pl) and pl.ph_prop==prop, "lost test actor")
        stage = stage+1
        if stage==7 then
            copied()
            -- Copy again in the same tick as reset, before the deferred pose.
            reset(models[1])
            copy()
        elseif stage==8 then
            copied()
            assert(gm:SelectorUsesLeft(pl)==1, "unexpected selector count")
            pass("copies clear arm offsets and reject stale pose timers")
            can:Remove()
            return true
        elseif stage%2==1 then
            copied()
            reset(models[(stage+1)/2])
        else
            standing(models[stage/2],75)
            copy()
        end
    end
end

hook.Add("InitPostEntity","PHModelTest",function()
    if not isolated() or #player.GetAll()>0 then return end
    local gm, cfg = GAMEMODE, GAMEMODE.PHConfig
    local draft = table.Copy(cfg.values)
    draft.hide, draft.pause = 3, 3
    if not cfg.apply(draft,cfg.version) then print("[PHPM] FAIL setup") return end
    timer.Simple(1,function()
        if not isolated() or #player.GetAll()>0 then return end
        player.CreateNextBot("ModelA")
        player.CreateNextBot("ModelB")
    end)
    local deadline, step = CurTime()+45
    local function tick()
        assert(CurTime()<deadline, "timeout waiting for ready bots")
        if step then return step() end
        if not gm:InRound() or not timer.Exists("RoundEndTimer")
            or CurTime()-GetGlobalFloat("RoundStartTime")<3.5 then return end
        local h,p = team.GetPlayers(TEAM_HUNTERS)[1],team.GetPlayers(TEAM_PROPS)[1]
        if not IsValid(h) or not IsValid(p) or not h:IsBot() or not p:IsBot() or not h:Alive()
            or h.PHHunterHiding or not gm:HasLiveDisguise(p) or not p:IsOnGround() then return end
        p:RemoveFlags(FL_DUCKING)
        step = inspect(gm,h,p)
    end
    timer.Create("PHModelTest",0.3,0,function()
        if not isolated() then timer.Remove("PHModelTest") return end
        local ok, done = pcall(tick)
        if ok and not done then return end
        timer.Remove("PHModelTest")
        print(ok and "[PHPM] DONE" or "[PHPM] FAIL " .. tostring(done))
    end)
end)
