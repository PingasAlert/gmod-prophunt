-- Admin edits are an overlay on the server's existing packs. Keep removed
-- rows as tombstones so an old purchase can never turn into a different item.
local gm = GM
local c, shop, dice, sprays = gm.PHContent, gm.PHShop, gm.PHDice, gm.PHSprays
local path, previous = "prop_hunt/content.json", "prop_hunt/content_previous.json"
local baseShop = util.JSONToTable(shop.custom or "[]")
local baseDice = util.JSONToTable(dice.customRaw)
local version = math.random(1, 2147483646)
local profile, source, packet, locked

util.AddNetworkString("PH_ContentSync")
util.AddNetworkString("PH_ContentEdit")
util.AddNetworkString("PH_ContentResult")

local function merge(base, additions)
    local rows = {}
    for _, item in ipairs(base) do rows[#rows+1] = item end
    for _, item in ipairs(additions) do rows[#rows+1] = item end
    return #rows == 0 and "[]" or util.TableToJSON(rows)
end

local function integer(value, low, high)
    return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

local function array(t)
    if type(t) ~= "table" then return false end
    local count = 0
    for i in pairs(t) do
        if not integer(i,1,#t) then return false end
        count = count+1
    end
    return count == #t
end

local function prepare(data)
    if type(data) ~= "table" or not array(data.items) or not array(data.pairs)
        or not array(data.sprays) or type(data.states) ~= "table" or type(data.refunds) ~= "table"
        or not integer(data.serial,0,4294967295) then return nil, "Invalid content file." end
    for key,state in pairs(data.states) do
        if type(key) ~= "string" or #key > 100 or (state ~= "disabled" and state ~= "removed") then
            return nil, "Invalid item status."
        end
    end
    local refunds = {}
    for key,event in pairs(data.refunds) do
        local id = type(key) == "string" and tonumber(key:match("^item(%d+)$"))
        if not integer(id,1,254) or type(event) ~= "table" or not integer(event.price,1,99999)
            or not integer(event.serial,1,data.serial) then return nil, "Invalid refund record." end
        refunds[id] = event
    end
    local items = merge(baseShop,data.items)
    local valid, reason = shop.ValidateCustom(items)
    if not valid then return nil, "Shop: " .. reason .. ". Check the name, price and asset path." end
    local rolls = merge(baseDice,data.pairs)
    local effects = dice.ValidatePairs(rolls)
    if not effects then return nil, "Check both unique roll names, team, effect and percent. Limit 16 custom pairs." end
    -- Keep unmounted entries in the file. A missing spray must never turn
    -- off shop refunds or alter the active roll list.
    local ok, err, available = sprays.CheckExtra(data.sprays,true)
    if not ok then return nil, err end
    -- Never send a player's purchase history or the server's refund ledger.
    local wire = util.TableToJSON({shop=items, dice=rolls, sprays=available, states=data.states})
    if not wire or #wire > 60000 then return nil, "Catalog is too large to send." end
    return {items=items, rolls=rolls, sprays=available, disabled=c.Masks("rtd",effects,data.states), wire=wire, refunds=refunds}
end

function GM:SendContent(pl, force)
    if not packet or (not force and pl.PHContentVersion == version) then return end
    pl.PHContentVersion = version
    net.Start("PH_ContentSync")
    net.WriteUInt(version,32)
    net.WriteString(packet)
    net.Send(pl)
end

local function install(data, built, raw, notify)
    profile, source, packet = data, raw, built.wire
    version = (version+1) % 4294967296
    shop.refundSerial, shop.refunds = data.serial, built.refunds
    shop.ReplaceCustom(built.items)
    gm:ApplyDiceCatalog(built.rolls,built.disabled)
    sprays.SetExtra(built.sprays)
    c.SetStates(data.states)
    if not notify then return end
    -- Catalog first, ownership flags second. Clients consume both in order.
    for _,pl in ipairs(player.GetHumans()) do gm:SendContent(pl) end
    gm:RefreshShopAccounts()
end

local empty = {items={}, pairs={}, sprays={}, states={}, refunds={}, serial=0}
local initial = file.Exists(path,"DATA") and file.Read(path,"DATA")
local saved = initial and #initial <= 65536 and util.JSONToTable(initial)
local built, problem = prepare(initial and saved or empty)
if (initial and not saved) or not built then
    locked = "Check " .. path .. " and reload the map. " .. (problem or "Invalid file.")
    print("[PH Content] " .. locked)
    built, saved = prepare(empty), nil
end
if built then install(saved or empty, built, initial or nil) end

local function save(data)
    local nextCatalog, err = prepare(data)
    if not nextCatalog then return false, err end
    local raw = util.TableToJSON(data)
    if not raw or #raw > 65536 then return false, "Content file is too large." end
    if file.Read(path,"DATA") ~= source then return false, "Content changed on disk. Reload the map first." end
    file.CreateDir("prop_hunt")
    if source then
        file.Write(previous,source)
        if file.Read(previous,"DATA") ~= source then return false, "Could not back up your content." end
    end
    file.Write(path,raw)
    if file.Read(path,"DATA") ~= raw then
        if source then file.Write(path,source) end
        return false, "Could not save your content."
    end
    install(data,nextCatalog,raw,true)
    return true
end

local function add(data,group,value)
    if type(value) ~= "table" then return false, "Missing item details." end
    local message
    if group == "spray" then
        local ok, err = sprays.CheckExtra({value.file or false})
        if not ok then return false, err end
        data.sprays[#data.sprays+1] = value.file
        message = "Spray added. Players missing its files may need to reconnect."
    elseif group == "rtd" then
        data.pairs[#data.pairs+1] = value
        message = "Added both rolls."
    else
        local start = c.ranges[group]
        local id = start
        while id < start+20 and shop.items[id] do id = id+1 end
        if id >= start+20 then return false, "All 20 custom IDs in this category are reserved." end
        if value.id then return false, "The server assigns IDs." end
        value.id = id
        data.items[#data.items+1] = value
        message = "Added item #" .. id .. "."
    end
    local ok, err = save(data)
    return ok, ok and message or err
end

local function change(group, action, value)
    if locked then return false, locked end
    if not c.titles[group] then return false, "Unknown category." end
    local data = table.Copy(profile)
    if action == "add" then return add(data,group,value) end
    local id = type(value) == "string" and tonumber(value)
    local row
    for _,item in ipairs(c.Rows(group)) do if item.id == id then row = item break end end
    if not row then return false, "Choose an ID from this category." end
    local state = row.state
    if action == "restore" and state == "removed" or action == "enable" and state == "disabled" then
        data.states[row.key] = nil
    elseif action == "disable" and state == "enabled" then
        data.states[row.key] = "disabled"
    elseif (action == "remove" or action == "refund") and state ~= "removed" then
        if action == "refund" then
            if not c.ranges[group] then return false, "Only Points Shop items can be refunded." end
            data.serial = data.serial + 1
            -- A legacy owner could miss several removals while offline.
            -- Keep the first removal price. Every repurchase stores its own.
            local key = "item" .. id
            local first = data.refunds[key]
            data.refunds[key] = {serial=data.serial,price=first and first.price or row.item.price}
        end
        data.states[row.key] = "removed"
    else
        return false, "Action unavailable. This entry is " .. state .. "."
    end
    local ok, err = save(data)
    if not ok then return false,err end
    if action == "refund" then return true, row.name .. " removed. Owners receive refunds on account access." end
    return true, row.name .. " is " .. (data.states[row.key] or "enabled") .. "."
end

-- Only a privileged caller can submit a definition. Parse the same typed
-- fields as the editor rather than accepting Lua, commands or filenames to run.
local formats = {
    badge="base|price|name[|icon]", tag="base|price|name[|r,g,b]",
    trail="base|price|name[|r,g,b|width|material]", death="base|price|name[|r,g,b]",
    hat="base|price|name[|model|scale|height]", spray="folder/file.png or folder/file.vmt",
    rtd="role|effect|percent|benefit|drawback"
}
local function parse(group,text)
    local parts = {}
    for v in (text.."|"):gmatch("(.-)|") do parts[#parts+1] = v:Trim() end
    if group == "spray" then return {file=text} end
    if group == "rtd" then
        if #parts ~= 5 then return end
        return {role=parts[1],effect=parts[2],percent=tonumber(parts[3]),benefit=parts[4],drawback=parts[5]}
    end
    if #parts < 3 or #parts > ((group == "trail" or group == "hat") and 6 or 4) then return end
    local row = {base=tonumber(parts[1]),price=tonumber(parts[2]),name=parts[3]}
    for i=4,#parts do if parts[i] == "" then parts[i] = nil end end
    if group == "hat" then
        row.model, row.scale, row.height = parts[4], parts[5] and (tonumber(parts[5]) or false),
            parts[6] and (tonumber(parts[6]) or false)
    elseif group == "badge" then
        row.icon = parts[4]
    else
        if parts[4] then
            local r,g,b = parts[4]:match("^(%d+),(%d+),(%d+)$")
            if not r then return end
            row.rgb = {tonumber(r),tonumber(g),tonumber(b)}
        end
        row.width, row.material = parts[5] and (tonumber(parts[5]) or false), parts[6]
    end
    return row
end

function c.Command(group,action,text)
    if not c.titles[group] then return false,"Use ph_content <badge|trail|death|hat|tag|spray|rtd> <list|add|enable|disable|remove|refund|restore> [ID or details]." end
    text = (text or ""):Trim()
    if #text > 512 then return false,"Details too long." end
    if action == "list" then
        local page, rows = text == "" and 1 or tonumber(text), c.Rows(group)
        local pages = math.max(1,math.ceil(#rows/6))
        if not integer(page,1,pages) then return false,"Choose a page from 1 to " .. pages end
        local out = {("%s (%d/%d)"):format(c.titles[group],page,pages)}
        for i=(page-1)*6+1, math.min(page*6,#rows) do
            local row = rows[i]
            out[#out+1] = row.id .. " " .. row.name .. " (" .. row.state .. ")"
        end
        return true,table.concat(out,"\n")
    end
    if action == "add" then
        local row = text ~= "" and parse(group,text)
        if not row then return false,"Add format: " .. formats[group] end
        return change(group,action,row)
    end
    return change(group,action,text)
end

local function canEdit(pl)
    return IsValid(pl) and pl:IsPlayer() and not pl:IsBot() and (pl:IsSuperAdmin() or pl:IsListenServerHost())
end
concommand.Add("ph_content",function(pl,_,args)
    if IsValid(pl) and not canEdit(pl) then return end
    local ok,msg = c.Command(args[1],args[2],table.concat(args," ",3))
    if IsValid(pl) then pl:PrintMessage(HUD_PRINTCONSOLE,msg .. "\n")
    else print("[PH Content] " .. msg) end
end)

net.Receive("PH_ContentEdit", function(bits,pl)
    if not canEdit(pl) or bits < 48 or bits > 12336 then return end
    local request, expected, raw = net.ReadUInt(8), net.ReadUInt(32), net.ReadString()
    if bits ~= 48+#raw*8 then return end
    local edit = util.JSONToTable(raw)
    if type(edit) ~= "table" or type(edit.action) ~= "string" or not c.titles[edit.group] then return end
    local now = RealTime()
    -- Permit short bursts such as opening the editor and immediately typing.
    local credit = math.min(5, (pl.PHContentCredit or 5) + (now - (pl.PHContentAt or now))*4)
    pl.PHContentAt, pl.PHContentCredit = now, math.max(0,credit-1)
    local ok, msg
    if credit < 1 then
        if now < (pl.PHContentWarn or 0) then return end
        pl.PHContentWarn = now + 0.25
        ok,msg = false,"Too many edits. Wait a moment and try again."
    elseif edit.action == "list" then
        sprays.SendCatalog(pl)
        gm:SendContent(pl,true)
        ok, msg = not locked, locked or "Changes are saved across maps."
    elseif version ~= expected then
        gm:SendContent(pl,true)
        ok, msg = false,"Content changed. Review the new list and try again."
    else
        ok, msg = change(edit.group,edit.action,edit.value)
    end
    net.Start("PH_ContentResult")
    net.WriteUInt(request,8)
    net.WriteBool(ok)
    net.WriteString(msg)
    net.Send(pl)
end)
