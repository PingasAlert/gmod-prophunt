-- Client effects at the elimination site. No physics entities.
local palette = {
    Color(255, 80, 88), Color(255, 219, 50), Color(92, 242, 132),
    Color(65, 195, 255), Color(215, 102, 255)
}
local rand = math.Rand
-- Slow the arcs as well as the fade. With the original gravity the
-- longer-lived particles would spend most of their time below the floor.
local effects = {
    [11] = {material="particles/balloon_bit", count=25, setup=function(p, i, dir, drift)
        local c = palette[(i-1) % #palette+1]
        p:SetColor(c.r, c.g, c.b)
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

function GM:PreviewShopSound()
    if not self:FeatureEnabled("shop") or not self:FeatureEnabled("cosmetics") then return end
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
    if not GAMEMODE:FeatureEnabled("cosmetics") then return end
    local id = net.ReadUInt(8)
    local item = GAMEMODE.PHShop.items[id]
    if not item or item.slot ~= "death" then return end
    local base = item.base or id
    local origin, drift = net.ReadVector(), net.ReadVector()
    if EyePos():DistToSqr(origin) > 2048 * 2048 then return end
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
    for i = 1, effect.count do
        local angle = i * math.pi * 2 / effect.count + rand(-0.12, 0.12)
        local dir = Vector(math.cos(angle), math.sin(angle), 0)
        local p = emitter:Add(effect.material, origin + dir * rand(0, 8))
        if p then
            p:SetStartAlpha(255)
            p:SetEndAlpha(0)
            p:SetCollide(false)
            effect.setup(p, i, dir, drift)
            if item.rgb then p:SetColor(item.rgb[1], item.rgb[2], item.rgb[3]) end
        end
    end
    emitter:Finish()
end)
