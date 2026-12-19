-- Real primary attacks, only on a disposable empty LAN server.
if not SERVER or not game.IsDedicated() then return end

local cases = {
    {"weapon_smg1", "miss"},
    {"weapon_smg1", "blocked"},
    {"weapon_smg1", "moving"},
    {"weapon_357", "hit"},
    {"weapon_shotgun", "hit"},
    {"weapon_crowbar", "hit"}
}

local function inspect(gm, h, p)
    if #player.GetHumans() > 0 then return end
    assert(h:IsBot() and p:IsBot() and h:Alive() and p:Alive() and not h:IsFrozen())
    local floor = util.TraceLine({start=Vector(2000,2000,-9000), endpos=Vector(2000,2000,-15000), mask=MASK_SOLID_BRUSHONLY})
    assert(floor.HitWorld)
    local origin = floor.HitPos + Vector(0,0,1)
    local function place(pl, pos)
        pl:SetPos(pos)
        pl:SetLocalVelocity(vector_origin)
        pl:SetEyeAngles(angle_zero)
    end
    place(h, origin)
    place(p, origin + Vector(125,0,0))
    local gun, aim, move, index, nextFire
    hook.Add("StartCommand", "PH34S", function(pl, cmd)
        if (pl ~= h and pl ~= p) or #player.GetHumans() > 0 then return end
        cmd:ClearMovement()
        cmd:ClearButtons()
        if pl == p then
            cmd:SetViewAngles(angle_zero)
            if move then cmd:SetSideMove(100) end
            return
        end
        if not IsValid(gun) then return end
        if h:GetActiveWeapon() ~= gun then cmd:SelectWeapon(gun) return end
        if not aim or nextFire then return end
        local angles = (aim() - h:GetShootPos()):Angle()
        h:SetEyeAngles(angles)
        cmd:SetViewAngles(angles)
        if gun:GetNextPrimaryFire() <= CurTime() then
            nextFire = gun:GetNextPrimaryFire()
            cmd:SetButtons(IN_ATTACK)
        end
    end)

    local prop = p.ph_prop
    local function nextShot()
        if #player.GetHumans() > 0 then hook.Remove("StartCommand", "PH34S") return end
        index = (index or 0) + 1
        if not cases[index] then
            hook.Remove("StartCommand", "PH34S")
            print("[PH34S] DONE")
            return
        end
        local class, kind = unpack(cases[index])
        local melee = class == "weapon_crowbar"
        place(p, origin + Vector(melee and 52 or 125,0,0))
        gun, aim, nextFire, move = h:GetWeapon(class), nil, nil, false
        assert(IsValid(gun), class)
        local clip, hp, pool = gun:Clip1(), h:Health(), prop.health
        local blocker
        if kind == "blocked" then
            blocker = ents.Create("prop_dynamic")
            blocker:SetModel(prop:GetModel())
            blocker:SetKeyValue("solid", "6")
            blocker:SetPos(origin + Vector(62,0,45))
            blocker:Spawn()
            blocker:Activate()
        end
        timer.Simple(1.5, function()
            move = kind == "moving"
        end)
        timer.Simple(1.85, function()
            local moved = math.abs(p:GetPos().y - origin.y) > 10 and math.abs(p:GetVelocity().y) > 1
            local blocked = false
            if IsValid(blocker) then
                local ray = {start=h:GetShootPos(), endpos=prop:WorldSpaceCenter(), mask=MASK_SHOT, filter=h}
                blocked = util.TraceLine(ray).Entity == blocker
                ray.filter = {h, blocker}
                blocked = blocked and util.TraceLine(ray).Entity == prop
            end
            aim = function()
                if kind == "miss" then return origin + Vector(0,125,10) end
                return prop:WorldSpaceCenter()
            end
            timer.Simple(0.4, function()
                move, aim = false, nil
                if IsValid(blocker) then blocker:Remove() end
                if #player.GetHumans() > 0 then hook.Remove("StartCommand", "PH34S") return end
                local loss = pool - prop.health
                local expectHit = kind == "hit" or kind == "moving"
                local fired = nextFire and (melee and gun:GetNextPrimaryFire() > nextFire or not melee and gun:Clip1() == clip - 1)
                local ok = fired and (kind ~= "moving" or moved) and (kind ~= "blocked" or blocked)
                    and (expectHit and loss > 0 or not expectHit and loss == 0)
                    and p:Alive() and p:Health() == math.ceil(prop.health) and h:Health() == hp
                print(("[PH34S] %s %s %s, Prop -%g HP, Hunter -%d HP, clip %d -> %d"):format(
                    ok and "PASS" or "FAIL", class, kind, loss, hp - h:Health(), clip, gun:Clip1()))
                nextShot()
            end)
        end)
    end
    timer.Simple(0.3, function()
        if #player.GetHumans() > 0 then hook.Remove("StartCommand", "PH34S") return end
        local source = ents.Create("prop_physics")
        source:SetModel("models/props_interiors/VendingMachineSoda01a.mdl")
        source:SetPos(origin + Vector(0,0,180))
        source:Spawn()
        assert(gm:TryPropDisguise(p, source))
        source:Remove()
        gm:UpdatePropPose(p, prop, 30)
        p.lockRotation = true
        nextShot()
    end)
end

hook.Add("InitPostEntity", "PH34S", function()
    if GetHostName() ~= "PH-Shots-Test" or game.GetMap() ~= "gm_flatgrass" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    gm.PHConfig.values.hide, gm.PHConfig.values.pause, gm.PHConfig.values.penalty = 3, 3, 5
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("ShotsA")
        player.CreateNextBot("ShotsB")
    end)
    timer.Create("PH34SReady", 0.1, 600, function()
        if #player.GetHumans() > 0 then timer.Remove("PH34SReady") return end
        if not gm:InRound() or not timer.Exists("RoundEndTimer") then return end
        local h, p = team.GetPlayers(TEAM_HUNTERS)[1], team.GetPlayers(TEAM_PROPS)[1]
        if not IsValid(h) or not IsValid(p) or h:IsFrozen() or h.PHHunterHiding then return end
        timer.Remove("PH34SReady")
        inspect(gm, h, p)
    end)
end)
