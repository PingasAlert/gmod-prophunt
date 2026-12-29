-- Leaving for spectator and rejoining the original side is still a switch.
local function leftRound(pl)
    if GAMEMODE:InRound() then pl.PHShopLeftRound = GAMEMODE.PHRoundGeneration end
end
hook.Add("OnPlayerChangedTeam", "PH_ShopRewards", leftRound)
hook.Add("PlayerDisconnected", "PH_ShopRewards", leftRound)

local function starter(gm, pl, side)
    if not IsValid(pl) or pl.PHShopLeftRound == gm.PHRoundGeneration then return false end
    for _, member in ipairs(gm.PHRoundRoster[side] or {}) do
        if member == pl then return pl:Team() == side end
    end
    return false
end

-- Each starter has one life. A disguise reports its validated attacker here
-- after KillSilent succeeds. Silent team changes are not eliminations.
function GM:RecordShopDeath(pl, attacker)
    local round = self.PHRoundGeneration
    if not round or not self.PHRoundRoster or not self:InRound() or not self:FeatureEnabled("shop") then return end
    local side = pl:Team()
    if pl.PHShopDeathRound == round or not starter(self, pl, side) then return end
    pl.PHShopDeathRound = round

    if side ~= TEAM_PROPS or not starter(self, attacker, TEAM_HUNTERS)
        or attacker:IsObserver() or attacker.PHHunterHiding then return end
    if attacker.PHShopKillRound ~= round then
        attacker.PHShopKillRound, attacker.PHShopKills = round, 0
    end
    attacker.PHShopKills = attacker.PHShopKills + 1
end

hook.Add("PlayerDeath", "PH_ShopRewards", function(pl, _, attacker)
    GAMEMODE:RecordShopDeath(pl, attacker)
end)

-- Fretta sets RoundResult before OnRoundEnd clears the roster. Settle once
-- so a zero balance cannot erase a death penalty before the win is applied.
function GM:AwardShopRound()
    local generation, roster = self.PHRoundGeneration, self.PHRoundRoster
    if self:InRound() or not generation or self.PHShopPaidRound == generation then return end
    self.PHShopPaidRound = generation
    if not roster or #(roster[TEAM_HUNTERS] or {}) == 0 or #(roster[TEAM_PROPS] or {}) == 0 then return end
    local result = GetGlobalInt("RoundResult", 0)
    if result ~= TEAM_HUNTERS and result ~= TEAM_PROPS and result ~= 1001 then return end
    if not self:FeatureEnabled("shop") then return end

    local rates, defaults = self.PHConfig and self.PHConfig.active or {}, self.PHShop
    local kill, death = rates.pointsKill or defaults.kill, rates.pointsDeath or defaults.death
    local win, loss = rates.pointsWin or defaults.win, rates.pointsLoss or defaults.loss
    for _, side in ipairs({TEAM_HUNTERS, TEAM_PROPS}) do
        local base, reason = 0, "Draw"
        if result == side then base, reason = win, "Round win"
        elseif result ~= 1001 then base, reason = -loss, "Round loss" end
        for _, pl in ipairs(roster[side]) do
            if IsValid(pl) and not pl:IsBot() and pl:Team() == side and pl.PHShopLeftRound ~= generation then
                local amount = base
                if pl.PHShopKillRound == generation then amount = amount + pl.PHShopKills * kill end
                if pl.PHShopDeathRound == generation then amount = amount - death end
                if amount ~= 0 then self:AdjustGPoints(pl, amount, reason) end
            end
        end
    end
end
