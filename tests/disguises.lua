-- Dedicated server diagnostic. Keep this outside the live add-ons.
if not SERVER or not game.IsDedicated() then return end

local function report(ok, label)
    print("[PH21] " .. (ok and "PASS " or "REVIEW ") .. label)
end

local function object(model, pos)
    local ent = ents.Create("prop_physics")
    ent:SetModel(model)
    ent:SetPos(pos)
    ent:Spawn()
    local physics = ent:GetPhysicsObject()
    assert(IsValid(physics), "No physics for " .. model)
    physics:EnableMotion(false)
    return ent
end

local function inspect(pl)
    local disguise = pl.ph_prop
    assert(IsValid(disguise) and disguise:GetOwner() == pl, "No owned disguise")
    -- NextBots can idle crouched. Use the normal standing transformation path.
    pl:RemoveFlags(FL_DUCKING)
    pl:SetEyeAngles(Angle(0, 0, 0))
    assert(pl:IsOnGround() and not pl:Crouching(), "Expected a standing bot")
    local origin = pl:GetPos()
    local function copy(ent)
        GAMEMODE:PlayerUse(pl, ent)
        return disguise:GetModel() == ent:GetModel()
    end
    local function measure(ent)
        assert(copy(ent), "Unable to copy " .. ent:GetModel())
        local mins, maxs = ent:OBBMins(), ent:OBBMaxs()
        local low, high = pl:GetHull()
        -- Compare the unrotated model box to the movement hull in Source units.
        local size, hull = maxs - mins, high - low
        local delta = size - hull
        report(math.max(math.abs(delta.x), math.abs(delta.y), math.abs(delta.z)) <= 0.5,
            string.format("%s bounds %.2f x %.2f x %.2f, hull %.2f x %.2f x %.2f",
                ent:GetModel(), size.x, size.y, size.z, hull.x, hull.y, hull.z))
        local duckLow, duckHigh = pl:GetHullDuck()
        report(low == duckLow and high == duckHigh, "standing and crouched dimensions agree")
    end

    local can = object("models/props_junk/PopCan01a.mdl", origin + Vector(0, 0, 150))
    local drum = object("models/props_c17/oildrum001.mdl", origin + Vector(0, 0, 220))
    local couch = object("models/props_c17/FurnitureCouch001a.mdl", origin + Vector(0, 0, 330))
    measure(couch)
    local _, initial = pl:GetHull()
    GAMEMODE:UpdatePropPose(pl, disguise, 90)
    local _, turned = pl:GetHull()
    report(turned.x == initial.y and turned.y == initial.x and turned.z == initial.z,
        "quarter turn swaps couch width and depth")
    GAMEMODE:UpdatePropPose(pl, disguise, 45)
    local _, diagonal = pl:GetHull()
    local size = couch:OBBMaxs() - couch:OBBMins()
    local projected = (size.x + size.y) / math.sqrt(2)
    report(diagonal.x == diagonal.y and math.abs(diagonal.x * 2 - projected) <= 0.5,
        "diagonal turn covers the rotated couch")
    local center = disguise:LocalToWorld((couch:OBBMins() + couch:OBBMaxs()) / 2)
    report(center:Distance(origin + Vector(0, 0, size.z / 2)) < 0.1,
        "model centered above player feet after a turn")
    GAMEMODE:UpdatePropPose(pl, disguise, 0)
    -- Freeze an obstacle just outside the narrow side, inside the turned hull.
    local edge = (initial.x + turned.x) / 2
    local wall = object(drum:GetModel(), origin + Vector(edge - drum:OBBMins().x, 0, 1 - drum:OBBMins().z))
    GAMEMODE:UpdatePropPose(pl, disguise, 90)
    local _, besideWall = pl:GetHull()
    report(besideWall == initial and math.abs(disguise:GetAngles().y) < 0.1,
        "obstructed turn keeps the last safe angle and dimensions")
    wall:Remove()
    couch:Remove()
    measure(can)
    measure(drum)
    local bigLow, bigHigh = pl:GetHull()
    assert(copy(can), "Could not return to the smaller model")
    local smallLow, smallHigh = pl:GetHull()
    local oldHealth = disguise.health

    -- Place a fixed obstacle above the small hull and inside the large one.
    local gap = (smallHigh.z + bigHigh.z) / 2
    local ceiling = object(drum:GetModel(), origin + Vector(0, 0, gap - drum:OBBMins().z))
    local function trace(low, high)
        local pos = origin + Vector(0, 0, 0.1)
        return util.TraceHull({start=pos, endpos=pos, mins=low, maxs=high,
            mask=MASK_PLAYERSOLID, filter={pl, disguise}})
    end
    local small, big = trace(smallLow, smallHigh), trace(bigLow, bigHigh)
    assert(not small.StartSolid and big.StartSolid and big.Entity == ceiling,
        "Could not isolate a low ceiling for the clearance check")
    local changed = copy(drum)
    local low, high = pl:GetHull()
    report(not changed and disguise:GetModel() == can:GetModel(), "low ceiling stops barrel transformation")
    report(disguise.health == oldHealth and low == smallLow and high == smallHigh,
        "blocked growth preserves health and hull")
    ceiling:SetPos(origin + Vector(0,0,420))
    -- Check the same attempted growth against different blockers.
    local saved = {pos=pl:GetPos(), angles=disguise:GetAngles(), shape=disguise.PHShape,
        health=pl:Health(), maxHealth=disguise.max_health, model=disguise:GetModel(), skin=disguise:GetSkin()}
    local function unchanged()
        local low, high = pl:GetHull()
        local duckLow, duckHigh = pl:GetHullDuck()
        return saved.shape == disguise.PHShape and saved.pos == pl:GetPos()
            and low == smallLow and high == smallHigh and duckLow == low and duckHigh == high
            and saved.angles == disguise:GetAngles() and saved.skin == disguise:GetSkin()
            and saved.model == disguise:GetModel() and saved.health == pl:Health()
            and saved.maxHealth == disguise.max_health and disguise.health == oldHealth
    end
    local function blocked(label)
        local accepted = GAMEMODE:TryPropDisguise(pl, drum)
        assert(not accepted, label .. " (accepted)")
        assert(unchanged(), label .. " (changed state)")
        report(true, label)
    end
    local function clear(label)
        assert(GAMEMODE:TryPropDisguise(pl,drum),label)
        assert(GAMEMODE:TryPropDisguise(pl,can))
        saved.shape = disguise.PHShape
        report(unchanged(),label)
    end
    local away = origin + Vector(0,0,500)
    local side = Vector(24,0,3)
    local left = object(drum:GetModel(), origin + Vector(-24,0,3))
    local right = object(drum:GetModel(), origin+side)
    blocked("narrow opening rejects expansion without changing state")
    left:SetPos(away-Vector(100,0,0))
    right:SetPos(away+Vector(100,0,0))
    clear("expansion succeeds once opening is clear")

    local ramp = object("models/hunter/plates/plate1x1.mdl", origin + Vector(0,0,-4))
    ramp:SetAngles(Angle(0,0,25))
    local smallRamp, bigRamp = trace(smallLow, smallHigh), trace(bigLow, bigHigh)
    assert(not smallRamp.StartSolid and bigRamp.StartSolid and bigRamp.Entity == ramp, "invalid slope fixture")
    blocked("slope prevents intersecting the uphill edge")
    ramp:SetPos(away+Vector(0,100,0))

    local other = team.GetPlayers(TEAM_HUNTERS)[1]
    assert(IsValid(other) and other:IsBot() and other:Alive(), "expected a Hunter bot")
    local oldPos = other:GetPos()
    other:SetPos(origin+side)
    blocked("other player occupies the proposed hull")
    other:SetPos(oldPos)
    clear("player moved clear")

    -- Sweep a real physics object through the space needed by the barrel.
    -- Stop it before it reaches the can, then retry with the opening clear.
    pl.lockRotation = true
    left:SetPos(origin + Vector(48,0,3))
    local physics = left:GetPhysicsObject()
    physics:EnableGravity(false)
    physics:EnableMotion(true)
    physics:Wake()
    physics:SetVelocity(Vector(-80,0,0))
    local deadline = CurTime() + 2
    timer.Create("PHMovingClearance",0.02,0,function()
        if #player.GetHumans() > 0 then timer.Remove("PHMovingClearance") return end
        local distance = left:GetPos().x - origin.x
        if distance > 25 and CurTime() < deadline then return end
        timer.Remove("PHMovingClearance")
        assert(distance > 18 and distance <= 25 and physics:GetVelocity().x < 0, "moving fixture missed opening")
        saved.pos, saved.angles = pl:GetPos(), disguise:GetAngles()
        assert(saved.pos:Distance(origin) < 2 and trace(bigLow, bigHigh).Entity == left, "invalid moving clearance setup")
        blocked("moving obstacle prevents expansion")
        physics:EnableMotion(false)
        left:SetPos(away-Vector(100,0,0))
        clear("transformation succeeds after moving obstacle clears")
        pl.lockRotation = false
        left:Remove()
        can:Remove()
        drum:Remove()
        print("[PH21] DONE")
    end)
    right:Remove()
    ramp:Remove()
    ceiling:Remove()
end

hook.Add("InitPostEntity", "PHDisguiseReview", function()
    if GetHostName() ~= "PH-Disguise-Test" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("TestA")
        player.CreateNextBot("TestB")
    end)
    timer.Create("PHDisguiseReview", 0.5, 40, function()
        if #player.GetHumans() > 0 then timer.Remove("PHDisguiseReview") return end
        local pl = team.GetPlayers(TEAM_PROPS)[1]
        if not IsValid(pl) or not pl:IsBot() or not pl:Alive() or not pl:IsOnGround() then return end
        if not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PHDisguiseReview")
        inspect(pl)
    end)
end)
