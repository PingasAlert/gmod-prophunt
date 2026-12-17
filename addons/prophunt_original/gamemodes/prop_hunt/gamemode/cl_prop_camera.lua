-- Keep horizontal movement and aim on the current frame.
local up = Vector(0, 0, 1)
local extent = Vector(4, 4, 4)
local mins = -extent
local function blocksCamera(ent)
    local pl = LocalPlayer()
    return ent ~= pl and not (ent:GetClass() == "ph_prop" and ent:GetOwner() == pl)
end

local function clearance(start, delta, low, high)
    local tr = util.TraceHull({
        start = start, endpos = start + delta, mins = low, maxs = high,
        mask = MASK_SOLID, filter = blocksCamera
    })
    if tr.StartSolid or tr.AllSolid then return 0 end
    return tr.Fraction
end

function GM:PropCameraView(pl, angles, fov)
    local feet = pl:GetPos()
    local height = (pl.PHHullHeight or 80) + 4
    if pl.PHOrbit then
        -- Keep the model in the middle of the orbit, including on tall props.
        angles = pl.PHOrbit
        height = math.max(5, (pl.PHHullHeight or 72) / 2)
    end
    local state = self.PHCamera
    if not state or state.owner ~= pl or feet:DistToSqr(state.feet) > 128*128 then
        state = {owner=pl, feet=feet, height=height, distance=80}
        self.PHCamera = state
    end
    local dt = FrameTime()
    local step = feet.z - state.feet.z
    state.feet = feet
    -- Only absorb changes in floor height. Airborne motion and large drops
    -- keep their real vertical speed, and teleports start with no offset.
    local offset = state.offset or 0
    local grounded = pl:IsOnGround()
    state.stepTime = math.max(0, (state.stepTime or 0) - dt)
    if grounded and math.abs(step) <= pl:GetStepSize() then
        offset = offset - step
        if math.abs(step) > 2 then state.stepTime = 0.18 end
    end
    state.offset = offset * math.exp(-16 * dt)
    local blend = 1 - math.exp(-12 * dt)
    local desired = Lerp(blend, state.height, height)

    -- A can fits closer to a riser than the standard camera probe does.
    local low, high = mins, extent
    if pl.PHHullHeight then
        local _, hull = pl:GetHull()
        local radius = math.max(1, math.min(hull.x,hull.y) - 0.25)
        if radius < 4 then
            high = Vector(radius,radius,radius)
            low = -high
        end
    end
    -- Check the vertical path first so a low ceiling cannot put the start
    -- of the rearward sweep on the other side of the ceiling.
    local base = feet + up * 5
    local rise = math.max(0, desired + math.max(0, state.offset) - 5)
    local safe = 5 + rise * clearance(base, up * rise, low, high)
    state.height = math.min(desired, safe)
    local pivot = feet + up * safe
    local back = angles:Forward() * -1
    local arm = back * 80 + up * math.min(0, state.offset)
    local limit = 80 * clearance(pivot, arm, low, high)
    -- Brief gaps between risers are not an exit. Retract immediately,
    -- but keep the shortest safe distance until the steps stop.
    if not grounded then state.stepTime = 0 end
    local reach = state.stepTime > 0 and state.distance or Lerp(blend, state.distance, 80)
    state.distance = math.min(limit, reach)
    return {origin=pivot + arm * (state.distance/80), angles=angles, fov=fov, znear=1}
end
