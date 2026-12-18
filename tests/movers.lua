-- Run on a disposable gm_flatgrass server only. See docs/disguises.md.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH29] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function block(model, pos)
    local ent = ents.Create("prop_physics")
    ent:SetModel("models/" .. model .. ".mdl")
    ent:SetPos(pos)
    ent:Spawn()
    ent:GetPhysicsObject():EnableMotion(false)
    return ent
end

-- Supply a model for each brush entity so the fixture needs no custom BSP.
local function mover(kind, pos)
    if kind == "swing" then
        local ent = ents.Create("prop_door_rotating")
        ent:SetModel("models/props_c17/door01_left.mdl")
        ent:SetPos(pos)
        ent:SetKeyValue("speed", "100")
        ent:SetKeyValue("opendir", "1")
        ent:SetKeyValue("returndelay", "-1")
        ent:Spawn()
        ent:Activate()
        return ent
    end
    local door = kind == "door" or kind == "blocked"
    local ent = ents.Create(door and "func_door" or "func_movelinear")
    ent:SetModel(door and "models/hunter/blocks/cube05x2x025.mdl" or "models/hunter/plates/plate3x3.mdl")
    ent:SetKeyValue("movedir", kind == "lift" and "-90 0 0" or "0 0 0")
    ent:SetKeyValue("speed", "96")
    if door then
        ent:SetKeyValue("wait", "-1")
        ent:SetKeyValue("lip", "-80")
    else
        ent:SetKeyValue("movedistance", "96")
    end
    ent:SetPos(pos)
    ent:Spawn()
    ent:Activate()
    return ent
end

local function inspect(pl)
    local gm = GAMEMODE
    local button = ents.Create("func_button")
    for _, class in ipairs({"prop_door_rotating", "func_door_rotating", "func_door"}) do
        local door = ents.Create(class)
        pl.last_door_time = nil
        check(gm:PlayerUse(pl, button) and gm:PlayerUse(pl, door)
            and not gm:PlayerUse(pl, door) and gm:PlayerUse(pl, button), class .. " cooldown")
        pl.last_door_time = CurTime() - 1
        check(gm:PlayerUse(pl, door), class .. " cooldown expires")
        door:Remove()
    end
    button:Remove()

    local origin = Vector(0,500,-11650)
    local floor = block("hunter/plates/plate6x6", origin - Vector(0,0,100))
    local ground = floor:GetPos() + Vector(0,0,floor:OBBMaxs().z)
    local group = pl:GetCollisionGroup()
    local cases = {}
    for _, model in ipairs({"props_junk/PopCan01a", "props_c17/oildrum001", "props_interiors/VendingMachineSoda01a"}) do
        for _, kind in ipairs({"lift","platform","door","blocked","swing"}) do
            table.insert(cases, {model,kind})
        end
    end
    hook.Add("StartCommand","PH29Stay",function(p,cmd)
        if not p:IsBot() then return end
        cmd:ClearMovement()
        cmd:ClearButtons()
        cmd:SetViewAngles(angle_zero)
        p:SetEyeAngles(angle_zero)
    end)

    local function run()
        if #player.GetHumans() > 0 or not IsValid(pl) or not pl:Alive() then
            check(false, "test interrupted")
            return
        end
        local case = table.remove(cases,1)
        if not case then
            hook.Remove("StartCommand","PH29Stay")
            floor:Remove()
            print("[PH29] DONE")
            return
        end
        local model, kind = unpack(case)
        local label = model .. " " .. kind
        local door = kind == "door" or kind == "blocked" or kind == "swing"
        pl:SetPos((door and ground or origin) + Vector(0,0,6))
        pl:SetLocalVelocity(vector_origin)
        pl:SetEyeAngles(angle_zero)
        pl.lockRotation = false
        local source = block(model, origin + Vector(0,300,0))
        assert(gm:TryPropDisguise(pl,source),label)
        source:Remove()
        pl.lockRotation = kind == "lift" or kind == "blocked"
        local pos = door and ground + Vector(-48,0,6) or origin
        if kind == "swing" then pos = ground + Vector(-32,0,55) end
        local ent = mover(kind, pos)
        local wall
        if kind == "blocked" then
            wall = block("hunter/blocks/cube1x1x1",ground + Vector(80,0,24))
        end
        local start = ent:GetPos()
        timer.Simple(0.4,function()
            local feet = pl:GetPos()
            local _, hull = pl:GetHull()
            local valid = pl:IsOnGround() and pl:GetCollisionGroup() == group
                and pl:OBBMaxs():Distance(hull) < 0.1 and (door or pl:GetGroundEntity()==ent)
            local worst = 0
            hook.Add("Tick","PH29Follow",function()
                local prop = pl.ph_prop
                if not IsValid(prop) then valid=false return end
                local offset = prop:GetPos() + prop.PHShape.offset
                worst = math.max(worst, offset:Distance(pl:GetPos()))
                if math.abs(math.AngleDifference(prop:GetAngles().y,0)) > 0.1 then valid=false end
            end)
            local function finish()
                hook.Remove("Tick","PH29Follow")
                check(valid and worst < 0.05 and pl:Alive(), label .. " (pose error " .. math.Round(worst,3) .. ")")
                ent:Remove()
                if wall then wall:Remove() end
                timer.Simple(0.05,run)
            end
            ent:Fire("Open")
            timer.Simple(1.3,function()
                local travel = ent:GetPos() - start
                local delta = pl:GetPos() - feet
                if kind == "swing" then
                    -- The panel can stop against a Prop or push it clear.
                    local angle = math.abs(ent:GetAngles().y)
                    local low, high = pl:GetHull()
                    local tr = util.TraceHull({
                        start=pl:GetPos(), endpos=pl:GetPos(), mins=low, maxs=high,
                        mask=MASK_PLAYERSOLID, filter=function(e) return e==ent end
                    })
                    valid = valid and angle > 0 and (angle < 89 or delta:Length() > 1) and not tr.StartSolid
                    ent:Fire("Close")
                    timer.Simple(1.3,function()
                        valid = valid and math.abs(ent:GetAngles().y) < 0.1
                        finish()
                    end)
                    return
                end
                if door then
                    local front = ent:GetPos().x + ent:OBBMaxs().x
                    valid = valid and delta.x > 1 and travel.x > 1 and pl:GetPos().x-hull.x >= front-0.5
                    if wall then
                        valid = valid and pl:GetPos().x+hull.x <= wall:GetPos().x + wall:OBBMins().x + 0.5
                    end
                    finish()
                    return
                end
                valid = valid and math.abs(travel:Length()-96)<0.1 and delta:Distance(travel)<0.1
                    and pl:GetGroundEntity()==ent
                ent:Fire("Close")
                timer.Simple(1.3,function()
                    valid = valid and ent:GetPos():Distance(start)<0.1 and pl:GetPos():Distance(feet)<0.1
                        and pl:GetGroundEntity()==ent
                    finish()
                end)
            end)
        end)
    end
    run()
end

hook.Add("InitPostEntity","PH29Movers",function()
    if GetHostName()~="PH-Mover-Test" or #player.GetAll()>0 or game.GetMap()~="gm_flatgrass" then return end
    if engine.ActiveGamemode()~="prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    timer.Simple(1,function()
        if #player.GetAll()>0 then return end
        player.CreateNextBot("MoverA")
        player.CreateNextBot("MoverB")
    end)
    timer.Create("PH29Ready",0.25,120,function()
        if #player.GetHumans()>0 then timer.Remove("PH29Ready") return end
        local pl = team.GetPlayers(TEAM_PROPS)[1]
        if not IsValid(pl) or not pl:IsBot() or not pl:Alive() or not IsValid(pl.ph_prop) then return end
        if not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PH29Ready")
        inspect(pl)
    end)
end)
