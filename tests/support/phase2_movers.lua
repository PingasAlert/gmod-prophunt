-- Requires locked and unlocked rotating doors and a flat brush for the test lift.
local t = PH2
if not t then return end
local id = "PH2_movers"

if CLIENT then
    t.On("door_use", function(d)
        local aim = Angle(d.pitch,d.yaw,0)
        local useAt = CurTime() + 0.25
        local function stop() hook.Remove("CreateMove",id) end
        t.Cleanup(stop)
        hook.Add("CreateMove",id,function(cmd)
            cmd:ClearMovement()
            cmd:ClearButtons()
            cmd:SetViewAngles(aim)
            if useAt and CurTime() >= useAt and cmd:CommandNumber() > 0 then
                cmd:SetButtons(IN_USE)
                useAt = nil
            end
        end)
        t.After(1.45,function()
            stop()
            t.Shot(d.locked and "door_locked" or "door_open")
        end)
    end)

    local ride
    local function stop() hook.Remove("RenderScene",id) end
    t.On("ride_orbit", function(_,pl)
        pl.PHOrbit = Angle(10,0,0)
        t.Cleanup(function() pl.PHOrbit = nil end)
    end)
    t.On("ride_begin", function(d)
        t.Check((LocalPlayer().PHOrbit~=nil)==d.orbit,"expected rider view")
        t.Cleanup(stop)
        ride = {frames=0, travel=0, reverse=0, jump=0, arm=80}
        local initial, last, frame, time
        hook.Add("RenderScene",id,function(origin)
            if frame == FrameNumber() then return end
            frame = FrameNumber()
            local cam = GAMEMODE.PHCamera
            if not cam or cam.owner ~= LocalPlayer() then return end
            initial = initial or origin.z
            ride.arm = math.min(ride.arm,cam.distance)
            if last then
                -- Discount the lift's expected travel since the previous render.
                local dz = (origin.z - last) * d.direction
                local excess = dz - 60*(CurTime()-time)
                ride.reverse = math.max(ride.reverse,-dz)
                ride.jump = math.max(ride.jump,excess)
                ride.travel = (origin.z - initial)*d.direction
            end
            last, time = origin.z, CurTime()
            ride.frames = ride.frames + 1
        end)
        t.After(0.65,function()
            t.Shot((d.orbit and "orbit_" or "") .. (d.direction>0 and "lift_up" or "lift_down"))
        end)
    end)
    t.On("ride_finish",function()
        stop()
        t.Send("ride_result",ride)
    end)
    return
end

include("phase2/phase2_site.lua")

local function findDoor(pl, locked)
    local mins, maxs = pl:GetHull()
    for _,ent in ipairs(ents.FindByClass("prop_door_rotating")) do
        if ent:CreatedByMap() and ent:HasSpawnFlags(2048) == locked
            and (ent:GetInternalVariable("m_eDoorState") or 0) == 0 then
            local center = ent:WorldSpaceCenter()
            for _,side in ipairs({1,-1}) do
                local start = center + side*46*ent:GetForward()
                local filter = {pl,pl.ph_prop}
                local ground = util.TraceLine({start=start,endpos=start-Vector(0,0,72),filter=filter})
                local pos = ground.HitPos + Vector(0,0,1)
                local clear = util.TraceHull({start=pos,endpos=pos,mins=mins,maxs=maxs,filter=filter})
                local view = util.TraceLine({start=pos+pl:GetViewOffset(),endpos=center,filter=filter})
                if ground.Hit and ground.HitNormal.z>0.9 and not clear.Hit and view.Entity == ent then
                    return ent,pos
                end
            end
        end
    end
end

local function useDoor(pl, locked, nextStep)
    local ent, pos = findDoor(pl,locked)
    local name = locked and "locked" or "unlocked"
    t.Check(IsValid(ent),"found " .. name .. " map door")
    local yaw = ent:GetAngles().y
    pl:SetPos(pos)
    pl:SetLocalVelocity(vector_origin)
    pl.last_door_time = nil
    t.Cleanup(function() if IsValid(ent) and not locked then ent:Fire("Close") end end)
    t.After(0.35,function()
        local aim = (ent:WorldSpaceCenter()-pl:EyePos()):Angle()
        pl:SetEyeAngles(aim)
        t.Send("door_use",{locked=locked,pitch=aim.p,yaw=aim.y})
        t.After(1.8,function()
            local travel = math.abs(math.AngleDifference(ent:GetAngles().y,yaw))
            t.Log(string.format("%s map door #%d rotation %.1f",name,ent:MapCreationID(),travel))
            t.Check(pl.last_door_time and (locked and travel<0.5 or not locked and travel>70),name .. " door response to Use")
            nextStep()
        end)
    end)
end

local lift, startZ, direction
local orbit = false
local function ride(pl, dir)
    direction = dir
    startZ = pl:GetPos().z
    t.Check(pl:GetGroundEntity()==lift,"rider grounded on lift")
    t.Send("ride_begin",{direction=dir,orbit=orbit})
    t.After(0.25,function()
        lift:Fire(dir>0 and "Open" or "Close")
        t.After(1.65,function()
            t.Check(pl:GetGroundEntity()==lift and math.abs((pl:GetPos().z-startZ)*dir-72)<1,"lift carried rider")
            t.Send("ride_finish",{})
        end)
    end)
end

t.On("ride_result",function(d,pl)
    t.Log(string.format("lift %d frames %d camera Z %.1f reverse %.2f excess %.2f arm %.2f",
        direction,d.frames,d.travel,d.reverse,d.jump,d.arm))
    t.Check(d.frames>12 and math.abs(d.travel-72)<2 and d.reverse<3 and d.jump<6 and d.arm>78,
        orbit and "smooth orbit rider camera" or "smooth rider camera")
    if direction==1 then return ride(pl,-1) end
    if not orbit then
        orbit = true
        t.Send("ride_orbit")
        return t.After(0.75,function() ride(pl,1) end)
    end
    t.Done()
end)

t.Case("movers",function(pl)
    local pos = t.Site(pl,Vector(-75,-75,-3),Vector(75,75,112),6)
    t.Check(pos,"open lift site")
    local original = pl:GetPos()
    lift = ents.Create("func_movelinear")
    t.Cleanup(function()
        if IsValid(lift) then lift:Remove() end
        if IsValid(pl) then pl:SetPos(original) end
    end)
    -- Use the model of a flat map brush without changing the source entity.
    -- A studio prop on a CBaseToggle cannot draw or predict as a BSP platform.
    local model
    for _,brush in ipairs(ents.FindByClass("func_breakable")) do
        local size = brush:OBBMaxs()-brush:OBBMins()
        if brush:CreatedByMap() and size.x>=80 and size.x<=145 and size.y>=80 and size.y<=145 and size.z<=6 then
            model = brush:GetModel()
            break
        end
    end
    t.Check(model,"flat map brush for test lift")
    lift:SetModel(model)
    lift:SetKeyValue("movedir","-90 0 0")
    lift:SetKeyValue("speed","60")
    lift:SetKeyValue("movedistance","72")
    lift:SetPos(pos)
    lift:Spawn()
    lift:Activate()
    local can = ents.Create("prop_physics")
    can:SetModel("models/props_junk/PopCan01a.mdl")
    can:SetPos(pos+Vector(30,0,32))
    can:Spawn()
    local ok, why = GAMEMODE:TryPropDisguise(pl,can)
    can:Remove()
    t.Check(ok,"pop can disguise " .. tostring(why or ""))
    useDoor(pl,true,function()
        useDoor(pl,false,function()
            pl:SetPos(pos + Vector(0,0,lift:OBBMaxs().z+3))
            pl:SetEyeAngles(Angle(10,0,0))
            pl:SetLocalVelocity(vector_origin)
            t.After(0.85,function() ride(pl,1) end)
        end)
    end)
end)
