-- Lua 5.4. Compare the camera sweeps against a flight of solid steps in the X/Z plane.
-- A riser is solid to the right of its face and below its tread.
local mt={}
local function vec(x,y,z) return setmetatable({x=x,y=y,z=z},mt) end
function mt.__add(a,b) return vec(a.x+b.x,a.y+b.y,a.z+b.z) end
function mt.__mul(a,b) return vec(a.x*b,a.y*b,a.z*b) end
function mt.__unm(a) return a * -1 end
mt.__index={DistToSqr=function(a,b) return (a.x-b.x)^2+(a.z-b.z)^2 end}
local pl={PHHullHeight=7.5}
function pl:GetPos() return self.pos end
function pl:GetHull() return vec(-2,-2.25,0),vec(2,2.25,7.5) end
function pl:GetStepSize() return 18 end
function pl:IsOnGround() return not self.airborne end
function pl:GetVelocity() return vec(0,0,0) end
local rise,run,rate=8,20,60
local function trace(t)
    local a,b=t.start,t.endpos
    local dx,dz=b.x-a.x,b.z-a.z
    local first=1
    for i=0,16 do
        local left,top=(i==0 and -200 or i*run)-t.maxs.x,i*rise+t.maxs.z
        if a.x>=left and a.z<=top then return {StartSolid=true} end
        if dx>0 and a.x<left then
            local f=(left-a.x)/dx
            if f<first and a.z+f*dz<=top then first=f end
        end
        if dz<0 and a.z>top then
            local f=(top-a.z)/dz
            if f<first and a.x+f*dx>=left then first=f end
        end
    end
    return {Fraction=first}
end
local gm={}
local env=setmetatable({GM=gm,FrameTime=function() return 1/rate end,Vector=vec,
    util={TraceHull=trace},Lerp=function(t,a,b) return a+(b-a)*t end},{__index=_G})
assert(loadfile("addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_prop_camera.lua","t",env))()
local function replay(dir,pitch,orbit,speed,mode)
    gm.PHCamera=nil
    local rad=math.rad(pitch)
    local angle={Forward=function() return vec(dir*math.cos(rad),0,-math.sin(rad)) end}
    pl.PHOrbit=orbit and angle or nil
    local prev,prevZ
    local out,bob=0,0
    for tick=0,math.floor(16*run*rate/speed) do
        local x=(dir==1 and 0 or 16*run)+dir*tick*speed/rate
        local floor=math.floor((x+2)/run)*rise+0.03125
        -- Simulate a client sampling the vertical change over several frames.
        if mode=="split" then
            local progress=math.min((x+2)/run,16)
            floor=progress*rise+0.03125
        end
        pl.airborne=mode=="gap" and tick%5==0
        pl.pos=vec(x,0,floor)
        local v=gm:PropCameraView(pl,angle,90)
        local distance=gm.PHCamera.distance
        if tick>math.floor(5*run*rate/speed) then
            assert(distance>0,"camera collapsed to the pivot")
            out=out+math.max(0,distance-prev)
            bob=math.max(bob,math.abs(v.origin.z-prevZ))
        end
        prev,prevZ=distance,v.origin.z
    end
    -- Keep walking onto the landing, looking level so the floor is clear.
    pl.airborne=false
    local level={Forward=function() return vec(dir,0,0) end}
    pl.PHOrbit=orbit and level or nil
    for tick=1,math.ceil((120/speed+1)*rate) do
        pl.pos=vec(pl.pos.x+dir*speed/rate,0,pl.pos.z)
        gm:PropCameraView(pl,level,90)
    end
    assert(gm.PHCamera.distance>79.9,"zoom stuck after reaching a clear landing")
    return out,bob
end

-- Once on a flight, retract for obstacles without repeatedly extending
-- between treads. Stationary recovery and jumping are in camera.lua.
local cases=0
for _,mode in ipairs({"full","gap","split","slow"}) do
    for _,orbit in ipairs({false,true}) do
        for _,dir in ipairs({1,-1}) do
            for _,pitch in ipairs({-10,0,8,16,25,35}) do
                local outward,bob=replay(dir,pitch,orbit,mode=="slow" and 60 or 220,mode)
                local id=string.format("%s orbit=%s direction=%d pitch=%d",mode,tostring(orbit),dir,pitch)
                assert(outward<0.01, id.." zoomed out by "..outward)
                assert(bob<=rise, id.." moved vertically by "..bob)
                cases=cases+1
            end
        end
    end
end
print("PASS "..cases.." soda-can stair runs with slow travel, partial steps and ground-contact gaps")
