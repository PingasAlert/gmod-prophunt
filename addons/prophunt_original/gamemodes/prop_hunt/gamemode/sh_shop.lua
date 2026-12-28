-- IDs are stored on the server. Keep them stable even when moving a row.
local shop = {complete=10, win=5, items={}}
GM.PHShop = shop
shop.categories = {
    {slot="badge", name="Badges", items={
        {id=1, name="Cardboard Box", icon="icon16/package.png",         price=10},
        {id=2, name="Detective",     icon="icon16/magnifier.png",       price=25},
        {id=3, name="Mechanic",      icon="icon16/wrench.png",          price=50},
        {id=4, name="Lightning",     icon="icon16/lightning.png",       price=75},
        {id=5, name="Ruby",          icon="icon16/ruby.png",            price=100},
        {id=6, name="Gold Star",     icon="icon16/award_star_gold_1.png", price=150}
    }},
    {slot="trail", name="Trails", items={
        {id=7, name="Smoke", icon="icon16/weather_clouds.png", price=30,
            material="trails/smoke", rgb={185,185,185}, width=16},
        {id=8, name="Laser", icon="icon16/weather_sun.png", price=50,
            material="trails/laser", rgb={255,60,60}, width=16},
        {id=9, name="Plasma", icon="icon16/wand.png", price=75,
            material="trails/plasma", rgb={80,190,255}, width=18},
        {id=10, name="Electric", icon="icon16/lightning.png", price=100,
            material="trails/electric", rgb={255,230,70}, width=16}
    }},
    {slot="death", name="Death effects", items={
        {id=11, name="Confetti", icon="icon16/rainbow.png", price=25},
        {id=12, name="Sparks", icon="icon16/lightning_go.png", price=50},
        {id=13, name="Bubbles", icon="icon16/water.png", price=75},
        {id=22, name="Block Fall", icon="icon16/bricks.png", price=75},
        {id=23, name="Last Fart", icon="icon16/sound_low.png", price=25}
    }},
    {slot="hat", name="Cosmetics", items={
        {id=14, name="Traffic Cone", icon="icon16/error.png", price=40,
            model="models/props_junk/trafficcone001a.mdl", scale=0.55, height=15.5},
        {id=15, name="Watermelon", icon="icon16/sport_tennis.png", price=60,
            model="models/props_junk/watermelon01.mdl", scale=0.66, height=10},
        {id=16, name="Box Hat", icon="icon16/box.png", price=80,
            model="models/props_junk/cardboard_box004a.mdl", scale=0.92, height=9.5}
    }},
    {slot="tag", name="Chat tags", items={
        {id=17, name="Decoy",      icon="icon16/tag_blue.png",   price=10,  rgb={115,205,255}},
        {id=18, name="Sleuth",     icon="icon16/tag_green.png",  price=25,  rgb={120,235,165}},
        {id=19, name="Mimic",      icon="icon16/tag_purple.png", price=40,  rgb={205,165,255}},
        {id=20, name="Trickster",  icon="icon16/tag_pink.png",   price=60,  rgb={255,155,205}},
        {id=21, name="Mastermind", icon="icon16/tag_yellow.png", price=100, rgb={255,220,110}},
        {id=24, name="MR HIGGLESWORTH", icon="icon16/tag_orange.png", price=50, rgb={255,175,105}}
    }}
}

-- Category rows are dense for F1. TAB and saved inventories use permanent IDs.
shop.badges, shop.ordered = {}, {}
-- Keep all slots in the catalog and wire format even while their category
-- is disabled. An equipped item can remain owned across feature changes.
local features = {trail="cosmetics", death="cosmetics", hat="cosmetics", tag="tags"}
function shop.CategoryEnabled(slot)
    local feature = features[slot]
    return not feature or GAMEMODE:FeatureEnabled(feature)
end

local function register(category, item)
    item.slot = category.slot
    shop.items[item.id] = item
    shop.ordered[#shop.ordered+1] = item
    if item.slot == "badge" then shop.badges[item.id] = item end
end

local names = {}
for _, category in ipairs(shop.categories) do
    for _, item in ipairs(category.items) do
        register(category, item)
        names[item.name:lower()] = true
    end
end

-- Ownership flags follow permanent ID order, even when a new effect
-- appears before older hats and tags in the menu.
local function byID(a, b) return a.id < b.id end
table.sort(shop.ordered, byID)

-- Stable ranges keep the type of an owned item known while its pack is
-- uninstalled. Do not infer the type from the current menu row order.
local ranges = {[5]="badge", [6]="trail", [7]="death", [8]="hat", [9]="tag"}
function shop.CustomSlot(id)
    if type(id) == "number" and id % 1 == 0 then return ranges[math.floor(id/20)] end
end

local function number(n, low, high)
    return type(n) == "number" and n >= low and n <= high
end

local function rgb(color)
    if type(color) ~= "table" then return false end
    local count = 0
    for i, v in pairs(color) do
        if not number(i, 1, 3) or i % 1 ~= 0 or not number(v, 0, 255) or v % 1 ~= 0 then return false end
        count = count + 1
    end
    return count == 3
end

local function asset(path, prefix, suffix)
    return type(path) == "string" and #path <= 128 and not path:find("//", 1, true)
        and path:match("^" .. prefix .. "/[%w_/-]+" .. suffix .. "$")
end

local common = {id=true, base=true, price=true, name=true, icon=true}
local options = {
    badge={}, trail={rgb=true, width=true, material=true}, death={rgb=true},
    hat={model=true, scale=true, height=true}, tag={rgb=true}
}
local function variant(row)
    if type(row) ~= "table" then return end
    local slot, base = shop.CustomSlot(row.id), shop.items[row.base]
    if not slot or not base or base.slot ~= slot or base.base then return end
    for key in pairs(row) do if not common[key] and not options[slot][key] then return end end
    if not number(row.price, 1, 99999) or row.price % 1 ~= 0 or type(row.name) ~= "string"
        or #row.name > 14 or not row.name:match("^%w[%w %-]*$") or row.name:match(" $") then return end
    local tag = row.name:lower():gsub("[ %-]", "")
    if slot == "tag" and (#row.name > 12 or tag:find("admin") or tag:find("staff")
        or tag:find("owner") or tag:find("moderator") or tag == "mod") then return end
    -- Last Fart is audio only, so there is nothing to recolor.
    if row.rgb ~= nil and (base.id == 23 or not rgb(row.rgb)) then return end
    if row.width ~= nil and not number(row.width, 2, 24) then return end
    if row.scale ~= nil and not number(row.scale, 0.05, 1) then return end
    if row.height ~= nil and not number(row.height, 0, 24) then return end
    if row.icon ~= nil and not (asset(row.icon, "icon16", "%.png")
        or asset(row.icon, "prop_hunt/shop", "%.png")) then return end
    if row.material ~= nil and not (asset(row.material, "trails", "")
        or asset(row.material, "prop_hunt/shop", "")) then return end
    if row.model ~= nil and not asset(row.model, "models", "%.mdl") then return end
    local item = {}
    for key, value in pairs(base) do item[key] = value end
    for key, value in pairs(row) do item[key] = value end
    if CLIENT and ((row.model and not file.Exists(row.model, "GAME"))
        or (row.material and not file.Exists("materials/" .. row.material .. ".vmt", "GAME"))
        or (row.icon and not file.Exists("materials/" .. row.icon, "GAME"))) then
        item.missing, item.icon = true, "icon16/error.png"
    end
    return item
end

-- Only the server reads a local file. Both sides install the same complete
-- list once per map, in ID order, before reading custom ownership flags.
shop.maxBytes = 16384
function shop.InstallCustom(raw)
    if shop.custom or type(raw) ~= "string" or #raw > shop.maxBytes
        or not raw:match("^%s*%[") or raw:find("%z") then return false, "expected a JSON array" end
    local rows = util.JSONToTable(raw)
    if type(rows) ~= "table" or #rows > 100 then return false, "invalid or oversized catalog" end
    for i in pairs(rows) do
        if not number(i, 1, #rows) or i % 1 ~= 0 then return false, "invalid item index" end
    end
    local accepted, ids, labels = {}, {}, {}
    -- Reject holes even when Lua counts past one in the decoded array.
    for i = 1, #rows do
        local item = variant(rows[i])
        if not item then return false, "invalid item at row " .. i end
        local label = item.name:lower()
        if names[label] or labels[label] or ids[item.id] then return false, "duplicate at row " .. i end
        labels[label], ids[item.id] = true, true
        accepted[i] = item
    end
    table.sort(accepted, byID)
    for _, item in ipairs(accepted) do
        for _, category in ipairs(shop.categories) do
            if category.slot == item.slot then
                category.items[#category.items+1] = item
                register(category, item)
                break
            end
        end
    end
    shop.custom = raw
    return true, #accepted
end
