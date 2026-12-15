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
    local hit = trace(pos, pos, starts.ignore or ply)
    return not hit.StartSolid and not hit.AllSolid and not hit.Hit
end

-- Sparse maps can have fewer starts than players. Stay on the same side of
-- walls and require walkable ground before using space beside a marker.
local function nearby(origin, starts, ply)
    for radius = 48, 96, 48 do
        for i = 0, 7 do
            local angle = i * math.pi / 4
            local pos = origin + Vector(math.cos(angle), math.sin(angle), 0) * radius
            if not trace(origin, pos, ply, MASK_PLAYERSOLID_BRUSHONLY).Hit then
                local floor = trace(pos, pos - Vector(0, 0, 48), starts.ignore or ply)
                if floor.Hit and not floor.StartSolid and floor.HitNormal.z >= 0.7 then
                    local target = floor.HitPos + lift
                    if clear(target, starts, ply) then return target end
                end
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
                local pos = point:GetPos() + lift
                if clear(pos, starts, ply) and hook.Run("IsSpawnpointSuitable", ply, point, false) then
                    return point, pos
                end
            end
        end
    end

    for _, group in ipairs(groups) do
        for _, point in ipairs(group) do
            if IsValid(point) then
                local pos = nearby(point:GetPos() + lift, starts, ply)
                if pos then return point, pos, true end
            end
        end
    end
end

function GM:PlayerSelectSpawn(ply, transition)
    ply.PHSpawnPosition = nil
    if transition then return end
    local starts = batch or collectStarts()
    local groups = starts[ply:Team()] or starts.observer
    local point, pos, offset = choose(ply, starts, groups)
    -- One-sided maps may have only the other team's markers.
    if not point and groups.other then
        point, pos, offset = choose(ply, starts, {groups.other})
    end
    if not point then
        -- Never force a kill or deliberately return a marker inside solid geometry.
        if batch then print("[Prop Hunt] No clear spawn for player " .. ply:UserID() .. " on " .. game.GetMap()) end
        return
    end
    starts.taken[#starts.taken + 1] = pos
    if offset then ply.PHSpawnPosition = pos end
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
    if ply.PHSpawnPosition then
        ply:SetPos(ply.PHSpawnPosition)
        ply.PHSpawnPosition = nil
    end
end)
