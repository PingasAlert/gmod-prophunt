-- Lua 5.4. Exercise the camera against axis-aligned wall and ceiling planes.
local mt={}
local function vec(x,y,z) return setmetatable({x=x,y=y,z=z},mt) end
function mt.__add(a,b) return vec(a.x+b.x,a.y+b.y,a.z+b.z) end
function mt.__mul(a,b) return vec(a.x*b,a.y*b,a.z*b) end
function mt.__unm(a) return a * -1 end
mt.__index={DistToSqr=function(a,b) return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2 end}
local pl={pos=vec(0,0,0),GetPos=function(p) return p.pos end}
function pl:GetHull()
    local size=self.halfWidth or 16
    return vec(-size,-size,0),vec(size,size,self.PHHullHeight or 72)
end
function pl:GetStepSize() return 18 end
function pl:IsOnGround() return not self.airborne end
function pl:GetVelocity() return vec(0,0,self.airborne and 200 or 0) end
local angle={Forward=function() return vec(1,0,0) end}
local wall,ceiling,rate,solid=-200,200,60,false
local function trace(t)
    if pl.halfWidth then
        assert(t.maxs.x < pl.halfWidth and t.mins.y > -pl.halfWidth,"probe must fit a can")
    end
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

-- A soda can climbs eight-unit steps, then walks down the same flight.
pl.halfWidth,pl.PHHullHeight=2,7.5
wall=-200
for _,fps in ipairs({30,60,120}) do
    rate=fps
    for _,orbiting in ipairs({false,true}) do
        pl.PHOrbit=orbiting and angle or nil
        for _,dir in ipairs({1,-1}) do
            gm.PHCamera=nil
            pl.pos=vec(0,0,0)
            local last=view()
            for frame=1,fps do
                local z=dir*8*math.ceil(frame*10/fps)
                pl.pos=vec(0,frame*200/fps,z)
                local pos=view()
                assert(pos.y==pl.pos.y and pos.x==-80,"no horizontal lag")
                local change=(pos.z-last.z)*dir
                assert(change>=0 and change<160/fps,"smooth stair travel in both directions")
                last=pos
            end
            for i=1,fps/2 do view() end
            assert(math.abs(view().z-pl.pos.z-(orbiting and 5 or 11.5))<0.01,"settle after stairs")
        end
    end
end
pl.PHOrbit=nil
gm.PHCamera=nil
rate=60
pl.pos=vec(0,0,0)
wall=-25
local close=view()
pl.pos=vec(0,4,-8)
wall=-41
assert(view().x==close.x,"don't extend into the next riser")
wall=-200
for i=1,6 do assert(view().x==close.x,"don't zoom out between risers") end
for i=1,12 do view() end
assert(view().x<close.x,"resume extension once clear")
gm.PHCamera=nil
local start=view()
pl.airborne=true
pl.pos=vec(0,4,2)
assert(view().z==start.z+10,"jump starts immediately")
pl.airborne,pl.halfWidth=false,nil
pl.pos=vec(0,4,-42)
assert(view().z==start.z-34,"a large drop is not a stair")
pl.pos=vec(0,0,0)
print("PASS soda-can steps at 30/60/120 FPS, orbit, close obstacles, jump and drop")

-- A descending brush can render several units above the predicted rider.
do
    local original = env.util.TraceHull
    local floor = 8
    local lift = {GetMoveType=function() return 7 end,
        WorldSpaceAABB=function() return vec(-64,-64,floor-4),vec(64,64,floor) end}
    env.MOVETYPE_PUSH,env.IsValid=7,function(ent) return ent~=nil end
    function pl:GetGroundEntity() if not self.airborne then return lift end end
    env.util.TraceHull=function(t)
        if t.start.z+t.mins.z < floor then return {StartSolid=true,AllSolid=true,Entity=lift} end
        return original(t)
    end
    gm.PHCamera,pl.halfWidth,pl.PHHullHeight=nil,2,7.5
    local riding=view()
    assert(riding.x==-80 and riding.z==11.5,"deck collapsed can camera")
    gm.PHCamera,pl.PHOrbit=nil,angle
    local orbit=view()
    assert(orbit.x==-80 and orbit.z>floor+1.75,"deck collapsed orbit camera")
    gm.PHCamera,pl.PHOrbit=nil,nil
    wall,ceiling=-30,12
    local tight=view()
    assert(tight.x>=-28.25 and tight.z<=10.25,"platform bypassed wall or ceiling")
    wall,ceiling=-200,200
    floor,gm.PHCamera=60,nil
    assert(view().x==0,"camera skipped a tall obstruction")
    env.util.TraceHull,pl.halfWidth,gm.PHCamera=original,nil,nil
    print("PASS predicted lift overlap, wall and ceiling clearance")
end

-- A small mismatch between the predicted feet and the landing can put
-- the bottom of the upward probe in the floor for one frame.
do
    local original = env.util.TraceHull
    local floor = 0
    env.util.TraceHull=function(t)
        if t.start.z+t.mins.z < floor then return {StartSolid=true,AllSolid=true} end
        return original(t)
    end
    pl.PHHullHeight=97
    for _,orbit in ipairs({false,true}) do
        for _,fps in ipairs({30,60,120}) do
            gm.PHCamera=nil
            rate=fps
            pl.PHOrbit=orbit and angle or nil
            pl.pos=vec(0,0,8)
            floor=8
            local before=view()
            floor=0
            pl.pos=vec(0,2,-2)
            local landing=view()
            local target=orbit and 48.5 or 101
            assert(landing.z>=target and landing.z<=before.z,"landing dropped to feet")
            assert(landing.x==-80,"landing collapsed camera distance")
            pl.pos=vec(0,4,0)
            for _=1,fps do
                local nextView=view()
                assert(nextView.z<=landing.z+0.001,"last-step rebound")
                landing=nextView
            end
            assert(math.abs(landing.z-target)<0.01,"landing did not settle")
            ceiling=40
            pl.pos=vec(0,5,-2)
            assert(view().z<=36.01,"landing probe skipped ceiling")
            ceiling=200
        end
    end
    pl.PHOrbit,pl.pos=nil,vec(0,0,0)
    env.util.TraceHull=original
    print("PASS vending machine last step, normal and orbit at 30/60/120 FPS, low ceiling")
end

-- Drive the actual client input hooks, then sample the same camera sweeps.
local hooks, cursor, menu = {}, false, false
local orbitEnabled = true
function gm:FeatureEnabled(key) assert(key=="orbit") return orbitEnabled end
env.GAMEMODE=gm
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
press(true)
assert(pl.PHOrbit)
hooks.PHFeatureChanged("sprays",false)
assert(pl.PHOrbit)
orbitEnabled=false
hooks.PHFeatureChanged("orbit",false)
assert(not pl.PHOrbit and pl.PHRotationLocked and gm:PropCameraView(pl,cmd.aim,90).angles==cmd.aim)
assert(not hooks.InputMouseApply(cmd,10,10) and hooks.HUDShouldDraw("CHudCrosshair")==nil)
press(false)
press(true)
assert(not pl.PHOrbit,"disabled orbit cannot be toggled")
orbitEnabled=true
hooks.PHFeatureChanged("orbit",true)
press(true)
assert(not pl.PHOrbit,"held attack must not toggle on re-enable")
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
