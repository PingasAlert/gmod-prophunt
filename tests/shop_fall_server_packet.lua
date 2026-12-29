-- Lua 5.4. Block Fall must use the visible entity even when disguise cleanup
-- happens before the shop's PostPlayerDeath hook.
local root = "addons/prophunt_original/gamemodes/prop_hunt/"
local gm = {PHRoundGeneration=3, active=true, PHRoundRoster={[1]={},[2]={}}}
function gm:InRound() return self.active end
function gm:FeatureEnabled(key) assert(key=="cosmetics" or key=="deathEffects") return not self.disabled end
function gm:AnnounceHazardDeath() end
local function vector(x,y,z)
    return setmetatable({x=x,y=y,z=z}, {
        __add=function(a,b) return vector(a.x+b.x,a.y+b.y,a.z+b.z) end,
        __mul=function(a,n) return vector(a.x*n,a.y*n,a.z*n) end,
        __index={Length=function() return 0 end, GetNormalized=function(a) return a end}
    })
end

local hooks, queue, packets, net = {}, {}, {}, {}
local packet
function net.Start(name) assert(name=="PH_ShopDeath") packet={} end
local function field(kind, value) packet[#packet+1]={kind,value} end
function net.WriteVector(v) field("pos",v) end
function net.WriteAngle(v) field("angle",v) end
function net.WriteBool(v) field("bool",v) end
function net.WriteUInt(v,bits) assert(v>=0 and v<2^bits) field(bits,v) end
function net.WriteString(v) field("str",v) end
function net.SendPVS(pos) assert(pos==packet[2][2]) packets[#packets+1]=packet end
local function noop() end
local env = setmetatable({
    GM=gm, GAMEMODE=gm, TEAM_HUNTERS=1, TEAM_PROPS=2, net=net, ENT={},
    AddCSLuaFile=noop, include=noop, Vector=vector,
    IsValid=function(ent) return ent and not ent.removed end,
    table=setmetatable({HasValue=function(t,pl) return t[1]==pl end}, {__index=table}),
    util={AddNetworkString=noop},
    hook={Add=function(event,_,f) hooks[event]=f end},
    timer={Simple=function(delay,f) assert(delay==0) queue[#queue+1]=f end}
},{__index=_G})
for _,name in ipairs({"gamemode/sh_shop.lua","gamemode/sv_shop_death.lua","entities/entities/ph_prop/init.lua"}) do
    assert(loadfile(root..name, "t", env))()
end
local function flush(n)
    for _,fn in ipairs(queue) do fn() end
    queue={}
    assert(#packets==n)
end
local function appearance(path, pos, yaw)
    local entity = {path=path, pos=pos, angles={y=yaw}}
    function entity:GetPos() return self.pos end
    function entity:GetAngles() return self.angles end
    function entity:GetModel() assert(not self.removed) return self.path end
    function entity:GetSkin() return 2 end
    function entity:GetNumBodyGroups() return 2 end
    function entity:GetBodygroup(index) return index+4 end
    return entity
end
local function spawn(team, id)
    local p=appearance("models/player/police.mdl",vector(10,20,30),45)
    p.PHShopDeath,p.deaths=id,0
    function p:Team() return team end
    function p:Deaths() return self.deaths end
    function p:AddDeaths(n) self.deaths=self.deaths+n end
    function p:Alive() return not self.dead end
    function p:GetVelocity() return vector(0,0,0) end
    function p:KillSilent()
        hooks.PlayerSilentDeath(self)
        if self.ph_prop then self.ph_prop.removed=true self.ph_prop=nil end
        self.dead=true
        hooks.PostPlayerDeath(self)
    end
    gm.PHRoundRoster[team]={p}
    hooks.PlayerSpawn(p)
    return p
end

local hunter=spawn(1,22)
assert(gm:ShouldUseBlockFall(hunter))
gm.PHShop.disabled[22]=true
assert(not gm:ShouldUseBlockFall(hunter))
gm.PHShop.disabled[22]=nil
gm.disabled=true
assert(not gm:ShouldUseBlockFall(hunter))
gm.disabled=false
gm.active=false
assert(not gm:ShouldUseBlockFall(hunter))
gm.active=true
hunter.PHShopLeftRound=3
assert(not gm:ShouldUseBlockFall(hunter))
hunter.PHShopLeftRound=nil
hunter.dead,hunter.deaths=true,1
hooks.PlayerDeath(hunter)
hooks.PostPlayerDeath(hunter)
hunter.pos=vector(999,999,999)
assert(not hunter.PHShopFall and not gm:ShouldUseBlockFall(hunter))
flush(1)
local h=packets[1]
assert(#h==12 and h[1][2]==22 and h[2][2].z==62 and h[4][2] and h[5][2])
assert(h[6][2]==hunter.path and h[7][2].x==10 and h[8][2].y==45)
assert(h[9][2]==2 and h[10][1]==5 and h[10][2]==2 and h[11][2]==4 and h[12][2]==5)

gm.PHShop.items[140]={id=140,slot="death",base=22}
local prop=spawn(2,140)
function prop:GetModel() error("hidden owner model was accessed") end
assert(not gm:ShouldUseBlockFall(prop))
local visible=appearance("models/props_c17/oildrum001.mdl",vector(5,8,54),-75)
visible.health,prop.ph_prop=1,visible
function visible:GetOwner() return prop end
function visible:GetNumBodyGroups() return 0 end
assert(gm:ShouldUseBlockFall(prop))
local hazard={GetClass=function() return "trigger_hurt" end}
env.ENT.ApplyPropDamage(visible,{GetDamage=function() return 2 end, GetAttacker=function() return hazard end})
assert(visible.removed and not prop.ph_prop and not prop.PHShopFall)
gm.active=false
flush(2)
local p=packets[2]
assert(#p==10 and p[1][2]==140 and p[2][2].z==46 and p[4][2] and p[5][2]==false)
assert(p[6][2]==visible.path and p[7][2].z==54 and p[8][2].y==-75 and p[10][2]==0)

gm.active=true
local missing=spawn(2,22)
missing:KillSilent()
missing:AddDeaths(1)
flush(3)
assert(#packets[3]==4 and packets[3][4][2]==false)
local silent=spawn(1,22)
silent:KillSilent()
flush(3)
local old=spawn(1,22)
assert(not gm:ShouldUseBlockFall(spawn(1,11)) and not gm:ShouldUseBlockFall(old))
assert(not gm:ShouldUseBlockFall(spawn(1,23)) and not gm:ShouldUseBlockFall(spawn(1002,22)))
print("PASS Block Fall eligibility, Hunter and silent Prop appearance, death site and missing model fallback")
