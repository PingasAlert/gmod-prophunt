-- Dedicated test runner only. Supply actual flights in PH2.Stairs, from low
-- to high along +X. Each run uses normal client input and predicted rendering.
local t = PH2
if not t then return end

local function label(r)
    return string.format("flight %d %s %s %s", r.flight, r.orbit and "orbit" or "third-person",
        r.run and "run" or "slow", r.dir == 1 and "up" or "down")
end

if SERVER then
    local queue, current, failed
    local function advance(pl)
        current = table.remove(queue, 1)
        if not current then
            if #failed > 0 then return t.Fail("Unsteady view: " .. table.concat(failed, ", ")) end
            return t.Done()
        end
        local r = current
        local a = t.Stairs[r.flight]
        r.start = r.dir == 1 and a.low or a.high
        r.finish = r.dir == 1 and a.high or a.low
        r.target = r.dir == 1 and a.top or a.bottom
        local z = r.dir == 1 and a.bottom or a.top
        pl:SetPos(Vector(r.start - r.dir * 42, a.y, z + 1))
        pl:SetLocalVelocity(vector_origin)
        pl:SetEyeAngles(Angle(16, r.dir == 1 and 0 or 180, 0))
        t.After(0.3, function()
            t.Log(label(r) .. " starting at " .. tostring(pl:GetPos()))
            t.Send("stairs_drive", r)
        end)
    end

    t.On("stairs_landed", function(m, pl)
        local r = current
        local pos = pl:GetPos()
        t.Log(string.format("%s at %s frames %d span %.1f speed %.1f min arm %.2f extension %.2f reverse Z %.2f (total %.2f)",
            label(r), tostring(pos), m.frames, m.span, m.speed, m.minimum, m.zoom, m.reverse, m.backtrack))
        t.Check(math.abs(pos.z - r.target) < 3 and (pos.x - r.finish) * r.dir > 0
            and math.abs(pos.y - t.Stairs[r.flight].y) < 5, label(r) .. " landed")
        t.Check(m.correct and m.span > math.abs(r.finish - r.start) * 0.65, label(r) .. " captured small Prop view")
        t.Check(m.frames >= 8 and m.speed > (r.run and 110 or 35)
            and (r.run or m.speed < 100), label(r) .. " traversal speed")
        if m.minimum <= 0 or m.zoom >= 1 or m.backtrack >= 1 then
            table.insert(failed, label(r))
            t.Log("Unsteady view on " .. label(r))
        end
        if m.collapse then t.Log(m.collapse) end
        advance(pl)
    end)

    t.Case("stairs", function(pl)
        t.Check(t.Stairs and #t.Stairs > 0, "supply stair coordinates")
        local can = ents.Create("prop_physics")
        can:SetModel("models/props_junk/PopCan01a.mdl")
        can:SetPos(pl:GetPos() + Vector(0, 24, 12))
        can:Spawn()
        can:GetPhysicsObject():EnableMotion(false)
        local ok, why = GAMEMODE:TryPropDisguise(pl, can)
        can:Remove()
        t.Check(ok, "pop can disguise " .. tostring(why or ""))
        queue, failed = {}, {}
        for i = #t.Stairs, 1, -1 do
            for _, orbit in ipairs({false, true}) do
                for _, run in ipairs({false, true}) do
                    for _, dir in ipairs({1, -1}) do
                        table.insert(queue, {flight=i, orbit=orbit, run=run, dir=dir})
                    end
                end
            end
        end
        advance(pl)
    end)
    return
end

local id = "PH2_staircase"
local function cleanup()
    hook.Remove("CreateMove", id)
    hook.Remove("RenderScene", id)
    if IsValid(LocalPlayer()) then LocalPlayer().PHOrbit = nil end
end
t.Cleanup(cleanup)

t.On("stairs_drive", function(r)
    local pl = LocalPlayer()
    local aim = Angle(16, r.dir == 1 and 0 or 180, 0)
    local m = {frames=0, speed=0, minimum=80, zoom=0, reverse=0, backtrack=0, correct=true, span=0}
    local start = CurTime() + 0.3
    local timeout = start + math.abs(r.finish - r.start) / 60 + 4
    local stop, frame, firstX, lastZ, lastArm, shot
    hook.Add("CreateMove", id, function(cmd)
        cmd:ClearMovement()
        cmd:ClearButtons()
        cmd:SetViewAngles(aim)
        pl.PHOrbit = r.orbit and Angle(aim.p, aim.y, 0) or nil
        if CurTime() >= start and not stop then
            cmd:SetButtons(r.run and bit.bor(IN_FORWARD, IN_SPEED) or IN_FORWARD)
            cmd:SetForwardMove(r.run and 450 or 65)
        end
    end)
    hook.Add("RenderScene", id, function(origin)
        if frame == FrameNumber() or CurTime() < start then return end
        frame = FrameNumber()
        local cam = GAMEMODE.PHCamera
        if CurTime() > timeout then
            cleanup()
            return t.Fail(label(r) .. " stalled at " .. tostring(pl:GetPos()))
        end
        if not cam or cam.owner ~= pl then return end
        local remaining = (r.finish - cam.feet.x) * r.dir
        local progress = (cam.feet.x - r.start) * r.dir
        -- A single collapse, even at the first or last step, can pin the
        -- view against the player for an entire flight.
        m.minimum = math.min(m.minimum, cam.distance)
        if cam.distance == 0 and not m.collapse then
            m.collapse = string.format("Arm collapsed at %s offset %.2f height %.2f",
                tostring(cam.feet), cam.offset, cam.height)
        end
        -- Exclude approach and recovery. Count *all* outward zoom between
        -- risers so even small repeated oscillations fail the test.
        if progress > 10 and remaining > 10 then
            firstX = firstX or cam.feet.x
            m.span = (cam.feet.x - firstX) * r.dir
            m.correct = m.correct and (pl.PHHullHeight or 80) < 12 and (pl.PHOrbit ~= nil) == r.orbit
            m.frames = m.frames + 1
            m.speed = math.max(m.speed, pl:GetVelocity():Length2D())
            if lastArm then
                m.zoom = m.zoom + math.max(0, cam.distance - lastArm)
                local reverse = math.max(0, (lastZ - origin.z) * r.dir)
                m.reverse = math.max(m.reverse, reverse)
                m.backtrack = m.backtrack + reverse
            end
            lastZ, lastArm = origin.z, cam.distance
            if not shot and not r.run and progress > remaining then
                shot = true
                t.Shot("stairs_" .. label(r):gsub(" ", "_"))
            end
        end
        if remaining < -18 and not stop then stop = CurTime() end
        if stop and CurTime() - stop > 0.35 and pl:IsOnGround() then
            cleanup()
            t.Send("stairs_landed", m)
        end
    end)
end)
