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
    elseif effect.crouch then
        restore = scale(pl, pl.GetCrouchedWalkSpeed, pl.SetCrouchedWalkSpeed, effect.crouch)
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

-- One scheduler per active roll. The controller checks life, team, round
-- and deadline before every pulse, so no timer can outlive its owner.
function GM:StartDiceEffect(pl, effect, roll, now)
    if effect.pulse then
        roll.nextPulse = now + ((effect.sonar or effect.beacon) and 1 or effect.pulse)
        if effect.changeSpeed and self:HasLiveDisguise(pl) then roll.model = pl.ph_prop:GetModel() end
    end
    if effect.steps then
        -- All clients predict footsteps. Publish only the suppression flag,
        -- not the owner's outcome, deadline or cooldown.
        pl:SetNWBool("PH_DiceMuteSteps", true)
        roll.restore = function()
            if IsValid(pl) then pl:SetNWBool("PH_DiceMuteSteps", false) end
        end
    else
        roll.restore = self:ApplyDiceMovement(pl, effect)
    end
end

-- Limit ammo rolls to the three standard primary clips. Never refill
-- grenades, touch reserves, overwrite bonus ammo or unload the last round.
local clipAmounts = {weapon_smg1=4, weapon_shotgun=1, weapon_357=1}
local function ammo(pl, direction)
    local weapon = pl:GetActiveWeapon()
    if not IsValid(weapon) then return end
    local amount = clipAmounts[weapon:GetClass()]
    if not amount then return end
    local count, limit = weapon:Clip1(), weapon:GetMaxClip1()
    if direction > 0 and count >= 0 and count < limit then
        weapon:SetClip1(math.min(limit, count + amount))
    elseif direction < 0 and count > 1 then
        weapon:SetClip1(math.max(1, count - amount))
    end
end

local function sonar(pl, radius)
    local enemy = pl:Team() == TEAM_HUNTERS and TEAM_PROPS or TEAM_HUNTERS
    local pos, count = pl:GetPos(), 0
    for _, other in ipairs(team.GetPlayers(enemy)) do
        if other:Alive() and not other:IsObserver() and pos:DistToSqr(other:GetPos()) <= radius^2 then
            count = count + 1
        end
    end
    pl:ChatPrint(("Sonar found %d %s within %d units."):format(count, count == 1 and "enemy" or "enemies", radius))
end

function GM:PulseDiceEffect(pl, effect, roll, now)
    -- Skip missed intervals after a server stall instead of emitting a burst.
    local due = roll.nextPulse
    roll.nextPulse = due + (math.floor((now - due) / effect.pulse) + 1) * effect.pulse
    if effect.heal then
        self:ApplyDiceHealth(pl, effect.heal)
    elseif effect.clip then
        ammo(pl, effect.clip)
    elseif effect.sonar then
        sonar(pl, effect.sonar)
    elseif effect.beacon then
        pl:EmitSound("buttons/blip1.wav", 75, 100, 0.85)
    elseif effect.changeSpeed and self:HasLiveDisguise(pl) then
        local model = pl.ph_prop:GetModel()
        if roll.model and roll.model ~= model then
            roll.nextPulse = nil
            roll.restore = self:ApplyDiceMovement(pl, {speed=effect.changeSpeed})
        end
        roll.model = model
    end
end
