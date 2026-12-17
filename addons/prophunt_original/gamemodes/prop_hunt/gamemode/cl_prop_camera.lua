-- Keep movement and aim on the current frame. Ease only changes in height
-- and the return to full distance after the camera clears an obstacle.
local up = Vector(0, 0, 1)
local extent = Vector(4, 4, 4)
local mins = -extent
local function blocksCamera(ent)
    local pl = LocalPlayer()
    return ent ~= pl and not (ent:GetClass() == "ph_prop" and ent:GetOwner() == pl)
end

local function clearance(start, delta)
    local tr = util.TraceHull({
        start = start, endpos = start + delta, mins = mins, maxs = extent,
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
        state = {owner=pl, height=height, distance=80}
        self.PHCamera = state
    end
    state.feet = feet
    local blend = 1 - math.exp(-12 * FrameTime())
    local desired = Lerp(blend, state.height, height)

    -- Check the vertical path first so a low ceiling cannot put the start
    -- of the rearward sweep on the other side of the ceiling.
    local base = feet + up * 5
    local rise = math.max(0, desired - 5)
    state.height = 5 + rise * clearance(base, up * rise)
    local pivot = feet + up * state.height
    local back = angles:Forward() * -1
    local limit = 80 * clearance(pivot, back * 80)
    state.distance = math.min(limit, Lerp(blend, state.distance, 80))
    return {origin=pivot + back * state.distance, angles=angles, fov=fov, znear=1}
end
