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
    if tr.StartSolid or tr.AllSolid then return 0, tr.StartSolid and not tr.AllSolid end
    return tr.Fraction
end

-- Use distance on level ground rather than a timer between risers.
-- At walking speed a single tread can take longer than 0.18 seconds.
local function followSteps(state, pl, feet, dt)
    local prev = state.feet
    state.feet = feet
    local dz = feet.z - prev.z
    local travel = math.sqrt((feet.x-prev.x)^2 + (feet.y-prev.y)^2)
    local stepSize = pl:GetStepSize()
    if pl:IsOnGround() then
        state.groundZ = feet.z
    elseif (dz > 0 and pl:GetVelocity().z > 0) or
            (state.groundZ and math.abs(state.groundZ - feet.z) > stepSize) then
        -- Let jumps and falls through. A stair can briefly lose ground
        -- contact, even on the frame when a predicted step moves us up.
        state.groundZ = nil
    end

    local offset = state.offset or 0
    if not state.groundZ or math.abs(dz) > stepSize then
        state.stepZ, state.tread = feet.z, 0
    else
        offset = offset - dz
        -- Several small prediction updates can add up to a single step.
        if math.abs(feet.z - (state.stepZ or prev.z)) >= 2 then
            state.stepZ, state.tread = feet.z, 32
        else
            state.stepZ = state.stepZ or prev.z
            -- When stationary, allow the camera to settle after a short pause.
            state.idle = travel < 0.01 and (state.idle or 0) + dt or 0
            state.tread = state.idle > 0.18 and 0 or math.max(0, (state.tread or 0) - travel)
        end
    end
    state.offset = offset * math.exp(-16 * dt)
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
    followSteps(state, pl, feet, dt)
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
    local fraction, embedded = clearance(base, up * rise, low, high)
    local safe = 5 + rise * fraction
    -- Predicted feet can briefly overlap a landing. Retry one probe radius
    -- higher inside a tall disguise, still sweeping for low ceilings.
    if embedded and rise > high.z and (pl.PHHullHeight or 0) / 2 >= 5 + high.z then
        local remaining = rise - high.z
        local clear = clearance(base + up * high.z, up * remaining, low, high)
        if clear > 0 then safe = 5 + high.z + remaining * clear end
    end
    state.height = math.min(desired, safe)
    local pivot = feet + up * safe
    local back = angles:Forward() * -1
    local arm = back * 80 + up * math.min(0, state.offset)
    local limit = 80 * clearance(pivot, arm, low, high)
    -- Brief gaps between risers are not an exit. Retract immediately,
    -- but keep the shortest safe distance until the steps stop.
    local reach = state.tread > 0 and state.distance or Lerp(blend, state.distance, 80)
    state.distance = math.min(limit, reach)
    return {origin=pivot + arm * (state.distance/80), angles=angles, fov=fov, znear=1}
end
