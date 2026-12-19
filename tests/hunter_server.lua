-- Empty, disposable loopback server only. Uses real commands, weapons and two rounds.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH31] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function fullLoadout(h)
    local shotgun, smg, revolver = h:GetWeapon("weapon_shotgun"), h:GetWeapon("weapon_smg1"), h:GetWeapon("weapon_357")
    return #h:GetWeapons()==4 and h:HasWeapon("weapon_crowbar")
        and IsValid(shotgun) and shotgun:Clip1()==6 and h:GetAmmoCount("Buckshot")==64
        and IsValid(smg) and smg:Clip1()==45 and h:GetAmmoCount("SMG1")==255
        and IsValid(revolver) and revolver:Clip1()==6 and h:GetAmmoCount("357")==12
        and h:GetAmmoCount("SMG1_Grenade")==1
end

local function unarmed(p)
    return #p:GetWeapons()==0 and p:GetAmmoCount("357")==0 and p:GetAmmoCount("Buckshot")==0
        and p:GetAmmoCount("SMG1")==0 and p:GetAmmoCount("SMG1_Grenade")==0
end

hook.Add("InitPostEntity","PH31Test",function()
    if GetHostName()~="PH-Hunter-Review" or game.GetMap()~="gm_flatgrass" or #player.GetAll()>0 then return end
    if engine.ActiveGamemode()~="prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    gm.PHConfig.values.hide = 3
    gm.PHConfig.values.pause = 3
    local seen, shots, inputs = 0, 0, 0
    local previousHunter
    local function age() return CurTime()-GetGlobalFloat("RoundStartTime",0) end

    hook.Add("StartCommand","PH31Input",function(p,cmd)
        if not p:IsBot() or #player.GetHumans()>0 then return end
        cmd:ClearButtons()
        cmd:ClearMovement()
        cmd:SetViewAngles(Angle(-60,0,0))
        if p:Team()~=TEAM_HUNTERS or not p:Alive() or not timer.Exists("RoundEndTimer") then return end
        local t=age()
        local secondary=GetGlobalInt("RoundNumber")==2
        local weapon=p:GetWeapon(secondary and "weapon_smg1" or "weapon_357")
        if IsValid(weapon) then cmd:SelectWeapon(weapon) end
        if (t>=0.15 and t<2.95) or (t>=3.5 and t<4.5) then
            if t<3 then inputs=inputs+1 end
            cmd:SetButtons((secondary and IN_ATTACK2 or IN_ATTACK) + IN_FORWARD)
            cmd:SetForwardMove(220)
        end
    end)
    hook.Add("EntityFireBullets","PH31Shots",function(p)
        if p:IsPlayer() and p:IsBot() and p:Team()==TEAM_HUNTERS then shots=shots+1 end
    end)
    timer.Simple(1,function()
        if #player.GetAll()>0 then return end
        player.CreateNextBot("Loadout1")
        player.CreateNextBot("Loadout2")
    end)
    timer.Create("PH31Ready",0.05,1200,function()
        if #player.GetHumans()>0 then timer.Remove("PH31Ready") return end
        local n=GetGlobalInt("RoundNumber")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") or n==seen then return end
        seen, shots, inputs = n, 0, 0
        local h,p=team.GetPlayers(TEAM_HUNTERS)[1],team.GetPlayers(TEAM_PROPS)[1]
        assert(IsValid(h) and IsValid(p) and h:IsBot() and p:IsBot() and IsValid(p.ph_prop))
        local function ready()
            return #player.GetHumans()==0 and IsValid(h) and IsValid(p) and h:Alive() and p:Alive()
                and gm:InRound() and GetGlobalInt("RoundNumber")==n
        end
        local origin=h:GetPos()
        local function travel() return (h:GetPos()-origin):Length2D() end
        print("[PH31] Round",n)
        if n==2 then check(p==previousHunter,"roles swapped") end
        previousHunter=h
        check(fullLoadout(h) and #ents.FindByClass("item_ar2_grenade")==0,"starting weapons, clips and reserves")
        check(unarmed(p),"Prop carries no weapons or reserve ammo")
        check(h:IsFrozen() and not p:IsFrozen(),"only Hunter locked at round start")
        local hp=p:Health()
        p.ph_prop:TakeDamage(1,h,h)
        check(p:Health()==hp,"blocked Hunter damage during hiding")
        timer.Simple(2.7,function()
            if not ready() then return end
            check(h:IsFrozen() and travel()<0.1 and inputs>0,"no movement from held forward input")
            check(shots==0 and fullLoadout(h),"no fire or ammo loss while locked")
        end)
        timer.Simple(3.2,function()
            if not ready() then return end
            check(not h:IsFrozen() and not h:HasGodMode() and not h.PHHunterHiding,"release ends lock and protection")
            p.ph_prop:TakeDamage(1,h,h)
            check(p:Health()==hp-1,"Hunter damage after release")
        end)
        timer.Simple(4.7,function()
            if not ready() then return end
            check(travel()>10,"Hunter moves after release")
            if n==1 then
                check(shots>0 and h:GetWeapon("weapon_357"):Clip1()<6,"revolver fires after release")
                gm:RoundEnd()
            else
                check(h:GetAmmoCount("SMG1_Grenade")==0,"SMG secondary fires after release")
                timer.Remove("PH31Ready")
                hook.Remove("StartCommand","PH31Input")
                hook.Remove("EntityFireBullets","PH31Shots")
                print("[PH31] DONE")
            end
        end)
    end)
end)
