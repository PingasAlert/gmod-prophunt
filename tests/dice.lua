-- Run with Lua 5.4. Drive the actual roll controller with a simulated round.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P = 1, 2
local now, start, round = 100, 100, 7
local gm = {PHRoundGeneration=1, active=true}
function gm:FeatureEnabled(key) assert(key=="dice") return not self.disabled end
function gm:InRound() return self.active end
function gm:ApplyDiceMovement(pl, effect)
    assert(not pl.movement, "movement stacked")
    if not effect.speed and not effect.jump then return end
    pl.movement = effect
    return function()
        assert(pl.movement == effect, "stale or duplicate cleanup")
        pl.movement = nil
        pl.restored = pl.restored + 1
    end
end

local roster, commands, hooks = {}, {}, {}
local channel, packet
local function clock() return now end
local function players() return roster end
local function noop() end
local env = setmetatable({
    SERVER=true, GM=gm, GAMEMODE=gm, HUNTER_FIRE_PENALTY=5, HUNTER_BLINDLOCK_TIME=30,
    IsValid=function(pl) return pl and not pl.removed end,
    CurTime=clock, RealTime=clock, PrintMessage=noop, HUD_PRINTTALK=3,
    GetGlobalInt=function(key) assert(key=="RoundNumber") return round end,
    GetGlobalFloat=function(key) assert(key=="RoundStartTime") return start end,
    player={GetAll=players, GetHumans=players},
    hook={Add=function(event, key, fn)
        hooks[event] = hooks[event] or {}
        hooks[event][key] = fn
    end},
    concommand={Add=function(name, fn) commands[name]=fn end},
    util={AddNetworkString=function(name) channel=name end},
    net={
        Start=function(name) assert(name=="PH_DiceState" and name==channel) packet={} end,
        WriteUInt=function(n,bits)
            assert((#packet==0 and bits==16 and n==round) or (#packet==1 and bits==4 and n>=0 and n<=8))
            packet[#packet+1]=n
        end,
        WriteFloat=function(n)
            assert(#packet==2 or #packet==3)
            packet[#packet+1]=n
        end,
        Send=function(pl)
            assert(#packet==4 and pl:IsPlayer())
            pl.state, packet = packet, nil
        end
    }
}, {__index=_G})
function env.include(name) return assert(loadfile(root..name,"t",env))() end
function string.Trim(text) return text:match("^%s*(.-)%s*$") end
local function add(side, id)
    local pl={side=side, id=id, restored=0}
    function pl:IsPlayer() return true end
    function pl:IsBot() return self.bot or false end
    function pl:Alive() return not self.dead end
    function pl:IsObserver() return self.observer or false end
    function pl:Team() return self.side end
    function pl:SteamID64() return self.steam or (self.lan and "0" or "7656119800000000"..id) end
    function pl:UserID() return id end
    function pl:Nick() return "Player"..id end
    function pl:ChatPrint(text) self.message=text end
    roster[#roster+1]=pl
    return pl
end
local function fire(event,...)
    for _,fn in pairs(hooks[event] or {}) do
        local result=fn(...)
        if result~=nil then return result end
    end
end
local function advance(seconds)
    now=now+seconds
    fire("Think")
end

-- CreateTeams runs after gamemode scripts are included.
math.randomseed(553)
env.include("sh_dice.lua")
env.include("sv_accounts.lua")
env.include("sv_dice.lua")
env.TEAM_HUNTERS,env.TEAM_PROPS=H,P
local dice=gm.PHDice
assert(dice.duration==12 and dice.cooldown==60 and #dice.effects==8)
local function pool(side, penalty, expected)
    local ids=dice.choices(side, penalty)
    table.sort(ids)
    assert(table.concat(ids)==expected, "wrong eligible rolls")
end
pool(P,5,"123456")
pool(H,5,"123478")
pool(H,0,"1234")
pool(1002,5,"")
local function roll(pl,command)
    pl.state=nil
    if command and command:sub(1,1)=="!" then
        assert(fire("PlayerSay",pl,command)=="")
    else
        commands[command or "ph_rtd"](pl)
    end
    local s=assert(pl.state, "owner did not get a roll")
    assert(s[2]~=0 and s[3]==now+12 and s[4]==now+60)
    assert(gm:GetDiceEffect(pl)==dice.effects[s[2]])
    return s[2]
end
local function rejected(pl)
    assert(not gm:RollDice(pl))
    assert(not gm:GetDiceEffect(pl), "ineligible roll")
end

local prop, hunter=add(P,1),add(H,2)
assert(fire("PlayerSay",prop,"!roll someone")==nil)
commands.rtd(nil)
advance(29)
rejected(prop)
rejected(hunter)
advance(1)
gm.active=false
rejected(prop)
gm.active=true
gm.IsEndOfGame=true
advance(1)
rejected(prop)
gm.IsEndOfGame=false
hunter.bot=true
rejected(hunter)
hunter.bot=false
hunter.PHHunterHiding=true
rejected(hunter)
hunter.PHHunterHiding=nil
prop.dead=true
advance(1)
rejected(prop)
prop.dead,prop.observer=false,true
advance(1)
rejected(prop)
prop.observer,prop.side=false,1002
advance(1)
rejected(prop)
prop.side=P
advance(2)

-- Neither repeated commands nor a second player can replace an active roll.
local first=roll(prop,"!roll")
assert(not hunter.state, "a different player received the roll")
local initial=prop.state
assert(not gm:RollDice(prop) and prop.state==initial, "duplicate request sent an extra reply")
roll(hunter,"!rtd")
advance(2)
commands.rtd(prop)
assert(gm:GetDiceEffect(prop)==dice.effects[first])
advance(9.9)
assert(gm:GetDiceEffect(prop))
advance(0.1)
assert(not gm:GetDiceEffect(prop) and not prop.movement)
rejected(prop)
advance(47.75)
rejected(prop)
advance(0.25)
roll(prop,"rtd")
gm:ClearDiceEffect(prop)
assert(not gm:GetDiceEffect(prop) and not prop.movement)
assert(prop.state[2]==0 and prop.state[3]==0 and prop.state[4]==now+60)
advance(1)
rejected(prop)

-- The same Steam account cannot reset its cooldown through a lifecycle event.
for _,event in ipairs({"PostPlayerDeath","PlayerSpawn","OnPlayerChangedTeam","OnReloaded","PlayerDisconnected"}) do
    advance(59)
    roll(prop)
    local before, moved=prop.restored,prop.movement
    if event=="OnPlayerChangedTeam" then prop.side=H end
    fire(event,prop,P,H)
    assert(not prop.movement and not gm:GetDiceEffect(prop),event.." left an effect")
    assert(prop.restored==before+(moved and 1 or 0))
    if event=="PlayerDisconnected" then
        prop.removed=true
        table.remove(roster,1)
        prop=add(P,1)
        fire("PlayerSpawn",prop)
        assert(prop.state[2]==0 and prop.state[4]==now+60, "missing reconnect cooldown")
    end
    advance(1)
    rejected(prop)
end
advance(59)
roll(prop)
roll(hunter)
gm.active=false
gm:ResetDiceEffects()
assert(not gm:GetDiceEffect(prop) and not gm:GetDiceEffect(hunter))
round,start,gm.PHRoundGeneration=round+1,now,gm.PHRoundGeneration+1
gm:ResetDiceEffects()
gm.active=true
advance(31)
rejected(prop)
rejected(hunter)

-- Interleave two players so a shared shuffle or shared cooldown fails.
local a,b=add(P,3),add(P,4)
local function cycle(people, expected)
    local seen={}
    for _,pl in ipairs(people) do seen[pl]={} end
    for i=1,#expected do
        for _,pl in ipairs(people) do
            local id=roll(pl)
            assert(expected:find(tostring(id),1,true) and not seen[pl][id], "ineligible or repeated effect")
            seen[pl][id]=true
            assert((pl.movement~=nil)==(id<=4))
        end
        advance(60)
    end
end
cycle({a,b},"123456")
assert(a.restored==4 and b.restored==4)
local c=add(H,5)
cycle({c},"123478")
roll(c)
advance(60)
env.HUNTER_FIRE_PENALTY=0
cycle({c},"1234")

-- A missing Steam ID must not give every LAN player the same cooldown.
local d,e=add(H,6),add(H,7)
d.lan,e.lan=true,true
roll(d)
roll(e)
gm.PHRoundGeneration=gm.PHRoundGeneration+1
assert(not gm:GetDiceEffect(d) and not gm:GetDiceEffect(e), "stale round state")
assert(d.restored==1 and e.restored==1)
d.lan=false
fire("PlayerAuthed",d)
fire("PlayerDisconnected",d)
local resumed=add(H,6)
fire("PlayerSpawn",resumed)
assert(resumed.state[4]==now+60 and #gm.PHDicePlayers[resumed:SteamID64()][H]==3,
    "authentication before disconnect must preserve the cooldown and remaining bag")
rejected(resumed)
local test=add(P,8)
roll(test)
local cooldown=test.state[4]
gm.disabled=true
fire("PHFeatureChanged","dice",false)
assert(not test.movement and test.state[2]==0 and test.state[4]==cooldown)
rejected(test)
gm.disabled=false
fire("PHFeatureChanged","dice",true)
rejected(test)
advance(60)
roll(test)

-- Two unverified clients must get independent rolls. Steam can resolve
-- between actions even if the server did not see PlayerAuthed.
local x,y=add(P,9),add(H,10)
x.steam,y.steam="00000000000000000","00000000000000000"
roll(x)
roll(y)
x.steam=""
advance(1)
assert(not gm:RollDice(x))
x.steam="76561198123456789"
assert(not gm:RollDice(x) and x.state[4]==now+59)
local account=gm.PHDicePlayers[x.steam]
assert(#account[P]==5)
fire("PlayerAuthed",x)
assert(gm.PHDicePlayers[x.steam]==account and account.nextRoll==now+59)
local known=gm.PHDicePlayers[test:SteamID64()]
local bag=known[P]
known.nextRoll=now+60
y.steam=test:SteamID64()
fire("PlayerAuthed",y)
assert(gm.PHDicePlayers[y.steam]==known and known.nextRoll==now+60 and known[P]==bag and #known[H]==3,
    "preserve the longer Steam cooldown and both roles' bags")
print("PASS dice commands, role shuffles, owner clocks, cooldowns, effect expiry and lifecycle cleanup")
