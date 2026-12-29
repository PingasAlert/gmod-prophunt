-- Client effects at the elimination site. No physics entities.
local palette = {
    Color(255, 80, 88), Color(255, 219, 50), Color(92, 242, 132),
    Color(65, 195, 255), Color(215, 102, 255)
}
local rand = math.Rand
local up = Vector(0, 0, 1)

local function tint(p, index)
    local c = palette[(index-1) % #palette+1]
    p:SetColor(c.r, c.g, c.b)
end

local function motion(p, velocity, gravity, startSize, endSize, duration)
    p:SetVelocity(velocity)
    p:SetGravity(gravity)
    p:SetStartSize(startSize)
    p:SetEndSize(endSize)
    p:SetDieTime(duration)
end

-- Project silhouettes into a vertical plane once at the death site. They
-- remain in world space when the viewer turns or changes spectator targets.
local function across(eye, origin)
    local x, y = eye.y - origin.y, origin.x - eye.x
    if x*x + y*y < 1 then return Vector(1, 0, 0) end
    return Vector(x, y, 0):GetNormalized()
end

local function starPoint(i, side)
    local angle = i * math.pi / 5
    local radius = i % 2 == 0 and 20 or 9
    return side * (math.sin(angle)*radius) + up * (math.cos(angle)*radius)
end

-- Slow the arcs as well as the fade. With the original gravity the
-- longer-lived particles would spend most of their time below the floor.
local effects = {
    [11] = {material="particles/balloon_bit", count=25, setup=function(p, i, dir, drift)
        tint(p, i)
        p:SetVelocity(drift + dir * rand(12, 30) + Vector(0, 0, rand(73, 92)))
        p:SetGravity(Vector(0, 0, -60))
        p:SetAngles(AngleRand())
        p:SetAngleVelocity(Angle(rand(-180, 180), rand(-180, 180), rand(-180, 180)))
        p:SetStartSize(rand(2, 3.5))
        p:SetEndSize(1.75)
        p:SetDieTime(rand(2.25, 2.75))
    end},
    [12] = {material="effects/spark", count=18, setup=function(p, _, dir, drift)
        p:SetColor(255, math.random(145, 230), 64)
        p:SetVelocity(drift + dir * rand(27, 60) + Vector(0, 0, rand(72, 110)))
        p:SetGravity(Vector(0, 0, -88))
        p:SetStartLength(rand(5, 11))
        p:SetEndLength(3)
        p:SetStartSize(1.6)
        p:SetEndSize(0.7)
        p:SetDieTime(rand(1.5, 1.9))
    end},
    [13] = {material="effects/bubble", count=14, setup=function(p, _, dir, drift)
        p:SetColor(154, 225, 255)
        p:SetVelocity(drift + dir * rand(7, 16) + Vector(0, 0, rand(8, 20)))
        p:SetGravity(Vector(0, 0, 8))
        p:SetStartSize(1.5)
        p:SetEndSize(rand(3, 6))
        p:SetDieTime(rand(2, 2.5))
    end},
    -- Snow Day
    [200] = {material="particle/snow", count=24,
        offset=function(_, dir) return dir * rand(6, 34) + up * rand(40, 72) end,
        setup=function(p, _, dir, drift)
            p:SetColor(195, 224, 255)
            motion(p, drift + dir * 5 + Vector(12, 0, -9), up * -7, rand(2, 4), 1, rand(2, 2.5))
        end},
    -- Fireflies
    [201] = {material="particle/particle_glow_04_additive", count=18,
        offset=function(_, dir) return dir * rand(3, 26) + up * rand(0, 24) end,
        setup=function(p, _, dir, drift)
            p:SetColor(rand(120, 230), 255, 60)
            local breeze = Vector(-dir.y, dir.x, 0) * rand(-20, 20)
            motion(p, drift + dir * 8 + up * rand(12, 21), breeze, rand(3, 6), 1, rand(2, 2.75))
        end},
    -- Fountain
    [202] = {material="particle/particle_glow_04", count=20, setup=function(p, i, dir, drift)
        local high = i % 2 == 0
        p:SetColor(44, high and 218 or 149, 255)
        p:SetStartLength(14)
        p:SetEndLength(5)
        motion(p, drift + dir * (high and 13 or 34) + up * (high and 96 or 68),
            up * -92, 4, 2, rand(1.5, 1.8))
    end},
    -- Petal Dance
    [203] = {material="particles/balloon_bit", count=21,
        offset=function(_, dir) return dir * rand(2, 18) + up * rand(0, 22) end,
        setup=function(p, _, dir, drift)
            p:SetColor(255, rand(90, 180), 190)
            p:SetRoll(rand(0, 6))
            p:SetRollDelta(rand(-5, 5))
            motion(p, drift + dir * rand(8, 20) + up * rand(29, 42), Vector(10, 0, -28), 3.5, 2, rand(2, 2.5))
        end},
    -- Campfire
    [204] = {material="particles/flamelet4", count=13,
        offset=function(_, dir) return dir * 10 end,
        setup=function(p, _, dir, drift)
            p:SetColor(255, rand(145, 230), 95)
            p:SetRollDelta(rand(-1.5, 1.5))
            motion(p, drift + dir * -6 + up * rand(10, 23), up * 11, rand(6, 10), 1, rand(1.5, 2))
        end},
    -- Sonar
    [205] = {material="particle/particle_ring_sharp_additive", count=3,
        offset=function() return up * 8 end,
        setup=function(p, i, _, drift)
            p:SetColor(70, 185 + 20*i, 255)
            motion(p, drift + up * 11, up * 1, 4*i, 20*i, rand(1.7, 2))
        end},
    -- Meteor Shower
    [206] = {material="effects/spark_inflator", count=15,
        offset=function(_, dir, side) return dir * rand(7, 32) + side * -25 + up * rand(60, 85) end,
        setup=function(p, _, _, drift, _, side)
            p:SetColor(158, 185, 255)
            p:SetStartLength(rand(15, 25))
            p:SetEndLength(5)
            motion(p, drift + side * 36 + up * -34, up * -13, 6, 2, rand(1.5, 1.7))
        end},
    -- Pinwheel. Each arm bends more sharply toward its tip.
    [207] = {material="particle/sparkles", count=25,
        offset=function(i, _, side)
            local step = math.ceil(i/5)
            local angle = i * 2*math.pi/5 + step * 0.22
            return (side * math.cos(angle) + up * math.sin(angle)) * (step * 3)
        end,
        setup=function(p, i, _, drift, offset, side)
            tint(p, i)
            local tangent = side * -offset.z + up * (offset.x*side.x + offset.y*side.y)
            motion(p, drift + up * 26 + tangent * 1.6, offset * -1.4, 4, 2, rand(1.5, 1.8))
        end},
    -- Whirlpool
    [208] = {material="effects/splashwake1", count=20,
        offset=function(i, dir) return dir * (10 + 1.5*i) + up * (20-i) end,
        setup=function(p, i, dir, drift)
            p:SetColor(70, 255, 222)
            local tangent = Vector(-dir.y, dir.x, 0)
            motion(p, drift + dir * (-6 - 0.9*i) + tangent * 16 + up * 15,
                tangent * -18 + up * 14, 7, 3, rand(1.8, 2))
        end},
    -- Rainbow Arch
    [209] = {material="particle/particle_glow_04_additive", count=25,
        offset=function(i, _, side)
            local angle = (i-1) * math.pi / 24
            return (side * math.cos(angle) + up * math.sin(angle)) * 22
        end,
        setup=function(p, i, _, drift, offset)
            tint(p, math.ceil(i/5))
            motion(p, drift + offset + up * 14, up * 4, 6, 2, rand(1.8, 2.2))
        end},
    -- Double Helix
    [210] = {material="particle/particle_glow_04", count=24,
        offset=function(i)
            local step = math.floor((i-1)/2)
            local angle = step * math.pi/4 + (i%2) * math.pi
            return Vector(10*math.cos(angle), 10*math.sin(angle), step*4)
        end,
        setup=function(p, i, _, drift, offset)
            if i % 2 == 0 then p:SetColor(255, 75, 190) else p:SetColor(45, 204, 255) end
            local tangent = Vector(-offset.y, offset.x, 0)
            motion(p, drift + tangent + up * 16, Vector(-offset.x, -offset.y, 5), 4.5, 2, rand(1.8, 2.2))
        end},
    -- Curtain Call
    [211] = {material="particle/particle_glow_04_additive", count=22,
        offset=function(i, _, side) return side * ((i-11.5)*2) + up * rand(36, 60) end,
        setup=function(p, i, _, drift, _, side)
            p:SetColor(255, rand(185, 235), 72)
            p:SetStartLength(12)
            p:SetEndLength(4)
            motion(p, drift + side * (i <= 11 and -24 or 24), up * -32, 4, 1, rand(1.5, 1.8))
        end},
    -- Stargazer. Add a point halfway along each edge of the star.
    [212] = {material="particle/sparkles", count=20,
        offset=function(i, _, side)
            return up * 10 + (starPoint(math.floor(i/2), side) + starPoint(math.ceil(i/2), side)) * 0.5
        end,
        setup=function(p, _, _, drift, offset)
            p:SetColor(255, 230, 90)
            motion(p, drift + offset * 0.6 + up * 16, up * 4, 5, 3, rand(2, 2.4))
        end},
    -- Parting Gift
    [213] = {material="particle/particle_glow_04_additive", count=24,
        offset=function(i, _, side)
            local t = i * math.pi / 12
            local z = 13*math.cos(t) - 5*math.cos(2*t) - 2*math.cos(3*t) - math.cos(4*t)
            return side * (16*math.sin(t)^3) + up * (z+12)
        end,
        setup=function(p, _, _, drift, offset)
            p:SetColor(255, 78, 140)
            motion(p, drift + offset * 0.65 + up * 14, up * 5, 5, 2.5, rand(2, 2.4))
        end}
}

-- A short, uneven flutter. Generate the mono clip once on first use without
-- a download or changes to the random stream used by other effects.
local fartName = "ph_shop_last_fart_v1"
local generated, nextPreview, nextSound = false, 0, 0
local function fartSound()
    if not generated then
        local rate, duration = 11025, 0.6
        local seed, phase, hiss, flutter = 1567, 0, 0, 0
        sound.Generate(fartName, rate, duration, function(i)
            local t = i / rate
            local x = t / duration
            seed = seed * 16807 % 2147483647
            local noise = seed / 1073741824 - 1
            hiss = hiss * 0.72 + noise * 0.28
            flutter = 0.983*flutter + 0.017*noise
            local hz = 94 - 53*x + 13*math.sin(t*39) + 220*flutter
            phase = (phase + hz/rate) % 1
            local pulse = math.sin(phase * 2*math.pi)
            local rasp = math.sin(phase * 4*math.pi + pulse*3.2)
            local envelope = math.min(1, t*80, (1-x)*4) * (0.8 + 0.2*math.sin(t*61))
            return envelope * (pulse*0.32 + rasp*0.31 + hiss*(0.23+0.13*pulse))
        end)
        generated = true
    end
    return fartName
end

function GM:PreviewShopSound(id)
    if not self:FeatureEnabled("shop") or not self.PHShop.CategoryEnabled("death")
        or self.PHShop.disabled[id or 23] then return end
    if RealTime() < nextPreview then return end
    nextPreview = RealTime() + 0.7
    surface.PlaySound(fartSound())
end

local function readFall()
    if not net.ReadBool() then return end
    local fall = {
        hunter=net.ReadBool(), model=net.ReadString(), pos=net.ReadVector(),
        angles=net.ReadAngle(), skin=net.ReadUInt(8), groups={}
    }
    for i=1,net.ReadUInt(5) do fall.groups[i] = net.ReadUInt(8) end
    return fall
end

local window, bursts = 0, 0
net.Receive("PH_ShopDeath", function()
    local shop = GAMEMODE.PHShop
    if not shop.CategoryEnabled("death") then return end
    local id = net.ReadUInt(8)
    local item = shop.items[id]
    if not item or shop.disabled[id] or item.slot ~= "death" then return end
    local base = item.base or id
    local origin, drift = net.ReadVector(), net.ReadVector()
    local eye = EyePos()
    if eye:DistToSqr(origin) > 2048 * 2048 then return end
    local now = CurTime()
    if now >= window then window, bursts = now+1, 0 end
    if bursts >= 16 then return end
    bursts = bursts+1
    if base == 22 then return GAMEMODE:StartShopFall(origin, readFall(), item.rgb) end
    if base == 23 then
        -- Simultaneous eliminations should not stack a dozen identical sounds.
        if now >= nextSound then
            nextSound = now + 0.25
            sound.Play(fartSound(), origin, 68, 100, 0.75)
        end
        return
    end
    local effect = effects[base]
    if not effect then return end
    local emitter = ParticleEmitter(origin, base == 11)
    if not emitter then return end
    -- Limit inherited movement to 10 units/s so a falling or sprinting
    -- player leaves the effect close to the elimination.
    drift = drift * 0.25
    local side = effect.offset and across(eye, origin)
    for i = 1, effect.count do
        local angle = i * math.pi * 2 / effect.count + rand(-0.12, 0.12)
        local dir = Vector(math.cos(angle), math.sin(angle), 0)
        local offset = effect.offset and effect.offset(i, dir, side) or dir * rand(0, 8)
        local p = emitter:Add(effect.material, origin + offset)
        if p then
            p:SetStartAlpha(255)
            p:SetEndAlpha(0)
            p:SetCollide(false)
            effect.setup(p, i, dir, drift, offset, side)
            if item.rgb then p:SetColor(item.rgb[1], item.rgb[2], item.rgb[3]) end
        end
    end
    emitter:Finish()
end)
