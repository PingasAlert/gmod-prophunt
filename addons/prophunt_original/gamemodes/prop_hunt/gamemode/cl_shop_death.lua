-- Stock materials, local particles only. No sounds, lights or physics entities.
local palette = {
    Color(255, 80, 88), Color(255, 219, 50), Color(92, 242, 132),
    Color(65, 195, 255), Color(215, 102, 255)
}
local rand = math.Rand
local effects = {
    [11] = {material="particles/balloon_bit", count=25, setup=function(p, i, dir, drift)
        local c = palette[(i-1) % #palette+1]
        p:SetColor(c.r, c.g, c.b)
        p:SetVelocity(drift + dir * rand(24, 72) + Vector(0, 0, rand(70, 142)))
        p:SetGravity(Vector(0, 0, -265))
        p:SetAngles(AngleRand())
        p:SetAngleVelocity(Angle(rand(-360, 360), rand(-360, 360), rand(-360, 360)))
        p:SetStartSize(rand(2, 3.5))
        p:SetEndSize(1)
        p:SetDieTime(rand(0.75, 1))
    end},
    [12] = {material="effects/spark", count=18, setup=function(p, _, dir, drift)
        p:SetColor(255, math.random(145, 230), 64)
        p:SetVelocity(drift + dir * rand(75, 165) + Vector(0, 0, rand(-20, 155)))
        p:SetGravity(Vector(0, 0, -380))
        p:SetStartLength(rand(5, 11))
        p:SetEndLength(0)
        p:SetStartSize(1.6)
        p:SetEndSize(0)
        p:SetDieTime(rand(0.24, 0.45))
    end},
    [13] = {material="effects/bubble", count=14, setup=function(p, _, dir, drift)
        p:SetColor(154, 225, 255)
        p:SetVelocity(drift + dir * rand(10, 34) + Vector(0, 0, rand(18, 52)))
        p:SetGravity(Vector(0, 0, 38))
        p:SetStartSize(1.5)
        p:SetEndSize(rand(3, 6))
        p:SetDieTime(rand(0.65, 1))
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
