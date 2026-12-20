-- Both the F1 preview and the server draw from this list. Indices are sent
-- to the owner only. Each pair contains one upside and one downside.
local dice = {cooldown = 60, duration = 12}
GM.PHDice = dice

dice.effects = {
    {name = "Quick Feet",    good = true,  speed = 1.2, description = "Walk and run 20% faster."},
    {name = "Heavy Boots",   good = false, speed = 0.8, description = "Walk and run 20% slower."},
    {name = "Spring Step",   good = true,  jump = 1.2,  description = "Gain 20% jump power."},
    {name = "Short Hop",     good = false, jump = 0.8,  description = "Lose 20% jump power."},
    {name = "Padded Shell",  good = true,  incoming = 0.75, description = "Take 25% less damage from Hunters."},
    {name = "Fragile",       good = false, incoming = 1.25, description = "Take 25% more damage from Hunters."},
    {name = "Free Pass",     good = true,  penalty = 0, description = "Skip your next wrong-prop penalty."},
    {name = "Double Trouble", good = false, penalty = 2, description = "Pay twice the next wrong-prop penalty."}
}

-- Fretta assigns the team IDs after loading the shared files.
function dice.choices(teamID, penalty)
    if teamID == TEAM_PROPS then return {1, 2, 3, 4, 5, 6} end
    if teamID == TEAM_HUNTERS then
        if penalty > 0 then return {1, 2, 3, 4, 7, 8} end
        return {1, 2, 3, 4}
    end
    return {}
end
