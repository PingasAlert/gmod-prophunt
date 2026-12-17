-- Lua 5.4. Exercise the camera against axis-aligned wall and ceiling planes.
local mt={}
local function vec(x,y,z) return setmetatable({x=x,y=y,z=z},mt) end
function mt.__add(a,b) return vec(a.x+b.x,a.y+b.y,a.z+b.z) end
function mt.__mul(a,b) return vec(a.x*b,a.y*b,a.z*b) end
function mt.__unm(a) return a * -1 end
mt.__index={DistToSqr=function(a,b) return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2 end}
local pl={pos=vec(0,0,0),GetPos=function(p) return p.pos end}
local angle={Forward=function() return vec(1,0,0) end}
local wall,ceiling,rate,solid=-200,200,60,false
local function trace(t)
    assert(not t.filter(pl))
    assert(not t.filter({GetClass=function() return "ph_prop" end,GetOwner=function() return pl end}))
    assert(t.filter({GetClass=function() return "prop_physics" end}))
    local a,b=t.start,t.endpos
    local f=1
    if b.z+t.maxs.z>ceiling then f=(ceiling-t.maxs.z-a.z)/(b.z-a.z) end
    if b.x+t.mins.x<wall then f=(a.x+t.mins.x-wall)/(a.x-b.x) end
    return {StartSolid=solid,Fraction=f}
end
local gm={}
local env=setmetatable({GM=gm,Vector=vec,LocalPlayer=function() return pl end,
    FrameTime=function() return 1/rate end,util={TraceHull=trace},
    Lerp=function(t,a,b) return a+(b-a)*t end},{__index=_G})
assert(loadfile("addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_prop_camera.lua","t",env))()
local function view()
    local v=gm:PropCameraView(pl,angle,90)
    assert(v.angles==angle and v.fov==90 and v.znear==1)
    return v.origin
end
assert(view().x==-80 and view().z==84)
wall,ceiling=-30,46
assert(view().x==-26 and view().z==42)
wall,ceiling=-200,200
local recovered=view()
assert(recovered.x < -26 and recovered.x > -80 and recovered.z>42 and recovered.z<84)
pl.pos=vec(0,10,0)
pl.PHHullHeight=6
local shrinking=view()
assert(shrinking.y==10 and shrinking.z<recovered.z and shrinking.z>10)
pl.pos=vec(0,300,0)
assert(view().z==10 and view().x==-80)
solid=true
assert(view().x==0 and view().z==5)
solid=false
local function recovery(fps)
    rate=fps
    wall=-30
    view()
    wall=-200
    for i=1,fps/5 do view() end
end
recovery(30)
local distance=gm.PHCamera.distance
recovery(120)
assert(math.abs(gm.PHCamera.distance-distance)<1e-6)
print("PASS wall, ceiling, size, movement, teleport, solid start and 30/120 FPS recovery")

-- Drive the actual client input hooks, then sample the same camera sweeps.
local hooks, cursor, menu = {}, false, false
env.hook={Add=function(event,_,fn) hooks[event]=fn end}
env.GetConVar=function() return {GetFloat=function() return 0.022 end} end
env.IsValid=function(p) return p==pl end
env.TEAM_PROPS,env.IN_ATTACK2=2,2048
env.vgui={CursorVisible=function() return cursor end}
env.gui={IsGameUIVisible=function() return menu end}
env.Color=function() end
env.Angle=function(p,y,r)
    return {p=p,y=y,r=r,Forward=function(a)
        local c=math.cos(math.rad(a.p))
        return vec(c*math.cos(math.rad(a.y)),c*math.sin(math.rad(a.y)),-math.sin(math.rad(a.p)))
    end}
end
env.math=setmetatable({
    Clamp=function(n,a,b) return math.max(a,math.min(n,b)) end,
    NormalizeAngle=function(n) return (n+180)%360-180 end
},{__index=math})
function pl:Team() return self.team end
function pl:Alive() return not self.dead end
function pl:IsObserver() return self.observer end
pl.team,pl.PHRotationLocked,pl.PHHullHeight=2,true,60
local cmd={aim=env.Angle(0,90,0)}
function cmd:KeyDown(key) assert(key==env.IN_ATTACK2) return self.down end
function cmd:GetViewAngles() return self.aim end
function cmd:CommandNumber() return self.number end
function cmd:SetMouseX(x) self.x=x end
function cmd:SetMouseY(y) self.y=y end
local function press(down,number)
    cmd.down,cmd.number=down,number or 1
    hooks.CreateMove(cmd)
end
assert(loadfile("addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_prop_orbit.lua","t",env))()
assert(not hooks.InputMouseApply(cmd,10,10))
press(true)
local orbit=pl.PHOrbit
assert(orbit and orbit.y==90 and hooks.HUDShouldDraw("CHudCrosshair")==false)
press(false,0)
press(true)
press(false)
assert(pl.PHOrbit==orbit,"holding and releasing must leave orbit active")
assert(hooks.InputMouseApply(cmd,90/0.022,0))
assert(math.abs(orbit.y)<0.001 and cmd.aim.y==90 and cmd.x==0 and cmd.y==0)
gm.PHCamera=nil
wall=-30
local v=gm:PropCameraView(pl,cmd.aim,90)
assert(v.angles==orbit and v.origin.x==-26 and v.origin.z==30,"centered, wall-safe orbit")
hooks.InputMouseApply(cmd,-10000,10000)
assert(orbit.p==89 and math.abs(orbit.y+140)<0.001)
press(true)
assert(not pl.PHOrbit and pl.PHRotationLocked and hooks.HUDShouldDraw("CHudCrosshair")==nil)
assert(gm:PropCameraView(pl,cmd.aim,90).angles==cmd.aim,"restore aim")
press(false)
cursor=true
press(true)
cursor=false
press(true)
assert(not pl.PHOrbit,"a click on a UI panel must not toggle")
press(false)
menu=true
press(true)
assert(not pl.PHOrbit,"game menu click")
menu=false
press(false)
for _,reason in ipairs({"dead","observer","hunter"}) do
    press(true)
    assert(pl.PHOrbit)
    press(false)
    if reason=="hunter" then pl.team=1 else pl[reason]=true end
    press(true)
    assert(not pl.PHOrbit and not hooks.InputMouseApply(cmd,10,10))
    pl.team,pl.dead,pl.observer=2,false,false
    press(false)
end
print("PASS orbit toggle, held button, pitch, yaw, clearance, aim, lock, cursor, death and team changes")
