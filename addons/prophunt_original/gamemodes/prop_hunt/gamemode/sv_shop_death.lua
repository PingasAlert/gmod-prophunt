util.AddNetworkString("PH_ShopDeath")

hook.Add("PlayerSpawn", "PH_ShopDeath", function(pl)
    pl.PHShopSpawnDeaths = pl:Deaths()
    pl.PHShopFall = nil
end)

local function eligible(gm, pl, item)
    if not item or item.slot ~= "death" or not pl.PHShopSpawnDeaths or not gm:InRound()
        or pl.PHShopLeftRound == gm.PHRoundGeneration or gm.PHShop.disabled[item.id]
        or not gm.PHShop.CategoryEnabled("death") then return false end
    local roster = gm.PHRoundRoster and gm.PHRoundRoster[pl:Team()]
    return roster and table.HasValue(roster, pl)
end

local function fallSource(gm, pl)
    if not IsValid(pl) then return end
    local item = gm.PHShop.items[pl.PHShopDeath]
    if not item or (item.base or item.id) ~= 22 or not eligible(gm, pl, item) then return end
    local ent
    if pl:Team() == TEAM_HUNTERS then
        ent = pl
    elseif pl:Team() == TEAM_PROPS then
        ent = pl.ph_prop
        if not IsValid(ent) or ent:GetOwner() ~= pl then return end
    else
        return
    end
    local model = ent:GetModel()
    if type(model) ~= "string" or #model > 240 then return end
    model = model:gsub("\\", "/")
    local path = model:lower()
    if path:match("^models/.+%.mdl$") and path ~= "models/error.mdl"
        and not path:find("..", 1, true) then return ent, model end
end

-- Fretta checks this before creating its normal ragdoll.
function GM:ShouldUseBlockFall(pl)
    return fallSource(self, pl) ~= nil
end

-- The PostPlayerDeath cleanup can remove ph_prop before the shop runs.
-- Take a value snapshot earlier, including the disguise's offset and locked
-- yaw. Never substitute the invisible Prop owner or send a player reference.
local function captureFall(pl)
    local ent, model = fallSource(GAMEMODE, pl)
    if not ent then return end
    local groups = {}
    for i = 1, math.min(31, ent:GetNumBodyGroups()) do
        groups[i] = math.min(255, ent:GetBodygroup(i-1))
    end
    pl.PHShopFall = {
        hunter = ent == pl, model = model, pos = ent:GetPos(), angles = ent:GetAngles(),
        skin = math.min(255, ent:GetSkin()), groups = groups
    }
end
hook.Add("PlayerDeath", "PH_ShopFall", captureFall)
hook.Add("PlayerSilentDeath", "PH_ShopFall", captureFall)

local function writeFall(fall)
    net.WriteBool(fall ~= nil)
    if not fall then return end
    net.WriteBool(fall.hunter)
    net.WriteString(fall.model)
    net.WriteVector(fall.pos)
    net.WriteAngle(fall.angles)
    net.WriteUInt(fall.skin, 8)
    net.WriteUInt(#fall.groups, 5)
    for _, group in ipairs(fall.groups) do net.WriteUInt(group, 8) end
end

-- KillSilent is used for both team changes and Prop eliminations. Only a real
-- elimination increments Deaths, and the disguise does that after this hook.
hook.Add("PostPlayerDeath", "PH_ShopDeath", function(pl)
    local gm, id, side = GAMEMODE, pl.PHShopDeath, pl:Team()
    local item = gm.PHShop.items[id]
    local before, fall = pl.PHShopSpawnDeaths, pl.PHShopFall
    local send = eligible(gm, pl, item)
    pl.PHShopSpawnDeaths, pl.PHShopFall = nil, nil
    if not send then return end

    -- Capture only the death site, before the spectator camera can move.
    local round = gm.PHRoundGeneration
    local origin = pl:GetPos() + Vector(0, 0, side == TEAM_PROPS and 16 or 32)
    local velocity = pl:GetVelocity()
    local drift = velocity:GetNormalized() * math.min(40, velocity:Length() * 0.15)
    timer.Simple(0, function()
        -- The last elimination may already have ended this round.
        if not gm.PHShop.CategoryEnabled("death") or gm.PHShop.disabled[id]
            or gm.PHShop.items[id] ~= item or gm.PHRoundGeneration ~= round
            or not IsValid(pl) or pl:Alive() or pl.PHShopSpawnDeaths
            or pl:Team() ~= side or pl.PHShopLeftRound == round or pl:Deaths() <= before then return end
        net.Start("PH_ShopDeath")
        net.WriteUInt(id, 8)
        net.WriteVector(origin)
        net.WriteVector(drift)
        if (item.base or item.id) == 22 then writeFall(fall) end
        net.SendPVS(origin)
    end)
end)
