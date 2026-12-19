-- Real SMG secondary attacks on a disposable, empty loopback server only.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH34G] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function inspect(gm)
    if #player.GetHumans() > 0 then return end
    local hunters, props = team.GetPlayers(TEAM_HUNTERS), team.GetPlayers(TEAM_PROPS)
    local h, p, q = hunters[1], props[1], props[2]
    assert(#hunters == 2 and #props == 2 and not h:IsFrozen())
    local floor = util.TraceLine({start=Vector(2000,2000,-9000), endpos=Vector(2000,2000,-15000), mask=MASK_SOLID_BRUSHONLY})
    assert(floor.HitWorld)
    local function place(pl, x, y)
        assert(pl:IsBot() and pl:Alive())
        pl:SetPos(floor.HitPos + Vector(x,y,1))
        pl:SetLocalVelocity(vector_origin)
        pl:SetEyeAngles(angle_zero)
    end
    place(h, -330, 0)
    place(p, 0, 0)
    place(q, -50, 253) -- The invisible hull used to intercept the blast here.

    local gun = h:GetWeapon("weapon_smg1")
    local direct, edge = p.ph_prop, q.ph_prop
    local names = {[p]="direct owner", [direct]="direct model", [q]="edge owner", [edge]="edge model"}
    local fireAt, hits, decoy
    local function stop()
        hook.Remove("StartCommand", "PH34G")
        hook.Remove("PostEntityTakeDamage", "PH34G")
        if IsValid(decoy) then decoy:Remove() end
    end
    hook.Add("StartCommand", "PH34G", function(pl, cmd)
        if #player.GetHumans() > 0 then stop() return end
        cmd:ClearMovement()
        cmd:ClearButtons()
        if pl ~= h then cmd:SetViewAngles(angle_zero) return end
        if h:GetActiveWeapon() ~= gun then cmd:SelectWeapon(gun) return end
        if not fireAt or not IsValid(direct) then return end
        local aim = (direct:WorldSpaceCenter() - h:GetShootPos()):Angle()
        cmd:SetViewAngles(aim)
        h:SetEyeAngles(aim)
        if CurTime() >= fireAt and gun:GetNextSecondaryFire() <= CurTime() then
            cmd:SetButtons(IN_ATTACK2)
            fireAt = nil
        end
    end)
    hook.Add("PostEntityTakeDamage", "PH34G", function(ent, dmg, took)
        if not hits or not names[ent] or not dmg:IsDamageType(DMG_BLAST) then return end
        local inflictor = dmg:GetInflictor()
        if not IsValid(inflictor) or inflictor:GetClass() ~= "grenade_ar2" or dmg:GetAttacker() ~= h then return end
        print(("[PH34G] %s damage=%g took=%s"):format(names[ent], dmg:GetDamage(), tostring(took)))
        if ent == decoy and not took then return end
        hits[ent] = (hits[ent] or 0) + dmg:GetDamage()
    end)

    local function shoot(stage)
        hits, fireAt = {}, CurTime() + 1.25
        local hp, kills = h:Health(), h:Frags()
        local deaths = stage == "mixed" and p:Deaths() or q:Deaths()
        local a, b = direct.health, IsValid(edge) and edge.health
        timer.Simple(2.25, function()
            if #player.GetHumans() > 0 then stop() return end
            check(not fireAt and h:GetAmmoCount("SMG1_Grenade") == 0, "SMG fired a grenade")
            if stage == "mixed" then
                check((hits[decoy] or 0) > 0, "same grenade dealt blast damage to the ordinary barrel")
                check((hits[direct] or 0) > 0 and not p:Alive() and not IsValid(p.ph_prop)
                    and p:Deaths() == deaths + 1 and h:Frags() == kills + 1, "mixed blast kills the last Prop once")
                check(h:Alive() and h:Health() == hp + 17 - 5, "one kill reward minus one decoy penalty")
                stop()
                print("[PH34G] DONE")
                return
            end
            check((hits[p] or 0) > 0 and (hits[direct] or 0) > 0 and p:Alive()
                and math.abs(a - direct.health - hits[direct]) < 0.001 and p:Health() == math.ceil(direct.health),
                "direct hit uses only model damage when both targets are struck")
            check((hits[edge] or 0) > 0 and (hits[edge] or 0) < (hits[direct] or 0),
                "blast reaches the distant model with falloff")
            if stage == "edge" then
                check(not q:Alive() and not IsValid(q.ph_prop) and q:Deaths() == deaths + 1
                    and h:Frags() == kills + 1 and h:Health() == hp + 17, "one edge kill and one reward")
                if not p:Alive() or q:Alive() then stop() return end
                -- Keep the barrel beside the impact, clear of the grenade's path along Y=0.
                decoy = ents.Create("prop_physics")
                decoy:SetModel("models/props_c17/oildrum001.mdl")
                decoy:SetPos(floor.HitPos + Vector(-95,-120,32))
                decoy:Spawn()
                decoy:Activate()
                decoy:GetPhysicsObject():EnableMotion(false)
                names[decoy] = "ordinary barrel"
                direct.health = 1
                p:SetHealth(1)
                h:SetAmmo(1, "SMG1_Grenade")
                h:SetHealth(30)
                shoot("mixed")
                return
            end
            check(q:Alive() and hits[edge] and math.abs(b - edge.health - hits[edge]) < 0.001
                and q:Health() == math.ceil(edge.health), "distant disguise takes exactly the model damage")
            check(h:Health() == hp and h:Frags() == kills, "no penalty or reward on nonlethal hits")
            if not p:Alive() or not q:Alive() then stop() return end
            direct.health, edge.health = a, 1
            p:SetHealth(math.ceil(a))
            q:SetHealth(1)
            h:SetAmmo(1, "SMG1_Grenade")
            h:SetHealth(30)
            shoot("edge")
        end)
    end
    timer.Simple(0.4, function()
        if #player.GetHumans() > 0 then stop() return end
        for _, pl in ipairs({p, q}) do
            local source = ents.Create("prop_physics")
            source:SetModel("models/props_interiors/VendingMachineSoda01a.mdl")
            source:SetPos(pl:GetPos() + Vector(0,0,260))
            source:Spawn()
            pl:SetEyeAngles(angle_zero)
            assert(gm:TryPropDisguise(pl, source))
            source:Remove()
            gm:UpdatePropPose(pl, pl.ph_prop, 0)
            pl.lockRotation = true
        end
        shoot("control")
    end)
end

hook.Add("InitPostEntity", "PH34G", function()
    if GetHostName() ~= "PH-Grenade-Test" or game.GetMap() ~= "gm_flatgrass" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    local values = gm.PHConfig.values
    values.hide, values.pause, values.reward, values.penalty = 3, 3, 17, 5
    timer.Simple(1, function()
        if #player.GetHumans() > 0 then return end
        for i = 1, 4 do player.CreateNextBot("Grenade" .. i) end
    end)
    timer.Create("PH34GReady", 0.1, 600, function()
        if #player.GetHumans() > 0 then timer.Remove("PH34GReady") return end
        if not gm:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PH34GReady")
        timer.Simple(3.6, function() inspect(gm) end)
    end)
end)
