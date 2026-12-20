-- Record the engine's actual value after each write. Speed and jump power
-- can be rounded by the engine or independently changed by another add-on.
local function scale(pl, get, set, factor)
    local previous = get(pl)
    set(pl, previous * factor)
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
