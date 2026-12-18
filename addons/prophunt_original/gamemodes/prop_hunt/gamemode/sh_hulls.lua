-- Player hulls are world-aligned. Center the model horizontally over the
-- player and put its lowest point at the player's feet.
local function apply(pl, high)
    if not high then
        pl:ResetHull()
        pl.PHHullHeight = nil
        pl.PHOrbit = nil
        return
    end
    local low = Vector(-high.x, -high.y, 0)
    pl:SetHull(low, high)
    pl:SetHullDuck(low, high)
    pl.PHHullHeight = high.z
end

-- Send exact dimensions to the owner for movement prediction. Use the same
-- ordered channel for resets so an old resize cannot follow a respawn.
local channel = "PH_PlayerHull"
if CLIENT then
    net.Receive(channel, function()
        local pl = LocalPlayer()
        if not IsValid(pl) then return end
        local high
        if net.ReadBool() then
            high = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
        end
        apply(pl, high)
    end)
    return
end

util.AddNetworkString(channel)
local function sync(pl, high)
    apply(pl, high)
    if pl:IsBot() then return end
    net.Start(channel)
    net.WriteBool(high ~= nil)
    if high then
        net.WriteFloat(high.x)
        net.WriteFloat(high.y)
        net.WriteFloat(high.z)
    end
    net.Send(pl)
end

function GM:ResetPropHull(pl)
    sync(pl)
end

-- Round full dimensions outward to half units. Tiny eye movements then
-- need no new hull or network message until the footprint actually changes.
local function span(n)
    return math.max(1, math.ceil(n * 2 - 0.000001) / 2)
end

-- Player collision groups can hide the owner from a movement trace. Check
-- the actual movement boxes too. Touching faces are safe, overlap is not.
local function overlapsPlayer(pl, pos, high)
    for _, other in player.Iterator() do
        if other ~= pl and other:Alive() and not other:IsObserver() then
            local delta = other:GetPos() - pos
            local low, top = other:GetHull()
            if other:Crouching() then low, top = other:GetHullDuck() end
            if delta.z + low.z < high.z and delta.z + top.z > 0
                and delta.x + low.x < high.x and delta.x + top.x > -high.x
                and delta.y + low.y < high.y and delta.y + top.y > -high.y then
                return true
            end
        end
    end
    return false
end

local function orient(pl, prop, shape, yaw)
    local angle = math.rad(yaw)
    local c, s = math.cos(angle), math.sin(angle)
    local x, y = shape.size.x, shape.size.y
    local high = Vector(span(math.abs(c) * x + math.abs(s) * y) / 2,
                        span(math.abs(s) * x + math.abs(c) * y) / 2,
                        span(shape.size.z))
    local old = shape.high
    if not old or high.x > old.x or high.y > old.y or high.z > old.z then
        local pos = pl:GetPos()
        local trace = util.TraceHull({
            start = pos, endpos = pos, filter = {pl, prop},
            mins = Vector(-high.x, -high.y, 0), maxs = high,
            mask = MASK_PLAYERSOLID, collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
        })
        if trace.StartSolid or trace.AllSolid or overlapsPlayer(pl, pos, high) then return false end
    end
    if high ~= old then sync(pl, high) end
    shape.high = high
    shape.yaw = yaw
    local center = shape.center
    shape.offset = Vector(c * center.x - s * center.y, s * center.x + c * center.y, shape.bottom)
    return true
end

local function place(pl, prop, shape)
    prop:SetPos(pl:GetPos() - shape.offset)
    prop:SetAngles(Angle(0, shape.yaw, 0))
end

function GM:UpdatePropPose(pl, prop, yaw)
    local shape = prop.PHShape
    if not shape then
        -- The initial player disguise keeps the standard player hull.
        prop:SetPos(pl:GetPos())
        prop:SetAngles(Angle(0, yaw, 0))
        return
    end
    -- A turn into a wall keeps the last safe orientation, even while moving.
    if yaw ~= shape.yaw then orient(pl, prop, shape, yaw) end
    place(pl, prop, shape)
end

-- Use the same orientation for a new disguise as for the next movement tick.
-- A blocked turn may have left the accepted hull yaw behind the camera.
function GM:GetPropYaw(pl, prop)
    if not pl.usesNewRotation then return pl:GetAngles().y end
    if not pl.lockRotation then return pl:EyeAngles().y end
    return prop.PHShape and prop.PHShape.yaw or prop:GetAngles().y
end

-- The invisible player must stay solid for Source pushers. Keep the movement
-- hull full size and tuck the antlion gib's single hitbox inside the copy.
-- A zero bone scale makes Source's hitbox transform singular.
local function protectOwner(pl, prop, height)
    if not pl.PHOwnerCollision then
        pl.PHOwnerCollision = {
            scale = pl:GetManipulateBoneScale(0),
            position = pl:GetManipulateBonePosition(0),
            customBox = bit.band(pl:GetSolidFlags(), FSOLID_CUSTOMBOXTEST) ~= 0
        }
        pl:AddSolidFlags(FSOLID_CUSTOMBOXTEST)
        pl:ManipulateBoneScale(0, Vector(0.001, 0.001, 0.001))
    end

    -- The center of a table can be empty. Find its top surface once per
    -- disguise and move just inside it, away from shots coming from below.
    local feet = pl:GetPos()
    local top = util.TraceLine({
        start = feet + Vector(0, 0, height + 1), endpos = feet - Vector(0, 0, 1),
        mask = MASK_SHOT, ignoreworld = true, filter = function(e) return e == prop end
    })
    local z = top.Entity == prop and top.HitPos.z - feet.z - 0.25 or height / 2
    pl:ManipulateBonePosition(0, Vector(0, 0, math.Clamp(z, 0, height)))
end

function GM:TryPropDisguise(pl, ent)
    local prop = pl.ph_prop
    local mins, maxs = ent:OBBMins(), ent:OBBMaxs()
    local shape = {size = maxs - mins, center = (mins + maxs) / 2, bottom = mins.z}
    local yaw = self:GetPropYaw(pl, prop)
    if not orient(pl, prop, shape, yaw) then return false end

    -- Reuse the same fraction until damage changes it. Repeatedly dividing
    -- the last scaled value can turn 1 HP into 1.0000000000000002.
    prop.healthFraction = prop.healthFraction or prop.health / prop.max_health
    prop.max_health = math.Clamp(ent:GetPhysicsObject():GetVolume() / 250, 1, 200)
    local scaled = prop.healthFraction * prop.max_health
    -- Remove floating-point noise at whole HP before both damage and HUD
    -- rounding. Never round a living disguise down to zero.
    local whole = math.floor(scaled + 0.5)
    prop.health = whole > 0 and math.abs(scaled - whole) < 1e-12 and whole or scaled
    pl:SetHealth(math.ceil(prop.health))
    prop.PHShape = shape
    -- Parenting can make model traces use the player's origin. The pose hook
    -- already follows the player, including when rotation locking is disabled.
    if IsValid(prop:GetParent()) then prop:SetParent(nil) end
    prop:SetModel(ent:GetModel())
    prop:SetSkin(ent:GetSkin())
    prop:SetSolid(SOLID_VPHYSICS)
    place(pl, prop, shape)
    protectOwner(pl, prop, shape.high.z)
    return true
end
