-- One write updates the balance, inventory and all equipped slots.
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
    if raw == nil then return {revision=0, balance=0, equipped={}, owned={}} end

    -- An unreadable record is never treated as a new account.
    local errorText = "Could not load your Points Shop data."
    local account = type(raw) == "string" and util.JSONToTable(raw)
    if type(account) ~= "table" or not unsigned(account.balance) or not unsigned(account.revision)
        or type(account.owned) ~= "table" then return nil, errorText end
    -- Phase 5.6 stores the active badge as a number. Upgrade in memory and
    -- only write back when a purchase, equipment change or reward succeeds.
    local legacy = unsigned(account.equipped)
    if legacy then
        account.equipped = account.equipped == 0 and {} or {badge=account.equipped}
    end
    if type(account.equipped) ~= "table" then return nil, errorText end
    local owned, count = {}, 0
    for index, itemID in pairs(account.owned) do
        if not unsigned(index) or index == 0 or index > #account.owned
            or not shop.items[itemID] or owned[itemID]
            or (legacy and not shop.badges[itemID]) then return nil, errorText end
        count = count + 1
        owned[itemID] = true
    end
    if count ~= #account.owned then return nil, errorText end
    for slot, itemID in pairs(account.equipped) do
        if not owned[itemID] or shop.items[itemID].slot ~= slot then return nil, errorText end
    end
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
        for _, category in ipairs(shop.categories) do
            net.WriteUInt(account.equipped[category.slot] or 0, 8)
        end
        for _, item in ipairs(shop.items) do
            net.WriteBool(account.owned[item.id] == true)
        end
    end
    net.Send(pl)
end

-- Closing the store pauses purchases and rewards. The separate feature
-- switches determine which equipped items other players can see.
local function publishEquipment(pl)
    local slots = pl.PHShopEquipment
    if not slots then return end
    local cosmetics = GAMEMODE:FeatureEnabled("cosmetics")
    pl:SetNWInt("PH_ShopBadge", slots.badge or 0)
    pl:SetNWInt("PH_ShopTrail", cosmetics and slots.trail or 0)
    pl:SetNWInt("PH_ShopHat", cosmetics and slots.hat or 0)
    pl:SetNWInt("PH_ShopTag", GAMEMODE:FeatureEnabled("tags") and slots.tag or 0)
    pl.PHShopDeath = cosmetics and slots.death or 0
end

local function applyEquipment(pl, account)
    pl.PHShopEquipment = account and account.equipped or {}
    publishEquipment(pl)
end

hook.Add("PHFeatureChanged", "PH_ShopEquipment", function(feature)
    if feature ~= "cosmetics" and feature ~= "tags" then return end
    for _, pl in ipairs(player.GetHumans()) do
        -- A player already connected during Lua refresh can predate the cache.
        if pl.PHShopEquipment then publishEquipment(pl) else applyEquipment(pl, readAccount(pl)) end
    end
end)

local function save(pl, account, message)
    account.revision = (account.revision + 1) % (maxValue + 1)
    local ids = {}
    for _, item in ipairs(shop.items) do
        if account.owned[item.id] then ids[#ids+1] = item.id end
    end
    local raw = util.TableToJSON({
        revision=account.revision, balance=account.balance, equipped=account.equipped, owned=ids
    })
    if not raw or not pl:SetPData(key, raw) then
        send(pl, nil, "Could not save changes. Please reload the shop.")
        return false
    end
    applyEquipment(pl, account)
    send(pl, account, message)
    return true
end

function GM:CreditGPoints(pl, amount)
    if not self:FeatureEnabled("shop") or not human(pl) or not unsigned(amount) or amount == 0 then return false end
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

local function restoreEquipment(pl)
    if not human(pl) then return end
    applyEquipment(pl, readAccount(pl))
end
hook.Add("PlayerInitialSpawn", "PH_Shop", restoreEquipment)
hook.Add("PlayerAuthed", "PH_Shop", restoreEquipment)

hook.Add("PlayerSay", "PH_Shop", function(pl, text)
    if text:lower():Trim() ~= "!shop" then return end
    if human(pl) and CurTime() >= (pl.PHNextShopOpen or 0) then
        pl.PHNextShopOpen = CurTime() + 0.5
        if not GAMEMODE:FeatureEnabled("shop") then
            pl:ChatPrint("The Points Shop is disabled.")
            return ""
        end
        net.Start("PH_OpenShop")
        net.Send(pl)
    end
    return ""
end)

-- Allow quick successive menu actions without unbounded database work.
net.Receive("PH_ShopRequest", function(bits, pl)
    if bits ~= 42 or not human(pl) or not GAMEMODE:FeatureEnabled("shop") then return end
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
    local item = shop.items[id]
    if not item then return send(pl, account, "Unknown item.") end
    local slot = item.slot
    if not shop.CategoryEnabled(slot) then return send(pl, account, "This category is disabled.") end
    if action == 1 then
        if account.owned[id] then return send(pl, account, "You already own this item.") end
        if account.balance < item.price then return send(pl, account, "Not enough GPoints.") end
        account.balance = account.balance - item.price
        account.owned[id], account.equipped[slot] = true, id
        save(pl, account, "Bought and equipped " .. item.name .. ".")
    elseif action == 2 and account.owned[id] and account.equipped[slot] ~= id then
        account.equipped[slot] = id
        save(pl, account, "Equipped " .. item.name .. ".")
    elseif action == 3 and account.equipped[slot] == id then
        account.equipped[slot] = nil
        save(pl, account, item.name .. " removed. You still own it.")
    else
        send(pl, account, "Choose an item you own.")
    end
end)
