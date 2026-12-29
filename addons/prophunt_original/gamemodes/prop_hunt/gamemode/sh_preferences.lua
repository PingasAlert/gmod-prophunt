-- Only menu choices cross this boundary. Bindings, file paths supplied by
-- clients, shop ownership and server rules have no fields here.
local prefs = {maxBytes=60*1024}
GM.PHPreferences = prefs

local function integer(n, low, high)
    return type(n) == "number" and n >= low and n <= high and n % 1 == 0
end

local function text(s, limit)
    return type(s) == "string" and #s <= limit and not s:find("%c")
end

local function validColor(s)
    if not text(s, 15) then return false end
    local r,g,b,a = s:match("^(%d+) (%d+) (%d+) (%d+)$")
    return r and tonumber(r)<=255 and tonumber(g)<=255 and tonumber(b)<=255 and tonumber(a)<=255
end

local sorts = {catalog=true, name=true, low=true, high=true}
local motions, categories = {}, {}
for _, name in ipairs(GM.PHSprays.Motions) do motions[name] = true end
for _, group in ipairs(GM.PHShop.categories) do categories[group.slot] = true end

local fields = {
    selectorSort = function(v) return sorts[v] end,
    selectorMaterial = function(v) return text(v,64) end,
    tauntPitch = function(v) return integer(v,50,255) end,
    tauntSort = function(v) return integer(v,-3,3) end,
    tauntFavoritesOnly = function(v) return type(v)=="boolean" end,
    shopCategory = function(v) return categories[v] end,
    hunterModel = function(v)
        return text(v,127) and not v:find('[/\\";]') and not v:lower():match("%.mdl$")
    end,
    propUseHunter = function(v) return type(v)=="boolean" end,
    sprayDesign = function(v)
        return text(v,96) and (v=="personal" or v:match("^spray_[%w_]+$")
            or v:match("^custom/[%w_%-]+%.png$") or v:match("^custom/[%w_%-]+%.vmt$")
            or v:match("^custom/[%w_%-]+/[%w_%-]+%.png$") or v:match("^custom/[%w_%-]+/[%w_%-]+%.vmt$"))
    end,
    sprayColor = validColor,
    sprayMotion = function(v) return motions[v] end
}

function prefs.Valid(key, value)
    return fields[key] and fields[key](value)
end

function prefs.ValidStar(name, enabled)
    if not text(name,244) or type(enabled) ~= "boolean" or name:find("..",1,true)
        or name:find("\\",1,true) or name:sub(1,1)=="/" then return false end
    local ext = name:sub(-4)
    return ext==".ogg" or ext==".wav" or ext==".mp3"
end

function prefs.Decode(raw)
    if type(raw) ~= "string" or #raw > prefs.maxBytes or not raw:match("^%s*{") then return end
    local values = util.JSONToTable(raw, false, true)
    if type(values) ~= "table" then return end
    for key, value in pairs(values) do
        if key == "stars" then
            if type(value) ~= "table" then return end
            for name, enabled in pairs(value) do
                if not prefs.ValidStar(name, enabled) or name ~= name:lower() then return end
            end
        elseif not prefs.Valid(key, value) then return end
    end
    return values
end
