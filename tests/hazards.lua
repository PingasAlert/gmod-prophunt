-- Dedicated loopback fixture only. See docs/disguises.md.
if not SERVER or not game.IsDedicated() then return end

local function hurt(pos, amount)
    local trigger = ents.Create("trigger_hurt")
    trigger:SetKeyValue("spawnflags", "1")
    trigger:SetKeyValue("damage", tostring(amount))
    trigger:SetKeyValue("damagetype", tostring(DMG_GENERIC))
    trigger:SetPos(pos)
    trigger:Spawn()
    trigger:SetSolid(SOLID_BBOX)
    trigger:SetCollisionBounds(Vector(-32,-32,-10), Vector(32,32,110))
    trigger:SetNotSolid(true)
    trigger:SetTrigger(true)
    trigger:Activate()
    return trigger
end

local function check(ok, name)
    print("[HZ] " .. (ok and "PASS " or "FAIL ") .. name)
end

local function copy(pl, model)
    local obj = ents.Create("prop_physics")
    obj:SetModel("models/" .. model .. ".mdl")
    obj:SetPos(pl:GetPos() + Vector(0,0,200))
    obj:Spawn()
    assert(GAMEMODE:TryPropDisguise(pl, obj), model)
    obj:Remove()
end

local function hit(target, source, amount)
    local dmg = DamageInfo()
    dmg:SetDamage(amount)
    dmg:SetAttacker(source)
    dmg:SetInflictor(source)
    target:TakeDamageInfo(dmg)
end

local function lethal(victim, survivor, final)
    local deaths, kills = victim:Deaths(), survivor:Frags()
    local hp, score = survivor:Health(), team.GetScore(survivor:Team())
    local trigger = hurt(victim:GetPos(), 2000)
    timer.Simple(1.3, function()
        trigger:Remove()
        if #player.GetHumans() > 0 then return end
        check(not victim:Alive() and victim:Deaths() == deaths+1, "one death for " .. team.GetName(victim:Team()))
        check(not IsValid(victim.ph_prop) and not victim.PHHullHeight and not victim.PHOwnerCollision,
            "no disguise state after death")
        check(survivor:Frags() == kills and survivor:Health() == hp, "no kill or health reward")
        check(not GAMEMODE:InRound() and team.GetScore(survivor:Team()) == score+1, "one round result")
        local after = ents.Create("point_hurt")
        hit(survivor, after, 10)
        after:Remove()
        check(survivor:Health() == hp, "no damage between rounds")
        if final then print("[HZ] DONE") end
    end)
end

local function inspect(p, h)
    local prop = p.ph_prop
    local other = ents.Create("prop_physics")
    local old = prop.health
    hit(p, other, 7)
    hit(prop, other, 7)
    hit(h, other, 7)
    other:Remove()
    hit(p, h, 7)
    hit(h, p, 7)
    check(prop.health == old and p:Health() == old and h:Health() == 100,
        "unrelated physics and direct player damage stay blocked")
    local beam = ents.Create("env_laser")
    local blade = ents.Create("func_rotating")
    hit(prop, beam, 0.5)
    hit(p, beam, 0.5)
    hit(p, blade, 2)
    hit(prop, blade, 2)
    check(prop.health == old-2.5 and p:Health() == math.ceil(old-2.5),
        "two independent sources, one charge per target pair")
    hit(prop, blade, 0.5)
    hit(prop, blade, 0.5)
    check(prop.health == old-3.5, "repeated hits after a matched pair")
    p:GodEnable()
    hit(p, beam, 10)
    hit(prop, blade, 10)
    p:GodDisable()
    check(prop.health == old-3.5, "god mode protects both targets")
    beam:Remove()
    blade:Remove()
    copy(p, "props_interiors/VendingMachineSoda01a")
    local start = prop.health
    check(math.abs(start / prop.max_health - (old-3.5)/old) < 0.0001, "fraction kept across disguise change")
    local a, b = hurt(p:GetPos(),10), hurt(h:GetPos(),10)
    timer.Simple(1.3, function()
        a:Remove()
        b:Remove()
        if #player.GetHumans() > 0 then return end
        local loss = start - prop.health
        check(loss >= 10 and loss <= 15 and p:Health() == math.ceil(prop.health),
            "repeated trigger_hurt pulses on disguised Prop")
        check(h:Health() >= 85 and h:Health() <= 90, "Hunter takes engine damage")
        local remaining = prop.health / prop.max_health
        copy(p, "props_c17/oildrum001")
        check(math.abs(prop.health / prop.max_health - remaining) < 0.0001, "no healing by recopying")
        local before = prop.health
        local point = ents.Create("point_hurt")
        point:SetPos(p:GetPos()+Vector(0,0,8))
        point:SetKeyValue("Damage", "4")
        point:SetKeyValue("DamageRadius", "50")
        point:SetKeyValue("StartDisabled", "1")
        point:Spawn()
        point:Activate()
        point:Fire("Hurt")
        timer.Simple(0.3, function()
            point:Remove()
            if #player.GetHumans() > 0 then return end
            check(math.abs(before - prop.health - 4) < 0.001, "point_hurt applies once")
            lethal(p,h,false)
        end)
    end)
end

hook.Add("InitPostEntity", "PHHazardCheck", function()
    if GetHostName() ~= "PH-Hazard-Test" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    GAMEMODE.PHConfig.values.pause = 3
    GAMEMODE.PHConfig.values.hide = 3
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("HazardA")
        player.CreateNextBot("HazardB")
    end)
    local seen = 0
    timer.Create("PHHazardReady", 0.25, 240, function()
        if #player.GetHumans() > 0 then timer.Remove("PHHazardReady") return end
        local round = GetGlobalInt("RoundNumber")
        if not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") or round == seen then return end
        seen = round
        timer.Simple(3.5, function()
            if #player.GetHumans() > 0 then return end
            local p, h = team.GetPlayers(TEAM_PROPS)[1], team.GetPlayers(TEAM_HUNTERS)[1]
            assert(IsValid(p) and IsValid(h) and p:IsBot() and h:IsBot() and IsValid(p.ph_prop))
            if round == 1 then
                inspect(p, h)
            else
                timer.Remove("PHHazardReady")
                lethal(h,p,true)
            end
        end)
    end)
end)
