-- Server choices and F1 use the same IDs. A spray or roll's display index
-- can change on a new map, so save its key or name instead of that index.
local c = {states={}, groups={"badge","trail","death","hat","tag","spray","rtd"},
    titles={badge="Badges",trail="Trails",death="Death effects",hat="Cosmetics",
        tag="Chat tags",spray="Moving Sprays",rtd="Roll the Dice"},
    ranges={badge=100,trail=120,death=140,hat=160,tag=180}}
GM.PHContent = c
local gm = GM

function c.Key(group, id, item)
    if group == "spray" then return "spray/" .. item.key end
    if group == "rtd" then return "rtd/" .. item.name end
    return group .. "/" .. id
end

function c.Rows(group)
    local rows = {}
    local function add(id, item, custom, detail)
        local key = c.Key(group,id,item)
        rows[#rows+1] = {id=id, item=item, key=key, name=item.name, custom=custom,
            state=c.states[key] or "enabled", detail=detail}
    end
    if group == "spray" then
        for id,item in ipairs(gm.PHSprays.Catalog) do add(id,item,item.custom,item.key) end
    elseif group == "rtd" then
        local dice = gm.PHDice
        for id,item in ipairs(dice.effects) do
            add(id,item,id > dice.defaultCount,(item.role or "both") .. " / " .. item.description)
        end
    else
        for _,item in ipairs(gm.PHShop.ordered) do
            if item.slot == group then add(item.id,item,item.base ~= nil,item.price .. " GPoints") end
        end
    end
    return rows
end

function c.Masks(group, entries, states)
    local out = {}
    for id,item in ipairs(entries) do
        if states[c.Key(group,id,item)] then
            out[group == "spray" and item.key or item.name] = true
        end
    end
    return out
end

function c.SetStates(states)
    c.states = states
    local shop = gm.PHShop
    shop.disabled = {}
    for _,item in ipairs(shop.ordered) do
        if states[c.Key(item.slot,item.id,item)] then shop.disabled[item.id] = true end
    end
    -- A client may receive the automatic spray catalog after this packet.
    local disabled = {}
    for key in pairs(states) do
        if key:sub(1,6) == "spray/" then disabled[key:sub(7)] = true end
    end
    gm.PHSprays.SetDisabled(disabled)
end

local command = "ulx phcontent"
local function register()
    local a = ULib and ULib.cmds
    if not ulx or not ulx.command or not a or not ULib.ACCESS_SUPERADMIN or not a.StringArg
        or not a.optional or not a.takeRestOfLine or not a.restrictToCompletes
        or not a.translatedCmds or a.translatedCmds[command] then return end
    local cmd = ulx.command("Prop Hunt",command,function(pl,group,action,value)
        if not SERVER then return end
        local ok, message = GAMEMODE.PHContent.Command(group,action,value)
        if ok then ULib.tsay(pl,message) else ULib.tsayError(pl,message) end
    end)
    cmd:addParam{type=a.StringArg,hint="Category",completes=c.groups,a.restrictToCompletes}
    cmd:addParam{type=a.StringArg,hint="Action",completes={"list","add","enable","disable","remove","refund","restore"},a.restrictToCompletes}
    cmd:addParam{type=a.StringArg,hint=SERVER and "ID, list page or add details" or "",a.optional,a.takeRestOfLine}
    cmd:defaultAccess(ULib.ACCESS_SUPERADMIN)
    cmd:help("List by page or manage an ID. Remove keeps ownership. Refund removes and repays owners. Use add without details for the format.")
end
hook.Add("Initialize","PH_ULXContent",register)
hook.Add("ULXLoaded","PH_ULXContent",register)
register()
