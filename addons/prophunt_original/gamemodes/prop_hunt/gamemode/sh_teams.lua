-- The picker and server use the same two playable teams, even when an add-on
-- registers extra teams. Count the roster, including eliminated players.
local function playing(id)
    return id == TEAM_HUNTERS or id == TEAM_PROPS
end

local function opposite(id)
    return id == TEAM_HUNTERS and TEAM_PROPS or TEAM_HUNTERS
end

function GM:TeamHasEnoughPlayers(id, ply)
    if not self.ForceJoinBalancedTeams or not playing(id) then return false end
    local other = opposite(id)
    local remaining = team.NumPlayers(other)
    if IsValid(ply) and ply:Team() == other then remaining = remaining - 1 end
    return team.NumPlayers(id) > remaining
end

-- Keep the English verdict for server callers and its key for the recipient.
local T = CLIENT and GM.PHText
local function denied(key, message)
    return false, T and T(key) or message, key
end

function GM:PropHuntTeamChoice(ply, id)
    if not IsValid(ply) or not ply:IsPlayer() then return denied("round.unavailable_player", "Player unavailable.") end
    if not playing(id) and id ~= TEAM_SPECTATOR then return denied("round.unknown_team", "Unknown team.") end
    if not team.Joinable(id) then return denied("round.unavailable_team", "This team is unavailable.") end
    if ply:Team() == id then return denied("round.already_joined", "You are already on this team.") end
    if id == TEAM_SPECTATOR then
        if not self.AllowSpectating then return denied("round.no_spectators", "Spectating is disabled.") end
        return true
    end
    if playing(ply:Team()) and GetGlobalBool("InRound", false) then
        return denied("round.between_rounds", "You can change sides between rounds.")
    end
    if self:TeamHasEnoughPlayers(id, ply) then
        return denied(opposite(id) == TEAM_HUNTERS and "round.balance_hunters" or "round.balance_props",
            "Join " .. team.GetName(opposite(id)) .. " to keep the teams balanced.")
    end
    return true
end

if CLIENT then
    include("cl_team_picker.lua")
    return
end

-- Team members are observers until the first spawn. Only count their choices.
function GM:CanStartRound()
    local hunters, props = team.NumPlayers(TEAM_HUNTERS), team.NumPlayers(TEAM_PROPS)
    if game.SinglePlayer() then return hunters + props > 0 end
    -- After a disconnect, balancing can split two remaining teammates.
    if self.ForceJoinBalancedTeams then return hunters + props >= 2 end
    return hunters > 0 and props > 0
end

-- Take the snapshot after balancing and spawning. A player waiting for the
-- next round cannot keep a team alive or turn solo practice into a scored game.
function GM:RecordPropHuntRoster()
    local roster = {[TEAM_HUNTERS]={}, [TEAM_PROPS]={}}
    for _, ply in ipairs(player.GetAll()) do
        local side = roster[ply:Team()]
        if side and ply:Alive() and not ply:IsObserver() then
            if ply:Team() == TEAM_PROPS and not IsValid(ply.ph_prop) then return false end
            side[#side+1] = ply
        end
    end
    local hunters, props = #roster[TEAM_HUNTERS], #roster[TEAM_PROPS]
    if hunters + props == 0 or ((hunters == 0 or props == 0) and not game.SinglePlayer()) then return false end
    self.PHRoundRoster = roster
    return true
end

local function roundState(gm)
    local roster = gm.PHRoundRoster
    if not roster then
        -- A server updated mid-round has no starting snapshot. Only score
        -- that round if we still have evidence both teams took part.
        local hunters, props = team.NumPlayers(TEAM_HUNTERS), team.NumPlayers(TEAM_PROPS)
        return gm:GetTeamAliveCounts(), hunters + props > 0, hunters > 0 and props > 0
    end
    local alive, present = {}, false
    for id, players in pairs(roster) do
        for _, ply in ipairs(players) do
            if IsValid(ply) and ply:Team() == id then
                present = true
                if ply:Alive() and not ply:IsObserver() then alive[id] = true end
            end
        end
    end
    return alive, present, #roster[TEAM_HUNTERS] > 0 and #roster[TEAM_PROPS] > 0
end

-- The clock can fire during Fretta's short delay after a death or disconnect.
-- Resolve both events against the same survivors before awarding a result.
local function resolveRound(gm, timedOut, periodic)
    if not gm.RoundBased or not gm:InRound() then return end
    local alive, present, contested = roundState(gm)
    local hunters, props = alive[TEAM_HUNTERS], alive[TEAM_PROPS]
    if not timedOut and (hunters and props or not contested and (hunters or props) and game.SinglePlayer()) then return end
    if periodic then
        -- Respect the same grace period as Fretta's death/disconnect hooks.
        local generation = gm.PHRoundGeneration
        timer.Simple(0.2, function()
            if gm.PHRoundGeneration == generation then resolveRound(gm, false) end
        end)
        return
    end
    if not present or not contested then return gm:RoundEnd() end
    if not hunters and not props then
        return gm:RoundEndWithResult(1001, "Draw, everyone loses!")
    end
    local winner = props and TEAM_PROPS or TEAM_HUNTERS
    return gm:RoundEndWithResult(winner, team.GetName(winner) .. " win!")
end

-- Fretta already ticks this once a second. Catch a team disappearing without
-- a death or disconnect hook, for example when an add-on forces observer mode.
function GM:CheckRoundEnd()
    return resolveRound(self, false, true)
end

function GM:CheckPlayerDeathRoundEnd(oldTeam)
    if playing(oldTeam) then return resolveRound(self, false) end
end

function GM:RoundTimerEnd()
    return resolveRound(self, true)
end

function GM:OnRoundResult(result)
    -- Fretta uses a numeric result for draws too.
    if playing(result) then team.AddScore(result, 1) end
end

function GM:PlayerCanJoinTeam(ply, id)
    local allowed, reason, key = self:PropHuntTeamChoice(ply, id)
    if not allowed then
        if IsValid(ply) and ply:IsPlayer() then
            if key then self.PHNotice(ply, key) else ply:ChatPrint(reason) end
        end
        return false
    end
    -- Keep Fretta's existing team-switch cooldown and normal join/class flow.
    return self.BaseClass:PlayerCanJoinTeam(ply, id)
end

function GM:AutoTeam(ply)
    if not self.TeamBased or not self.AllowAutoTeam or not IsValid(ply) or not ply:IsPlayer() then return end
    if playing(ply:Team()) then return end
    local hunters, props = team.NumPlayers(TEAM_HUNTERS), team.NumPlayers(TEAM_PROPS)
    local first = hunters < props or (hunters == props and math.random(2) == 1)
    local target = first and TEAM_HUNTERS or TEAM_PROPS
    if not self:PropHuntTeamChoice(ply, target) then target = opposite(target) end
    self:PlayerRequestTeam(ply, target)
end

-- Prefer bots. Among humans, rotate corrections, then prefer newer arrivals.
local function moveFirst(a, b)
    if a:IsBot() ~= b:IsBot() then return a:IsBot() end
    local lastA, lastB = a.PHBalanceRound or 0, b.PHBalanceRound or 0
    if lastA ~= lastB then return lastA < lastB end
    return a:UserID() > b:UserID()
end

function GM:PreparePropHuntTeams(number)
    -- On a failed start, rebalance any new arrivals without reversing the swap.
    local swap = self.PHPreparedRound ~= number and number > 1 and self:FeatureEnabled("swap")
    self.PHPreparedRound = number
    local hunters, props = team.GetPlayers(TEAM_HUNTERS), team.GetPlayers(TEAM_PROPS)
    local larger = #hunters > #props and hunters or props
    local corrections = self.ForceJoinBalancedTeams and math.floor(math.abs(#hunters - #props) / 2) or 0
    if corrections > 0 then table.sort(larger, moveFirst) end

    -- Compute the final side once per player. Calling PlayerJoinTeam here would
    -- kill survivors and trigger death hooks immediately before the new spawn.
    for _, roster in ipairs({hunters, props}) do
        for index, ply in ipairs(roster) do
            local correct = roster == larger and index <= corrections
            local current = ply:Team()
            local target = swap ~= correct and opposite(current) or current
            if target ~= current then
                ply.m_SpawnAsClass = nil
                ply:SetTeam(target)
            end
            if correct then
                ply.PHBalanceRound = number
                self.PHNotice(ply, target == TEAM_HUNTERS and "notices.to_hunters" or "notices.to_props")
            elseif swap then
                self.PHNotice(ply, "notices.swapped")
            end
        end
    end
end
