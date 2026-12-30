-- A roll belongs to one life. The bag and cooldown belong to the account
-- for this map, so switching teams, dying or reconnecting can't reroll it.
local dice = GM.PHDice
local active = GAMEMODE and GAMEMODE.PHDiceActive or {}
local accounts = GAMEMODE and GAMEMODE.PHDicePlayers or {}
GM.PHDiceActive, GM.PHDicePlayers = active, accounts

util.AddNetworkString("PH_DiceState")

local path = "prop_hunt/dice.json"
if file.Exists(path, "DATA") then
    if not dice.loadPairs(file.Read(path, "DATA")) then
        print("[PH Dice] Invalid " .. path .. ". Using the packaged rolls.")
    end
end

local function playerKey(pl)
    local id = GAMEMODE:PropHuntAccountID(pl)
    if not id then return pl end
    -- Authentication can finish after the first roll. Retain each Steam
    -- bag already in progress and carry over any missing role's bag.
    local pending = accounts[pl]
    if pending then
        local saved = accounts[id] or pending
        saved.nextRoll = math.max(saved.nextRoll, pending.nextRoll)
        saved[TEAM_PROPS] = saved[TEAM_PROPS] or pending[TEAM_PROPS]
        saved[TEAM_HUNTERS] = saved[TEAM_HUNTERS] or pending[TEAM_HUNTERS]
        accounts[id], accounts[pl] = saved, nil
    end
    return id
end

local function sendState(pl)
    if pl:IsBot() then return end
    local roll, account = active[pl], accounts[playerKey(pl)]
    net.Start("PH_DiceState")
    net.WriteUInt(GetGlobalInt("RoundNumber", 0), 16)
    -- Keep the short packet for the original 14 outcomes. Seven extra
    -- bits cover all 36 defaults plus up to 32 host-defined outcomes.
    local index = roll and roll.index or 0
    net.WriteUInt(math.min(index, 15), 4)
    net.WriteFloat(roll and roll.deadline or 0)
    net.WriteFloat(account and account.nextRoll or 0)
    if index >= 15 then net.WriteUInt(index, 7) end
    net.Send(pl)
end

local function clear(pl, disconnect)
    local roll = active[pl]
    if not roll then return end
    active[pl] = nil
    if roll.restore then roll.restore() end
    if not disconnect and IsValid(pl) then sendState(pl) end
end

function GM:ClearDiceEffect(pl)
    clear(pl)
end

function GM:ResetDiceEffects()
    for pl in pairs(active) do clear(pl) end
end

-- The content editor syncs the same catalog to clients. Preserve a running
-- effect if only its slot moved. Never reapply HP or restart its duration.
function GM:ApplyDiceCatalog(raw, disabled)
    if type(disabled) ~= "table" then return false end
    local old = dice.effects
    if not dice.loadPairs(raw) then return false end
    local enabled = {}
    dice.Disabled = {}
    for i, effect in ipairs(dice.effects) do
        if disabled[effect.name] then
            dice.Disabled[effect.name] = true
        else
            enabled[effect.name] = i
        end
    end
    for pl, roll in pairs(active) do
        local prior = old[roll.index]
        local index = prior and enabled[prior.name]
        local effect = dice.effects[index]
        if not effect or effect.role ~= prior.role or effect.description ~= prior.description then
            clear(pl)
        elseif index ~= roll.index then
            roll.index = index
            if IsValid(pl) then sendState(pl) end
        end
    end
    return true
end

-- Only the disguise's validated Hunter damage path supplies an opponent.
-- UI, expiry and penalty checks must never consume an on-hit effect.
function GM:GetDiceEffect(pl, opponent)
    local roll = active[pl]
    if not roll then return end
    if not IsValid(pl) or not self:InRound() or self.IsEndOfGame
        or self.PHRoundGeneration ~= roll.round or CurTime() >= roll.deadline
        or not pl:Alive() or pl:IsObserver() or pl:Team() ~= roll.team then
        clear(pl)
        return
    end
    local effect = dice.effects[roll.index]
    if opponent and effect then
        if effect.range and pl:GetPos():DistToSqr(opponent:GetPos()) > effect.range^2 then return end
        if effect.still and pl:GetVelocity():LengthSqr() > 1 then return end
        if effect.once then clear(pl) end
    end
    return effect
end

-- A same-size swap of enabled rolls must invalidate the previous shuffle.
local function draw(account, side, pool)
    local bag = account[side]
    local signature = table.concat(pool, ",")
    if not bag or bag.signature ~= signature or bag.profile ~= dice.customRaw or #bag == 0 then
        local last = bag and bag.last
        bag = pool
        bag.signature, bag.profile = signature, dice.customRaw
        for i = #bag, 2, -1 do
            local j = math.random(i)
            bag[i], bag[j] = bag[j], bag[i]
        end
        if #bag > 1 and bag[#bag] == last then bag[1], bag[#bag] = bag[#bag], bag[1] end
        account[side] = bag
    end
    bag.last = table.remove(bag)
    return bag.last
end

-- Throttle feedback only. A request just before release or cooldown expiry
-- must never delay a valid roll.
local function reject(pl, key, sync, ...)
    local now = CurTime()
    if now >= (pl.PHNextDiceReply or 0) then
        pl.PHNextDiceReply = now + 0.4
        GAMEMODE.PHNotice(pl, key, ...)
        if sync then sendState(pl) end
    end
    return false
end

function GM:RollDice(pl)
    if not IsValid(pl) or not pl:IsPlayer() or pl:IsBot() then return false end
    if not self:FeatureEnabled("dice") then return reject(pl, "notices.dice_off") end
    local now = CurTime()
    local side = pl:Team()
    if not self:InRound() or self.IsEndOfGame or not pl:Alive() or pl:IsObserver()
        or (side ~= TEAM_PROPS and side ~= TEAM_HUNTERS) then
        return reject(pl, "notices.dice_alive")
    end
    if pl.PHHunterHiding or now < GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME then
        return reject(pl, "notices.dice_release")
    end

    local key = playerKey(pl)
    local account = accounts[key] or {nextRoll = 0}
    if now < account.nextRoll then
        return reject(pl, "notices.dice_wait", true, math.ceil(account.nextRoll - now))
    end

    local pool = dice.choices(side, HUNTER_FIRE_PENALTY)
    if #pool == 0 then return reject(pl, "dice.none") end
    clear(pl)
    local index = draw(account, side, pool)
    local effect = dice.effects[index]
    local instant = effect.health and self:ApplyDiceHealth(pl, effect.health)
    if not instant then
        local roll = {team=side, round=self.PHRoundGeneration, index=index, deadline=now+dice.duration}
        self:StartDiceEffect(pl, effect, roll, now)
        active[pl] = roll
    end
    account.nextRoll = now + dice.cooldown
    accounts[key] = account
    pl.PHNextDiceReply = now + 0.4
    sendState(pl)
    -- Only built-ins have stable catalogue numbers. A custom name cannot
    -- contain a dot, so it can never be mistaken for a stock phrase.
    local stock = index <= dice.defaultCount
    local name = stock and "rolls.name." .. index or effect.name
    if instant then
        self.PHNotice(pl, "notices.rolled_hp", name, pl:Health())
    elseif effect.health then
        local message = effect.good and "notices.rolled_faster" or "notices.rolled_slower"
        self.PHNotice(pl, message, name, dice.duration, math.abs(effect.health))
    else
        local detail = stock and "rolls.detail." .. index or effect.description
        self.PHNotice(pl, "notices.rolled", name, dice.duration, detail)
    end
    return true
end

local function request(pl) GAMEMODE:RollDice(pl) end
concommand.Add("ph_rtd", request)
concommand.Add("rtd", request)
hook.Add("PlayerSay", "PH_Dice", function(pl, text)
    local cmd = text:lower():Trim()
    if cmd ~= "!rtd" and cmd ~= "!roll" then return end
    request(pl)
    return ""
end)

hook.Add("Think", "PH_Dice", function()
    local now = CurTime()
    for pl, roll in pairs(active) do
        local effect = GAMEMODE:GetDiceEffect(pl)
        if effect and roll.nextPulse and now >= roll.nextPulse then
            GAMEMODE:PulseDiceEffect(pl, effect, roll, now)
        end
    end
end)
hook.Add("EntityFireBullets", "PH_Dice", function(pl, bullet)
    if active[pl] then dice.adjustSpread(GAMEMODE:GetDiceEffect(pl), bullet) end
end)
hook.Add("PlayerFootstep", "PH_Dice", function(pl)
    local effect = GAMEMODE:GetDiceEffect(pl)
    if not effect or not effect.steps then return end
    if effect.steps == "metal" and not GAMEMODE.NoPlayerFootsteps then
        pl:EmitSound("player/footsteps/metal" .. math.random(1,4) .. ".wav", 75, 95, 0.9)
    end
    return true
end)
hook.Add("PlayerSpawn", "PH_Dice", function(pl)
    clear(pl, true)
    if not pl:IsBot() and accounts[playerKey(pl)] then sendState(pl) end
end)
hook.Add("PostPlayerDeath", "PH_Dice", function(pl) clear(pl) end)
hook.Add("OnPlayerChangedTeam", "PH_Dice", function(pl) clear(pl) end)
hook.Add("PlayerAuthed", "PH_Dice", function(pl) playerKey(pl) end)
hook.Add("PlayerDisconnected", "PH_Dice", function(pl)
    clear(pl, true)
    accounts[pl] = nil
end)
hook.Add("OnReloaded", "PH_Dice", function() GAMEMODE:ResetDiceEffects() end)
hook.Add("PHFeatureChanged", "PH_Dice", function(key, enabled)
    if key == "dice" and not enabled then GAMEMODE:ResetDiceEffects() end
end)
