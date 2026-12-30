-- Recovery is server-only. Never accept a direction or destination from a client.
local GM = GM or GAMEMODE
local automaticDelay, manualDelay, cooldown = 2, 0.5, 10
local maxDrop = 128
local rings = {1, 2, 4, 6, 8, 12, 16, 24, 32, 40, 48}
local limit = rings[#rings]
local directions = {}
for i = 0, 7 do
    local angle = i * math.pi / 4
    directions[i+1] = Vector(math.Round(math.cos(angle), 6), math.Round(math.sin(angle), 6), 0)
end

-- All players in one timer pass share the round clock and Hunter release.
local function roundState(gm)
    if not gm:InRound() or not timer.Exists("RoundEndTimer") then return end
    local now = CurTime()
    return now, now >= GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME
end

local function eligible(gm, pl, released)
    if not pl:Alive() or pl:IsObserver() or pl:IsFrozen() or pl:InVehicle()
        or pl:GetMoveType() ~= MOVETYPE_WALK or IsValid(pl:GetParent()) then return false end
    local id = pl:Team()
    if id == TEAM_PROPS then return gm:HasLiveDisguise(pl) end
    return id == TEAM_HUNTERS and released
end

local function bounds(pl)
    if pl:Crouching() then return pl:GetHullDuck() end
    return pl:GetHull()
end

local function trace(from, to, low, high, ignore)
    return util.TraceHull({
        start = from, endpos = to, mins = low, maxs = high, filter = ignore,
        mask = MASK_PLAYERSOLID, collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
    })
end

local function inside(p, box)
    local a, b = box.low, box.high
    return p.x > a.x and p.x < b.x and p.y > a.y and p.y < b.y and p.z > a.z and p.z < b.z
end

-- Player collision groups can hide a body from traces. Expand each body by
-- our movement bounds and test our feet against that volume instead.
local function occupants(pl, pos, low, high, ignore)
    local boxes = {}
    for _, other in player.Iterator() do
        if other ~= pl and other:Alive() and not other:IsObserver() then
            local a, b = bounds(other)
            local at = other:GetPos()
            local box = {low = at + a - high, high = at + b - low}
            box.overlap = inside(pos, box)
            if box.overlap then
                -- We may move out of this player, never into another one.
                ignore[#ignore+1] = other
                if IsValid(other.ph_prop) then ignore[#ignore+1] = other.ph_prop end
            end
            boxes[#boxes+1] = box
        end
    end
    return boxes
end

local function clearOfPlayers(pos, dest, boxes)
    for _, box in ipairs(boxes) do
        if inside(dest, box) then return false end
        if box.overlap then
            -- Leave on the near side instead of skipping through a player.
            local center = (box.low + box.high) * 0.5
            if not ((dest.x <= box.low.x and pos.x <= center.x) or (dest.x >= box.high.x and pos.x >= center.x)
                or (dest.y <= box.low.y and pos.y <= center.y) or (dest.y >= box.high.y and pos.y >= center.y)) then
                return false
            end
        elseif util.IntersectRayWithOBB(pos, dest - pos, vector_origin, angle_zero, box.low, box.high) then
            return false
        end
    end
    return true
end

-- Sweeping the full hull from inside a solid always fails. Sweep the leading
-- part, including the center, so even a thin door between us and a clear
-- landing stops the search. Never filter out the world or a blocking prop.
local function corridor(pos, dir, low, high, ignore, axis)
    local a, b = Vector(low), Vector(high)
    if dir[axis] > 0 then a[axis] = 0 else b[axis] = 0 end
    local path = trace(pos, pos + dir * limit, a, b, ignore)
    if path.StartSolid or path.AllSolid then return 0 end
    return path.Fraction * limit
end

local function findExit(pl, pos, low, high, ignore)
    local boxes = occupants(pl, pos, low, high, ignore)
    local function landing(from, to, probeHigh)
        local floor = trace(from, to, low, probeHigh or high, ignore)
        if not floor.Hit or floor.StartSolid or floor.AllSolid or floor.HitNormal.z < 0.7 then return end
        if IsValid(floor.Entity) and (floor.Entity:IsPlayer() or floor.Entity:GetClass() == "ph_prop") then return end
        local dest = floor.HitPos + Vector(0,0,0.1)
        if not util.IsInWorld(dest) or not clearOfPlayers(pos, dest, boxes) then return end
        local final = trace(dest, dest, low, high, ignore)
        if final.StartSolid or final.AllSolid then return end
        -- An edge touching one corner of a wide prop is not enough support.
        local support = util.TraceLine({
            start = dest, endpos = dest - Vector(0,0,2), filter = ignore,
            mask = MASK_PLAYERSOLID, collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
        })
        if support.Hit and not support.StartSolid and support.HitNormal.z >= 0.7 then return dest end
    end

    -- A shallow floor clip can be resolved in place. The starting feet of
    -- the downward probe must stay below the middle of the original body.
    local up = landing(pos + Vector(0,0,math.min(4, high.z * 0.4)), pos)
    if up then return up end

    -- A ceiling clip blocks every full-height sweep. Trace the entire
    -- footprint up to the body center down to the first floor. The landing
    -- still needs headroom for the full hull and clear space below us.
    local lowerHalf = Vector(high.x, high.y, (low.z + high.z) * 0.5)
    local down = landing(pos, pos - Vector(0,0,maxDrop), lowerHalf)
    if down then return down end

    local reach = {}
    for i, dir in ipairs(directions) do
        -- Check both leading faces on a diagonal to catch off-center posts.
        local x = dir.x == 0 and limit or corridor(pos, dir, low, high, ignore, "x")
        local y = dir.y == 0 and limit or corridor(pos, dir, low, high, ignore, "y")
        reach[i] = math.min(x, y)
    end

    -- Try the nearest ring first, staying on the same level.
    for _, radius in ipairs(rings) do
        for i, dir in ipairs(directions) do
            if reach[i] >= radius then
                local at = pos + dir * radius
                local dest = landing(at + Vector(0,0,1), at - Vector(0,0,4))
                if dest then return dest end
            end
        end
    end
end

-- Both the periodic check and !unstuck require a persistent, stationary
-- obstruction. A player standing perfectly still in the clear is just hiding.
local function check(gm, pl, manual, now, released)
    if not now or not eligible(gm, pl, released) then
        pl.PHStuck = nil
        return false, "Unstuck is only available while you can play.", nil, "notices.unstuck_playing"
    end
    if now < (pl.PHNextRecovery or 0) then
        return false, "Please wait before trying unstuck again.", nil, "notices.unstuck_wait"
    end

    local pos, prop = pl:GetPos(), pl.ph_prop
    local low, high = bounds(pl)
    local ignore = {pl, prop}
    local hit = trace(pos, pos, low, high, ignore)
    if not hit.StartSolid and not hit.AllSolid then
        local requested = pl.PHStuck and pl.PHStuck.requested
        pl.PHStuck = nil
        return false, "You aren't stuck.", requested, "notices.unstuck_clear"
    end
    local state = pl.PHStuck
    local shape = IsValid(prop) and prop.PHShape or nil
    if not state or state.round ~= gm.PHRoundGeneration or state.shape ~= shape
        or state.low ~= low or state.high ~= high or state.pos:DistToSqr(pos) > 4 then
        state = {since = now, pos = pos, low = low, high = high, shape = shape, round = gm.PHRoundGeneration}
        pl.PHStuck = state
    end
    if manual then state.requested = true end
    if now - state.since < (state.requested and manualDelay or automaticDelay) then
        return false, "Checking for a safe spot...", nil, "notices.unstuck_check"
    end
    local dest = findExit(pl, pos, low, high, ignore)
    pl.PHStuck = nil
    if not dest then
        return false, "No safe spot nearby. Try again when the obstruction moves.", state.requested, "notices.unstuck_blocked"
    end

    pl.PHNextRecovery = now + cooldown
    pl:SetPos(dest)
    pl:SetLocalVelocity(vector_origin)
    if IsValid(prop) and not IsValid(prop:GetParent()) then
        prop:SetPos(shape and dest - shape.offset or dest)
    end
    return true, "You're unstuck.", nil, "notices.unstuck_done"
end

function GM:CheckUnstuck(pl, manual)
    if not self:FeatureEnabled("unstuck") then
        pl.PHStuck = nil
        return false, "Unstuck is disabled on this server.", nil, "notices.unstuck_disabled"
    end
    return check(self, pl, manual, roundState(self))
end

timer.Create("PH_Unstuck", 0.25, 0, function()
    if not GAMEMODE:FeatureEnabled("unstuck") then return end
    local now, released = roundState(GAMEMODE)
    for _, pl in player.Iterator() do
        local moved, _, requested, key = check(GAMEMODE, pl, false, now, released)
        if moved or requested then GAMEMODE.PHNotice(pl, key) end
    end
end)

hook.Add("PHFeatureChanged", "PH_Unstuck", function(key, enabled)
    if key ~= "unstuck" or enabled then return end
    -- Discard old observations and requests without resetting cooldowns.
    for _, pl in player.Iterator() do pl.PHStuck = nil end
end)

local function request(pl)
    if not IsValid(pl) or CurTime() < (pl.PHNextUnstuckRequest or 0) then return end
    pl.PHNextUnstuckRequest = CurTime() + 1
    local _, message, _, key = GAMEMODE:CheckUnstuck(pl, true)
    if key then GAMEMODE.PHNotice(pl, key) else pl:ChatPrint(message) end
end

hook.Add("PlayerSay", "PH_Unstuck", function(pl, text)
    if text:lower():Trim() ~= "!unstuck" then return end
    request(pl)
    return ""
end)
concommand.Add("ph_unstuck", request)

local function reset(pl)
    pl.PHStuck = nil
    pl.PHNextRecovery = nil
    pl.PHNextUnstuckRequest = nil
end
hook.Add("PlayerSpawn", "PH_Unstuck", reset)
hook.Add("PostPlayerDeath", "PH_Unstuck", reset)
hook.Add("OnPlayerChangedTeam", "PH_Unstuck", reset)
if GM:FeatureEnabled("unstuck") then print("[Prop Hunt] Unstuck recovery enabled.") end
