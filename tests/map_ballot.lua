-- Lua 5.4. Exercise the server's real net handlers and timer callbacks.
local src = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_map_ballot.lua"
local gm, now, active = {}, 100, false
local channels, handlers, timers, events = {}, {}, {}, {}
local input, packet, sent, total = {}, nil, {}, 0
local function actor(role)
    return {IsPlayer=function() return role ~= "entity" end, IsBot=function() return role == "bot" end,
        IsConnected=function(self) return not self.offline end, invalid=role == "invalid"}
end
local a, b, c, bot = actor(), actor(), actor(), actor("bot")
local humans = {a, b}
local env = setmetatable({
    GM=gm, GAMEMODE=gm, RealTime=function() return now end, CurTime=function() return now end,
    IsValid=function(pl) return pl and not pl.invalid end,
    player={GetHumans=function() return humans end}, game={GetMap=function() return "PH_home" end},
    SetGlobalBool=function(name,value) assert(name=="InGamemodeVote" and value) active=true end,
    util={AddNetworkString=function(name) channels[name]=true end},
    hook={Add=function(event,_,fn) events[event]=fn end},
    timer={Create=function(name,delay,reps,fn)
        assert(reps==1 and not timers[name],"replaced a pending timer")
        timers[name]={due=now+delay,run=fn}
    end},
    math=setmetatable({}, {__index=math})
}, {__index=_G})
env.net = {
    Receive=function(name,fn) handlers[name]=fn end,
    ReadUInt=function(bits)
        assert(bits==(#input==2 and 32 or 8), "request field width")
        return assert(table.remove(input,1), "read past request")
    end,
    Start=function(name) assert(active and name=="PH_MapVoteState" and not packet) packet={} end,
    WriteUInt=function(n,bits)
        assert(bits==(#packet==0 and 32 or #packet<5 and 8 or 16) and n>=0 and n<2^bits)
        packet[#packet+1]=n
    end,
    WriteFloat=function(n) assert(#packet==1) packet[2]=n end,
    WriteString=function(s) assert(#packet>=5 and #packet%2==1) packet[#packet+1]=s end,
    Send=function(pl)
        assert(pl:IsConnected() and not pl:IsBot() and #packet==5+packet[5]*2)
        sent[pl], packet, total = packet, nil, total+1
    end
}
local function loadServer() assert(loadfile(src,"t",env))() end
loadServer()
assert(channels.PH_MapVoteState and channels.PH_MapVoteCast and channels.PH_MapVoteSync)
local function sync(pl,bits) handlers.PH_MapVoteSync(bits or 0,pl) end
local function cast(pl,choice,id,bits)
    input={id or gm.PHBallot.id,choice}
    handlers.PH_MapVoteCast(bits or 40,pl)
end
local function fire(name)
    local t=assert(timers[name])
    now=math.max(now,t.due)
    timers[name]=nil
    t.run()
    return t.run
end
local finish, update = "PH.MapVoteFinish", "PH.MapVoteUpdate"
local maps = {"ph_home","ph_other","ph_last"}
local result
local function won(name)
    assert(not result and sent[a][4]>0 and sent[a][2]==now+5,"expected a single published result")
    result=name
end
local function check(pl,choice,winner,counts)
    local p=assert(sent[pl])
    assert(p[1]==gm.PHBallot.id and p[2]==gm.PHBallot.deadline and p[3]==choice and p[4]==winner)
    assert(p[5]==#maps)
    for i,map in ipairs(maps) do assert(p[4+i*2]==map and p[5+i*2]==counts[i]) end
end
sync(a) cast(a,1,12)
assert(total==0 and gm:PHStartBallot(maps,20,won))
assert(total==2 and sent[a][2]==120 and timers[finish].due==120)
check(a,0,0,{0,0,0}) check(b,0,0,{0,0,0})
local id=sent[a][1]
local offline=actor()
offline.offline=true
for _,pl in ipairs({bot,actor("entity"),actor("invalid"),offline}) do sync(pl) cast(pl,3) end
for _,bits in ipairs({0,32,39,41,48}) do cast(a,1,id,bits) end
sync(a,1) cast(a,2,id+1) cast(a,0) cast(a,4) cast(a,255)
assert(not timers[update] and total==2)
cast(a,2) cast(a,1) cast(b,2)
assert(total==2)
fire(update)
check(a,2,0,{0,2,0}) check(b,2,0,{0,2,0})
humans[3]=c
sync(c) sync(c)
assert(total==5,"late join sync must be private and throttled")
check(c,0,0,{0,2,0})
now=101
cast(b,2)
assert(not timers[update],"duplicate vote rebroadcast")
cast(a,3) cast(c,1)
loadServer()
assert(not gm:PHStartBallot(maps,15,won) and gm.PHBallot.id==id)
fire(update)
check(a,3,0,{1,1,1}) check(c,1,0,{1,1,1})
events.PlayerDisconnected(b)
b.offline=true
fire(update)
check(a,3,0,{1,0,1})
now=120
cast(a,1)
assert(not timers[update],"accepted a vote at the deadline")
local draws=0
env.math.random=function(n) assert(n==2) draws=draws+1 return 2 end
local oldFinish=fire(finish)
assert(draws==1 and result=="ph_last")
check(a,3,3,{1,0,1}) check(c,1,3,{1,0,1})
events.PlayerDisconnected(c)
c.offline=true
b.offline=false
sync(b) cast(b,2) oldFinish()
assert(not timers[update] and draws==1 and not gm:PHStartBallot(maps,20,won))
check(b,0,3,{1,0,1}) -- Final counts survive a disconnect during the result screen.

-- Simulate a new map. Without votes the current map is excluded, even for mixed case.
gm.PHBallot, result, env.math.random = nil,nil,nil
assert(gm:PHStartBallot(maps,10,won))
oldFinish()
assert(not result)
env.math.random=function(n) assert(n==2) return 1 end
fire(finish)
assert(result=="ph_other")
check(a,0,2,{0,0,0})

-- A last-moment replay vote counts even if the batched update hasn't run yet.
gm.PHBallot, result, env.math.random = nil,nil,nil
for i=4,12 do maps[i]="ph_test"..i end
assert(gm:PHStartBallot(maps,10,won))
env.math.random=function() error("drew lots for a clear winner") end
now=gm.PHBallot.deadline-0.01
cast(a,1)
fire(finish)
local locked=total
fire(update)
assert(result=="ph_home" and total==locked)
check(a,1,1,{1,0,0,0,0,0,0,0,0,0,0,0})
print("PASS map ballot protocol, eligibility, changing votes, late joins, ties, replay and result lock")
