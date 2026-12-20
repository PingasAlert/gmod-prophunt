-- Lua 5.4. Exercise the round boundary and rotation independently of the ballot UI.
local root = "addons/prophunt_original/gamemodes/"
local gm, pool, humans, current, now
local flags, commands, hooks, timers, announcements, changed, ballot
local vars = {fretta_voting_enabled=true, fretta_voting_gamemode=true,
    fretta_votetime=20, fretta_votesneeded=0.75, fretta_votegraceperiod=30}
local function actor(id,bot)
    return {Nick=function() return "Player "..id end,
        IsPlayer=function() return true end, IsBot=function() return bot end,
        SetNWBool=function(self,k,v) self[k]=v end, GetNWBool=function(self,k) return self[k] end,
        ConCommand=function(self,cmd) assert(cmd=="-showscores") self.released=true end}
end
local function start(files,name)
    pool,current,now=files,name,0
    flags,commands,hooks,timers,announcements={},{},{},{},{}
    humans,changed,ballot={actor(1),actor(2),actor(3),actor(4)},nil,nil
    gm={VotingDelay=5,BaseClass={HasReachedRoundLimit=function(_,n) return n>10 end}}
    function gm:PHStartBallot(maps,seconds,finish)
        assert(not ballot and #maps>=2 and #maps<=12)
        ballot={maps=maps,seconds=seconds,finish=finish}
        return true
    end
    local env=setmetatable({
        GM=gm, GAMEMODE=gm, HUD_PRINTTALK=3,
        math=setmetatable({Clamp=function(n,lo,hi) return math.min(hi,math.max(lo,n)) end},{__index=math}),
        engine={ActiveGamemode=function() return "prop_hunt" end},
        game={GetMap=function() return current end},
        file={Find=function(pattern,area)
            assert(pattern=="maps/*.bsp" and area=="GAME")
            return pool,{}
        end},
        hook={Add=function(event,_,fn) hooks[event]=fn end},
        concommand={Add=function(k,fn) commands[k]=fn end},
        player={GetHumans=function() return humans end},
        IsValid=function(pl) return pl~=nil end,
        CurTime=function() return now end,
        SetGlobalBool=function(k,v) flags[k]=v end,
        PrintMessage=function(_,line) announcements[#announcements+1]=line end,
        GetConVar=function(k)
            assert(vars[k]~=nil,k)
            return {GetFloat=function() return vars[k] end,GetBool=function() return vars[k] end}
        end,
        timer={Create=function(k,d,n,fn)
            assert(n==1 and not timers[k])
            timers[k]={fn=fn,delay=d}
        end},
        gamemode={Call=function(event,voting)
            assert(event=="OnEndOfGame" and gm.IsEndOfGame and flags.IsEndOfGame)
            gm.endingWithVote=voting
        end},
        RunConsoleCommand=function(k,v)
            assert(k=="changelevel" and not changed,"unexpected gamemode switch or duplicate map change")
            changed=v
        end
    },{__index=_G})
    assert(loadfile(root.."prop_hunt/gamemode/sv_map_vote.lua","t",env))()
    hooks.InitPostEntity()
end
local function fire(k,delay)
    local t=assert(timers[k],k)
    assert(t.delay==delay)
    timers[k]=nil
    t.fn()
end
local function finish()
    gm:EndOfGame(true)
    gm:EndOfGame(true)
    fire("PH_MapVoteStart",5)
    for _,pl in ipairs(humans) do assert(pl.released) end
end

start({"gm_flatgrass.bsp","gm_construct.bsp"},"gm_construct")
assert(not flags.PH_MapVoteAvailable and gm:HasReachedRoundLimit(11))
finish()
assert(not ballot and changed=="gm_construct")
for _,map in ipairs({"ph_only","gm_construct"}) do
    start({"ph_only.bsp","gm_construct.bsp"},map)
    commands.voteforchange(humans[1])
    assert(not flags.PH_MapVoteAvailable and not humans[1].WantsVote)
    finish()
    assert(not ballot and changed=="ph_only")
end

local files={"ph_box.bsp","cs_hall.bsp","PH_BOX.bsp","de-yard.bsp","de_mill-2.bsp",
    "gm_construct.bsp","ph_bad;quit.bsp","ph_../bad.bsp","ph_.bsp","ph_box.bsp.bak"}
start(files,"ph_box")
assert(flags.PH_MapVoteAvailable and table.concat(gm.PHMapPool,",")=="cs_hall,de_mill-2,ph_box")
commands.voteforchange(nil)
commands.voteforchange(actor(5,true))
vars.fretta_voting_gamemode=false
commands.voteforchange(humans[1])
assert(#announcements==0 and not humans[1].WantsVote)
vars.fretta_voting_gamemode=true
for i=1,3 do commands.voteforchange(humans[i]) end
commands.voteforchange(humans[1])
assert(#announcements==3 and not gm:HasReachedRoundLimit(2),"duplicate or grace period")
now=30
assert(gm:HasReachedRoundLimit(2) and not gm.IsEndOfGame and not ballot,"exact quorum at break")
table.remove(humans,1)
assert(not gm:HasReachedRoundLimit(2),"disconnected voter counted")
commands.voteforchange(humans[3])
finish()
assert(gm.endingWithVote and ballot.seconds==20 and not changed)
ballot.finish("de_mill-2")
assert(not changed)
fire("PH_MapVoteChange",5)
assert(changed=="de_mill-2")

local many={}
for i=1,50 do many[i]="ph_room"..i..".bsp" end
start(many,"ph_room8")
finish()
local seen={}
for _,map in ipairs(ballot.maps) do assert(not seen[map]) seen[map]=true end
assert(#ballot.maps==12 and seen.ph_room8)
ballot.finish(ballot.maps[1])
pool={"cs_remaining.bsp"}
fire("PH_MapVoteChange",5)
assert(changed=="cs_remaining","removed map was launched")

start(files,"ph_box")
vars.fretta_voting_enabled=false
commands.voteforchange(humans[1])
assert(not humans[1].WantsVote)
finish()
assert(not ballot and changed=="cs_hall")
start(files,"cs_hall")
finish()
assert(not ballot and changed=="de_mill-2","disabled voting must cycle past the first two maps")
vars.fretta_voting_enabled=true
start(files,"ph_box")
gm:EndOfGame(true)
pool={"ph_box.bsp"}
hooks.OnReloaded()
fire("PH_MapVoteStart",5)
assert(not ballot and changed=="ph_box","lost all alternatives while the scores were showing")
start(files,"ph_box")
humans={}
now=40
assert(not gm:HasReachedRoundLimit(1))
finish()
assert(not ballot and changed=="cs_hall")
print("PASS original map pool, zero/one map skips, early requests, quorum, grace, disabled vote and safe transition")
