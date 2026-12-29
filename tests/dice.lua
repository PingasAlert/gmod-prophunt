-- Run with Lua 5.4. Drive the actual roll controller with a simulated round.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P = 1, 2
local now, start, round = 100, 100, 7
local gm = {PHRoundGeneration=1, active=true}
function gm:FeatureEnabled(key) assert(key=="dice") return not self.disabled end
function gm:InRound() return self.active end
function gm:HasLiveDisguise(pl) return pl.ph_prop ~= nil end
function gm:ApplyDiceMovement(pl, effect)
    assert(not pl.movement, "movement stacked")
    if not effect.speed and not effect.jump and not effect.gravity then return end
    pl.movement = effect
    return function()
        assert(pl.movement == effect, "stale or duplicate cleanup")
        pl.movement = nil
        pl.restored = pl.restored + 1
    end
end

local roster, commands, hooks = {}, {}, {}
local channels, packet, receivers = {}, nil, {}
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
    file={Exists=function() return false end},
    util={AddNetworkString=function(name) channels[name]=true end},
    net={
        Receive=function(name,fn) receivers[name]=fn end,
        Start=function(name) assert(name=="PH_DiceState" and channels[name]) packet={} end,
        WriteUInt=function(n,bits)
            assert((#packet==0 and bits==16 and n==round) or (#packet==1 and bits==4 and n>=0 and n<=15)
                or (#packet==4 and bits==6 and packet[2]==15 and n>=15 and n<=46))
            packet[#packet+1]=n
        end,
        WriteFloat=function(n)
            assert(#packet==2 or #packet==3)
            packet[#packet+1]=n
        end,
        Send=function(pl)
            assert(#packet==(packet[2]==15 and 5 or 4) and pl:IsPlayer())
            pl.state, packet = packet, nil
        end
    }
}, {__index=_G})
function env.include(name) return assert(loadfile(root..name,"t",env))() end
function string.Trim(text) return text:match("^%s*(.-)%s*$") end
local function add(side, id)
    local pl={side=side, id=id, restored=0, hp=50, ph_prop={health=50,max_health=100}}
    function pl:Health() return self.hp end
    function pl:SetHealth(value) self.hp=value end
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
local movement=gm.ApplyDiceMovement
env.include("sv_dice_effects.lua")
gm.ApplyDiceMovement=movement
env.include("sv_dice.lua")
env.TEAM_HUNTERS,env.TEAM_PROPS=H,P
local dice=gm.PHDice
assert(dice.duration==12 and dice.cooldown==60 and #dice.effects==14)
local propIDs={1,2,3,4,5,6,9,10,13,14}
local hunterIDs={1,2,3,4,7,8,9,10,11,12}
local noPenaltyIDs={1,2,3,4,9,10,11,12}
local function pool(side, penalty, expected)
    local ids=dice.choices(side, penalty)
    table.sort(ids)
    assert(table.concat(ids,",")==table.concat(expected,","), "wrong eligible rolls")
end
pool(P,5,propIDs)
pool(H,5,hunterIDs)
pool(H,0,noPenaltyIDs)
pool(1002,5,{})
local function roll(pl,command)
    pl.state=nil
    if command and command:sub(1,1)=="!" then
        assert(fire("PlayerSay",pl,command)=="")
    else
        commands[command or "ph_rtd"](pl)
    end
    local s=assert(pl.state, "owner did not get a roll")
    local id=gm.PHDicePlayers[gm:PropHuntAccountID(pl) or pl][pl:Team()].last
    assert(s[4]==now+60)
    if s[2]==0 then
        assert(dice.effects[id].health and s[3]==0 and not gm:GetDiceEffect(pl) and not pl.movement)
        assert(pl.message:find("HP.") and not pl.message:find("12s"))
    else
        assert((s[5] or s[2])==id and s[3]==now+12 and gm:GetDiceEffect(pl)==dice.effects[id])
    end
    return id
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
    local allowed={}
    for _,id in ipairs(expected) do allowed[id]=true end
    for _,pl in ipairs(people) do seen[pl]={} end
    for i=1,#expected do
        for _,pl in ipairs(people) do
            local id=roll(pl)
            assert(allowed[id] and not seen[pl][id], "ineligible or repeated effect")
            seen[pl][id]=true
            assert((pl.movement~=nil)==(id<=4 or id==13 or id==14))
        end
        advance(60)
    end
end
cycle({a,b},propIDs)
assert(a.restored==6 and b.restored==6)
local c=add(H,5)
cycle({c},hunterIDs)
roll(c)
advance(60)
env.HUNTER_FIRE_PENALTY=0
cycle({c},noPenaltyIDs)

-- A missing Steam ID must not give every LAN player the same cooldown.
local d,e=add(H,6),add(H,7)
d.lan,e.lan=true,true
roll(d)
roll(e)
gm.PHRoundGeneration=gm.PHRoundGeneration+1
assert(not gm:GetDiceEffect(d) and not gm:GetDiceEffect(e), "stale round state")
assert(not d.movement and not e.movement)
d.lan=false
fire("PlayerAuthed",d)
fire("PlayerDisconnected",d)
local resumed=add(H,6)
fire("PlayerSpawn",resumed)
assert(resumed.state[4]==now+60 and #gm.PHDicePlayers[resumed:SteamID64()][H]==#noPenaltyIDs-1,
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
assert(#account[P]==#propIDs-1)
fire("PlayerAuthed",x)
assert(gm.PHDicePlayers[x.steam]==account and account.nextRoll==now+59)
local known=gm.PHDicePlayers[test:SteamID64()]
local bag=known[P]
known.nextRoll=now+60
y.steam=test:SteamID64()
fire("PlayerAuthed",y)
assert(gm.PHDicePlayers[y.steam]==known and known.nextRoll==now+60 and known[P]==bag and #known[H]==#noPenaltyIDs-1,
    "preserve the longer Steam cooldown and both roles' bags")

-- Bias only the simulated shuffle. Rolls still run through the actual command.
local function force(pl,index,ids)
    local bag={index,size=#ids}
    gm.PHDicePlayers[pl:SteamID64()]={nextRoll=0,[pl:Team()]=bag}
    assert(roll(pl)==index)
end
local owner=add(P,11)
owner.steam="76561198000000011"
owner.hp,owner.ph_prop.health=100,100
force(owner,9,propIDs)
assert(owner.movement and owner.movement.speed==1.15 and owner.hp==100)
assert(owner.message:find("15%% faster") and not gm:RollDice(owner))
advance(60)
owner.hp,owner.ph_prop.health=1,1
force(owner,10,propIDs)
assert(owner.movement and owner.movement.speed==0.85 and owner.hp==1)
assert(owner.message:find("15%% slower"))
advance(60)
force(owner,9,propIDs)
assert(owner.hp==16 and owner.ph_prop.health==16 and not gm:RollDice(owner))
advance(60)
force(owner,10,propIDs)
assert(owner.hp==1 and owner.ph_prop.health==1 and not gm:RollDice(owner))
for _,event in ipairs({"PostPlayerDeath","OnPlayerChangedTeam","RoundEnd"}) do
    advance(60)
    force(owner,13,propIDs)
    assert(owner.movement.gravity==0.85)
    if event=="RoundEnd" then gm:ResetDiceEffects() else fire(event,owner) end
    assert(not owner.movement and not gm:GetDiceEffect(owner))
end

-- Host-defined pairs are atomic and use only known effects. Install on
-- the server first, then deliver the profile to a separate client table.
local pairsList={
    {role="hunters",effect="outgoing",percent=10,benefit="Sharp",drawback="Blunt"},
    {role="props",effect="gravity",percent=25,benefit="Cloud",drawback="Steel"},
    {role="both",effect="speed",percent=5,benefit="Dash",drawback="Tired"}
}
local sample="[profile]"
env.util.JSONToTable=function(raw) if raw==sample then return pairsList end end
env.file.Exists=function(path,where) return path=="prop_hunt/dice.json" and where=="DATA" end
env.file.Read=function() return sample end
env.include("sv_dice.lua")
pool(H,0,{1,2,3,4,9,10,11,12,15,16,19,20})
pool(P,0,{1,2,3,4,5,6,9,10,13,14,17,18,19,20})
local custom=dice.effects
assert(#custom==20 and custom[15].outgoing==1.1 and custom[18].gravity==1.25 and custom[20].speed==0.95)
-- A gap must not silently drop later pairs or replace the active profile.
local valid=pairsList
for _,sparse in ipairs({{valid[1],nil,valid[2],valid[3]}, {valid[1],[15]=valid[2]}}) do
    pairsList=sparse
    assert(not dice.loadPairs(sample) and dice.effects==custom)
end
pairsList=valid
for _,change in ipairs({{"role","props"},{"role","all"},{"effect","lua"},{"percent",31},
    {"percent",4},{"percent",10.1},{"benefit","hot shot"},{"benefit","Tired"},{"drawback",""},
    {"benefit","Unreasonably long label"},{"drawback","text\n"},{"unknown",true}}) do
    local key,value=table.unpack(change)
    local old=pairsList[1][key]
    pairsList[1][key]=value
    assert(not dice.loadPairs(sample) and dice.effects==custom)
    pairsList[1][key]=old
end
assert(not dice.loadPairs(string.rep("[",4097)) and not dice.loadPairs("[broken"))
local sync=receivers.PH_DiceCatalog
local sent,reply=0
local net=env.net
env.net={Start=function(name) assert(name=="PH_DiceCatalog") end,
    WriteString=function(raw) reply=raw end, Send=function(who) assert(who==owner) sent=sent+1 end}
sync(8,owner)
assert(sent==0)
sync(0,owner)
sync(0,owner)
assert(sent==1 and reply==sample)
env.net=net

local client,receive={},{}
local clientEnv=setmetatable({GM=client,GAMEMODE=client,CLIENT=true,
    LocalPlayer=function() return owner end,hook={Add=noop},net={
        Receive=function(name,fn) receive[name]=fn end,
        ReadString=function() return reply end,
        ReadUInt=function(bits)
            local i=6-#packet
            assert(bits==({16,4,0,0,6})[i])
            return table.remove(packet,1)
        end,
        ReadFloat=function() return table.remove(packet,1) end
    }},{__index=env})
for _,file in ipairs({"sh_dice.lua","cl_derma.lua","cl_dice.lua"}) do assert(loadfile(root..file,"t",clientEnv))() end
assert(#client.PHDice.effects==14)
receive.PH_DiceCatalog()
for i,entry in ipairs(custom) do
    local row=client.PHDice.effects[i]
    assert(row.name==entry.name and row.description==entry.description and row.role==entry.role)
end
local bag={17,size=#dice.choices(P,0),profile=sample}
gm.PHDicePlayers[owner:SteamID64()]={nextRoll=0,[P]=bag}
assert(roll(owner)==17 and owner.state[2]==15 and owner.state[5]==17)
packet=owner.state
receive.PH_DiceState(90)
assert(#packet==0 and client.PHDiceState.index==17 and client.PHDiceState.deadline==now+12)
print("PASS dice commands, role shuffles, owner clocks, cooldowns, effect expiry and lifecycle cleanup")
