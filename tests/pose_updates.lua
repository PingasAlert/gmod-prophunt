-- Lua 5.4. Run with --baseline on the pre-7.2 scripts to reproduce the old
-- call counts. These are writes into the engine, not timings or network sends.
local baseline = arg[1] == "--baseline"
assert(baseline or not arg[1], "Usage: lua tests/pose_updates.lua [--baseline]")
local dir = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm, hooks, props = {}, {}, {}
local roster
local positions, angles, traces, sends = 0, 0, 0, 0
local blocked, enabled = false, true
local function noop() end
gm.PHNotice = noop
local vec, ang = {}, {}
vec.__index=vec
function vec:Sub(b) self.x,self.y,self.z=self.x-b.x,self.y-b.y,self.z-b.z end
local function Vector(x,y,z) return setmetatable({x=x,y=y,z=z},vec) end
local function Angle(p,y,r) return setmetatable({p=p,y=y,r=r},ang) end
function vec.__eq(a,b) return a.x==b.x and a.y==b.y and a.z==b.z end
function vec.__sub(a,b) return Vector(a.x-b.x,a.y-b.y,a.z-b.z) end
function ang.__eq(a,b) return a.p==b.p and a.y==b.y and a.r==b.r end

local env = setmetatable({
    SERVER=true, CLIENT=false, GM=gm, GAMEMODE=gm, TEAM_PROPS=2, IN_RELOAD=8192,
    FindMetaTable=function(name)
        if name=="Player" then
            return {Team=function(p) return p:Team() end, Alive=function(p) return p:Alive() end}
        end
        assert(name=="Entity")
        return {
            GetPos=function(p) return p:GetPos() end, GetAngles=function(p) return p:GetAngles() end,
            GetParent=function(p) return p:GetParent() end, IsValid=function(p) return p and not p.removed end
        }
    end,
    Vector=Vector, Angle=Angle, vector_origin=Vector(0,0,0), angle_zero=Angle(0,0,0),
    AddCSLuaFile=noop, IsValid=function(v) return v and not v.removed end,
    GetConVar=function(name)
        assert(name=="ph_rotation_support")
        return {GetBool=function() return enabled end}
    end,
    hook={Add=function(event,_,run) hooks[event]=run end},
    team={GetPlayers=function(id) assert(id==2) return props end},
    player={Iterator=function() return ipairs(roster or props) end},
    util={AddNetworkString=noop, TraceHull=function()
        traces=traces+1
        return {StartSolid=blocked}
    end},
    net={Receive=noop, Start=noop, WriteBool=noop, WriteFloat=noop,
        Send=function() sends=sends+1 end}
},{__index=_G})
for _, file in ipairs({"sh_hulls.lua","rotation_lock.lua"}) do
    assert(loadfile(dir..file,"t",env))()
end

local function disguise(owner)
    local prop = {pos=Vector(0,0,0), ang=Angle(0,0,0)}
    function prop:GetOwner() return owner end
    function prop:GetParent() return self.parent end
    function prop:SetParent(pl) self.parent=pl end
    function prop:SetLagCompensated(on) self.lag=on end
    function prop:SetLocalPos(pos) assert(self.parent and pos==env.vector_origin) end
    function prop:SetLocalAngles(a) assert(self.parent and a==env.angle_zero) end
    function prop:GetPos() return Vector(self.pos.x,self.pos.y,self.pos.z) end
    function prop:GetAngles() return Angle(self.ang.p,self.ang.y,self.ang.r) end
    function prop:SetPos(v) self.pos=v positions=positions+1 end
    function prop:SetAngles(a) self.ang=a angles=angles+1 end
    return prop
end

local function player(x)
    local pl = {pos=Vector(x,20,30), yaw=0, usesNewRotation=true, ChatPrint=noop, PrintMessage=noop}
    function pl:Team() return env.TEAM_PROPS end
    function pl:Alive() return not self.dead end
    function pl:IsObserver() return false end
    function pl:IsBot() return false end
    function pl:EyeAngles() return Angle(0,self.yaw,0) end
    function pl:GetAngles() return Angle(0,self.body or 0,0) end
    function pl:GetPos() return Vector(self.pos.x,self.pos.y,self.pos.z) end
    function pl:SetHull(lo,hi) self.low,self.high=lo,hi end
    function pl:SetHullDuck(lo,hi) self.duckLow,self.duckHigh=lo,hi end
    function pl:GetHull() return self.low,self.high end
    function pl:Crouching() return false end
    pl.ph_prop=disguise(pl)
    -- A non-square model with an off-center origin. Let the real hull code
    -- compute and accept its initial footprint, yaw and offset.
    pl.ph_prop.PHShape={size=Vector(20,40,30),center=Vector(5,8,6),bottom=-9}
    gm:UpdatePropPose(pl,pl.ph_prop,0)
    return pl
end

for i=1,16 do props[i]=player(i*100) end
local function checkPose(pl,yaw)
    local prop=pl.ph_prop
    local wanted=prop.PHShape and pl.pos-prop.PHShape.offset or pl.pos
    assert(prop.pos==wanted,"disguise did not follow the player's feet")
    assert(prop.ang==Angle(0,yaw,0),"unexpected disguise angle")
end

for _,moving in ipairs({0,4,16}) do
    positions,angles,traces,sends=0,0,0,0
    for tick=1,66 do
        hooks.Think()
        for i,pl in ipairs(props) do
            if i<=moving then pl.pos.y=pl.pos.y+1 end
            hooks.PlayerPostThink(pl)
            checkPose(pl,0)
        end
    end
    print(("16 Props x 66 ticks, %d moving: %d SetPos, %d SetAngles, %d traces, %d sends")
        :format(moving,positions,angles,traces,sends))
    assert(traces==0 and sends==0,"fixed yaw caused a trace or network message")
    assert(positions==(baseline and 2112 or moving*66),"unexpected position write count")
    assert(angles==(baseline and 1056 or 0),"unexpected angle write count")
end

local pl=props[1]
local prop=pl.ph_prop
-- A blocked yaw must be retried even if neither the owner nor the aim moves.
-- A disguise that was active during a Lua refresh has no cached angles.
prop.PHShape.angles=nil
blocked,pl.yaw=true,90
hooks.Think()
checkPose(pl,0)
assert(traces==1 and sends==0 and prop.PHShape.yaw==0)
blocked=false
hooks.Think()
checkPose(pl,90)
assert(traces==2 and sends==1 and pl.high==Vector(20,10,30) and pl.high==pl.duckHigh)
assert(math.abs(prop.pos.x-pl.pos.x-8)<1e-6 and math.abs(prop.pos.y-pl.pos.y+5)<1e-6)

-- Moving during a lock must still follow the new origin. Unlock immediately.
hooks.KeyPress(pl,env.IN_RELOAD)
pl.yaw=0
pl.pos.z=pl.pos.z+0.125
hooks.Think()
checkPose(pl,90)
hooks.KeyPress(pl,env.IN_RELOAD)
checkPose(pl,0)
pl.pos=Vector(100,20,400)
hooks.PlayerPostThink(pl)
checkPose(pl,0)

-- The entity can be displaced externally, independently of the player.
prop.pos=Vector(-80,30,0)
hooks.PlayerPostThink(pl)
checkPose(pl,0)
prop.pos,prop.ang=Vector(1,2,3),Angle(5,0,-7)
hooks.Think()
checkPose(pl,0)
prop.ang=Angle(0,40,0)
hooks.Think()
checkPose(pl,0)

-- A tiny move must reach the model immediately, even after an earlier
-- position change in the same tick. A repeated final callback is a no-op.
pl.pos.x=pl.pos.x+1
hooks.Think()
checkPose(pl,0)
local before=positions
pl.pos.x=pl.pos.x+1/4096
hooks.PlayerPostThink(pl)
checkPose(pl,0)
hooks.PlayerPostThink(pl)
assert(positions==before+(baseline and 2 or 1))

-- A disabled lock still follows body yaw for a copied model. A new life
-- starts with a parented player model until support is re-enabled.
enabled,pl.body=false,90
hooks.Think()
assert(not prop.parent and prop.lag)
checkPose(pl,90)
props={pl}
pl.dead=true
positions,angles=0,0
hooks.Think()
hooks.PlayerPostThink(pl)
pl.dead,prop.removed=false,true
hooks.Think()
hooks.PlayerPostThink(pl)
assert(positions==0 and angles==0,"wrote to a dead or removed disguise")
pl.ph_prop=disguise(pl)
gm:SetupPropRotation(pl)
assert(pl.ph_prop.parent==pl and not pl.ph_prop.lag)
hooks.Think()
hooks.PlayerPostThink(pl)
assert(positions==0 and angles==0,"parented model was moved manually")
enabled,pl.yaw=true,45
hooks.Think()
assert(not pl.ph_prop.parent and pl.ph_prop.lag)
checkPose(pl,45)

-- An undisguised Prop still follows the eyes. A player who just changed
-- teams must not be included in the rotation pass, even with a stale prop.
local hunter=player(200)
function hunter:Team() return 1 end
hunter.yaw=90
roster={hunter,pl}
pl.yaw=-45
positions,angles=0,0
hooks.Think()
hooks.Think()
checkPose(hunter,0)
checkPose(pl,-45)
if not baseline then assert(angles==1 and positions==0,"unnecessary default pose update") end
print("PASS pose writes, late movement, blocked turns, lock, external drift and respawn")
