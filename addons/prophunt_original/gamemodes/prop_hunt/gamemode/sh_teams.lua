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

function GM:PropHuntTeamChoice(ply, id)
    if not IsValid(ply) or not ply:IsPlayer() then return false, "Player unavailable." end
    if not playing(id) and id ~= TEAM_SPECTATOR then return false, "Unknown team." end
    if not team.Joinable(id) then return false, "This team is unavailable." end
    if ply:Team() == id then return false, "You are already on this team." end
    if id == TEAM_SPECTATOR then
        if not self.AllowSpectating then return false, "Spectating is disabled." end
        return true
    end
    if playing(ply:Team()) and GetGlobalBool("InRound", false) then
        return false, "You can change sides between rounds."
    end
    if self:TeamHasEnoughPlayers(id, ply) then
        return false, "Join " .. team.GetName(opposite(id)) .. " to keep the teams balanced."
    end
    return true
end

if CLIENT then
    local picker
    function GM:ShowTeam()
        if IsValid(picker) then picker:MakePopup() return end
        picker = vgui.CreateFromTable(vgui_Splash)
        picker:SetHeaderText("Choose Team")
        local function addTeam(id)
            local name = team.GetName(id)
            local button = picker:AddSelectButton(name, function()
                RunConsoleCommand("changeteam", tostring(id))
            end)
            button.m_colBackground = team.GetColor(id)
            button.Think = function(b)
                local allowed, reason = self:PropHuntTeamChoice(LocalPlayer(), id)
                b:SetText(string.format("%s (%d)", name, team.NumPlayers(id)))
                b:SetDisabled(not allowed)
                if b.reason ~= reason then
                    b.reason = reason
                    b:SetTooltip(reason or "")
                end
            end
        end
        if self.AllowAutoTeam then
            local auto = picker:AddSelectButton("Auto-assign", function()
                RunConsoleCommand("autoteam")
            end, "Join the smaller team. Ties are decided at random.")
            auto.Think = function(b)
                local ply = LocalPlayer()
                b:SetDisabled(not IsValid(ply) or playing(ply:Team()) or
                    not (self:PropHuntTeamChoice(ply, TEAM_HUNTERS) or self:PropHuntTeamChoice(ply, TEAM_PROPS)))
            end
        end
        addTeam(TEAM_HUNTERS)
        addTeam(TEAM_PROPS)
        if self.AllowSpectating then
            picker:AddSpacer(10)
            addTeam(TEAM_SPECTATOR)
        end
        picker:AddCancelButton()
        picker:MakePopup()
    end
    return
end

-- Fretta retries while the lobby is empty. A single player can still test either side.
function GM:CanStartRound()
    return team.NumPlayers(TEAM_HUNTERS) + team.NumPlayers(TEAM_PROPS) > 0
end

-- Take the snapshot after balancing and spawning. A player waiting for the
-- next round cannot keep a team alive or turn solo practice into a scored game.
function GM:RecordPropHuntRoster()
    local roster = {[TEAM_HUNTERS]={}, [TEAM_PROPS]={}}
    for _, ply in ipairs(player.GetAll()) do
        local side = roster[ply:Team()]
        if side and ply:Alive() then side[#side+1] = ply end
    end
    self.PHRoundRoster = roster
end

local function roundState(gm)
    local roster = gm.PHRoundRoster
    if not roster then
        -- A server updated mid-round has no starting snapshot. Only score
        -- that round if we still have evidence both teams took part.
        local both = team.NumPlayers(TEAM_HUNTERS) > 0 and team.NumPlayers(TEAM_PROPS) > 0
        return gm:GetTeamAliveCounts(), gm:CanStartRound(), both
    end
    local alive, present = {}, false
    for id, players in pairs(roster) do
        for _, ply in ipairs(players) do
            if IsValid(ply) and ply:Team() == id then
                present = true
                if ply:Alive() then alive[id] = true end
            end
        end
    end
    return alive, present, #roster[TEAM_HUNTERS] > 0 and #roster[TEAM_PROPS] > 0
end

-- The clock can fire during Fretta's short delay after a death or disconnect.
-- Resolve both events against the same survivors before awarding a result.
local function resolveRound(gm, timedOut)
    if not gm.RoundBased or not gm:InRound() then return end
    local alive, present, contested = roundState(gm)
    local hunters, props = alive[TEAM_HUNTERS], alive[TEAM_PROPS]
    if not present then return gm:RoundEnd() end
    if not contested then
        if timedOut or not (hunters or props) then return gm:RoundEnd() end
        return
    end
    if not hunters and not props then
        return gm:RoundEndWithResult(1001, "Draw, everyone loses!")
    end
    if hunters and props and not timedOut then return end
    local winner = props and TEAM_PROPS or TEAM_HUNTERS
    return gm:RoundEndWithResult(winner, team.GetName(winner) .. " win!")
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
    local allowed, reason = self:PropHuntTeamChoice(ply, id)
    if not allowed then
        if IsValid(ply) and ply:IsPlayer() then ply:ChatPrint(reason) end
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
    -- A second preparation for the same round would reverse the first swap.
    if self.PHPreparedRound == number then return end
    self.PHPreparedRound = number
    local swap = number > 1 and SWAP_TEAMS_EVERY_ROUND == 1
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
                ply:ChatPrint("Team balance placed you on " .. team.GetName(target) .. ".")
            elseif swap then
                ply:ChatPrint("Teams have been swapped!")
            end
        end
    end
end
