-- Record the engine's actual value after each write. Speed and jump power
-- can be rounded by the engine or independently changed by another add-on.
local function scale(pl, get, set, factor, default)
    local previous = get(pl)
    -- Zero gravity in Source means to use normal map gravity.
    local base = previous == 0 and default or previous
    set(pl, base * factor)
    local applied = get(pl)
    return function()
        if get(pl) == applied then set(pl, previous) end
    end
end

function GM:ApplyDiceMovement(pl, effect)
    if not IsValid(pl) then return end
    if pl.PHRestoreDiceMovement then pl.PHRestoreDiceMovement() end

    local restore, restoreRun
    if effect.speed then
        restore = scale(pl, pl.GetWalkSpeed, pl.SetWalkSpeed, effect.speed)
        restoreRun = scale(pl, pl.GetRunSpeed, pl.SetRunSpeed, effect.speed)
    elseif effect.jump then
        restore = scale(pl, pl.GetJumpPower, pl.SetJumpPower, effect.jump)
    elseif effect.gravity then
        restore = scale(pl, pl.GetGravity, pl.SetGravity, effect.gravity, 1)
    else
        return
    end

    local function cleanup()
        if not IsValid(pl) or pl.PHRestoreDiceMovement ~= cleanup then return end
        pl.PHRestoreDiceMovement = nil
        restore()
        if restoreRun then restoreRun() end
    end
    pl.PHRestoreDiceMovement = cleanup
    return cleanup
end

-- Instant HP rolls must change the disguise's fractional pool too. A flat
-- bonus on a tiny disguise could otherwise heal a larger one almost fully.
function GM:ApplyDiceHealth(pl, percent)
    local prop, hp, cap
    if pl:Team() == TEAM_PROPS then
        if not self:HasLiveDisguise(pl) then return false end
        prop = pl.ph_prop
        hp, cap = prop.health, prop.max_health
    else
        hp, cap = pl:Health(), HUNTER_START_HEALTH or 100
    end
    if not cap or cap <= 0 or not hp or hp <= 0 then return false end
    local amount = cap * math.abs(percent)/100
    if not prop then amount = math.max(1, math.floor(amount + 0.5)) end
    local nextHP
    if percent > 0 then
        if hp >= cap then return false end
        nextHP = math.min(cap, hp + amount)
    else
        if hp <= 1 then return false end
        nextHP = math.max(1, hp - amount)
    end
    if prop then
        prop.health, prop.healthFraction = nextHP, nil
    end
    pl:SetHealth(math.ceil(nextHP))
    return true
end
