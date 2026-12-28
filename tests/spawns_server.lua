-- Only on an empty disposable LAN server. Leave the map's own starts intact.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PHSpawn] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function marker(pos)
    local ent = ents.Create("info_player_combine")
    ent:SetPos(pos)
    ent:Spawn()
    return ent
end

local function inspect(gm, h, p)
    local floor = util.TraceLine({start=Vector(2000,2000,-9000), endpos=Vector(2000,2000,-15000),
        mask=MASK_SOLID_BRUSHONLY})
    assert(floor.HitWorld and floor.HitNormal.z > 0.99)
    local ground = floor.HitPos
    local other = ground + Vector(250,0,0)
    local low, high = Vector(-16,-16,0), Vector(16,16,72)
    local function obstructed(pos)
        local tr = util.TraceHull({start=pos, endpos=pos, mins=low, maxs=high, filter=h,
            mask=MASK_PLAYERSOLID, collisiongroup=COLLISION_GROUP_PLAYER_MOVEMENT})
        return tr.StartSolid or tr.AllSolid
    end

    -- Check immediately, before gravity or automatic unstuck can hide a bad start.
    local first = marker(ground + Vector(0,0,40))
    h:Spawn()
    check(h:GetPos():Distance(ground) < 2, "airborne marker settles to the floor at spawn")
    h:SetPos(other + Vector(250,0,1))
    h:SetLocalVelocity(vector_origin)

    local roof = ents.Create("prop_physics")
    roof:SetModel("models/hunter/plates/plate2x2.mdl")
    roof:SetPos(ground + Vector(0,0,54))
    roof:Spawn()
    roof:GetPhysicsObject():EnableMotion(false)
    -- Check rejection before adding a second marker so random order cannot mask it.
    check(obstructed(ground + Vector(0,0,1)) and gm:PlayerSelectSpawn(h) ~= first,
        "standing Hunter cannot spawn under the low ceiling")
    local second = marker(other + Vector(0,0,1))
    h:Spawn()
    check(h:GetPos():Distance(other) < 2, "clear Hunter marker takes priority over shared starts")
    local a, b = h:GetHull()
    check(h:Alive() and a == low and b == high and not obstructed(h:GetPos()),
        "normal standing hull is clear")

    -- A passable Prop can overlap a grounded Hunter without blocking a trace.
    -- Run the release check before either bot can move or unstuck can intervene.
    local original = p:GetPos()
    roof:SetPos(other + Vector(500,0,54))
    local overlap = h:GetPos() + Vector(12,0,0)
    p:SetPos(overlap)
    gm:CheckHunterSpawn(h)
    check(h.PHHunterHiding and h:IsFrozen() and h:GetPos():Distance(ground)<2
        and p:Alive() and p:GetPos():Distance(overlap)<1,
        "grounded Hunter moves clear of an overlapping Prop without moving the Prop")
    p:SetPos(original)
    roof:SetPos(ground + Vector(0,0,54))
    h:Spawn()

    -- Simulate a ceiling dropping onto the selected start during hiding.
    timer.Simple(2, function()
        if #player.GetHumans()>0 or not IsValid(h) then return end
        roof:SetPos(other + Vector(0,0,54))
        check(h.PHHunterHiding and h:IsFrozen() and obstructed(h:GetPos()), "Hunter embedded while blind")
    end)
    timer.Simple(4.5, function()
        if #player.GetHumans()>0 or not IsValid(h) then return end
        check(h:Alive() and not h:IsFrozen() and not obstructed(h:GetPos())
            and h:GetPos():Distance(ground)<2, "release moves the trapped Hunter to the clear marker")
        first:Remove()
        second:Remove()
        roof:Remove()

        -- Reproduce a previous observer origin winning the race with spawn.
        -- Use clear, supported ground far from all of the map's starts.
        local death = ground + Vector(750,0,1)
        local spawn = gm.SpawnPropHuntPlayers
        function gm:SpawnPropHuntPlayers()
            self.SpawnPropHuntPlayers = spawn
            local ok = spawn(self)
            if #player.GetHumans()>0 or not IsValid(p) then return ok end
            local planned = p.PHHunterStart
            check(p:Team()==TEAM_HUNTERS and p:Alive() and p.PHHunterHiding and not p:IsObserver()
                and planned and p:GetPos():Distance(planned)<2 and p:GetPos():Distance(death)>100,
                "dead Prop starts the next round as a Hunter at a new marker")
            if not planned then return ok end
            p:SetPos(death)
            timer.Simple(0.25,function()
                if #player.GetHumans()>0 or not IsValid(p) then return end
                check(p.PHHunterHiding and p:GetPos():Distance(planned)<2,
                    "stale death position corrected while still blind")
            end)
            timer.Simple(4.5,function()
                if #player.GetHumans()>0 or not IsValid(p) then return end
                check(not p:IsFrozen() and p:GetPos():Distance(planned)<2,
                    "clear Hunter stays on the same start through release")
                print("[PHSpawn] DONE")
            end)
            return ok
        end
        p:SetPos(death)
        p:KillSilent()
    end)
end

hook.Add("InitPostEntity", "PHSpawn", function()
    if GetHostName() ~= "PH-Spawns-Test" or game.GetMap() ~= "gm_flatgrass" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    GAMEMODE.PHConfig.values.hide = 4
    GAMEMODE.PHConfig.values.pause = 3
    hook.Add("StartCommand","PHSpawnStay",function(p,cmd)
        if not p:IsBot() then return end
        cmd:ClearMovement()
        cmd:ClearButtons()
    end)
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("SpawnA")
        player.CreateNextBot("SpawnB")
    end)
    timer.Create("PHSpawnReady", 0.1, 600, function()
        if #player.GetHumans() > 0 then timer.Remove("PHSpawnReady") return end
        if not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") then return end
        local h = team.GetPlayers(TEAM_HUNTERS)[1]
        local p = team.GetPlayers(TEAM_PROPS)[1]
        if not IsValid(h) or not h:IsBot() or not h:Alive() then return end
        if not IsValid(p) or not p:IsBot() or not p:Alive() or not IsValid(p.ph_prop) then return end
        timer.Remove("PHSpawnReady")
        inspect(GAMEMODE, h, p)
    end)
end)
