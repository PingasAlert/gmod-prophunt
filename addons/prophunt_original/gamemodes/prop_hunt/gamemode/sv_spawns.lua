-- Use the standing hull that PlayerSpawn restores, even after playing a tiny prop.
local mins, maxs = Vector(-16, -16, 0), Vector(16, 16, 72)
local lift = Vector(0, 0, 1)

local function collectStarts()
    local hunters, props, shared = {}, {}, {}
    local classes = {info_player_start = shared, gmod_player_start = shared, info_player_teamspawn = shared}
    for _, name in ipairs(scripted_ents.GetMember("gmod_player_start", "SpawnPointClasses") or {}) do
        if name ~= "info_survivor_position" then classes[name] = shared end
    end
    for _, name in ipairs(team.GetSpawnPoint(TEAM_HUNTERS) or {}) do classes[name] = hunters end
    for _, name in ipairs(team.GetSpawnPoint(TEAM_PROPS) or {}) do
        classes[name] = classes[name] == hunters and shared or props
    end

    for _, ent in ents.Iterator() do
        local pool = classes[ent:GetClass()]
        if pool and ent:IsInWorld() then pool[#pool + 1] = ent end
    end
    return {
        [TEAM_HUNTERS] = {hunters, shared, other = props},
        [TEAM_PROPS] = {props, shared, other = hunters},
        observer = {shared, hunters, props},
        taken = {}
    }
end

local function trace(from, to, ignore, mask)
    return util.TraceHull({
        start = from, endpos = to, mins = mins, maxs = maxs, filter = ignore,
        mask = mask or MASK_PLAYERSOLID, collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
    })
end

-- Some player collision groups are invisible to movement traces.
local function addOccupant(boxes, other)
    if not other:Alive() or other:IsObserver() then return end
    local low, high = other:GetHull()
    if other:Crouching() then low, high = other:GetHullDuck() end
    local pos = other:GetPos()
    boxes[#boxes + 1] = {low = pos + low, high = pos + high}
end

local function clear(pos, starts, ply)
    if not util.IsInWorld(pos) then return false end
    for _, other in ipairs(starts.taken) do
        if math.abs(pos.x - other.x) < 32 and math.abs(pos.y - other.y) < 32
            and math.abs(pos.z - other.z) < 72 then return false end
    end
    if starts.occupied then
        for _, box in ipairs(starts.occupied) do
            if pos.x + maxs.x > box.low.x and pos.x + mins.x < box.high.x
                and pos.y + maxs.y > box.low.y and pos.y + mins.y < box.high.y
                and pos.z + maxs.z > box.low.z and pos.z < box.high.z then return false end
        end
    end
    local hit = trace(pos, pos, starts.ignore or ply)
    return not hit.StartSolid and not hit.AllSolid and not hit.Hit
end

local function supported(pos, ignore)
    local center = util.TraceLine({
        start = pos, endpos = pos - Vector(0, 0, 3), filter = ignore,
        mask = MASK_PLAYERSOLID, collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
    })
    if not center.Hit or center.StartSolid or center.HitNormal.z < 0.7 then return false end
    local ent = center.Entity
    return not IsValid(ent) or not (ent:IsPlayer() or ent:GetClass() == "ph_prop")
end

-- A marker is a search origin. A clear box in midair or balanced over an
-- edge isn't a safe place to lock a Hunter for the entire hiding period.
local function landing(origin, starts, ply)
    local ignore = starts.ignore or ply
    local floor = trace(origin, origin - Vector(0, 0, 48), ignore)
    if not floor.Hit or floor.StartSolid or floor.AllSolid or floor.HitNormal.z < 0.7 then return end
    local support = floor.Entity
    if IsValid(support) and (support:IsPlayer() or support:GetClass() == "ph_prop") then return end
    local pos = floor.HitPos + lift
    if clear(pos, starts, ply) and supported(pos, ignore) then return pos end
end

-- Sparse maps can have fewer starts than players. Stay on the same side of
-- walls and require walkable ground before using space beside a marker.
local function nearby(origin, starts, ply)
    for radius = 48, 96, 48 do
        for i = 0, 7 do
            local angle = i * math.pi / 4
            local pos = origin + Vector(math.cos(angle), math.sin(angle), 0) * radius
            local path = trace(origin, pos, ply, MASK_PLAYERSOLID_BRUSHONLY)
            if not path.Hit and not path.StartSolid and not path.AllSolid then
                local target = landing(pos, starts, ply)
                if target then return target end
            end
        end
    end
end

local function suitable(ply, point, starts)
    if starts.ignore then
        -- The base gamemode checks last round's occupants. For a batch we
        -- check reservations and nonparticipants instead, retaining add-on vetoes.
        return hook.Call("IsSpawnpointSuitable", nil, ply, point, false) ~= false
    end
    return hook.Run("IsSpawnpointSuitable", ply, point, false)
end

local function choose(ply, starts, groups)
    for _, group in ipairs(groups) do
        -- Random starting index, then visit every marker once without replacement.
        local offset = #group > 0 and math.random(#group) - 1 or 0
        for i = 1, #group do
            local point = group[(offset + i - 1) % #group + 1]
            if IsValid(point) then
                local pos = landing(point:GetPos() + lift, starts, ply)
                if pos and suitable(ply, point, starts) then
                    return point, pos
                end
            end
        end
    end

    for _, group in ipairs(groups) do
        for _, point in ipairs(group) do
            if IsValid(point) then
                local pos = nearby(point:GetPos() + lift, starts, ply)
                if pos then return point, pos end
            end
        end
    end
end

local function selectStart(ply, starts)
    local groups = starts[ply:Team()] or starts.observer
    local point, pos = choose(ply, starts, groups)
    -- One-sided maps may have only the other team's markers.
    if not point and groups.other then
        return choose(ply, starts, {groups.other})
    end
    return point, pos
end

function GM:PlayerSelectSpawn(ply, transition)
    -- The round has already checked and reserved this player's destination.
    if ply.PHSpawnMarker then return ply.PHSpawnMarker end
    ply.PHSpawnPosition = nil
    if transition then return end
    local point, pos = selectStart(ply, collectStarts())
    ply.PHSpawnPosition = pos
    return point
end

local function place(ply, pos)
    ply:SetPos(pos)
    ply:SetLocalVelocity(vector_origin)
end

function GM:SpawnPropHuntPlayers()
    -- Rebuild after map cleanup and team swaps. Only this round's participants
    -- are moving away from their old positions. Leave observers in place.
    local players, starts, markers = {}, collectStarts(), {}
    starts.ignore, starts.occupied = {}, {}
    for _, ply in ipairs(player.GetAll()) do
        if (ply:Team() == TEAM_HUNTERS or ply:Team() == TEAM_PROPS) and ply:CanRespawn() then
            players[#players + 1] = ply
            starts.ignore[#starts.ignore + 1] = ply
            if IsValid(ply.ph_prop) then starts.ignore[#starts.ignore + 1] = ply.ph_prop end
        else
            addOccupant(starts.occupied, ply)
        end
    end
    -- Reserve the full batch before spawning anyone. A nil selection lets
    -- the engine choose an unchecked origin, including an old spectator view.
    for i, ply in ipairs(players) do
        local point, pos = selectStart(ply, starts)
        if not point then
            print("[Prop Hunt] No clear spawn for player " .. ply:UserID() .. " on " .. game.GetMap())
            return false
        end
        markers[i], starts.taken[i] = point, pos
    end

    for i, ply in ipairs(players) do
        if not IsValid(ply) then return false end
        local pos = starts.taken[i]
        if ply:IsObserver() then ply:UnSpectate() end
        ply.PHSpawnMarker, ply.PHSpawnPosition = markers[i], pos
        ply:Spawn()
        ply.PHSpawnMarker, ply.PHSpawnPosition = nil, nil
        if not ply:Alive() or ply:IsObserver() then return false end
        -- Finish the spawn at the reserved origin even if a hook restored
        -- the old position after PlayerSpawn ran.
        if ply:GetPos():DistToSqr(pos) > 4 then place(ply, pos) end
        if ply.PHHunterHiding then
            local generation = ply.PHHunterSpawnGeneration
            timer.Simple(engine.TickInterval(), function()
                if IsValid(ply) and ply.PHHunterSpawnGeneration == generation then
                    self:CheckHunterSpawn(ply, true)
                end
            end)
        end
    end
    return true
end

hook.Add("PlayerSpawn", "PH_ApplySpawnPosition", function(ply)
    ply.PHHunterStart = ply:Team() == TEAM_HUNTERS and ply.PHSpawnPosition or nil
    if ply.PHSpawnPosition then
        place(ply, ply.PHSpawnPosition)
        ply.PHSpawnPosition = nil
    end
end)

-- Check once after the observer transition settles, then again at release
-- in case a moving object or another player has blocked the Hunter.
function GM:CheckHunterSpawn(ply, settling)
    local planned = ply.PHHunterStart
    if not ply.PHHunterHiding or ply:Team() ~= TEAM_HUNTERS or not ply:Alive() then return end
    if not settling then ply.PHHunterStart = nil end

    local occupied = {}
    for _, other in ipairs(player.GetAll()) do
        if other ~= ply then addOccupant(occupied, other) end
    end
    local here = ply:GetPos()
    local starts = {taken = {}, occupied = occupied}
    -- A stale death position can also have good ground. Enforce the spawn
    -- reservation only at the start, never pull a clear Hunter back at release.
    if not settling or not planned or here:DistToSqr(planned) <= 4 then
        -- Test the standing hull where it is. Applying the marker's extra
        -- lift to grounded feet can falsely reject a low but clear ceiling.
        if clear(here, starts, ply) and supported(here + lift, ply) then return end
    end

    local dest = planned and landing(planned, starts, ply)
    if not dest then
        starts = collectStarts()
        starts.occupied = occupied
        local _, alternate = selectStart(ply, starts)
        dest = alternate
    end
    if not dest then
        print("[Prop Hunt] No clear Hunter start for player " .. ply:UserID() .. " on " .. game.GetMap())
        return
    end
    if settling then ply.PHHunterStart = dest end
    place(ply, dest)
end
