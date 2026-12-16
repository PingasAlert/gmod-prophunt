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
    ceiling:Remove()
    can:Remove()
    drum:Remove()
    print("[PH21] DONE")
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
