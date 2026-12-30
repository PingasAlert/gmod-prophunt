-- Run with Lua 5.4. Drive the actual roll controller with a simulated round.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P = 1, 2
local now, start, round = 100, 100, 7
local gm = {PHRoundGeneration=1, active=true}
dofile("tests/support/notices.lua")(gm)
function gm:FeatureEnabled(key) assert(key=="dice") return not self.disabled end
function gm:InRound() return self.active end
function gm:HasLiveDisguise(pl) return pl.ph_prop ~= nil end
function gm:ApplyDiceMovement(pl, effect)
    assert(not pl.movement, "movement stacked")
    if not effect.speed and not effect.jump and not effect.gravity and not effect.crouch then return end
    pl.movement = effect
    return function()
        assert(pl.movement == effect, "stale or duplicate cleanup")
        pl.movement = nil
        pl.restored = pl.restored + 1
    end
end

local roster, commands, hooks = {}, {}, {}
local channels, packet = {}, nil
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
    team={GetPlayers=function(side)
        local list={}
        for _,pl in ipairs(roster) do if pl:Team()==side then list[#list+1]=pl end end
        return list
    end},
    hook={Add=function(event, key, fn)
        hooks[event] = hooks[event] or {}
        hooks[event][key] = fn
    end},
    concommand={Add=function(name, fn) commands[name]=fn end},
    file={Exists=function() return false end},
    util={AddNetworkString=function(name) channels[name]=true end},
    net={
        Start=function(name) assert(name=="PH_DiceState" and channels[name]) packet={} end,
        WriteUInt=function(n,bits)
            assert((#packet==0 and bits==16 and n==round) or (#packet==1 and bits==4 and n>=0 and n<=15)
                or (#packet==4 and bits==7 and packet[2]==15 and n>=15 and n<=68))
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
    local pl={side=side, id=id, restored=0, hp=50, ph_prop={health=50,max_health=100,model="barrel"},
        x=0, speed=0, noises={}}
    function pl.ph_prop:GetModel() return self.model end
    function pl:GetPos() return self end
    function pl:DistToSqr(other) return (self.x-other.x)^2 end
    function pl:GetVelocity() return self end
    function pl:LengthSqr() return self.speed^2 end
    function pl:EmitSound(path) self.noises[#self.noises+1]=path end
    function pl:SetNWBool(key,value) assert(key=="PH_DiceMuteSteps") self.muted=value end
    function pl:GetNWBool(key) assert(key=="PH_DiceMuteSteps") return self.muted end
    function pl:GetActiveWeapon() return self.weapon end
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
assert(dice.duration==12 and dice.cooldown==60 and dice.defaultCount==36 and #dice.effects==36)
assert(dice.customRaw=="[]" and not next(dice.Disabled))
local propIDs={1,2,3,4,5,6,9,10,13,14,15,16,17,18,19,20,21,22,23,24,31,32,33,34,35,36}
local hunterIDs={1,2,3,4,7,8,9,10,11,12,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30}
local noPenaltyIDs={1,2,3,4,9,10,11,12,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30}
local function pool(side, penalty, expected)
    local ids=dice.choices(side, penalty)
    table.sort(ids)
    assert(table.concat(ids,",")==table.concat(expected,","), "wrong eligible rolls")
end
pool(P,5,propIDs)
pool(H,5,hunterIDs)
pool(H,0,noPenaltyIDs)
pool(1002,5,{})
for _,poolIDs in ipairs({propIDs,hunterIDs,noPenaltyIDs}) do
    local score, seen=0,{}
    for _,id in ipairs(poolIDs) do
        local effect=dice.effects[id]
        assert(not seen[effect.name:lower()] and #effect.name<=16 and #effect.description<=45)
        seen[effect.name:lower()]=true
        score=score+(effect.good and 1 or -1)
    end
    assert(score==0,"unbalanced packaged pool")
end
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
            assert((pl.movement~=nil)==(id<=4 or (id>=13 and id<=16)))
        end
        advance(60)
    end
end
cycle({a,b},propIDs)
assert(a.restored==8 and b.restored==8)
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
    ids=ids or dice.choices(pl:Team(),env.HUNTER_FIRE_PENALTY)
    local bag={index,signature=table.concat(ids,","),profile=dice.customRaw}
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

-- Exercise the new timed outcomes through their real life and expiry gates.
for _,index in ipairs({17,18}) do
    local count=#owner.noises
    force(owner,index)
    assert(owner.muted and fire("PlayerFootstep",owner))
    assert(#owner.noises==count+(index==18 and 1 or 0))
    if index==18 then assert(owner.noises[#owner.noises]:find("metal")) end
    fire("PostPlayerDeath",owner)
    assert(not owner.muted and not fire("PlayerFootstep",owner))
end

owner.hp,owner.ph_prop.health=50,50
force(owner,19)
for i=1,5 do
    advance(2)
    assert(owner.hp==50+i*3 and owner.ph_prop.health==owner.hp)
    advance(0)
end
advance(2)
assert(owner.hp==65 and not gm:GetDiceEffect(owner))
owner.hp,owner.ph_prop.health=3,3
force(owner,20)
advance(2)
assert(owner.hp==1 and owner.ph_prop.health==1)
owner.hp,owner.ph_prop.health=20,20
fire("OnPlayerChangedTeam",owner)
advance(4)
assert(owner.hp==20 and not gm:GetDiceEffect(owner))

local shooter=add(H,12)
shooter.steam="76561198000000012"
for _,pl in ipairs(roster) do pl.x=1000 end
owner.x,shooter.x,hunter.x=0,600,0
hunter.observer=true
force(owner,23)
advance(1)
assert(owner.message=="Sonar found 1 enemy within 600 units.")
shooter.x=601
advance(4)
assert(owner.message=="Sonar found 0 enemies within 600 units.")
hunter.observer=false
advance(4)
assert(owner.message=="Sonar found 1 enemy within 600 units.")
local count=#owner.noises
force(owner,24)
advance(1)
advance(4)
advance(4)
advance(3)
assert(#owner.noises==count+3 and not gm:GetDiceEffect(owner))

local weapon={class="weapon_smg1",count=4,max=10}
function weapon:GetClass() return self.class end
function weapon:Clip1() return self.count end
function weapon:GetMaxClip1() return self.max end
function weapon:SetClip1(value) self.count=value end
shooter.weapon=weapon
force(shooter,25)
advance(3)
assert(weapon.count==8)
advance(3)
assert(weapon.count==10)
weapon.count=15
advance(3)
assert(weapon.count==15)
force(shooter,26)
advance(3)
assert(weapon.count==11)
weapon.class,weapon.count="weapon_shotgun",2
advance(3)
assert(weapon.count==1)
advance(3)
assert(weapon.count==1)
force(shooter,25)
weapon.class="weapon_357"
advance(3)
assert(weapon.count==2)
weapon.class="custom_gun"
advance(3)
assert(weapon.count==2)

local function spread(x)
    return {Spread=setmetatable({x=x,y=x},{__mul=function(vec,n) return vec.x*n end})}
end
for _,index in ipairs({27,28}) do
    force(shooter,index)
    local shot,exact=spread(1),spread(0)
    assert(fire("EntityFireBullets",shooter,shot)==nil)
    assert(shot.Spread==(index==27 and 0.65 or 1.35))
    fire("EntityFireBullets",shooter,exact)
    assert(exact.Spread.x==0)
    advance(12)
    shot=spread(1)
    fire("EntityFireBullets",shooter,shot)
    assert(shot.Spread.x==1)
end

-- A real disguise hit supplies both combatants. A lookup (such as Think)
-- and an uncredited map hit cannot use up the next-hit protection.
env.AddCSLuaFile,env.ENT=noop,{}
env.include=function() end
assert(loadfile(root.."../entities/entities/ph_prop/init.lua","t",env))()
env.include=function(name) return assert(loadfile(root..name,"t",env))() end
function owner.ph_prop:GetOwner() return owner end
local function hit(attacker)
    local disguise=owner.ph_prop
    disguise.health=100
    env.ENT.ApplyPropDamage(disguise,{GetDamage=function() return 10 end},attacker)
    return 100-disguise.health
end
for _,index in ipairs({29,30}) do
    force(shooter,index)
    shooter.x=257
    assert(hit(shooter)==10)
    shooter.x=256
    assert(hit(shooter)==(index==29 and 13.5 or 6.5))
end
force(shooter,29)
for _,index in ipairs({31,32}) do
    force(owner,index)
    advance(0.1)
    assert(hit(nil)==10 and gm:GetDiceEffect(owner))
    assert(hit(shooter)==(index==31 and 6.75 or 20.25))
    assert(not gm:GetDiceEffect(owner) and hit(shooter)==13.5)
end
gm:ClearDiceEffect(shooter)
for _,index in ipairs({33,34}) do
    force(owner,index)
    owner.speed=4
    assert(hit(shooter)==10)
    owner.speed=0
    assert(hit(shooter)==(index==33 and 6.5 or 13.5))
end
for _,index in ipairs({35,36}) do
    force(owner,index)
    advance(1)
    assert(not owner.movement)
    owner.ph_prop.model="model"..index
    advance(1)
    assert(owner.movement.speed==(index==35 and 1.3 or 0.7))
    owner.ph_prop.model="again"
    advance(1)
    advance(9)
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
env.util.JSONToTable=function(raw) if raw==sample then return pairsList elseif raw=="[]" then return {} end end
env.file.Exists=function(path,where) return path=="prop_hunt/dice.json" and where=="DATA" end
env.file.Read=function() return sample end
env.include("sv_dice.lua")
local function extended(base, ...)
    local ids={table.unpack(base)}
    for _,i in ipairs({...}) do ids[#ids+1]=i end
    return ids
end
pool(H,0,extended(noPenaltyIDs,37,38,41,42))
pool(P,0,extended(propIDs,39,40,41,42))
local custom=dice.effects
assert(#custom==42 and custom[37].outgoing==1.1 and custom[40].gravity==1.25 and custom[42].speed==0.95)
assert(dice.customRaw==sample and #dice.ValidatePairs("[]")==36 and dice.effects==custom)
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
local client,receive,clientHooks,drawn={FeatureEnabled=gm.FeatureEnabled},{},{}
local clientEnv=setmetatable({GM=client,GAMEMODE=client,CLIENT=true,SERVER=false,
    GetGlobalBool=function() return gm.active end, DrawColorModify=function(settings) drawn=settings end,
    LocalPlayer=function() return owner end,hook={Add=function(event,_,fn) clientHooks[event]=fn end},net={
        Receive=function(name,fn) receive[name]=fn end,
        ReadUInt=function(bits)
            local i=6-#packet
            assert(bits==({16,4,0,0,7})[i])
            return table.remove(packet,1)
        end,
        ReadFloat=function() return table.remove(packet,1) end
    }},{__index=env})
dofile("tests/support/localization.lua")(clientEnv)
for _,file in ipairs({"sh_dice.lua","cl_derma.lua","cl_dice.lua"}) do assert(loadfile(root..file,"t",clientEnv))() end
assert(#client.PHDice.effects==36 and client.PHDice.loadPairs(dice.customRaw))
for i,entry in ipairs(custom) do
    local row=client.PHDice.effects[i]
    assert(row.name==entry.name and row.description==entry.description and row.role==entry.role)
end
local function receiveExtended(id)
    assert(owner.state[2]==15 and owner.state[5]==id)
    packet={table.unpack(owner.state)}
    receive.PH_DiceState(91)
    assert(#packet==0 and client.PHDiceState.index==id and client.PHDiceState.deadline==now+12)
end
force(owner,39)
receiveExtended(39)

-- Changing another pair should preserve the active gravity modifier even
-- when its ID shifts. Disabling it must restore the exact previous state.
local inProgress,applied=gm.PHDiceActive[owner],owner.movement
local cooldown=owner.state[4]
pairsList={valid[2],valid[3]}
assert(gm:ApplyDiceCatalog(sample,{}))
assert(gm.PHDiceActive[owner]==inProgress and owner.movement==applied and owner.state[5]==37)
assert(not gm:ApplyDiceCatalog("[broken",{}) and owner.movement==applied)
assert(gm:ApplyDiceCatalog(sample,{Cloud=true}))
assert(not owner.movement and not gm:GetDiceEffect(owner) and owner.state[4]==cooldown)
assert(not gm:RollDice(owner))
force(owner,38)
pairsList[1].percent=20
assert(gm:ApplyDiceCatalog(sample,{}) and not gm:GetDiceEffect(owner) and not owner.movement)
force(owner,39)
assert(gm:ApplyDiceCatalog("[]",{}) and not gm:GetDiceEffect(owner) and not owner.movement)

local disabled={}
for _,entry in ipairs(dice.effects) do disabled[entry.name]=true end
assert(gm:ApplyDiceCatalog("[]",disabled))
advance(60)
rejected(owner)
assert(owner.message:find("No rolls") and #dice.choices(P,5)==0)
disabled["Quick Feet"],disabled["Heavy Boots"]=nil,nil
assert(gm:ApplyDiceCatalog("[]",disabled))
local actual=roll(owner)
assert(actual==1 or actual==2)
disabled["Quick Feet"],disabled["Heavy Boots"]=true,true
disabled["Low Profile"],disabled["Stiff Knees"]=nil,nil
assert(gm:ApplyDiceCatalog("[]",disabled))
advance(60)
actual=roll(owner)
assert(actual==15 or actual==16,"same-sized pool change reused a disabled outcome")

-- Highest possible custom index must reach the owner intact.
pairsList={}
for i=1,16 do
    pairsList[i]={role="both", effect="speed",percent=10,benefit="Gain "..i,drawback="Loss "..i}
end
assert(gm:ApplyDiceCatalog(sample,{}) and client.PHDice.loadPairs(sample))
force(owner,68)
receiveExtended(68)
assert(client:ActiveDiceEffect(owner).name=="Loss 16")
pairsList[17]={role="both", effect="speed",percent=10,benefit="Gain 17",drawback="Loss 17"}
assert(not gm:ApplyDiceCatalog(sample,{}) and gm:GetDiceEffect(owner).name=="Loss 16")
for _,index in ipairs({21,22}) do
    force(owner,index)
    receiveExtended(index)
    clientHooks.RenderScreenspaceEffects()
    assert(drawn and drawn["$pp_colour_inv"]==0 and (drawn["$pp_colour_contrast"]>1)==(index==21))
    drawn=nil
    advance(12)
    clientHooks.RenderScreenspaceEffects()
    assert(not drawn,"expired filter")
end
print("PASS 36 dice outcomes, role shuffles, owner state, lifecycle, live edits and 68-slot catalog")
