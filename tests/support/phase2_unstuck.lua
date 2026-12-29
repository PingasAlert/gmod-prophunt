-- Exercise the chat command, including the normal timed check and private replies.
local t = PH2
if not t then return end
local key = "PH2_recovery"

if CLIENT then
    local public, origin = false
    hook.Add("OnPlayerChat", key, function(pl, text)
        if pl == LocalPlayer() and text == "!unstuck" then public = true end
    end)
    hook.Add("RenderScene", key, function(view) origin = view end)
    t.Cleanup(function()
        hook.Remove("OnPlayerChat", key)
        hook.Remove("RenderScene", key)
    end)
    local baseline
    t.On("recovery_check", function(data, pl)
        t.After(0.45, function()
            local cam = GAMEMODE.PHCamera
            t.Check(origin and cam and cam.owner == pl and pl:Alive(), "live third person view")
            local expected = Vector(data.x, data.y, data.z)
            t.Check(cam.feet:Distance(expected) < 1 and pl:GetPos():Distance(expected) < 1,
                "camera follows authoritative feet")
            local offset = origin - expected
            t.Log(string.format("camera offset %s distance %.2f", tostring(offset), cam.distance))
            local sight = util.TraceLine({
                start=expected + Vector(0,0,5), endpos=origin, mask=MASK_SOLID,
                filter=function(ent)
                    return ent ~= pl and not (ent:GetClass() == "ph_prop" and ent:GetOwner() == pl)
                end
            })
            t.Check(cam.distance > 78 and not sight.Hit, "clear view of disguise " .. tostring(sight.Entity))
            if data.before then
                baseline = offset
                t.Send("recovery_ready")
            else
                t.Check(not public, "command suppressed from public chat")
                t.Check(baseline:Distance(offset) < 1, "camera returned to the same relative position")
                t.Shot("recovery")
                t.After(0.2,function() t.Send("recovery_done") end)
            end
        end)
    end)
    return
end

include("phase2/phase2_site.lua")
local block
local function frozen(model, position)
    local ent = ents.Create("prop_physics")
    t.Cleanup(function() if IsValid(ent) then ent:Remove() end end)
    ent:SetModel(model)
    ent:SetPos(position)
    ent:Spawn()
    ent:GetPhysicsObject():EnableMotion(false)
    return ent
end

local function view(pl, before)
    local pos = pl:GetPos()
    t.Send("recovery_check", {x=pos.x,y=pos.y,z=pos.z,before=before})
end

t.Case("unstuck", function(pl)
    local pos = t.Site(pl, Vector(-92,-30,0), Vector(75,30,82))
    t.Check(pos, "clear floor for recovery")
    local original = pl:GetPos()
    t.Cleanup(function() if IsValid(pl) then pl:SetPos(original) end end)
    pl:SetPos(pos)
    pl:SetEyeAngles(Angle(8,0,0))
    pl:SetLocalVelocity(vector_origin)
    local drum = frozen("models/props_c17/oildrum001.mdl", pos+Vector(45,0,28))
    local ok, why = GAMEMODE:TryPropDisguise(pl,drum)
    drum:Remove()
    t.Check(ok, "barrel disguise " .. tostring(why or ""))
    t.After(0.8,function() view(pl,true) end)
end)

t.On("recovery_ready", function(_,pl)
    local before, hp = pl:GetPos(), pl:Health()
    local low, high = pl:GetHull()
    local function embedded()
        local at = pl:GetPos()
        return util.TraceHull({start=at,endpos=at,mins=low,maxs=high,
            filter={pl,pl.ph_prop}, mask=MASK_PLAYERSOLID,
            collisiongroup=COLLISION_GROUP_PLAYER_MOVEMENT}).StartSolid
    end
    local meta, replies = FindMetaTable("Player"), {}
    local original = meta.ChatPrint
    function meta:ChatPrint(text)
        if text == "Checking for a safe spot..." or text == "You're unstuck." then
            table.insert(replies,{recipient=self,text=text})
        end
        return original(self,text)
    end
    t.Cleanup(function() meta.ChatPrint = original end)
    block = frozen("models/hunter/blocks/cube1x1x1.mdl",before+Vector(50,0,25))
    block:SetPos(before+Vector(high.x-block:OBBMins().x-7,0,25))
    t.After(0.1,function()
        t.Check(embedded(), "partial obstruction confirmed")
        pl:Say("!unstuck")
        t.After(1.3,function()
            local dist = before:Distance(pl:GetPos())
            t.Log(string.format("moved %.2f units, %d chat replies",dist,#replies))
            for i,reply in ipairs(replies) do
                t.Log(reply.text)
                t.Check(reply.recipient == pl, "private reply " .. i)
            end
            t.Check(#replies==2 and replies[1].text=="Checking for a safe spot..."
                and replies[2].text=="You're unstuck.", "both status messages")
            t.Check(dist>0 and dist<=48 and not embedded() and pl.PHNextRecovery>CurTime(),
                "safe recovery and cooldown")
            t.Check(pl:Health()==hp and IsValid(pl.ph_prop), "unchanged health and live disguise")
            view(pl,false)
        end)
    end)
end)
t.On("recovery_done", function() t.Done() end)
