-- A roll belongs to one life. The bag and cooldown belong to the account
-- for this map, so switching teams, dying or reconnecting can't reroll it.
local dice = GM.PHDice
local active = GAMEMODE and GAMEMODE.PHDiceActive or {}
local accounts = GAMEMODE and GAMEMODE.PHDicePlayers or {}
GM.PHDiceActive, GM.PHDicePlayers = active, accounts

util.AddNetworkString("PH_DiceState")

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
    net.WriteUInt(roll and roll.index or 0, 4)
    net.WriteFloat(roll and roll.deadline or 0)
    net.WriteFloat(account and account.nextRoll or 0)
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

function GM:GetDiceEffect(pl)
    local roll = active[pl]
    if not roll then return end
    if not IsValid(pl) or not self:InRound() or self.IsEndOfGame
        or self.PHRoundGeneration ~= roll.round or CurTime() >= roll.deadline
        or not pl:Alive() or pl:IsObserver() or pl:Team() ~= roll.team then
        clear(pl)
        return
    end
    return dice.effects[roll.index]
end

-- Each role draws without replacement. A live penalty change can add or
-- remove the Hunter pair, so refresh that bag when its pool changes.
local function draw(account, side, pool)
    local bag = account[side]
    if not bag or bag.size ~= #pool or #bag == 0 then
        local last = bag and bag.last
        bag = pool
        bag.size = #pool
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
local function reject(pl, message, sync)
    local now = CurTime()
    if now >= (pl.PHNextDiceReply or 0) then
        pl.PHNextDiceReply = now + 0.4
        pl:ChatPrint(message)
        if sync then sendState(pl) end
    end
    return false
end

function GM:RollDice(pl)
    if not IsValid(pl) or not pl:IsPlayer() or pl:IsBot() then return false end
    if not self:FeatureEnabled("dice") then return reject(pl, "Roll the Dice is disabled.") end
    local now = CurTime()
    local side = pl:Team()
    if not self:InRound() or self.IsEndOfGame or not pl:Alive() or pl:IsObserver()
        or (side ~= TEAM_PROPS and side ~= TEAM_HUNTERS) then
        return reject(pl, "Only living Hunters and Props can roll during a round.")
    end
    if pl.PHHunterHiding or now < GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME then
        return reject(pl, "Wait until the Hunters are released to roll.")
    end

    local key = playerKey(pl)
    local account = accounts[key] or {nextRoll = 0}
    if now < account.nextRoll then
        return reject(pl, "You can roll again in " .. math.ceil(account.nextRoll - now) .. "s.", true)
    end

    clear(pl)
    local index = draw(account, side, dice.choices(side, HUNTER_FIRE_PENALTY))
    local effect = dice.effects[index]
    active[pl] = {
        team = side, round = self.PHRoundGeneration, index = index,
        deadline = now + dice.duration, restore = self:ApplyDiceMovement(pl, effect)
    }
    account.nextRoll = now + dice.cooldown
    accounts[key] = account
    pl.PHNextDiceReply = now + 0.4
    sendState(pl)
    pl:ChatPrint("You rolled " .. effect.name .. " for " .. dice.duration .. "s. " .. effect.description)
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
    for pl in pairs(active) do GAMEMODE:GetDiceEffect(pl) end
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
