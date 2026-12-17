-- Run only on an isolated, empty loopback server. This changes an archived ConVar.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, name)
    print("[PH26] " .. (ok and "PASS " or "FAIL ") .. name)
end

local function inspect(pl, support)
    local prop = pl.ph_prop
    local function facing(yaw)
        return math.abs(math.AngleDifference(prop:GetAngles().y, yaw)) < 0.1
    end
    local function copy(model)
        local obj = ents.Create("prop_physics")
        obj:SetModel(model)
        obj:SetPos(pl:GetPos() + Vector(0,0,180))
        obj:Spawn()
        pl:RemoveFlags(FL_DUCKING)
        GAMEMODE:PlayerUse(pl, obj)
        obj:Remove()
        assert(prop:GetModel():lower() == model:lower(), "failed to copy " .. model)
    end

    check(pl.usesNewRotation and not pl.lockRotation, "spawn unlocked")
    local can, drum = "models/props_junk/PopCan01a.mdl", "models/props_c17/oildrum001.mdl"
    -- Drive the normal input path, including holding the key across many ticks.
    local step, presses, yaw, down = 0, 0, 0, false
    support:SetInt(0)
    hook.Add("KeyPress","PH26Count",function(p,key)
        if p == pl and key == IN_RELOAD then presses = presses + 1 end
    end)
    hook.Add("StartCommand","PH26Input",function(p,cmd)
        if p ~= pl or #player.GetHumans() > 0 then return end
        cmd:SetButtons(down and IN_RELOAD or 0)
        cmd:SetViewAngles(Angle(0,yaw,0))
        p:SetEyeAngles(cmd:GetViewAngles())
    end)
    timer.Create("PH26Steps",0.2,50,function()
        if #player.GetHumans() > 0 or not IsValid(pl) or not IsValid(prop) then
            timer.Remove("PH26Steps")
            return
        end
        -- Let the bot land before either standing-only disguise change.
        if (step == 3 or step == 7) and not pl:IsOnGround() then return end
        step = step + 1
        if step == 1 then
            check(not pl.usesNewRotation and prop:GetParent() == pl, "default follows owner when disabled")
            hook.Run("KeyPress", pl, IN_RELOAD)
            check(not pl.lockRotation, "disabled reload ignored")
            presses = 0
            support:SetInt(1)
        elseif step == 2 then
            support:SetInt(2)
        elseif step == 3 then
            check(pl.usesNewRotation and not IsValid(prop:GetParent()), "equivalent enabled values stay enabled")
            support:SetInt(1)
        elseif step == 4 then
            copy(drum)
        elseif step == 5 then
            down = true
        elseif step == 6 then
            check(presses == 1 and pl.lockRotation and facing(0), "reload locks once")
            yaw = 90
        elseif step == 7 then
            check(presses == 1 and pl.lockRotation and facing(0) and
                math.abs(math.AngleDifference(pl:EyeAngles().y,90)) < 1, "held reload allows free look")
            down = false
        elseif step == 8 then
            copy(can)
            check(pl.lockRotation and facing(0) and prop.PHShape.yaw == 0, "copy preserves locked yaw")
            down = true
        elseif step == 9 then
            check(presses == 2 and not pl.lockRotation and facing(90), "second press follows view")
            down = false
        elseif step == 10 then
            down = true
        elseif step == 11 then
            check(pl.lockRotation, "can relock")
            support:SetInt(0)
            down = false
        elseif step == 12 then
            check(not pl.lockRotation and not pl.usesNewRotation and not IsValid(prop:GetParent()),
                "disabling clears lock without parenting copied model")
            check(facing(pl:GetAngles().y), "disabled disguise follows body")
            support:SetInt(1)
        elseif step == 13 then
            down = true
        elseif step == 14 then
            check(pl.usesNewRotation and pl.lockRotation, "reload works after re-enabling")
            hook.Remove("StartCommand","PH26Input")
            hook.Remove("KeyPress","PH26Count")
            timer.Remove("PH26Steps")
            pl:KillSilent()
            check(not pl.lockRotation and not pl.usesNewRotation and not IsValid(pl.ph_prop), "death clears lock")
            print("[PH26] DONE")
        end
    end)
end

hook.Add("InitPostEntity","PH26",function()
    if GetHostName() ~= "PH-Rotation-Test" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local support = GetConVar("ph_rotation_support")
    support:SetInt(1)
    timer.Simple(1,function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("TestA")
        player.CreateNextBot("TestB")
    end)
    timer.Create("PH26Ready",0.5,60,function()
        if #player.GetHumans() > 0 then timer.Remove("PH26Ready") return end
        local pl = team.GetPlayers(TEAM_PROPS)[1]
        if not IsValid(pl) or not pl:Alive() or not pl:IsOnGround() then return end
        if not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PH26Ready")
        inspect(pl, support)
    end)
end)
