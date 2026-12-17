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
