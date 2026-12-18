-- Fretta blocks non-player attacks by default. Make a narrow exception for
-- map damage sources, leaving physics props, NPCs and player weapons alone.
local hazards = {
    trigger_hurt = true, point_hurt = true,
    env_laser = true, env_beam = true, env_explosion = true, env_fire = true,
    func_rotating = true, func_door = true, func_door_rotating = true,
    prop_door_rotating = true, func_movelinear = true, func_tracktrain = true,
    func_train = true, func_plat = true, func_platrot = true
}

local function hazard(attacker)
    return IsValid(attacker) and hazards[attacker:GetClass()]
end

local function vulnerable(pl)
    return GAMEMODE:InRound() and not GAMEMODE.NoPlayerDamage
        and pl:Alive() and not pl:IsObserver() and not pl:HasGodMode()
end

function GM:PlayerShouldTakeDamage(pl, attacker)
    if hazard(attacker) then
        -- Hunters use engine damage. Props are handled before this filter.
        return pl:Team() == TEAM_HUNTERS and vulnerable(pl)
    end
    return self.BaseClass.PlayerShouldTakeDamage(self, pl, attacker)
end

hook.Add("EntityTakeDamage", "PH_MapHazards", function(target, dmg)
    local attacker = dmg:GetAttacker()
    if not hazard(attacker) then return end

    -- A volume can touch the player, while a beam can strike the visible
    -- model first. Never pass a second damage event back into the engine.
    local pl = target
    if target:GetClass() == "ph_prop" then
        pl = target:GetOwner()
        if not IsValid(pl) or not pl:IsPlayer() or pl.ph_prop ~= target then return true end
    elseif not target:IsPlayer() or target:Team() ~= TEAM_PROPS then
        return
    end
    local prop = pl.ph_prop
    if not IsValid(prop) or prop:GetOwner() ~= pl or pl:Team() ~= TEAM_PROPS
        or dmg:GetDamage() <= 0 or not vulnerable(pl) then return true end

    -- Pair hits on the two targets within a tick, separately for each source.
    -- Positive counts are unmatched player hits, negative counts model hits.
    local tick = engine.TickCount()
    if prop.PHHazardTick ~= tick then
        prop.PHHazardTick = tick
        prop.PHHazardHits = {}
    end
    local pending = prop.PHHazardHits[attacker] or 0
    local change = target == pl and 1 or -1
    prop.PHHazardHits[attacker] = pending + change
    if pending * change < 0 then return true end
    prop:ApplyPropDamage(dmg)
    return true
end)

function GM:AnnounceHazardDeath(pl, cause)
    self:SendDeathNotice("#" .. cause, cause, pl, 0)
    MsgAll(pl:Nick() .. " was killed by a map hazard (" .. cause .. ").\n")
end

function GM:PlayerDeath(pl, inflictor, attacker)
    if not hazard(attacker) then
        return self.BaseClass.PlayerDeath(self, pl, inflictor, attacker)
    end
    -- The base game reports trigger_hurt as suicide. Keep the normal Hunter
    -- death callbacks and the death already counted by Fretta's DoPlayerDeath.
    pl.DeathTime = CurTime()
    pl.NextSpawnTime = pl.DeathTime + 2
    player_manager.RunClass(pl, "Death", inflictor, attacker)
    self:AnnounceHazardDeath(pl, attacker:GetClass())
end
