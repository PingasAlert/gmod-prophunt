-- Only the server decides which events occurred and who can see them.
-- A nil recipient is an announcement to everyone. No client receiver
-- exists on this side, and no chat input is parsed for translation.
util.AddNetworkString("PH_Notice")

function GM.PHNotice(pl, key, ...)
    if pl and pl:IsBot() then return end
    local count = select("#", ...)
    assert(count <= 3, "Too many notice arguments")
    net.Start("PH_Notice")
    net.WriteString(key)
    net.WriteUInt(count, 2)
    for i = 1, count do net.WriteString(tostring((select(i, ...)))) end
    if pl then net.Send(pl) else net.Broadcast() end
end

-- The disguise and selector APIs also return English reasons to server
-- scripts. Only translate these exact verdicts at their two UI boundaries.
local propReasons = {
    ["That prop has been banned by the server."] = "notices.prop_banned",
    ["You can't copy that object."] = "notices.prop_copy",
    ["You are already using your starting model."] = "notices.prop_start",
    ["You need room to stand up."] = "notices.prop_stand",
    ["That object has invalid bounds."] = "notices.prop_bounds",
    ["You need a clear path and room to stand there."] = "notices.prop_path",
    ["There isn't room for that prop here."] = "notices.prop_room",
    ["The Prop Selector is disabled."] = "notices.prop_disabled",
    ["Only living Props can use the selector during a round."] = "notices.prop_alive",
    ["Only living Props can open the selector during a round."] = "notices.prop_open",
    ["No selector changes left this round."] = "notices.prop_quota",
    ["Stand on the ground to change props."] = "notices.prop_ground",
    ["The prop list is loading. Please try again shortly."] = "notices.prop_loading",
    ["The prop list is too large to send."] = "notices.prop_large",
    ["Reopen the selector to refresh your choices."] = "notices.prop_refresh",
    ["That prop is no longer available."] = "notices.prop_unavailable",
    ["You are already that prop."] = "notices.prop_same",
    ["That map prop is no longer available."] = "notices.prop_removed",
    ["That model is unavailable."] = "notices.prop_model",
    ["Look directly at a nearby physics prop."] = "notices.prop_aim",
    ["That object is outside the selector's limits."] = "notices.prop_limits",
    ["That object is owned or attached to something."] = "notices.prop_owned",
    ["Choose a stationary, upright prop."] = "notices.prop_still",
    ["Choose an opaque prop."] = "notices.prop_opaque",
}

function GM.PHPropNotice(pl, reason)
    local key = propReasons[reason]
    if key then GAMEMODE.PHNotice(pl, key) else pl:ChatPrint(reason) end
end
