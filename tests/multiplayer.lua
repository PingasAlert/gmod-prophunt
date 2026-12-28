-- Run only on an empty, disposable loopback server.
if not SERVER or not game.IsDedicated() then return end
local function check(ok, label)
    print("[PH18] " .. (ok and "PASS " or "FAIL ") .. label)
end

hook.Add("InitPostEntity","PHMultiplayerTest",function()
    local gm=GAMEMODE
    if GetHostName()~="PH-Multiplayer-Test" or #player.GetAll()>0 then return end
    if engine.ActiveGamemode()~="prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    gm.PHConfig.values.pause=3
    gm.PHConfig.values.hide=3
    local spectator,late
    local H,P=TEAM_HUNTERS,TEAM_PROPS
    local function playing(id)
        local active={}
        for _,pl in ipairs(team.GetPlayers(id)) do
            if pl:Alive() and not pl:IsObserver() then active[#active+1]=pl end
        end
        return active
    end
    -- Simulate losing both Props during round setup, before the roster is
    -- recorded or death hooks can resolve a live round. Intercept one batch.
    local retryTeams = {}
    local spawn = gm.SpawnPropHuntPlayers
    function gm:SpawnPropHuntPlayers()
        if GetGlobalInt("RoundNumber")~=2 then return spawn(self) end
        self.SpawnPropHuntPlayers = spawn
        local spawned = spawn(self)
        if #player.GetHumans()>0 or spawned==false then return spawned end
        local hunters, props = playing(H), playing(P)
        for _,pl in ipairs(hunters) do retryTeams[pl]=H end
        for _,pl in ipairs(props) do
            retryTeams[pl]=P
            pl:KillSilent()
        end
        check(#props==2 and #playing(P)==0 and #hunters==2 and hunters[1].PHHunterHiding,
            "no living Props before the first attempt at round two")
        timer.Simple(0.1,function()
            if #player.GetHumans()>0 then return end
            check(not gm:InRound() and not gm.PHRoundRoster and GetGlobalInt("RoundNumber")==1
                and timer.Exists("Fretta.NextRound"),"empty team defers the same round")
            check(not timer.Exists("RoundEndTimer") and GetGlobalFloat("RoundEndTime")==-1
                and GetGlobalInt("RoundResult")==0 and team.GetScore(H)==1 and team.GetScore(P)==0,
                "failed start has no clock or result")
            local released=true
            for _,pl in ipairs(hunters) do
                if pl.PHHunterHiding or pl:IsFrozen() or pl:HasGodMode() or not pl:IsObserver() then released=false end
            end
            check(released,"failed start releases Hunter locks and waits in spectator mode")
        end)
        return spawned
    end
    timer.Simple(1,function()
        for i=1,4 do player.CreateNextBot("Player"..i) end
        spectator=player.CreateNextBot("Spectator")
        gm:PlayerJoinTeam(spectator,TEAM_SPECTATOR)
    end)
    -- Never run test actions on human players.
    local seen=0
    timer.Create("PHMultiplayer",0.2,0,function()
        if #player.GetHumans()>0 then timer.Remove("PHMultiplayer") return end
        local num=GetGlobalInt("RoundNumber")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") or seen==num then return end
        seen=num
        timer.Simple(3.5,function()
            if #player.GetHumans()>0 then return end
            local h,p=playing(H),playing(P)
            print("[PH18] ROUND",num,#h,#p,team.GetScore(H),team.GetScore(P))
            check(spectator:IsObserver() and spectator:Team()==TEAM_SPECTATOR,"spectator preserved")
            check(#ents.FindByClass("ph_prop")==#p,"exactly one disguise per Prop")
            check(#gm:GetSpectatorTargets(spectator)==#h+#p,"both teams visible to spectator")
            check(not h[1]:IsFrozen() and not p[1]:IsFrozen(),"players released")
            if num==1 then
                check(#h==2 and #p==2,"balanced opening")
                late=player.CreateNextBot("Late")
                check(late:IsObserver() and not table.HasValue(gm.PHRoundRoster[late:Team()],late),"late join waits")
                check(#gm:GetSpectatorTargets(late)==2 and not gm:IsValidSpectatorTarget(late,late:Team()==H and p[1] or h[1]),"late join sees teammates only")
                local hunter,victim=h[1],p[1]
                local kills,deaths=hunter:Frags(),victim:Deaths()
                local disguise=victim.ph_prop
                hunter:SetHealth(95)
                disguise:TakeDamage(25,hunter,hunter)
                check(victim:Health()==75 and p[2]:Health()==100,"damage isolated to one disguise")
                -- NextBots can idle crouched. Disguise changes require a standing player.
                victim:RemoveFlags(FL_DUCKING)
                local function transform(model,quiet)
                    local obj=ents.Create("prop_physics")
                    obj:SetModel(model)
                    obj:SetPos(victim:GetPos()+Vector(0,0,150))
                    obj:Spawn()
                    local capacity=math.Clamp(obj:GetPhysicsObject():GetVolume()/250,1,200)
                    gm:PlayerUse(victim,obj)
                    local copied=disguise:GetModel():lower()==model:lower() and disguise.max_health==capacity
                    if not quiet then check(copied,"copied "..model) end
                    obj:Remove()
                    return copied
                end
                transform("models/props_junk/PopCan01a.mdl")
                check(victim:Health()==1,"small disguise displays one HP")
                transform("models/props_c17/oildrum001.mdl")
                check(math.abs(disguise.health/disguise.max_health-0.75)<0.0001,"disguise changes preserve damage")
                check(victim:Health()==math.ceil(disguise.health),"display agrees with damage handler")
                disguise:TakeDamage(1,hunter,hunter)
                local remaining=disguise.health
                local stable=true
                for i=1,10 do
                    local small=transform("models/props_junk/PopCan01a.mdl",true)
                    stable=stable and small and victim:Health()==1
                    local large=transform("models/props_c17/oildrum001.mdl",true)
                    stable=stable and large and math.abs(disguise.health-remaining)<1e-10
                        and victim:Health()==math.ceil(remaining)
                end
                check(stable,"20 changes keep damage taken after the first change")
                disguise:TakeDamage(300,hunter,hunter)
                timer.Simple(0.6,function()
                    check(gm:InRound() and not victim:Alive() and not IsValid(disguise),"first elimination keeps round running")
                    check(victim:Deaths()==deaths+1 and hunter:Frags()==kills+1,"one death and one frag")
                    check(hunter:Health()==math.min(100,95+HUNTER_KILL_BONUS),"bonus capped")
                    check(#gm:GetSpectatorTargets(victim)==1,"one surviving teammate")
                    p[2]:Kick("test disconnect")
                end)
            elseif num==2 then
                local sameTeams=table.Count(retryTeams)==4
                for pl,id in pairs(retryTeams) do
                    if not IsValid(pl) or pl:Team()~=id then sameTeams=false end
                end
                check(sameTeams,"retry preserves the first swap")
                check(team.GetScore(H)==1 and team.GetScore(P)==0,"last Prop disconnect awards Hunters once")
                check(late:Alive() and not late:IsObserver() and #h==2 and #p==2,"late player joins balanced round")
                local deaths=h[1]:Deaths()
                gm:PlayerJoinTeam(h[1],TEAM_SPECTATOR)
                check(h[1]:IsObserver() and h[1]:Deaths()==deaths,"switching to spectator avoids death penalty")
                timer.Simple(0.5,function()
                    check(gm:InRound() and #playing(H)==1,"remaining Hunter keeps round running")
                    gm:PlayerJoinTeam(h[2],TEAM_SPECTATOR)
                end)
            elseif num==3 then
                check(team.GetScore(H)==1 and team.GetScore(P)==1,"last Hunter departure awards Props once")
                check(#h==1 and #p==1,"two remaining players rebalanced")
                h[1]:KillSilent()
                p[1]:KillSilent()
                timer.Simple(0.5,function()
                    check(not gm:InRound() and GetGlobalInt("RoundResult")==1001,"simultaneous elimination draws")
                    check(team.GetScore(H)==1 and team.GetScore(P)==1,"draw keeps scores")
                    timer.Remove("PHMultiplayer")
                    print("[PH18] DONE")
                end)
            end
        end)
    end)
end)
