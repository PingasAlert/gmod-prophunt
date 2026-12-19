-- Use the standing hull that PlayerSpawn restores, even after playing a tiny prop.
local mins, maxs = Vector(-16, -16, 0), Vector(16, 16, 72)
local lift = Vector(0, 0, 1)
local batch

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

-- A marker is a search origin. A clear box in midair or balanced over an
-- edge isn't a safe place to lock a Hunter for the entire hiding period.
local function landing(origin, starts, ply)
    local ignore = starts.ignore or ply
    local floor = trace(origin, origin - Vector(0, 0, 48), ignore)
    if not floor.Hit or floor.StartSolid or floor.AllSolid or floor.HitNormal.z < 0.7 then return end
    local support = floor.Entity
    if IsValid(support) and (support:IsPlayer() or support:GetClass() == "ph_prop") then return end
    local pos = floor.HitPos + lift
    if not clear(pos, starts, ply) then return end
    local center = util.TraceLine({
        start = pos, endpos = pos - Vector(0, 0, 3), filter = ignore,
        mask = MASK_PLAYERSOLID, collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
    })
    if center.Hit and not center.StartSolid and center.HitNormal.z >= 0.7 then return pos end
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

local function choose(ply, starts, groups)
    for _, group in ipairs(groups) do
        -- Random starting index, then visit every marker once without replacement.
        local offset = #group > 0 and math.random(#group) - 1 or 0
        for i = 1, #group do
            local point = group[(offset + i - 1) % #group + 1]
            if IsValid(point) then
                local pos = landing(point:GetPos() + lift, starts, ply)
                if pos and hook.Run("IsSpawnpointSuitable", ply, point, false) then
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
    ply.PHSpawnPosition = nil
    if transition then return end
    local starts = batch or collectStarts()
    local point, pos = selectStart(ply, starts)
    if not point then
        -- Never force a kill or deliberately return a marker inside solid geometry.
        if batch then print("[Prop Hunt] No clear spawn for player " .. ply:UserID() .. " on " .. game.GetMap()) end
        return
    end
    starts.taken[#starts.taken + 1] = pos
    ply.PHSpawnPosition = pos
    return point
end

function GM:SpawnPropHuntPlayers()
    -- Rebuild after map cleanup and team swaps. Only this round's participants
    -- are moving away from their old positions. Leave observers in place.
    local players = {}
    for _, ply in ipairs(player.GetAll()) do
        if (ply:Team() == TEAM_HUNTERS or ply:Team() == TEAM_PROPS) and ply:CanRespawn() then
            players[#players + 1] = ply
        end
    end
    batch = collectStarts()
    batch.ignore = players
    for _, ply in ipairs(players) do
        if IsValid(ply) then ply:Spawn() end
    end
    batch = nil
end

hook.Add("PlayerSpawn", "PH_ApplySpawnPosition", function(ply)
    ply.PHHunterStart = ply:Team() == TEAM_HUNTERS and ply.PHSpawnPosition or nil
    if ply.PHSpawnPosition then
        ply:SetPos(ply.PHSpawnPosition)
        ply:SetLocalVelocity(vector_origin)
        ply.PHSpawnPosition = nil
    end
end)

-- Map cleanup and moving objects can invalidate a start after selection.
-- Called once by the current spawn's release timer, never during hunting.
function GM:CheckHunterSpawn(ply)
    local planned = ply.PHHunterStart
    ply.PHHunterStart = nil
    if not ply.PHHunterHiding or ply:Team() ~= TEAM_HUNTERS or not ply:Alive() then return end

    -- Movement traces can miss players. Check live hulls at the Hunter's
    -- current position as well as at any fallback, even on level ground.
    local occupied = {}
    for _, other in ipairs(player.GetAll()) do
        if other ~= ply and other:Alive() and not other:IsObserver() then
            local low, high = other:GetHull()
            if other:Crouching() then low, high = other:GetHullDuck() end
            local pos = other:GetPos()
            occupied[#occupied + 1] = {low = pos + low, high = pos + high}
        end
    end
    local here = ply:GetPos()
    local starts = {taken = {}, occupied = occupied}
    local floor = landing(here, starts, ply)
    if floor and math.abs(floor.z - here.z) <= 2 then return end

    local dest = planned and landing(planned, starts, ply)
    if not dest then
        starts = collectStarts()
        starts.occupied = occupied
        local _, alternate = selectStart(ply, starts)
        dest = alternate
    end
    if not dest then
        print("[Prop Hunt] No clear Hunter start at release for player " .. ply:UserID() .. " on " .. game.GetMap())
        return
    end
    ply:SetPos(dest)
    ply:SetLocalVelocity(vector_origin)
end
