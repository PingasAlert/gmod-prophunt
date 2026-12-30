-- Lua 5.4. Run the server callbacks on a fixed clock. The dedicated test covers real physics.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_unstuck.lua"
local mt = {}
local function vec(x,y,z)
    if type(x)=="table" then return vec(x.x,x.y,x.z) end
    return setmetatable({x=x,y=y,z=z},mt)
end
function mt.__eq(a,b) return a.x==b.x and a.y==b.y and a.z==b.z end
function mt.__add(a,b) return vec(a.x+b.x,a.y+b.y,a.z+b.z) end
function mt.__sub(a,b) return vec(a.x-b.x,a.y-b.y,a.z-b.z) end
function mt.__mul(a,n) return vec(a.x*n,a.y*n,a.z*n) end
mt.__index={DistToSqr=function(a,b) return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2 end}
function string.Trim(s) return s:match("^%s*(.-)%s*$") end

local hooks, commands, messages = {}, {}, {}
local tick, now, start = nil, 100, 100
local stuck, sealed, traces, moves = true, false, 0, 0
local ceiling
local gm = {PHRoundGeneration=1}
dofile("tests/support/notices.lua")(gm)
function gm:FeatureEnabled(key) assert(key=="unstuck") return not self.disabled end
local pl = {team=2,pos=vec(0,0,0),ph_prop={}}
function pl:Alive() return not self.dead end
function pl:IsObserver() return self.observer end
function pl:IsFrozen() return self.frozen end
function pl:InVehicle() return self.vehicle end
function pl:GetMoveType() return self.move or 2 end
function pl:GetParent() return self.parent end
function pl:Team() return self.team end
function pl:GetPos() return self.pos end
function pl:Crouching() return false end
function pl:GetHull() return vec(-16,-16,0),vec(16,16,72) end
function pl:SetPos(pos) moves=moves+1 self.pos=pos end
function pl:SetLocalVelocity(v) assert(v==vec(0,0,0)) end
function pl:ChatPrint(msg) messages[#messages+1]=msg end
function pl.ph_prop:GetParent() end
function pl.ph_prop:SetPos(pos) self.pos=pos end
function gm:InRound() return not self.ended end
function gm:HasLiveDisguise(p) return p.ph_prop~=nil end

-- A stationary obstruction with either a clear floor next to it or no exit.
local function trace(t)
    traces=traces+1
    if ceiling then
        if t.start.z + (t.maxs and t.maxs.z or 0) > ceiling then return {StartSolid=true} end
        if t.endpos.z<=0 and t.start.z>0 then
            return {Hit=true,HitNormal=vec(0,0,1),HitPos=vec(t.start.x,t.start.y,0)}
        end
        return {Fraction=1}
    end
    if t.start==t.endpos then return {StartSolid=stuck and t.start==pl.pos} end
    if sealed then return {AllSolid=true} end
    if t.endpos.z<t.start.z then
        return {Hit=true,HitNormal=vec(0,0,1),HitPos=vec(t.endpos.x,t.endpos.y,0)}
    end
    return {Fraction=1}
end
local env = setmetatable({
    GM=gm, GAMEMODE=gm, TEAM_PROPS=2, TEAM_HUNTERS=1, HUNTER_BLINDLOCK_TIME=10, MOVETYPE_WALK=2,
    CurTime=function() return now end, GetGlobalFloat=function() return start end,
    Vector=vec, vector_origin=vec(0,0,0), IsValid=function(v) return v~=nil end,
    math=setmetatable({Round=function(n) return math.floor(n*1e6+0.5)/1e6 end},{__index=math}),
    util={TraceHull=trace,TraceLine=trace,IsInWorld=function() return true end},
    player={Iterator=function() return ipairs({pl}) end},
    hook={Add=function(event,_,fn) hooks[event]=fn end},
    concommand={Add=function(name,fn) commands[name]=fn end},
    timer={
        Exists=function(name) return name=="RoundEndTimer" and not gm.waiting end,
        Create=function(_,delay,reps,fn) assert(delay==0.25 and reps==0) tick=fn end
    }
},{__index=_G})
assert(loadfile(path,"t",env))()
local function advance(seconds)
    for _=1,seconds*4 do now=now+0.25 tick() end
end

for field,value in pairs({dead=true,observer=true,frozen=true,vehicle=true,parent={},move=8,team=3}) do
    local old=pl[field]
    pl[field]=value
    tick()
    pl[field]=old
end
local prop=pl.ph_prop
pl.ph_prop=nil tick()
pl.team=1 tick()
gm.waiting=true start=now-10 tick()
gm.waiting=false gm.ended=true tick()
assert(traces==0,"ineligible players must not trigger recovery probes")
gm.ended=false tick()
assert(traces==1,"Hunter is eligible at release")
pl.team=2 pl.ph_prop=prop hooks.OnPlayerChangedTeam(pl)
assert(not pl.PHStuck,"team change clears pending recovery")

stuck=false advance(3)
assert(moves==0 and #messages==0,"hiding in clear space")
stuck=true tick() advance(0.25)
stuck=false advance(2)
assert(moves==0,"temporary overlap must clear")
assert(hooks.PlayerSay(pl,"!unstuck now")==nil and #messages==0)
stuck=true
assert(hooks.PlayerSay(pl,"  !UnStuCK ")=="")
commands.ph_unstuck(pl)
advance(0.25)
assert(#messages==1 and moves==0,"chat and console share a throttle")
advance(0.25)
assert(moves==1 and #messages==2 and prop.pos==pl.pos,"manual recovery at 0.5s")
local before=traces
advance(0.5) commands.ph_unstuck(pl) advance(9.25)
assert(#messages==3 and moves==1 and traces==before,"ten-second recovery cooldown")
advance(0.25) advance(1.75)
assert(moves==1,"auto waits for two full seconds of obstruction")
advance(0.25)
assert(moves==2,"automatic recovery after cooldown")

hooks.PostPlayerDeath(pl)
sealed=true commands.ph_unstuck(pl)
before=#messages
advance(0.5)
assert(moves==2 and #messages==before+1,"report failed manual recovery")
advance(2.25)
assert(moves==2 and #messages==before+1,"no automatic failure spam")
sealed=false commands.ph_unstuck(pl)
hooks.PlayerSpawn(pl)
commands.ph_unstuck(pl)
assert(#messages==before+3,"spawn clears command throttle")
advance(0.25)
gm.PHRoundGeneration=2 advance(0.25)
prop.PHShape={offset=vec(1,0,0)} advance(2)
pl.pos=pl.pos+vec(4,0,0) advance(2)
assert(moves==2,"round, disguise and movement invalidate old requests")
advance(0.25)
assert(moves==3 and prop.pos==pl.pos-prop.PHShape.offset,"recovery after settling")
hooks.PlayerSpawn(pl)
commands.ph_unstuck(pl)
assert(pl.PHStuck and pl.PHStuck.requested)
hooks.PHFeatureChanged("sprays",false)
assert(pl.PHStuck)
gm.disabled=true
hooks.PHFeatureChanged("unstuck",false)
assert(not pl.PHStuck,"disabling cancels pending recovery immediately")
before=traces
advance(3)
assert(hooks.PlayerSay(pl,"!unstuck")=="")
assert(messages[#messages]:find("disabled"))
advance(1)
commands.ph_unstuck(pl)
assert(messages[#messages]:find("disabled") and not gm:CheckUnstuck(pl,true))
assert(moves==3 and traces==before and not pl.PHStuck,"no manual or automatic probes while off")
gm.disabled=false
hooks.PHFeatureChanged("unstuck",true)
advance(2)
assert(moves==3 and pl.PHStuck and not pl.PHStuck.requested,"new obstruction must settle from scratch")
advance(0.25)
assert(moves==4)

-- A released Hunter's upper body is inside the ceiling. Every full-height
-- horizontal sweep starts solid. Only the floor directly below can be safe.
pl.team=1 pl.ph_prop=nil
local function ceilingRequest(feet, roof)
    hooks.PlayerSpawn(pl)
    ceiling=roof
    pl.pos=vec(8,16,feet)
    assert(hooks.PlayerSay(pl,"!unstuck")=="" and pl.PHStuck.requested)
    advance(0.5)
    assert(not pl.PHStuck)
end
ceilingRequest(64,120)
assert(pl.pos==vec(8,16,0.1) and pl.PHNextRecovery,"ceiling clip should recover directly below")
ceilingRequest(24,66)
assert(pl.pos.z==24 and not pl.PHNextRecovery,"the full player must fit on the floor")
ceilingRequest(64,90)
assert(pl.pos.z==64 and not pl.PHNextRecovery,"never cross a solid containing the body center")
ceilingRequest(160,220)
assert(pl.pos.z==160 and not pl.PHNextRecovery,"no recovery over a deep drop")
ceiling=nil pl.team=2 pl.ph_prop=prop

-- One second of checks with both teams. Shared state should scale with
-- timer passes while hull probes must still scale with eligible players.
local roster, reads = {}, 0
for i=1,32 do
    roster[i]=setmetatable({team=1+i%2},{__index=pl})
end
hooks.PlayerSpawn(pl)
env.player.Iterator=function() return ipairs(roster) end
for _,pair in ipairs({{gm,"FeatureEnabled"},{gm,"InRound"},{env.timer,"Exists"},
    {env,"CurTime"},{env,"GetGlobalFloat"}}) do
    local t,key=table.unpack(pair)
    local original=t[key]
    t[key]=function(...) reads=reads+1 return original(...) end
end
stuck=false
before=traces
advance(1)
print(("32 players x 4 passes: %d shared checks, %d probes"):format(reads,traces-before))
assert(reads==5*4 and traces-before==32*4)
start=now
stuck=true
tick()
assert(traces-before==32*4+16 and roster[1].PHStuck and not roster[2].PHStuck,"Hunters wait until release")
gm.waiting=true
tick()
assert(not roster[1].PHStuck and traces-before==32*4+16,"clear pending requests between rounds")
print("PASS unstuck eligibility, chat, timer, cooldown, failed exits and lifecycle resets")
