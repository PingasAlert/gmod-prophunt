util.AddNetworkString("PH_ShopDeath")

hook.Add("PlayerSpawn", "PH_ShopDeath", function(pl)
    pl.PHShopSpawnDeaths = pl:Deaths()
end)

-- KillSilent is used for both team changes and Prop eliminations. Only a real
-- elimination increments Deaths, and the disguise does that after this hook.
hook.Add("PostPlayerDeath", "PH_ShopDeath", function(pl)
    local before = pl.PHShopSpawnDeaths
    pl.PHShopSpawnDeaths = nil
    local gm, id, side = GAMEMODE, pl.PHShopDeath, pl:Team()
    local item = gm.PHShop.items[id]
    if not before or not item or item.slot ~= "death" or not gm:InRound()
        or not gm:FeatureEnabled("cosmetics") then return end
    local roster = gm.PHRoundRoster and gm.PHRoundRoster[side]
    if not roster or not table.HasValue(roster, pl) then return end

    -- Capture only the death site, before the spectator camera can move.
    local round = gm.PHRoundGeneration
    local origin = pl:GetPos() + Vector(0, 0, side == TEAM_PROPS and 16 or 32)
    local velocity = pl:GetVelocity()
    local drift = velocity:GetNormalized() * math.min(40, velocity:Length() * 0.15)
    timer.Simple(0, function()
        -- The last elimination may already have ended this round.
        if not gm:FeatureEnabled("cosmetics") or gm.PHRoundGeneration ~= round
            or not IsValid(pl) or pl:Alive() or pl.PHShopSpawnDeaths
            or pl:Team() ~= side or pl.PHShopLeftRound == round or pl:Deaths() <= before then return end
        net.Start("PH_ShopDeath")
        net.WriteUInt(id, 8)
        net.WriteVector(origin)
        net.WriteVector(drift)
        net.SendPVS(origin)
    end)
end)
