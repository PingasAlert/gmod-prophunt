-- Lua 5.4. Use the actual disguise damage handlers and map hazard hook.
local path="addons/prophunt_original/gamemodes/prop_hunt/"
local function noop() end
local gm, hazard, notices, traps = {}, nil, 0, 0
function gm:InRound() return true end
function gm:GetDiceEffect(pl) return pl.dice end
function gm:SendDeathNotice(_,cause) assert(cause=="trigger_hurt") traps=traps+1 end
local env=setmetatable({
    ENT={}, GM=gm, GAMEMODE=gm, TEAM_HUNTERS=1, TEAM_PROPS=2,
    AddCSLuaFile=noop, include=noop, MsgAll=noop, IsValid=function(v) return v~=nil end,
    hook={Add=function(event,_,fn) if event=="EntityTakeDamage" then hazard=fn end end},
    engine={TickCount=function() return 1 end},
    net={Start=function(channel) assert(channel=="PlayerKilledByPlayer") end,
        WriteEntity=noop, WriteString=noop, Broadcast=function() notices=notices+1 end},
    math=setmetatable({Clamp=function(n,a,b) return math.max(a,math.min(n,b)) end},{__index=math})
},{__index=_G})
assert(loadfile(path.."entities/entities/ph_prop/init.lua","t",env))()
assert(loadfile(path.."gamemode/sv_hazards.lua","t",env))()

local player={}
function player:GetClass() return "player" end
function player:IsPlayer() return true end
function player:Team() return self.team end
function player:Alive() return not self.dead end
function player:IsObserver() return self.observing end
function player:HasGodMode() return self.god end
function player:Name() return "Bot" end
player.Nick=player.Name
player.GetActiveWeapon=noop
function player:Health() return self.hp end
function player:SetHealth(hp) self.hp=hp end
function player:AddDeaths(n) self.deaths=self.deaths+n end
function player:AddFrags(n) self.frags=self.frags+n end
function player:KillSilent() self.dead=true self.ph_prop=nil end

local function damage(attacker,n)
    return {GetAttacker=function() return attacker end, GetInflictor=function() return attacker end,
        GetDamage=function() return n end}
end
local function check(hp,bonus,expected,trap)
    local hunter=setmetatable({team=1,hp=hp,frags=0},{__index=player})
    local victim=setmetatable({team=2,hp=10,deaths=0},{__index=player})
    local prop=setmetatable({health=10,GetOwner=function() return victim end},{__index=env.ENT})
    victim.ph_prop=prop
    local before=notices
    for _, guard in ipairs({{victim,"god"}, {victim,"observing"}, {hunter,"PHHunterHiding"},
        {hunter,"observing"}, {hunter,"dead"}, {gm,"NoPlayerDamage"}}) do
        guard[1][guard[2]]=true
        prop:OnTakeDamage(damage(hunter,10))
        guard[1][guard[2]]=nil
        assert(prop.health==10 and not victim.dead and hunter.frags==0 and notices==before,guard[2])
    end
    env.HUNTER_KILL_BONUS=1
    prop:OnTakeDamage(damage(hunter,4))
    assert(victim.hp==6 and hunter.hp==hp and hunter.frags==0 and victim.deaths==0 and notices==before)

    env.HUNTER_KILL_BONUS=bonus -- Live change before the final hit.
    if trap then
        local source={GetClass=function() return "trigger_hurt" end}
        assert(hazard(victim,damage(source,6)))
    else
        prop:OnTakeDamage(damage(hunter,6))
    end
    prop:OnTakeDamage(damage(hunter,6)) -- Late hit after the disguise was removed.
    assert(victim.dead and victim.deaths==1,"record exactly one death")
    local credit=trap and 0 or 1
    assert(hunter.frags==credit and notices==before+credit,"one notice and frag for a Hunter kill only")
    assert(hunter.hp==expected,("HP %d, bonus %d, expected %d, got %d"):format(hp,bonus,expected,hunter.hp))
end
check(40,0,40)
check(40,15,55)
check(95,15,100)
check(1,100,100)
check(125,100,125)
check(125,0,125)
check(40,100,40,true)
env.HUNTER_START_HEALTH=60
check(45,25,60)
check(80,25,80)
env.HUNTER_START_HEALTH=200
check(110,25,135)
check(190,25,200)
check(210,25,210)
check(0,100,0)
assert(traps==1,"one map hazard notice")

-- Apply the modifier to the owner's fractional health pool, never a map hit.
for _,factor in ipairs({0.75,1.25}) do
    local hunter=setmetatable({team=1,hp=80,frags=0,dice={incoming=9}},{__index=player})
    local victim=setmetatable({team=2,hp=10,deaths=0,dice={incoming=factor}},{__index=player})
    local prop=setmetatable({health=10,healthFraction=1,GetOwner=function() return victim end},{__index=env.ENT})
    victim.ph_prop=prop
    local hit=damage(hunter,2)
    hunter.PHHunterHiding=true
    prop:OnTakeDamage(hit)
    assert(prop.health==10 and prop.healthFraction==1,"blocked damage cannot spend health")
    hunter.PHHunterHiding=nil
    prop:OnTakeDamage(hit)
    local hp=10-2*factor
    assert(prop.health==hp and prop.healthFraction==nil and victim.hp==math.ceil(hp))
    assert(hit:GetDamage()==2)
    local source={GetClass=function() return "trigger_hurt" end}
    assert(hazard(victim,damage(source,4)))
    assert(prop.health==hp-4 and victim.hp==math.ceil(hp-4),"trap damage must not scale")
    prop:OnTakeDamage(damage(hunter,factor==0.75 and 6 or 3))
    prop:OnTakeDamage(hit)
    assert(victim.dead and victim.deaths==1 and hunter.frags==1 and traps==1)
end
for _,scale in ipairs({0.8,1.2}) do
    local hunter=setmetatable({team=1,hp=80,frags=0,dice={outgoing=scale}},{__index=player})
    local victim=setmetatable({team=2,hp=100,deaths=0,dice={incoming=0.75}},{__index=player})
    local prop=setmetatable({health=100,GetOwner=function() return victim end},{__index=env.ENT})
    victim.ph_prop=prop
    local hit=damage(hunter,10)
    prop:OnTakeDamage(hit)
    local expected=100-10*0.75*scale
    assert(prop.health==expected and victim.hp==expected and hit:GetDamage()==10)
    local world={GetClass=function() return "trigger_hurt" end}
    assert(hazard(victim,damage(world,4)) and prop.health==expected-4,"hazards must bypass both rolls")
end
-- Padded Shell and Dud Rounds together turn each 6 damage into 3.6.
-- Five such hits must kill an 18 HP Prop, including the normal kill credit.
local function rolledHit(hp,incoming,outgoing,amount,count)
    local hunter=setmetatable({team=1,hp=80,frags=0,dice={outgoing=outgoing}},{__index=player})
    local victim=setmetatable({team=2,hp=math.ceil(hp),deaths=0,dice={incoming=incoming}},{__index=player})
    local prop=setmetatable({health=hp,GetOwner=function() return victim end},{__index=env.ENT})
    victim.ph_prop=prop
    for i=1,count do
        assert(not victim.dead,"fractional damage killed the Prop early")
        prop:OnTakeDamage(damage(hunter,amount))
    end
    return prop,victim,hunter
end
local prop,victim,hunter=rolledHit(18,0.75,0.8,6,5)
assert(victim.dead and victim.deaths==1 and hunter.frags==1,"stacked rolls left a phantom HP")
prop,victim=rolledHit(64,1,0.7,90,1)
assert(prop.health==1 and victim.hp==1,"a 30% damage penalty displayed an extra HP")
prop,victim=rolledHit(63+1e-9,1,0.7,90,1)
assert(not victim.dead and prop.health>0 and prop.health<2e-9 and victim.hp==1,"lost real fractional HP")
print("PASS live Hunter kill rewards, round health caps, overhealth, death credit and hazard exclusion")
