-- One server clock drives human and bot Props. Only the owner needs the deadlines.
local function sync(pl, deadline, manual)
    if pl:IsBot() then return end
    manual = manual or 0
    net.Start("PH_TauntClock")
    net.WriteUInt(GetGlobalInt("RoundNumber", 0), 16)
    net.WriteFloat(deadline)
    net.WriteFloat(manual > CurTime() and manual or 0)
    net.Send(pl)
end

local function clear(pl)
    if not pl.PHAutoTaunt then return end
    pl.PHAutoTaunt = nil
    sync(pl, 0)
end

-- Draw without replacement, including across interval changes and manual plays.
local function draw(state, catalog)
    local bag = state.bag
    if #bag == 0 then
        for i = 1, #catalog do bag[i] = i end
        for i = #bag, 2, -1 do
            local j = math.random(i)
            bag[i], bag[j] = bag[j], bag[i]
        end
        if #bag > 1 and bag[#bag] == state.last then
            bag[1], bag[#bag] = bag[#bag], bag[1]
        end
    end
    state.last = table.remove(bag)
    return catalog[state.last]
end

return function(access)
    util.AddNetworkString("PH_TauntClock")

    local function update(pl, now, manual, inRound)
        local catalog = access.auto
        if not inRound or pl:Team() ~= TEAM_PROPS
            or not pl:Alive() or pl:IsObserver() then
            clear(pl)
            return
        end

        local state = pl.PHAutoTaunt
        if not state or state.generation ~= GAMEMODE.PHRoundGeneration then
            state = {generation=GAMEMODE.PHRoundGeneration, catalog=catalog, bag={}, playingUntil=0}
            pl.PHAutoTaunt = state
        elseif state.catalog ~= catalog then
            -- Rebuild the shuffle without losing the deadline or interrupting a clip.
            state.catalog, state.bag, state.last = catalog, {}, nil
        end

        local interval = #catalog > 0 and AUTO_TAUNT_DELAY or 0
        if manual or state.interval ~= interval then
            -- A manual play or live interval edit starts a fresh wait. Never
            -- schedule another auto sound on top of the previous auto clip.
            state.interval = interval
            state.deadline = interval > 0 and math.max(now, state.playingUntil) + interval or 0
            sync(pl, state.deadline, pl.PHNextTaunt)
        elseif interval > 0 and now >= state.deadline then
            local sound = draw(state, catalog)
            state.playingUntil = now + sound.duration
            state.deadline = state.playingUntil + interval
            pl:EmitSound(sound.path, 100, 100, 1, CHAN_AUTO)
            sync(pl, state.deadline, pl.PHNextTaunt)
            return true
        end
    end

    -- Fretta spawns players before it sets InRound. Arm the countdown on
    -- the first eligible tick, including late spawns and round restarts.
    local nextCheck = 0
    hook.Add("Think", "PH_AutoTaunts", function()
        local now = CurTime()
        if now < nextCheck then return end
        nextCheck = now + 0.1
        if not GAMEMODE:FeatureEnabled("taunts") then return end
        local inRound = GAMEMODE:InRound()
        for _, pl in player.Iterator() do
            if IsValid(pl) and update(pl, now, false, inRound) then
                -- A sound hook can end the round during a batch of due clips.
                inRound = GAMEMODE:InRound()
            end
        end
    end)
    hook.Add("PlayerSpawn", "PH_AutoTaunts", clear)
    hook.Add("PostPlayerDeath", "PH_AutoTaunts", clear)
    hook.Add("OnPlayerChangedTeam", "PH_AutoTaunts", clear)
    hook.Add("PHFeatureChanged", "PH_AutoTaunts", function(key, enabled)
        if key ~= "taunts" or enabled then return end
        for _, pl in player.Iterator() do clear(pl) end
    end)
    hook.Add("PlayerDisconnected", "PH_AutoTaunts", function(pl) pl.PHAutoTaunt = nil end)

    return function(pl) update(pl, CurTime(), true, GAMEMODE:InRound()) end
end
