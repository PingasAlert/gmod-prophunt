-- Lua 5.4. Record client output without changing any real player's permissions.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm = {BaseClass={}}
function gm:FeatureEnabled(name) assert(name=="tags") return not self.disabled end
local pl = {}
function pl:IsPlayer() return true end
function pl:IsSuperAdmin() return self.group == "superadmin" end
function pl:IsAdmin() return self.group == "admin" or self:IsSuperAdmin() end
function pl:GetNWInt(key, default)
    assert(key == "PH_ShopTag" and default == 0)
    return self.tag or default
end

local filters, forwarded, output, filtered = 0
local env = setmetatable({
    GM=gm, unpack=table.unpack, color_white="white",
    Color=function(r, g, b) return string.format("%d,%d,%d", r, g, b) end,
    IsValid=function(obj) return obj ~= nil and not obj.invalid end,
    language={GetPhrase=function(key) return "localized-" .. key end},
    bit={band=function(a, b) return a & b end},
    GetConVarNumber=function(name) assert(name == "cl_chatfilters") return filters end,
    TEXT_FILTER_GAME_CONTENT=1, TEXT_FILTER_CHAT=2,
    util={FilterText=function(text, context, speaker)
        assert(not filtered and text == "raw" and speaker == pl)
        filtered = context
        return "filtered"
    end},
    chat={AddText=function(...) assert(not output) output = {...} end}
}, {__index=_G})
function gm.BaseClass:OnPlayerChat(speaker, text, teamOnly, dead)
    assert(self == gm and not forwarded and text == "raw" and teamOnly and dead)
    forwarded = speaker
    return "base"
end
assert(loadfile(root .. "sh_shop.lua", "t", env))()
assert(loadfile(root .. "cl_chat_tags.lua", "t", env))()

local function fallback(speaker)
    forwarded, output, filtered = nil, nil, nil
    assert(gm:OnPlayerChat(speaker, "raw", true, true) == "base")
    assert(forwarded == speaker and not output and not filtered)
end
local function render(teamOnly, dead, ...)
    forwarded, output, filtered = nil, nil, nil
    assert(gm:OnPlayerChat(pl, "raw", teamOnly, dead) == true)
    assert(not forwarded and output)
    assert(filtered == (filters & 64 ~= 0 and env.TEXT_FILTER_CHAT or env.TEXT_FILTER_GAME_CONTENT))
    local expected = {...}
    local n = #expected
    assert(#output == n + 3)
    for i, value in ipairs(expected) do assert(output[i] == value) end
    assert(output[n+1] == pl and output[n+2] == env.color_white and output[n+3] == ": filtered")
end

fallback({invalid=true})
fallback({IsPlayer=function() return false end})
fallback(pl)
pl.tag = 1
fallback(pl)
pl.tag = 255
fallback(pl)

for _, item in ipairs(gm.PHShop.ordered) do
    pl.tag = item.id
    if item.slot == "tag" then
        assert(item.name ~= "Admin" and item.name ~= "Superadmin")
        render(false, false, table.concat(item.rgb, ","), "[" .. item.name .. "] ")
    else
        fallback(pl)
    end
end

-- A role change or unequip must affect the next line immediately.
local tag = table.concat(gm.PHShop.items[17].rgb, ",")
pl.tag = 17
filters = 8
render(false, false, tag, "[Decoy] ")
render(false, true, "255,30,40", "localized-chat.dead ", tag, "[Decoy] ")
pl.group = "admin"
filters = 72
render(true, false, "30,160,40", "localized-chat.team ", "113,224,194", "[Admin] ", tag, "[Decoy] ")
pl.group = "superadmin"
gm.disabled = true
fallback(pl) -- ordinary chat formatting even with both staff and purchased tags
gm.disabled = false
render(true, true, "255,30,40", "localized-chat.dead ", "30,160,40", "localized-chat.team ",
    "255,202,89", "[Superadmin] ", tag, "[Decoy] ")
pl.tag = 0
render(false, false, "255,202,89", "[Superadmin] ")
pl.group, pl.tag = "admin", 1
render(false, false, "113,224,194", "[Admin] ")
pl.group = "user"
fallback(pl)
print("Chat tags passed")
