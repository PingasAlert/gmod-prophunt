-- Lua 5.4. Count per-tick work through Fretta's real player class dispatch.
local dir = "addons/prophunt_original/gamemodes/"
local fretta, meta, players = {}, {}, {}
local lists, scans, lookups, calls, base = 0, 0, 0, 0, 0
local function noop() end
function meta:GetNWString(key)
    assert(key == "Class")
    lookups = lookups + 1
    return self.class
end
local env = setmetatable({
    GM=fretta, SERVER=true, include=noop, AddCSLuaFile=noop, concommand={Add=noop},
    FindMetaTable=function(name) assert(name=="Player") return meta end,
    player={
        GetAll=function() lists=lists+1 return players end,
        Iterator=function() scans=scans+1 return ipairs(players) end
    },
    CurTime=function() return 10 end
},{__index=_G})
local function loadGLua(file, scope)
    local f = assert(io.open(dir..file))
    local code = f:read("a")
    f:close()
    code = code:gsub("/%*.-%*/",""):gsub("//","--"):gsub("!=","~=")
               :gsub("!([%a_(])","not %1"):gsub("&&"," and "):gsub("||"," or ")
    assert(load(code,"@"..file,"t",scope or env))()
end
-- Stand in for Lua 5.1's module environment and GMod's table.Inherit.
local registry = setmetatable({module=noop, table={}}, {__index=env})
function registry.table.Inherit(child, parent)
    for key, value in pairs(parent) do
        if child[key]==nil then child[key]=value end
    end
    child.BaseClass=parent
    return child
end
env.player_class=registry
loadGLua("fretta/gamemode/player_class.lua", registry)
loadGLua("fretta/gamemode/class_default.lua")
loadGLua("fretta/gamemode/init.lua")
loadGLua("fretta/gamemode/player_extension.lua")
-- GMod copies Fretta's method onto the derived table, so self is Prop Hunt.
registry.table.Inherit(fretta, {Think=function() base=base+1 end})
local requestTeam, requests = fretta.PlayerRequestTeam, 0
function fretta:PlayerRequestTeam(...)
    requests=requests+1
    return requestTeam(self,...)
end
local gm = registry.table.Inherit({},fretta)
env.GM,env.GAMEMODE=gm,gm
loadGLua("prop_hunt/gamemode/player_class/class_hunter.lua")
loadGLua("prop_hunt/gamemode/player_class/class_prop.lua")
local checks, deadline = 0, 11
gm.GetTimeLimit = function() checks=checks+1 return deadline end
function gm:EndOfGame(timeout) self.IsEndOfGame=timeout end
for i=1,32 do players[i] = setmetatable({class=i<=16 and "Prop" or "Hunter"}, {__index=meta}) end
local function sample(label)
    lists, scans, lookups, calls, base = 0, 0, 0, 0, 0
    gm.IsEndOfGame, checks = false, 0
    for _=1,66 do gm:Think() end
    print(("%s (32 players x 66 ticks): %d scans, %d class reads, %d callbacks, %d time checks")
        :format(label,scans,lookups,calls,checks))
    assert(lists==0 and base==66 and not gm.IsEndOfGame)
end
-- Phase 7.4 entered Fretta twice through self.BaseClass before the engine base.
local legacy = arg and arg[1]=="--benchmark" and not registry.HasThink
local passes = legacy and 2 or 1
sample("Stock")
assert(checks==66*passes and calls==0)
assert(scans==(legacy and 132 or 0) and lookups==scans*32)

-- Hot changes to an existing class must take effect on the next tick.
local class=registry.Get("Prop")
function class:Think(pl)
    assert(self == class and pl.class == "Prop")
    calls = calls + 1
end
for _, pl in ipairs(players) do pl.class="Prop" end
sample("Custom Think")
assert(scans==66*passes and checks==scans and lookups==32*scans and calls==lookups)

-- One unresolved class must not suppress other callbacks or the map timeout.
players[1].GetPlayerClass = noop
calls, deadline = 0, 10
gm:Think()
assert(calls==31*passes and gm.IsEndOfGame and base==67)
players[1].GetPlayerClass, class.Think = nil, nil
local before = lookups
gm:Think()
if not legacy then assert(lookups==before) end

-- Late registrations, inherited callbacks and changes to Default itself.
registry.Register("Parent", {Think=function(self, pl)
    assert(self==registry.Get("Child") and pl==players[1])
    calls=calls+1
end})
local child={Base="Parent"}
registry.Register("Child", child)
players[1].class="Child"
assert(not child.m_HasBeenSetup and not child.Think)
calls=0
gm:Think()
assert(calls==passes and child.m_HasBeenSetup, "missed first lazy inheritance")
registry.Get("Parent").Think=nil
gm:Think()
assert(calls==passes*2, "inherited callback skipped")
registry.Get("Child").Think=nil
local default=registry.Get("Default")
local empty=assert(default.Think)
players[1].class="Default"
function default:Think(pl)
    empty(self,pl)
    calls=calls+1
end
-- A wrapper around the inherited method should not duplicate dispatch.
local inherited=gm.Think
function gm:Think() inherited(self) end
gm.IsEndOfGame,base,calls=false,0,0
gm:Think()
assert(calls==passes and gm.IsEndOfGame and base==1, "default override or timeout skipped")
print("PASS stock and custom Think dispatch, inheritance and timeout")

-- Older builds are used only for the Think comparison above.
if arg and arg[1]=="--benchmark" then return end
local engine, pl = fretta.BaseClass, players[1]
local disconnects, spectating = 0, false
function pl:UniqueID() return "fixture" end
function engine:PlayerDisconnected(p)
    assert(self==engine and p==pl)
    disconnects=disconnects+1
end
gm:PlayerDisconnected(pl)
assert(disconnects==1 and #gm.ReconnectedPlayers==1 and gm.ReconnectedPlayers[1]=="fixture",
    "expected one reconnect record per disconnect")

function engine:PlayerRequestTeam(p, id)
    assert(self==engine and p==pl and id==2)
    return "joined"
end
gm.TeamBased=true
assert(gm:PlayerRequestTeam(pl,2)=="joined" and requests==1, "duplicated Fretta team request")
gm.TeamBased,gm.AllowSpectating,env.TEAM_SPECTATOR=false,true,1002
function gm:StartSpectating(p) spectating=p end
gm:PlayerRequestTeam(pl,env.TEAM_SPECTATOR)
assert(spectating==pl and requests==2, "spectator request escaped Fretta")
print("PASS inherited disconnect, team request and spectator dispatch")
