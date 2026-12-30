-- One write updates the balance, inventory and all equipped slots.
local shop = GM.PHShop
local key = "prop_hunt.shop.v1"
local maxValue = 4294967295
util.AddNetworkString("PH_OpenShop")
util.AddNetworkString("PH_ShopRequest")
util.AddNetworkString("PH_ShopState")
util.AddNetworkString("PH_ShopCatalog")

local path = "prop_hunt/shop.json"
if file.Exists(path, "DATA") then
    if file.Size(path, "DATA") > shop.maxBytes then
        print("[PH Shop] Ignoring " .. path .. " over 16 KiB.")
    else
        local ok, result = shop.InstallCustom(file.Read(path, "DATA"))
        print("[PH Shop] " .. (ok and result .. " custom items." or "Ignoring " .. path .. ": " .. result))
    end
end

local function human(pl)
    return IsValid(pl) and pl:IsPlayer() and not pl:IsBot()
end

-- Spectators also need badges and tags before ever opening the shop.
local function catalog(pl)
    if GAMEMODE.SendContent then return GAMEMODE:SendContent(pl) end
    if not shop.custom or pl.PHShopCatalogSent == shop then return end
    pl.PHShopCatalogSent = shop
    net.Start("PH_ShopCatalog")
    net.WriteString(shop.custom)
    net.Send(pl)
end
net.Receive("PH_ShopCatalog", function(bits, pl)
    if bits == 0 and human(pl) then catalog(pl) end
end)

local function unsigned(value)
    return type(value) == "number" and value >= 0 and value <= maxValue and value % 1 == 0
end

local reconcile
local function readAccount(pl)
    if not GAMEMODE:PropHuntAccountID(pl) then
        return nil, "A Steam account is required to save GPoints."
    end
    local raw = pl:GetPData(key)
    if raw == nil then return {revision=0, balance=0, equipped={}, owned={}, paid={}} end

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
            or not unsigned(itemID) or (not shop.items[itemID] and not shop.CustomSlot(itemID))
            or owned[itemID] or (legacy and (itemID > 6 or not shop.badges[itemID])) then return nil, errorText end
        count = count + 1
        owned[itemID] = true
    end
    if count ~= #account.owned then return nil, errorText end
    for slot, itemID in pairs(account.equipped) do
        if not owned[itemID] or (shop.CustomSlot(itemID) or shop.items[itemID].slot) ~= slot then return nil, errorText end
    end
    account.owned = owned
    if account.paid == nil then account.paid = {} end
    if type(account.paid) ~= "table" or not unsigned(account.refundSerial or 0) then return nil, errorText end
    for name, price in pairs(account.paid) do
        local id = type(name) == "string" and tonumber(name:match("^item(%d+)$"))
        if not owned[id] or not unsigned(price) or price > 99999 then return nil, errorText end
    end
    if (account.refundSerial or 0) < (shop.refundSerial or 0) then return reconcile(pl, account) end
    return account
end

-- A temporarily unmounted pack must never break a balance, delete an
-- item or show a missing cosmetic. Preserve its ID in PData only.
local function active(id)
    return shop.items[id] and not shop.disabled[id] and id or 0
end

local function send(pl, account, message)
    net.Start("PH_ShopState")
    net.WriteBool(account ~= nil)
    net.WriteString(message or "")
    if account then
        net.WriteUInt(account.revision, 32)
        net.WriteUInt(account.balance, 32)
        for _, category in ipairs(shop.categories) do
            net.WriteUInt(active(account.equipped[category.slot]), 8)
        end
        for _, item in ipairs(shop.ordered) do
            net.WriteBool(account.owned[item.id] == true)
        end
    end
    net.Send(pl)
end

-- Closing the store pauses purchases and rewards. The separate feature
-- switches determine which equipped items other players can see.
local function visible(id)
    return shop.items[id] and shop.CategoryEnabled(shop.items[id].slot) and active(id) or 0
end

local function publishEquipment(pl)
    local slots = pl.PHShopEquipment
    if not slots then return end
    pl:SetNWInt("PH_ShopBadge", visible(slots.badge))
    pl:SetNWInt("PH_ShopTrail", visible(slots.trail))
    pl:SetNWInt("PH_ShopHat", visible(slots.hat))
    pl:SetNWInt("PH_ShopTag", visible(slots.tag))
    pl.PHShopDeath = visible(slots.death)
end

local function applyEquipment(pl, account)
    pl.PHShopEquipment = account and account.equipped or {}
    publishEquipment(pl)
end

hook.Add("PHFeatureChanged", "PH_ShopEquipment", function(feature)
    if feature ~= "cosmetics" and feature ~= "tags" and feature ~= "badges" and feature ~= "trails"
        and feature ~= "deathEffects" and feature ~= "hats" then return end
    for _, pl in ipairs(player.GetHumans()) do
        -- A player already connected during Lua refresh can predate the cache.
        if pl.PHShopEquipment then publishEquipment(pl) else applyEquipment(pl, readAccount(pl)) end
    end
end)

local function persist(pl, account)
    account.revision = (account.revision + 1) % (maxValue + 1)
    local ids = {}
    for id in pairs(account.owned) do ids[#ids+1] = id end
    table.sort(ids)
    local raw = util.TableToJSON({
        revision=account.revision, balance=account.balance, equipped=account.equipped, owned=ids,
        paid=account.paid, refundSerial=shop.refundSerial or 0
    })
    return raw and pl:SetPData(key, raw)
end

-- Offline owners settle on their next read. Saving the serial in the same
-- record as the refund prevents a retry or a later repurchase paying twice.
reconcile = function(pl, account)
    local total, changed = 0, false
    for id, event in pairs(shop.refunds) do
        if event.serial > (account.refundSerial or 0) and account.owned[id] then
            local field = "item" .. id
            total = total + (account.paid[field] or event.price)
            account.owned[id], account.paid[field], changed = nil, nil, true
            for slot, equipped in pairs(account.equipped) do
                if equipped == id then account.equipped[slot] = nil end
            end
        end
    end
    if changed then
        local delta = math.min(total, maxValue-account.balance)
        account.balance = account.balance + delta
        if not persist(pl, account) then return nil, "Refund pending. Retry to refresh your account." end
        applyEquipment(pl, account)
        GAMEMODE.PHNotice(pl, "shop.refunded", delta)
    end
    return account
end

function GM:RefreshShopAccounts()
    for _, pl in ipairs(player.GetHumans()) do
        local account, err = readAccount(pl)
        applyEquipment(pl, account)
        if pl.PHShopReset then send(pl, account, err) end
    end
end

local function save(pl, account, message)
    if not persist(pl, account) then
        send(pl, nil, "Could not save changes. Retry to check your items.")
        return false
    end
    applyEquipment(pl, account)
    send(pl, account, message)
    return true
end

-- Apply the net round change in one write. Keep the existing unsigned
-- balance and never show a larger deduction than the account can pay.
function GM:AdjustGPoints(pl, amount, reason)
    if not self:FeatureEnabled("shop") or not human(pl) or type(amount) ~= "number"
        or not unsigned(math.abs(amount)) or amount == 0 then return false end
    local account, err = readAccount(pl)
    if not account or account.balance > maxValue - amount then
        self.PHNotice(pl, err and (shop.accountErrors[err] or "shop.load_error") or "shop.full")
        return false
    end
    amount = math.max(-account.balance, amount)
    if amount == 0 then return true end
    account.balance = account.balance + amount
    reason = reason or "Round result"
    local delta = string.format("%+d %s", amount, math.abs(amount) == 1 and "GPoint" or "GPoints")
    local message = reason .. "  " .. delta
    if not save(pl, account, message) then
        self.PHNotice(pl, "shop.points_error")
        return false
    end
    local result = shop.rewards[reason]
    if result then self.PHNotice(pl, result, delta, account.balance)
    else self.PHNotice(pl, "shop.custom_reward", delta, account.balance, reason) end
    return true
end

function GM:CreditGPoints(pl, amount)
    return unsigned(amount) and self:AdjustGPoints(pl, amount, "Reward")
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
            GAMEMODE.PHNotice(pl, "shop.closed")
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
    if action == 0 then catalog(pl) end
    local account, err = readAccount(pl)
    if not account or action == 0 then return send(pl, account, err) end
    if revision ~= account.revision then
        return send(pl, account, "Your shop changed. Check the new balance and try again.")
    end
    local item = shop.items[id]
    if not item or shop.disabled[id] then return send(pl, account, "Unknown item.") end
    local slot = item.slot
    if not shop.CategoryEnabled(slot) then return send(pl, account, "This category is disabled.") end
    if item.personal and action ~= 3 and not GAMEMODE:FeatureEnabled("sprays") then
        return send(pl, account, "Moving Sprays are disabled.")
    end
    if action == 1 then
        if account.owned[id] then return send(pl, account, "You already own this item.") end
        if account.balance < item.price then return send(pl, account, "Not enough GPoints.") end
        account.balance = account.balance - item.price
        account.paid["item" .. id] = item.price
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
