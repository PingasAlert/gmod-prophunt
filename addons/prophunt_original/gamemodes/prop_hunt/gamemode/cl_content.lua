local c = GM.PHContent
local revision, request, pending = 0, 0

net.Receive("PH_ContentSync", function()
    local version, raw = net.ReadUInt(32), net.ReadString()
    local data = util.JSONToTable(raw)
    local dice, sprays, shop = GAMEMODE.PHDice, GAMEMODE.PHSprays, GAMEMODE.PHShop
    if type(data) ~= "table" or type(data.states) ~= "table" or not sprays.CheckExtra(data.sprays)
        or not dice.ValidatePairs(data.dice) or not shop.ReplaceCustom(data.shop) then return end
    dice.loadPairs(data.dice)
    dice.Disabled = c.Masks("rtd",dice.effects,data.states)
    sprays.SetExtra(data.sprays)
    c.SetStates(data.states)
    revision, c.ready = version, true
    hook.Run("PHContentChanged")
end)

function c.Send(group,action,value)
    if not GAMEMODE:CanEditServerSettings() then return false,"Server access required." end
    if pending then return false,"Waiting for the previous change." end
    if not c.ready and action ~= "list" then return false,"Waiting for the server catalog." end
    local raw = util.TableToJSON({group=group,action=action,value=value})
    if not raw or #raw > 1536 then return false,"Check the item details." end
    request = (request + 1) % 256
    local ticket = {id=request}
    pending = ticket
    net.Start("PH_ContentEdit")
    net.WriteUInt(request,8)
    net.WriteUInt(revision,32)
    net.WriteString(raw)
    net.SendToServer()
    timer.Simple(6,function()
        if pending ~= ticket then return end
        pending = nil
        hook.Run("PHContentResult",false,"No reply. Check the list before trying again.")
    end)
    return true
end

net.Receive("PH_ContentResult", function()
    local id = net.ReadUInt(8)
    if not pending or id ~= pending.id then return end
    pending = nil
    local ok, message = net.ReadBool(), net.ReadString()
    hook.Run("PHContentResult",ok,message)
end)
