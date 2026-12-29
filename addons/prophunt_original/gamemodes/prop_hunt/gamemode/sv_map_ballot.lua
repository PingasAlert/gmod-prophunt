util.AddNetworkString("PH_MapVoteState")
util.AddNetworkString("PH_MapVoteTally")
util.AddNetworkString("PH_MapVoteCast")
util.AddNetworkString("PH_MapVoteSync")

local function human(pl)
    return IsValid(pl) and pl:IsPlayer() and not pl:IsBot() and pl:IsConnected()
end

local function tally(ballot)
    local counts = {}
    for i = 1, #ballot.maps do counts[i] = 0 end
    for pl, voter in pairs(ballot.players) do
        if voter.choice and human(pl) then
            counts[voter.choice] = counts[voter.choice] + 1
        end
    end
    return counts
end

local function sendState(ballot, pl, counts, compact)
    local voter = ballot.players[pl]
    net.Start(compact and "PH_MapVoteTally" or "PH_MapVoteState")
    net.WriteUInt(ballot.id, 32)
    if not compact then net.WriteFloat(ballot.deadline) end
    net.WriteUInt(voter and voter.choice or 0, 8)
    if not compact then net.WriteUInt(ballot.winner or 0, 8) end
    net.WriteUInt(#ballot.maps, 8)
    for i, name in ipairs(ballot.maps) do
        if not compact then net.WriteString(name) end
        net.WriteUInt(counts[i], 16)
    end
    net.Send(pl)
end

local function broadcast(ballot, tallyOnly)
    local counts = ballot.finalCounts or tally(ballot)
    for _, pl in ipairs(player.GetHumans()) do
        if human(pl) then sendState(ballot, pl, counts, tallyOnly and pl.PHCompactBallot) end
    end
end

-- Coalesce simultaneous votes into one update without postponing it on each click.
local function queueUpdate(ballot)
    if ballot.pending then return end
    ballot.pending = true
    timer.Create("PH.MapVoteUpdate", 0.1, 1, function()
        ballot.pending = nil
        if GAMEMODE.PHBallot == ballot and not ballot.winner and CurTime() < ballot.deadline then
            broadcast(ballot, true)
        end
    end)
end

hook.Add("PlayerDisconnected", "PH_MapVoteCleanup", function(pl)
    local ballot = GAMEMODE.PHBallot
    if not ballot then return end
    local voter = ballot.players[pl]
    ballot.players[pl] = nil
    if voter and voter.choice and not ballot.winner then queueUpdate(ballot) end
end)

local function accept(ballot, pl, action, delay)
    local now = RealTime()
    local voter = ballot.players[pl] or {}
    if now < (voter[action] or 0) then return end
    voter[action] = now + delay
    ballot.players[pl] = voter
    return voter
end

-- The empty sync also identifies clients that understand compact tallies.
-- Always send full snapshots on join, resync, opening and winner reveal.
local function sync(bits, pl, compact)
    if bits ~= 0 or not human(pl) then return end
    pl.PHCompactBallot = compact
    local ballot = GAMEMODE.PHBallot
    if ballot and accept(ballot, pl, "sync", 1) then
        sendState(ballot, pl, ballot.finalCounts or tally(ballot))
    end
end
net.Receive("PH_MapVoteSync", function(bits, pl) sync(bits, pl, false) end)
net.Receive("PH_MapVoteTally", function(bits, pl) sync(bits, pl, true) end)

net.Receive("PH_MapVoteCast", function(bits, pl)
    local ballot = GAMEMODE.PHBallot
    if bits ~= 40 or not ballot or ballot.winner or CurTime() >= ballot.deadline or not human(pl) then return end
    if net.ReadUInt(32) ~= ballot.id then return end
    local choice = net.ReadUInt(8)
    if not ballot.maps[choice] then return end
    local voter = accept(ballot, pl, "cast", 0.15)
    if not voter or voter.choice == choice then return end
    voter.choice = choice
    queueUpdate(ballot)
end)

local function pickWinner(ballot)
    local current = string.lower(game.GetMap())
    local leaders, best = {}, 0
    for i, count in ipairs(ballot.finalCounts) do
        if count > best then leaders, best = {}, count end
        -- Replaying the current map requires an actual vote.
        if count == best and (count > 0 or string.lower(ballot.maps[i]) ~= current) then
            leaders[#leaders + 1] = i
        end
    end
    if #leaders == 1 then return leaders[1] end
    return leaders[math.random(#leaders)]
end

-- The rotation controller supplies 2-12 distinct eligible maps and owns changelevel.
function GM:PHStartBallot(maps, seconds, onWinner)
    if self.PHBallot then return false end
    local ballot = {
        id = math.random(1, 2147483646),
        maps = {}, players = {}, deadline = CurTime() + seconds
    }
    for i, name in ipairs(maps) do ballot.maps[i] = name end
    self.PHBallot = ballot
    SetGlobalBool("InGamemodeVote", true)
    timer.Create("PH.MapVoteFinish", seconds, 1, function()
        if GAMEMODE.PHBallot ~= ballot or ballot.winner then return end
        ballot.finalCounts = tally(ballot)
        ballot.winner = pickWinner(ballot)
        ballot.deadline = CurTime() + 5
        broadcast(ballot)
        onWinner(ballot.maps[ballot.winner])
    end)
    broadcast(ballot)
    return true
end
