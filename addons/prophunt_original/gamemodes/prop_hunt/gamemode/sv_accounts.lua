-- SteamID64 can be missing or a placeholder while the client joins. Keep
-- temporary limits on the player. Persistent records require a real ID.
function GM:PropHuntAccountID(pl)
    if pl:IsBot() then return end
    local id = pl:SteamID64()
    if type(id) == "string" and #id == 17 and id:match("^%d+$") and id ~= "00000000000000000" then
        return id
    end
end
