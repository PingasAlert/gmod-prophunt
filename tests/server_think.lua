-- Lua 5.4. Count per-tick work through Fretta's real player class dispatch.
local dir = "addons/prophunt_original/gamemodes/fretta/gamemode/"
local gm, meta, players = {}, {}, {}
local lists, lookups, calls, base = 0, 0, 0, 0
local function noop() end
local class = {}
function class:Think(pl)
    assert(self == class and pl.class == "Prop")
    calls = calls + 1
end
function meta:GetNWString(key)
    assert(key == "Class")
    lookups = lookups + 1
    return self.class
end
local env = setmetatable({
    GM=gm, GAMEMODE=gm, SERVER=true, include=noop, AddCSLuaFile=noop, concommand={Add=noop},
    FindMetaTable=function(name) assert(name=="Player") return meta end,
    player_class={Get=function(name) if name=="Prop" then return class end end},
    player={
        GetAll=function() lists=lists+1 return players end,
        Iterator=function() return ipairs(players) end
    },
    CurTime=function() return 10 end
},{__index=_G})
for _, file in ipairs({"init.lua", "player_extension.lua"}) do
    local f = assert(io.open(dir..file))
    local code = f:read("a")
    f:close()
    code = code:gsub("/%*.-%*/",""):gsub("//","--"):gsub("!=","~=")
               :gsub("!([%a_(])","not %1"):gsub("&&"," and "):gsub("||"," or ")
    assert(load(code,"@"..file,"t",env))()
end
gm.BaseClass = {Think=function() base=base+1 end}
gm.GetTimeLimit = function() return 10 end
function gm:EndOfGame(timeout) self.IsEndOfGame=timeout end
gm.IsEndOfGame = true
for i=1,32 do players[i] = setmetatable({class="Prop"}, {__index=meta}) end
for _=1,66 do gm:Think() end
print(("32 players x 66 ticks: %d GetAll calls, %d class reads, %d callbacks"):format(lists,lookups,calls))
assert(lists==0 and lookups==32*66 and calls==lookups and base==66)

-- One unresolved class must not suppress other callbacks or the map timeout.
players[1].GetPlayerClass = noop
gm.IsEndOfGame = false
gm:Think()
assert(calls==32*66+31 and gm.IsEndOfGame and base==67)
print("PASS server Think dispatch and timeout")
