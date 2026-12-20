-- Keep one server-side record per Steam account. A purchase updates ownership,
-- balance and the selected badge in a single database write.
local shop = GM.PHShop
local key = "prop_hunt.shop.v1"
local maxValue = 4294967295
util.AddNetworkString("PH_OpenShop")
util.AddNetworkString("PH_ShopRequest")
util.AddNetworkString("PH_ShopState")

local function human(pl)
    return IsValid(pl) and pl:IsPlayer() and not pl:IsBot()
end

local function unsigned(value)
    return type(value) == "number" and value >= 0 and value <= maxValue and value % 1 == 0
end

local function readAccount(pl)
    local id = pl:SteamID64()
    if not id or #id ~= 17 or not id:match("^%d+$") then
        return nil, "A Steam account is required to save GPoints."
    end
    local raw = pl:GetPData(key)
    if raw == nil then return {revision=0, balance=0, equipped=0, owned={}} end

    -- An unreadable record is never treated as a new account.
    local errorText = "Could not load your Points Shop data."
    local account = type(raw) == "string" and util.JSONToTable(raw)
    if type(account) ~= "table" or not unsigned(account.balance) or not unsigned(account.revision)
        or not unsigned(account.equipped) or type(account.owned) ~= "table" then return nil, errorText end
    local owned, count = {}, 0
    for index, badgeID in pairs(account.owned) do
        if not unsigned(index) or index == 0 or index > #account.owned
            or not shop.badges[badgeID] or owned[badgeID] then return nil, errorText end
        count = count + 1
        owned[badgeID] = true
    end
    if count ~= #account.owned then return nil, errorText end
    if account.equipped ~= 0 and not owned[account.equipped] then return nil, errorText end
    account.owned = owned
    return account
end

local function send(pl, account, message)
    net.Start("PH_ShopState")
    net.WriteBool(account ~= nil)
    net.WriteString(message or "")
    if account then
        net.WriteUInt(account.revision, 32)
        net.WriteUInt(account.balance, 32)
        net.WriteUInt(account.equipped, 8)
        for _, badge in ipairs(shop.badges) do
            net.WriteBool(account.owned[badge.id] == true)
        end
    end
    net.Send(pl)
end

local function save(pl, account, message)
    account.revision = (account.revision + 1) % (maxValue + 1)
    local ids = {}
    for _, badge in ipairs(shop.badges) do
        if account.owned[badge.id] then ids[#ids+1] = badge.id end
    end
    local raw = util.TableToJSON({
        revision=account.revision, balance=account.balance, equipped=account.equipped, owned=ids
    })
    if not raw or not pl:SetPData(key, raw) then
        send(pl, nil, "Could not save changes. Please reload the shop.")
        return false
    end
    pl:SetNWInt("PH_ShopBadge", account.equipped)
    send(pl, account, message)
    return true
end

function GM:CreditGPoints(pl, amount)
    if not human(pl) or not unsigned(amount) or amount == 0 then return false end
    local account, err = readAccount(pl)
    if not account or account.balance > maxValue - amount then
        pl:ChatPrint(err or "GPoints balance is full.")
        return false
    end
    account.balance = account.balance + amount
    local message = "Round reward  +" .. amount .. " GPoints"
    if not save(pl, account, message) then
        pl:ChatPrint("Your GPoints reward could not be saved.")
        return false
    end
    pl:ChatPrint(message .. "  (" .. account.balance .. " total)")
    return true
end

local function restoreBadge(pl)
    if not human(pl) then return end
    local account = readAccount(pl)
    pl:SetNWInt("PH_ShopBadge", account and account.equipped or 0)
end
hook.Add("PlayerInitialSpawn", "PH_Shop", restoreBadge)
hook.Add("PlayerAuthed", "PH_Shop", restoreBadge)

hook.Add("PlayerSay", "PH_Shop", function(pl, text)
    if text:lower():Trim() ~= "!shop" then return end
    if human(pl) and CurTime() >= (pl.PHNextShopOpen or 0) then
        pl.PHNextShopOpen = CurTime() + 0.5
        net.Start("PH_OpenShop")
        net.Send(pl)
    end
    return ""
end)

-- Allow quick successive menu actions without unbounded database work.
net.Receive("PH_ShopRequest", function(bits, pl)
    if bits ~= 42 or not human(pl) then return end
    local now = CurTime()
    if now >= (pl.PHShopReset or 0) then
        pl.PHShopReset, pl.PHShopRequests = now + 1, 0
    end
    if pl.PHShopRequests >= 6 then return end
    pl.PHShopRequests = pl.PHShopRequests + 1

    local action, id, revision = net.ReadUInt(2), net.ReadUInt(8), net.ReadUInt(32)
    local account, err = readAccount(pl)
    if not account or action == 0 then return send(pl, account, err) end
    if revision ~= account.revision then
        return send(pl, account, "Your shop changed. Check the new balance and try again.")
    end
    local badge = shop.badges[id]
    if not badge then return send(pl, account, "Unknown badge.") end
    if action == 1 then
        if account.owned[id] then return send(pl, account, "You already own this badge.") end
        if account.balance < badge.price then return send(pl, account, "Not enough GPoints.") end
        account.balance = account.balance - badge.price
        account.owned[id], account.equipped = true, id
        save(pl, account, "Bought and equipped " .. badge.name .. ".")
    elseif action == 2 and account.owned[id] and account.equipped ~= id then
        account.equipped = id
        save(pl, account, "Equipped " .. badge.name .. ".")
    elseif action == 3 and account.equipped == id then
        account.equipped = 0
        save(pl, account, "Badge removed. You still own it.")
    else
        send(pl, account, "Choose a badge you own.")
    end
end)
