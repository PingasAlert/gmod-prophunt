-- A mild test volume checks health carryover. Deaths require a real map trigger.
local t = PH2
if not t then return end

if CLIENT then
    local notices = {}
    hook.Add("AddDeathNotice","PH2_hazards",function(attacker, side, cause, victim, role)
        if victim == LocalPlayer():Name() then
            notices[#notices+1] = {attacker=attacker,side=side,cause=cause,role=role}
        end
    end)
    t.Cleanup(function()
        hook.Remove("AddDeathNotice","PH2_hazards")
        GAMEMODE:ScoreboardHide()
    end)
    t.On("hazard_result",function(d,pl)
        local first = notices[1]
        t.Check(#notices==1 and first.role==d.role and first.side==-1 and first.cause=="trigger_hurt"
            and first.attacker=="#trigger_hurt",d.label .. " one map death notice " .. util.TableToJSON(notices))
        notices = {}
        local visible = 0
        for _,entry in ipairs(g_DeathNotify:GetItems()) do
            if IsValid(entry) and entry:IsVisible() and entry.m_bHighlight and #entry.Items==3
                and entry.Items[3]:GetText()==pl:Name() then visible = visible+1 end
        end
        t.Check(visible==1,d.label .. " visible kill feed entries " .. visible)
        t.Shot("hazard_notice_" .. d.label)
        t.After(0.25,function()
            GAMEMODE:ScoreboardShow()
            local board = GAMEMODE:GetScoreboard()
            local dead = d.role==TEAM_PROPS and board.props or board.hunters
            local winner = d.role==TEAM_PROPS and board.hunters or board.props
            local row = dead.rows[1]
            t.Check(board:IsVisible() and IsValid(row) and row.player==pl and not row.phAlive,
                d.label .. " scoreboard shows player dead")
            local deaths = tonumber(row.deaths:GetText())
            local frags = tonumber(winner.rows[1].kills:GetText())
            local score = tonumber(winner.score:GetText():match("%d+$"))
            t.Check(deaths==d.deaths and frags==d.frags and score==d.score,string.format(
                "%s scoreboard deaths %s, opposing kills %s, opposing score %s",d.label,tostring(deaths),
                tostring(frags),tostring(score)))
            t.Shot("hazard_score_" .. d.label)
            t.After(0.35,function()
                GAMEMODE:ScoreboardHide()
                t.Send("hazard_verified",{})
            end)
        end)
    end)
    return
end

include("phase2/phase2_site.lua")

local function disguise(pl,model)
    local obj = ents.Create("prop_physics")
    obj:SetModel("models/" .. model .. ".mdl")
    obj:SetPos(pl:GetPos()+Vector(0,0,100))
    obj:Spawn()
    local ok, reason = GAMEMODE:TryPropDisguise(pl,obj)
    obj:Remove()
    t.Check(ok,model .. " " .. tostring(reason or ""))
end

local function mildTrap(pos)
    local trigger = ents.Create("trigger_hurt")
    t.Cleanup(function() if IsValid(trigger) then trigger:Remove() end end)
    trigger:SetKeyValue("spawnflags","1")
    trigger:SetKeyValue("damage","10")
    trigger:SetPos(pos)
    trigger:Spawn()
    trigger:SetSolid(SOLID_BBOX)
    trigger:SetCollisionBounds(Vector(-20,-20,-10),Vector(20,20,100))
    trigger:SetNotSolid(true)
    trigger:SetTrigger(true)
    trigger:Activate()
    return trigger
end

local function lethal(pl)
    local role = pl:Team()
    local label = role==TEAM_PROPS and "prop" or "hunter"
    local survivor = player.GetBots()[1]
    t.Check(player.GetCount()==2 and IsValid(survivor) and survivor:Alive() and survivor:Team()~=role,
        "one living player per team")
    local deaths, frags = pl:Deaths(), survivor:Frags()
    local hp, score = survivor:Health(), team.GetScore(survivor:Team())
    local trap
    for _,ent in ipairs(ents.FindByClass("trigger_hurt")) do
        if ent:CreatedByMap() and not ent:GetInternalVariable("m_bDisabled") then
            trap = ent
            break
        end
    end
    t.Check(IsValid(trap),"active map trap")
    t.Log(label .. " entering trigger #" .. trap:MapCreationID() .. " at " .. tostring(trap:WorldSpaceCenter()))
    pl:SetPos(trap:WorldSpaceCenter())
    pl:SetLocalVelocity(vector_origin)
    -- Allow the trigger pulse, the one-second round check, then replication.
    t.After(1.8,function()
        t.Check(not pl:Alive() and pl:Deaths()==deaths+1,label .. " one death")
        t.Check(not IsValid(pl.ph_prop) and not pl.PHHullHeight and not pl.PHOwnerCollision,"no stale disguise")
        t.Check(survivor:Frags()==frags and survivor:Health()==hp,"no kill or health reward")
        t.Check(not GAMEMODE:InRound() and team.GetScore(survivor:Team())==score+1,"one round result")
        t.Send("hazard_result",{role=role,label=label,deaths=deaths+1,frags=frags,score=score+1})
    end)
end

t.On("hazard_verified",function(_,pl)
    if pl:Team()==TEAM_HUNTERS then return t.Done() end
    local deadline = CurTime()+25
    local function nextRound()
        if GAMEMODE:InRound() and pl:Team()==TEAM_HUNTERS and pl:Alive() and not pl.PHHunterHiding then
            return t.After(0.65,function() lethal(pl) end)
        end
        if CurTime()>deadline then return t.Fail("Hunter did not spawn and release after swap") end
        t.After(0.25,nextRound)
    end
    nextRound()
end)

t.Case("hazards",function(pl)
    local pos = t.Site(pl,Vector(-27,-27,0),Vector(90,27,90))
    t.Check(pos,"open ground for health test")
    pl:SetPos(pos)
    pl:SetLocalVelocity(vector_origin)
    t.After(0.35,function()
        disguise(pl,"props_c17/oildrum001")
        local start = pl.ph_prop.health
        local center = pos+Vector(60,0,0)
        local trigger = mildTrap(center)
        pl:SetPos(center)
        t.After(0.85,function()
            local prop = pl.ph_prop
            local hp = prop.health
            t.Check(hp>0 and hp<start and pl:Health()==math.ceil(hp),"nonlethal trap damage")
            pl:SetPos(pos)
            t.After(0.7,function()
                trigger:Remove()
                t.Check(prop.health==hp,"damage stopped after leaving")
                local capacity = prop.max_health
                local fraction = hp/capacity
                disguise(pl,"props_junk/watermelon01")
                t.Log(string.format("health %.4f / %.4f -> %.4f / %.4f",hp,capacity,prop.health,prop.max_health))
                t.Check(prop.max_health~=capacity and math.abs(fraction-prop.health/prop.max_health)<0.0001
                    and pl:Health()==math.ceil(prop.health),"health fraction and displayed HP")
                t.After(0.4,function() lethal(pl) end)
            end)
        end)
    end)
end)
