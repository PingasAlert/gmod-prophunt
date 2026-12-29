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
local compact = "PH_HullCompact"
if CLIENT then
    hook.Add("InitPostEntity", compact, function()
        if util.NetworkStringToID(compact) == 0 then return end
        net.Start(compact)
        net.SendToServer()
    end)
    net.Receive(channel, function(bits)
        local pl = LocalPlayer()
        if not IsValid(pl) then return end
        local high
        if net.ReadBool() then
            if bits == 31 then
                high = Vector(net.ReadUInt(10) / 4, net.ReadUInt(10) / 4, net.ReadUInt(10) / 2)
            elseif bits == 97 then
                high = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
            else
                return
            end
        elseif bits ~= 1 then
            return
        end
        apply(pl, high)
    end)
    return
end

util.AddNetworkString(channel)
util.AddNetworkString(compact)
-- An older connected client still needs the original three floats after a
-- server Lua refresh. The capability message carries no dimensions.
net.Receive(compact, function(bits, pl)
    if bits == 0 and IsValid(pl) then pl.PHCompactHull = true end
end)
local function sync(pl, high)
    apply(pl, high)
    if pl:IsBot() then return end
    net.Start(channel)
    net.WriteBool(high ~= nil)
    -- span() rounds full dimensions to half units. X and Y are half
    -- extents, so these integers preserve every step exactly.
    if high and pl.PHCompactHull and high.x < 256 and high.y < 256 and high.z < 512 then
        net.WriteUInt(high.x * 4, 10)
        net.WriteUInt(high.y * 4, 10)
        net.WriteUInt(high.z * 2, 10)
    elseif high then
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

-- Clip the path of the replacement's feet to the open box around a player.
-- All three axes must overlap for the same interval. Grazing a face or
-- touching a corner at a single instant leaves no such interval.
local axes = {"x", "y", "z"}
local function crossesBox(start, travel, low, high)
    local enter, leave = 0, 1
    for _, axis in ipairs(axes) do
        local origin, step = start[axis], travel[axis]
        if step == 0 then
            if origin <= low[axis] or origin >= high[axis] then return false end
        else
            local a, b = (low[axis] - origin) / step, (high[axis] - origin) / step
            if a > b then a, b = b, a end
            enter, leave = math.max(enter, a), math.min(leave, b)
            if enter >= leave then return false end
        end
    end
    return true
end

-- Player collision groups can hide the owner from a movement trace. Check
-- the actual movement boxes too. Touching faces are safe, overlap is not.
local function overlapsPlayer(pl, pos, high, sweep)
    local travel = sweep and pos - sweep.start
    for _, other in player.Iterator() do
        if other ~= pl and other:Alive() and not other:IsObserver() then
            local at = other:GetPos()
            local low, top = other:GetHull()
            if other:Crouching() then low, top = other:GetHullDuck() end
            if sweep then
                -- Expand the player's box by the full, rotated disguise hull.
                if crossesBox(sweep.start - at, travel, low - high, top - sweep.mins) then return true end
            else
                local delta = at - pos
                if delta.z + low.z < high.z and delta.z + top.z > 0
                    and delta.x + low.x < high.x and delta.x + top.x > -high.x
                    and delta.y + low.y < high.y and delta.y + top.y > -high.y then
                    return true
                end
            end
        end
    end
    return false
end

local function roomAt(pl, prop, pos, high)
    local trace = util.TraceHull({
        start = pos, endpos = pos, filter = {pl, prop},
        mins = Vector(-high.x, -high.y, 0), maxs = high,
        mask = MASK_PLAYERSOLID, collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
    })
    return not trace.StartSolid and not trace.AllSolid and not overlapsPlayer(pl, pos, high)
end

-- Find the ground under a resting object. Only ignore the original target
-- after the player's line of sight has been verified by the selector.
local function replacementPosition(pl, prop, target, offset, high)
    local bottom = target:GetPos() + offset
    if bottom:DistToSqr(pl:GetPos()) > 160*160 then return end
    local sweep = {
        start = bottom + Vector(0,0,2), endpos = bottom - Vector(0,0,3),
        mins = Vector(-high.x,-high.y,0), maxs = high, filter = {pl, prop, target},
        mask = MASK_PLAYERSOLID, collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
    }
    local ground = util.TraceHull(sweep)
    if ground.StartSolid or not ground.Hit or ground.HitNormal.z < 0.7 then return end
    local dest = ground.HitPos + Vector(0,0,0.1)
    if not util.IsInWorld(dest) then return end
    -- Eye traces can see over low barriers. Sweep the entire new hull too.
    sweep.start = pl:GetPos() + Vector(0,0,0.1)
    sweep.endpos = dest
    if overlapsPlayer(pl, dest, high, sweep) then return end
    local path = util.TraceHull(sweep)
    if not path.Hit and not path.StartSolid and not path.AllSolid then return dest end
end

local function orient(pl, prop, shape, yaw, target)
    local angle = math.rad(yaw)
    local c, s = math.cos(angle), math.sin(angle)
    local x, y = shape.size.x, shape.size.y
    local high = Vector(span(math.abs(c) * x + math.abs(s) * y) / 2,
                        span(math.abs(s) * x + math.abs(c) * y) / 2,
                        span(shape.size.z))
    local old = shape.high
    local center = shape.center
    local offset = Vector(c * center.x - s * center.y, s * center.x + c * center.y, shape.bottom)
    if target then
        local dest = replacementPosition(pl, prop, target, offset, high)
        if not dest then return false end
        target:SetNotSolid(true)
        pl:SetPos(dest)
        pl:SetLocalVelocity(vector_origin)
    elseif not old or high.x > old.x or high.y > old.y or high.z > old.z then
        if not roomAt(pl, prop, pl:GetPos(), high) then return false end
    end
    if high ~= old then sync(pl, high) end
    shape.high = high
    shape.yaw = yaw
    shape.angles = Angle(0, yaw, 0)
    shape.offset = offset
    return true
end

-- Both movement hooks read these transforms for every live disguise.
local entity = FindMetaTable("Entity")
local getPos, getAngles = entity.GetPos, entity.GetAngles

-- Check the entity itself. A pusher can displace it independently of its
-- owner, and even a small move after Think must reach the hit model.
function GM:FollowPropPosition(pl, prop, shape)
    local pos = getPos(pl)
    if shape then pos:Sub(shape.offset) end
    if getPos(prop) ~= pos then prop:SetPos(pos) end
end

-- Use the same orientation for a new disguise as for the next movement tick.
-- A blocked turn may have left the accepted hull yaw behind the camera.
function GM:GetPropYaw(pl, prop, shape)
    if not pl.usesNewRotation then return pl:GetAngles().y end
    if not pl.lockRotation then return pl:EyeAngles().y end
    shape = shape or prop.PHShape
    return shape and shape.yaw or prop:GetAngles().y
end

function GM:UpdatePropPose(pl, prop, yaw)
    local shape = prop.PHShape
    yaw = yaw or self:GetPropYaw(pl, prop, shape)
    -- Keep retrying blocked turns, but only apply the last safe angles.
    if shape and yaw ~= shape.yaw then orient(pl, prop, shape, yaw) end
    self:FollowPropPosition(pl, prop, shape)
    -- Disguises created before a Lua refresh may only have the accepted yaw.
    local angles = shape and shape.angles or Angle(0, shape and shape.yaw or yaw, 0)
    if getAngles(prop) ~= angles then prop:SetAngles(angles) end
end

-- Keep the player solid for pushers. A crowbar swing or blast visibility
-- trace must reach the disguise without stopping at the movement hull.
-- A zero bone scale makes Source's hitbox transform singular.
function GM:ProtectPropOwner(pl, prop)
    if not pl.PHOwnerCollision then
        pl.PHOwnerCollision = {
            scale = pl:GetManipulateBoneScale(0),
            position = pl:GetManipulateBonePosition(0),
            customRay = bit.band(pl:GetSolidFlags(), FSOLID_CUSTOMRAYTEST) ~= 0,
            customBox = bit.band(pl:GetSolidFlags(), FSOLID_CUSTOMBOXTEST) ~= 0
        }
        pl:AddSolidFlags(FSOLID_CUSTOMRAYTEST)
        pl:AddSolidFlags(FSOLID_CUSTOMBOXTEST)
        pl:ManipulateBoneScale(0, Vector(0.001, 0.001, 0.001))
    end

    if not prop.PHShape then
        -- Tuck the invisible player's tiny hitbox inside the standing model.
        pl:ManipulateBonePosition(0, Vector(0, 0, 40))
        return
    end
    local height = prop.PHShape.high.z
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

-- Normalize only for comparison. Use the original model path when copying.
local function modelKey(path)
    if type(path) ~= "string" then return "" end
    local key = path:lower():match("^%s*(.-)%s*$")
    return (key:gsub("\\", "/"):gsub("/+", "/"):gsub("^%./", ""))
end

local function positive(n)
    return type(n) == "number" and n > 0 and n < math.huge
end

-- Read the current list on each attempt so map scripts can amend it.
function GM:IsDisguiseModelAllowed(model)
    local key = modelKey(model)
    if not key:match("^models/.+%.mdl$") or key == "models/error.mdl"
        or key:find("/../", 1, true) or key:find("/./", 1, true) then return false end
    for _, banned in pairs(BANNED_PROP_MODELS) do
        if key == modelKey(banned) then return false, "That prop has been banned by the server." end
    end
    return util.IsValidModel(model)
end

function GM:DisguiseSourceVolume(ent)
    if not IsValid(ent) or ent:IsMarkedForDeletion()
        or not table.HasValue(USABLE_PROP_ENTITIES, ent:GetClass()) then return end
    local allowed, reason = self:IsDisguiseModelAllowed(ent:GetModel())
    if not allowed then return nil, reason end
    if ent:GetNoDraw() or not ent:IsSolid() or ent:GetModelScale() ~= 1 then return end
    local physics = ent:GetPhysicsObject()
    if not IsValid(physics) then return end
    local volume = physics:GetVolume()
    if positive(volume) then return volume end
end

function GM:HasLiveDisguise(pl)
    if not IsValid(pl) or not pl:IsPlayer() or not pl:Alive() or pl:IsObserver()
        or pl:Team() ~= TEAM_PROPS then return false end
    local prop = pl.ph_prop
    return IsValid(prop) and prop:GetOwner() == pl
end

function GM:TryPropDisguise(pl, ent)
    if not self:HasLiveDisguise(pl) then return false end
    local volume, reason = self:DisguiseSourceVolume(ent)
    if not volume then return false, reason or "You can't copy that object." end
    return self:ApplyDisguiseShape(pl, ent:GetModel(), ent:GetSkin(), ent:OBBMins(), ent:OBBMaxs(), volume)
end

local function resizeHealth(pl, prop, capacity)
    -- Preserve fractional damage across changes, including a reset.
    prop.healthFraction = prop.healthFraction or prop.health / prop.max_health
    prop.max_health = capacity
    local scaled = prop.healthFraction * capacity
    -- Avoid rounding 1.0000000000000002 to two HP without losing tiny fractions.
    local whole = math.floor(scaled + 0.5)
    prop.health = whole > 0 and math.abs(scaled - whole) < 1e-12 and whole or scaled
    pl:SetHealth(math.ceil(prop.health))
end

local function appearance(prop, target)
    if not target and not prop.PHReplaced then return end
    prop:SetMaterial(target and target:GetMaterial() or "")
    prop:SetColor(target and target:GetColor() or color_white)
    prop:SetRenderMode(target and target:GetRenderMode() or RENDERMODE_NORMAL)
    prop.PHReplaced = target ~= nil
end

function GM:ResetDefaultProp(pl)
    local ready, reason = self:CanUseSelector(pl)
    if not ready then return false, reason end
    local prop = pl.ph_prop
    if not prop.PHShape then return false, "You are already using your starting model." end
    if not roomAt(pl, prop, pl:GetPos(), Vector(16,16,72)) then
        return false, "You need room to stand up."
    end

    local yaw = self:GetPropYaw(pl, prop)
    self:ResetPropHull(pl)
    prop.PHShape = nil
    prop:SetDefaultModel()
    self:ProtectPropOwner(pl, prop)
    prop:SetSkin(0)
    appearance(prop)
    prop:SetSolid(SOLID_BBOX)
    resizeHealth(pl, prop, 100)
    if pl.usesNewRotation then
        self:UpdatePropPose(pl, prop, yaw)
    else
        self:SetupPropRotation(pl)
    end
    return self:FinishSelectorChange(pl)
end

-- Server-only commit path. Inputs come from an eligible world object or
-- the server's measured catalog, never a client-supplied model or size.
function GM:ApplyDisguiseShape(pl, model, skin, mins, maxs, volume, target)
    local prop = pl.ph_prop
    local shape = {size = maxs - mins, center = (mins + maxs) / 2, bottom = mins.z}
    if not positive(shape.size.x) or not positive(shape.size.y) or not positive(shape.size.z) then
        return false, "That object has invalid bounds."
    end
    local yaw = target and target:GetAngles().y or self:GetPropYaw(pl, prop)
    if not orient(pl, prop, shape, yaw, target) then
        return false, target and "You need a clear path and room to stand there." or "There isn't room for that prop here."
    end

    resizeHealth(pl, prop, math.Clamp(volume / 250, 1, 200))
    prop.PHShape = shape
    -- Parenting can make model traces use the player's origin. The pose hook
    -- already follows the player, including when rotation locking is disabled.
    if IsValid(prop:GetParent()) then
        prop:SetParent(nil)
        prop:SetLagCompensated(true)
    end
    if prop.PHDefaultPose then prop:ClearDefaultPose() end
    prop:SetModel(model)
    prop:SetSkin(skin)
    appearance(prop, target)
    prop:SetSolid(SOLID_VPHYSICS)
    self:UpdatePropPose(pl, prop, shape.yaw)
    self:ProtectPropOwner(pl, prop)
    return true
end
