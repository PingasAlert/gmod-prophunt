-- Leaving for spectator and rejoining the original side is still a switch.
local function leftRound(pl)
    if GAMEMODE:InRound() then pl.PHShopLeftRound = GAMEMODE.PHRoundGeneration end
end
hook.Add("OnPlayerChangedTeam", "PH_ShopRewards", leftRound)
hook.Add("PlayerDisconnected", "PH_ShopRewards", leftRound)

-- Fretta sets RoundResult and ends play before OnRoundEnd clears the roster.
-- Eliminated starters keep their team membership and earn the same reward.
function GM:AwardShopRound()
    local generation, roster = self.PHRoundGeneration, self.PHRoundRoster
    if self:InRound() or not generation or self.PHShopPaidRound == generation then return end
    if not roster or #(roster[TEAM_HUNTERS] or {}) == 0 or #(roster[TEAM_PROPS] or {}) == 0 then return end
    local result = GetGlobalInt("RoundResult", 0)
    if result ~= TEAM_HUNTERS and result ~= TEAM_PROPS and result ~= 1001 then return end

    self.PHShopPaidRound = generation
    if not self:FeatureEnabled("shop") then return end
    for _, side in ipairs({TEAM_HUNTERS, TEAM_PROPS}) do
        local amount = self.PHShop.complete + (result == side and self.PHShop.win or 0)
        for _, pl in ipairs(roster[side]) do
            if IsValid(pl) and not pl:IsBot() and pl:Team() == side and pl.PHShopLeftRound ~= generation then
                self:CreditGPoints(pl, amount)
            end
        end
    end
end
