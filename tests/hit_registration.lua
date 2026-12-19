-- Disposable dedicated server only. Compare the same world-aligned grid of
-- line traces on a real physics object and the player's copy.
if not SERVER or not game.IsDedicated() then return end

local cases = {
    {"models/props_junk/PopCan01a.mdl", 0},
    {"models/props_c17/oildrum001.mdl", 0},
    {"models/props_c17/FurnitureCouch001a.mdl", 0},
    {"models/props_c17/FurnitureCouch001a.mdl", 45},
    {"models/props_c17/FurnitureTable002a.mdl", 90},
    {"models/props_junk/PopCan01a.mdl", 0}
}

local function probe(target, owner)
    local function include(ent) return ent == target or ent == owner end
    return function(start, finish)
        return util.TraceLine({start=start, endpos=finish, mask=MASK_SHOT,
            filter=include, ignoreworld=true})
    end
end

local function compare(pl, source, yaw)
    local copy = pl.ph_prop
    local reference, actual = probe(source), probe(copy, pl)
    local shift = copy:GetPos() - source:GetPos()
    local size = source:OBBMaxs() - source:OBBMins()
    local center = source:LocalToWorld(source:OBBCenter())
    local rad = math.rad(yaw)
    local c, s = math.abs(math.cos(rad)), math.abs(math.sin(rad))
    local axes = {
        Vector(size.x*c + size.y*s, 0, 0) / 2,
        Vector(0, size.y*c + size.x*s, 0) / 2,
        Vector(0, 0, size.z) / 2
    }
    local hits, misses, extra, intercepted, depth = 0, 0, 0, 0, 0
    local function sample(i, axis)
        local u, v = axes[i%3+1], axes[(i+1)%3+1]
        local delta = axis * 2
        for x=-6,6 do
            for y=-6,6 do
                local point = center + (u*x + v*y) * 0.18
                local a, b = point + delta, point - delta
                local expected = reference(a,b)
                local got = actual(a+shift,b+shift)
                if got.Entity == pl then intercepted = intercepted + 1 end
                if expected.Entity == source then
                    hits = hits + 1
                    if got.Entity ~= copy then
                        misses = misses + 1
                    elseif math.abs(expected.Fraction - got.Fraction) * delta:Length() * 2 > 0.5 then
                        depth = depth + 1
                    end
                elseif got.Entity == copy then
                    extra = extra + 1
                end
            end
        end
    end
    for i, axis in ipairs(axes) do
        sample(i, axis)
        sample(i, -axis)
    end
    local ok = hits > 0 and hits < 1014 and misses + extra + intercepted + depth == 0
    print(string.format("[PH23] %s %s %d deg: hits=%d missed=%d extra=%d owner=%d depth=%d",
        ok and "PASS" or "REVIEW", source:GetModel(), yaw, hits, misses, extra, intercepted, depth))
end

local function inspect(pl)
    pl:RemoveFlags(FL_DUCKING)
    assert(pl:IsOnGround() and not pl:Crouching(), "Expected a standing bot")
    local group = pl:GetCollisionGroup()
    local original = assert(pl.PHOwnerCollision)
    assert(pl.ph_prop:IsLagCompensated())
    local at, scan = pl:GetPos(), probe(pl.ph_prop, pl)
    for _, z in ipairs({2, 10, 24, 32, 42, 55, 65}) do
        local target = scan(at + Vector(-120,0,z), at + Vector(120,0,z))
        assert(target.Entity == pl.ph_prop, "Kleiner missed at height " .. z)
    end
    print("[PH23] PASS Kleiner at seven heights")
    local index = 0
    local function nextCase()
        index = index + 1
        local case = cases[index]
        if not case then
            local pos = pl:GetPos()
            -- Sample before Think can hide a one-tick lag by catching up.
            local gm, samples, worst = GAMEMODE, 0, 0
            local update = gm.UpdatePropPose
            function gm:UpdatePropPose(p, prop, yaw)
                if p == pl and p:GetVelocity():Length2D() > 1 then
                    local feet = prop:GetPos() + prop.PHShape.offset
                    samples = samples + 1
                    worst = math.max(worst, feet:Distance(p:GetPos()))
                end
                return update(self, p, prop, yaw)
            end
            pl:SetVelocity(Vector(100,0,0))
            timer.Simple(0.25,function()
                gm.UpdatePropPose = update
                if not IsValid(pl) or #player.GetHumans()>0 then return end
                assert(pl:GetPos():DistToSqr(pos)>1, "Disguised player failed to move")
                assert(samples > 0 and worst < 0.05, "Disguise trailed movement by " .. worst)
                pl:KillSilent()
                assert(pl:GetCollisionGroup()==group and not IsValid(pl.ph_prop), "Owner reset failed")
                assert(pl:GetManipulateBoneScale(0)==original.scale and pl:GetManipulateBonePosition(0)==original.position,
                    "Owner bone transform leaked")
                assert((bit.band(pl:GetSolidFlags(), FSOLID_CUSTOMBOXTEST)~=0)==original.customBox and
                    (bit.band(pl:GetSolidFlags(), FSOLID_CUSTOMRAYTEST)~=0)==original.customRay,
                    "Owner collision flag leaked")
                print("[PH23] PASS movement and owner reset")
                print("[PH23] DONE")
            end)
            return
        end
        if not IsValid(pl) or not pl:Alive() or #player.GetHumans()>0 then return end
        local model, yaw = unpack(case)
        local source = ents.Create("prop_physics")
        source:SetModel(model)
        source:SetPos(pl:GetPos() + Vector(0,0,180))
        source:SetAngles(Angle(0,yaw,0))
        source:Spawn()
        assert(IsValid(source:GetPhysicsObject()), model)
        source:GetPhysicsObject():EnableMotion(false)
        pl:SetEyeAngles(Angle(0,yaw,0))
        GAMEMODE:PlayerUse(pl,source)
        assert(pl.ph_prop:GetModel() == source:GetModel(), "Failed to copy "..model)
        assert(pl.ph_prop:IsLagCompensated())
        GAMEMODE:UpdatePropPose(pl,pl.ph_prop,yaw)
        pl.lockRotation=true
        timer.Simple(0.2,function()
            if not IsValid(pl) or not pl:Alive() or #player.GetHumans()>0 then return end
            assert(math.abs(math.AngleDifference(pl.ph_prop:GetAngles().y,yaw))<0.1, "Unexpected yaw")
            compare(pl,source,yaw)
            source:Remove()
            pl.lockRotation=false
            nextCase()
        end)
    end
    nextCase()
end

hook.Add("InitPostEntity","PHHitReview",function()
    if GetHostName() ~= "PH-Hit-Test" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    timer.Simple(1,function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("TestA")
        player.CreateNextBot("TestB")
    end)
    timer.Create("PHHitReview",0.5,40,function()
        if #player.GetHumans() > 0 then timer.Remove("PHHitReview") return end
        local pl = team.GetPlayers(TEAM_PROPS)[1]
        if not IsValid(pl) or not pl:IsBot() or not pl:Alive() or not pl:IsOnGround() then return end
        if not pl.usesNewRotation or not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PHHitReview")
        timer.Simple(1, function() if IsValid(pl) and #player.GetHumans()==0 then inspect(pl) end end)
    end)
end)
