-- Stock materials, local particles only. No sounds, lights or physics entities.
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

local window, bursts = 0, 0
net.Receive("PH_ShopDeath", function()
    if not GAMEMODE:FeatureEnabled("cosmetics") then return end
    local id = net.ReadUInt(8)
    local item = GAMEMODE.PHShop.items[id]
    if not item or item.slot ~= "death" then return end
    local effect = effects[item.base or id]
    if not effect then return end
    local origin, drift = net.ReadVector(), net.ReadVector()
    if EyePos():DistToSqr(origin) > 2048 * 2048 then return end
    local now = CurTime()
    if now >= window then window, bursts = now+1, 0 end
    if bursts >= 16 then return end
    bursts = bursts+1
    local emitter = ParticleEmitter(origin, (item.base or id) == 11)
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
