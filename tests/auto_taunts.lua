-- Run with Lua 5.4. Use the real menu and scheduler with a controlled server clock.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P = 1, 2

local function fixture(delay, count, duration)
    local gm = {PHRoundGeneration=7, round=2, active=true, roundReads=0, lists=0}
    function gm:FeatureEnabled(key) assert(key=="taunts") return not self.disabled end
    function gm:InRound()
        self.roundReads=self.roundReads+1
        return self.active
    end
    local now, roster, catalog = 100, {}, {}
    for i=1,count do
        catalog[i] = {path="phe_taunts/"..i..".ogg",key=i..".ogg",duration=duration}
    end
    local hooks, receivers, registered = {}, {}, {}
    local packet, input
    local function append(n) packet[#packet+1]=n end
    local env = setmetatable({
        GM=gm, GAMEMODE=gm, TEAM_PROPS=P, TEAM_HUNTERS=H, CHAN_AUTO=0,
        TAUNT_DELAY=2, AUTO_TAUNT_DELAY=delay,
        CurTime=function() return now end,
        GetGlobalInt=function(key) assert(key=="RoundNumber") return gm.round end,
        IsValid=function(pl) return pl and not pl.removed end,
        player={GetAll=function() gm.lists=gm.lists+1 return roster end,
            Iterator=function() return ipairs(roster) end},
        math=setmetatable({Clamp=function(n,a,b) return math.max(a,math.min(b,n)) end},{__index=math}),
        hook={Add=function(event,key,fn)
            hooks[event]=hooks[event] or {}
            hooks[event][key]=fn
        end},
        concommand={Add=function() end},
        util={AddNetworkString=function(name) registered[name]=true end},
        net={
            Receive=function(name,fn) receivers[name]=fn end,
            Start=function(name) assert(registered[name]) packet={name=name} end,
            WriteString=append, WriteFloat=append,
            WriteUInt=function(n,bits)
                if packet.name=="PH_TauntClock" then assert(bits==16 and #packet==0) end
                append(n)
            end,
            ReadUInt=function(bits)
                local field=table.remove(input,1)
                assert(bits==field[1])
                return field[2]
            end,
            Send=function(pl)
                assert(not pl:IsBot(), "bots do not need HUD messages")
                if packet.name=="PH_TauntClock" then
                    assert(#packet==3 and packet[1]==gm.round, "wrong clock payload or round")
                    pl.auto,pl.manual=packet[2],packet[3]
                    pl.updates=pl.updates+1
                elseif packet.name=="PH_TauntList" then
                    pl.token=packet[1]
                end
            end
        }
    }, {__index=_G})
    function env.include(name)
        if name=="sv_taunt_catalog.lua" then return catalog end
        if name=="sv_taunt_access.lua" then
            env.access = {manual=function() return catalog end, auto=catalog}
            return function() return env.access end
        end
        return assert(loadfile(root..name, "t", env))()
    end
    function env.add(side,bot)
        local pl={side=side,plays={},updates=0}
        function pl:IsPlayer() return true end
        function pl:IsBot() return bot or false end
        function pl:Team() return self.side end
        function pl:Alive() return not self.dead end
        function pl:IsObserver() return self.observer or false end
        function pl:EmitSound(path,level,pitch,volume,channel)
            assert(level==100 and volume==1 and channel==0)
            self.plays[#self.plays+1]={path=path,pitch=pitch,time=now}
        end
        roster[#roster+1]=pl
        return pl
    end
    function env.tick(t)
        now=t
        hooks.Think.PH_AutoTaunts()
    end
    function env.event(event,...)
        for _,fn in pairs(hooks[event] or {}) do fn(...) end
    end
    function env.play(pl,token)
        input={{16,token or pl.token},{10,1},{8,125}}
        receivers.PH_TauntPlay(34,pl)
    end
    env.include("sv_taunts.lua")
    assert(not receivers.PH_TauntClock, "a client must not control its deadline")
    return env
end

-- Fretta spawns players before it marks a round active.
local s=fixture(45,3,2.5)
local prop,bot,hunter=s.add(P),s.add(P,true),s.add(H)
s.GM.active=false
s.event("PlayerSpawn",prop)
s.tick(100)
assert(not prop.auto or prop.auto==0)
s.GM.active=true
s.tick(101)
assert(prop.auto==146 and prop.manual==0 and hunter.updates==0)
local initial=prop.updates
for t=102,145 do s.tick(t) end
assert(prop.updates==initial and #prop.plays==0 and #bot.plays==0)
local expected=146
for i=1,6 do
    s.tick(expected)
    for _,pl in ipairs({prop,bot}) do
        assert(#pl.plays==i and pl.plays[i].pitch==100 and pl.plays[i].time==expected)
        if i>1 then assert(pl.plays[i].path~=pl.plays[i-1].path, "repeat across a shuffle") end
        if i%3==0 then
            local seen={}
            for j=i-2,i do seen[pl.plays[j].path]=true end
            for j=1,3 do assert(seen["phe_taunts/"..j..".ogg"], "repeat before bag exhausted") end
        end
    end
    expected=expected+2.5+45
    assert(prop.auto==expected and prop.manual==0)
    s.tick(expected-0.5)
    assert(#prop.plays==i and #bot.plays==i and #hunter.plays==0)
end

-- Two humans joining at different times keep separate deadlines and packets.
s=fixture(5,2,1)
prop=s.add(P)
s.tick(100)
local late=s.add(P)
s.tick(102)
assert(prop.auto==105 and late.auto==107 and prop.updates==1 and late.updates==1)
s.tick(105)
assert(#prop.plays==1 and #late.plays==0 and late.updates==1)
s.event("PlayerDisconnected",late)
late.removed=true
s.tick(107)
assert(#late.plays==0 and prop.auto==111)

-- Opening, stale clicks and cooldown rejection cannot postpone the next sound.
s=fixture(5,1,4)
prop=s.add(P)
s.tick(100)
s.tick(103)
s.GM:OpenTauntMenu(prop)
s.play(prop,prop.token+1)
assert(prop.auto==105 and #prop.plays==0)
s.play(prop)
assert(prop.auto==108 and prop.manual==105 and prop.plays[1].pitch==125)
s.tick(104)
s.play(prop)
assert(prop.auto==108 and #prop.plays==1)
s.tick(108)
assert(#prop.plays==2 and prop.auto==117)
s.tick(109)
s.play(prop)
assert(#prop.plays==3 and prop.auto==117, "manual reset cut short the auto clip")
s.AUTO_TAUNT_DELAY=1
s.tick(110)
assert(prop.auto==113, "respect the playing clip when changing the interval")
s.tick(113)
assert(#prop.plays==4 and prop.auto==118)
s.AUTO_TAUNT_DELAY=0
s.tick(114)
s.tick(150)
assert(prop.auto==0 and #prop.plays==4)
s.play(prop)
assert(#prop.plays==5 and prop.auto==0 and prop.manual==152)
s.AUTO_TAUNT_DELAY=600
s.tick(151)
assert(prop.auto==751)
s.AUTO_TAUNT_DELAY=30
s.tick(152)
assert(prop.auto==182)

-- Ineligible players must not play even if the deadline has already arrived.
for _,state in ipairs({"dead","observer","hunter","between","generation","removed","respawn","team"}) do
    s=fixture(3,1,0)
    prop=s.add(P)
    s.tick(100)
    if state=="hunter" then prop.side=H
    elseif state=="between" then s.GM.active=false
    elseif state=="generation" then s.GM.PHRoundGeneration=8
    elseif state=="respawn" then s.event("PlayerSpawn",prop)
    elseif state=="team" then s.event("OnPlayerChangedTeam",prop)
    else prop[state]=true end
    s.tick(103)
    assert(#prop.plays==0,state.." leaked a stale taunt")
    if state~="removed" then
        prop.dead,prop.observer,prop.side,s.GM.active=false,false,P,true
        s.tick(104)
        assert(prop.auto>=106 and #prop.plays==0, "fresh interval after "..state)
        s.tick(prop.auto)
        assert(#prop.plays==1,state.." did not rearm")
    end
end

s=fixture(45,0)
prop=s.add(P)
s.tick(100)
s.tick(200)
assert(#prop.plays==0 and (not prop.auto or prop.auto==0), "empty pack advertised playback")

-- Manual-only taunts still get their HUD cooldown. Removing the last Auto
-- permission clears the timer even when the clip is still playing.
s=fixture(3,1,6)
prop=s.add(P)
local enabled=s.access.auto
s.tick(100)
s.tick(103)
assert(#prop.plays==1 and prop.auto==112)
s.access.auto={}
s.tick(104)
assert(prop.auto==0)
s.GAMEMODE:OpenTauntMenu(prop)
s.play(prop)
assert(prop.manual==106 and prop.auto==0 and #prop.plays==2)
s.access.auto=enabled
s.tick(105)
assert(prop.auto==112, "enabling auto overlapped an existing clip")
s.tick(112)
assert(#prop.plays==3)
s=fixture(5,1,1)
prop=s.add(P)
s.tick(100)
assert(prop.auto==105)
s.GM.disabled=true
s.event("PHFeatureChanged","taunts",false)
assert(prop.auto==0 and not prop.PHAutoTaunt)
s.tick(106)
assert(#prop.plays==0 and not prop.PHAutoTaunt)
s.GM.disabled=false
s.event("PHFeatureChanged","taunts",true)
s.tick(107)
assert(prop.auto==112 and #prop.plays==0)
s.tick(112)
assert(#prop.plays==1)

-- Ten scheduler passes during the initial countdown. Each Prop should
-- receive exactly one owner clock, even when the whole team joins at once.
s=fixture(45,1,1)
local roster={}
for i=1,32 do roster[i]=s.add(i<=16 and P or H) end
for i=0,9 do s.tick(100+i*0.11) end
for i,pl in ipairs(roster) do
    assert(pl.updates==(i<=16 and 1 or 0) and #pl.plays==0)
end
if arg and arg[1]=="--benchmark" then
    print(("Auto taunts (32 players x 10 passes): %d GetAll calls, %d round reads"):format(s.GM.lists,s.GM.roundReads))
else
    assert(s.GM.lists==0 and s.GM.roundReads==10)
end

-- A synchronous sound hook ends the round before the next due player.
roster[1].EmitSound=function() s.GM.active=false end
s.tick(145)
for i=2,16 do
    assert(#roster[i].plays==0 and roster[i].auto==0)
end
print("PASS automatic taunts, owner clocks, shuffle, bots, manual resets, live intervals and cancellations")
