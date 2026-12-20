-- Lua 5.4. Exercise the damage hooks registered by the actual gamemode.
local path="addons/prophunt_original/gamemodes/prop_hunt/gamemode/init.lua"
local hooks, gm, tick = {}, {active=true}, 0
function gm:InRound() return self.active end
function gm:GetDiceEffect(pl) return pl.dice end
function gm:ClearDiceEffect(pl)
    assert(pl.dice and pl.dice.penalty~=nil)
    pl.dice=nil
    pl.clears=(pl.clears or 0)+1
end
local function noop() end
local env=setmetatable({
    GM=gm, GAMEMODE=gm, SERVER=true, TEAM_HUNTERS=1, TEAM_PROPS=2, TEAM_SPECTATOR=1002,
    HUNTER_FIRE_PENALTY=5, DMG_BUCKSHOT=536870912, AddCSLuaFile=noop, include=noop, MsgAll=noop,
    file={Exists=function() return false end}, game={GetMap=function() return "gm_flatgrass" end},
    engine={TickCount=function() return tick end},
    IsValid=function(e) return e~=nil and not e.invalid end,
    table=setmetatable({HasValue=function(list,v)
        for _,x in ipairs(list) do if v==x then return true end end
        return false
    end},{__index=table}),
    hook={Add=function(event,_,fn) hooks[event]=fn end}
},{__index=_G})
local f=assert(io.open(path))
local source=f:read("a")
f:close()
source=source:gsub("//","--"):gsub("!=","~="):gsub("!([%a_(])","not %1")
             :gsub("&&"," and "):gsub("||"," or ")
assert(load(source,"@"..path,"t",env))()

local player={}
function player:IsPlayer() return true end
function player:Team() return self.team end
function player:IsObserver() return self.observer end
function player:Alive() return not self.dead end
function player:Name() return "Hunter" end
function player:Health() return self.hp end
function player:SetHealth(n) self.hp=n self.writes=self.writes+1 end
function player:Kill() self.killed=self.killed+1 self.dead=true end
local function makeHunter()
    return setmetatable({hp=100, team=1, killed=0, writes=0},{__index=player})
end
local hunter, second=makeHunter(), makeHunter()

local function entity(class)
    return {
        GetClass=function() return class end,
        IsPlayer=function() return class=="player" end,
        GetNoDraw=function(e) return e.hidden end,
        IsSolid=function(e) return not e.nonsolid end,
        IsWorld=function() return class=="worldspawn" end
    }
end
local prop=entity("prop_physics")
local disguise=entity("ph_prop")
local function damage(amount,attacker,melee)
    return {
        GetAttacker=function() return attacker end, GetDamage=function() return amount end,
        IsBulletDamage=function() return not melee end, IsDamageType=function() return false end
    }
end
local function sameTick(target,amount,attacker,took,melee)
    local dmg=damage(amount,attacker,melee)
    local blocked=hooks.EntityTakeDamage(target,dmg)
    hooks.PostEntityTakeDamage(target,dmg,not blocked and took~=false)
    return blocked
end
local function hit(...)
    tick=tick+1
    return sameTick(...)
end

hunter.PHHunterHiding=true
assert(hit(prop,10,hunter)==true and hit(disguise,10,hunter)==true,"block outbound damage while hiding")
hooks.PostEntityTakeDamage(prop,damage(10,hunter),true)
assert(hunter.hp==100,"post-hook independently guards hiding")
hunter.PHHunterHiding=false
for _,class in ipairs({"func_door","func_door_rotating","prop_door_rotating","func_button",
        "prop_dynamic","worldspawn","player","ph_prop"}) do
    assert(not hit(entity(class),10,hunter) and hunter.hp==100,class)
end
hit(prop,0,hunter)
hit(prop,-3,hunter)
hit(prop,10,hunter,false)
for _,field in ipairs({"invalid","hidden","nonsolid"}) do
    prop[field]=true
    hit(prop,10,hunter)
    prop[field]=nil
end
hit(prop,10,nil)
hit(prop,10,entity("trigger_hurt"))
for field,value in pairs({dead=true,observer=true,invalid=true,team=2}) do
    local old=hunter[field]
    hunter[field]=value
    hit(prop,10,hunter)
    hunter[field]=old
end
gm.active=false
hit(prop,10,hunter)
gm.active=true
env.HUNTER_FIRE_PENALTY=0
hit(prop,10,hunter)
assert(hunter.writes==0 and hunter.killed==0,"exclusions and disabled penalty must leave health untouched")

env.HUNTER_FIRE_PENALTY=5
hooks.EntityFireBullets(hunter,{Num=8})
sameTick(prop,3,hunter,false)
assert(not sameTick(prop,0.5,hunter) and hunter.hp==95,"cancelled pellet must not mask a valid hit")
sameTick(prop,3,hunter)
assert(hunter.hp==95,"same-tick pellets on one target")
local buckshot=damage(3,hunter,true)
function buckshot:IsDamageType(kind) return kind==env.DMG_BUCKSHOT end
hooks.PostEntityTakeDamage(prop,buckshot,true)
assert(hunter.hp==95,"buckshot without the bullet flag is part of the same shot")
sameTick(prop,3,second)
assert(second.hp==95,"another Hunter is independent")
sameTick(entity("prop_physics_multiplayer"),40,hunter)
sameTick(prop,3,hunter)
assert(hunter.hp==90,"another target is billed once, even with interleaved pellets")
hooks.EntityFireBullets(hunter,{Num=8})
sameTick(prop,3,hunter)
sameTick(prop,3,hunter)
assert(hunter.hp==85,"another shot in the same tick counts separately")
sameTick(prop,10,hunter,true,true)
assert(hunter.hp==80,"a melee hit is independent of pellets")
env.HUNTER_FIRE_PENALTY=8
assert(not hit(prop,40,hunter) and hunter.hp==72,"live penalty on next tick")
hooks.EntityFireBullets(hunter,{Num=1})
sameTick(prop,3,hunter)
assert(hunter.hp==64,"a single bullet is independent")
hunter.hp=8
hit(prop,10,hunter)
hit(prop,10,hunter)
assert(hunter.killed==1,"lethal penalty only once")
second.hp=2
hit(prop,10,second)
assert(second.killed==1,"penalty greater than remaining health")

local roller=makeHunter()
roller.dice={penalty=0}
env.HUNTER_FIRE_PENALTY=0
hit(prop,5,roller)
env.HUNTER_FIRE_PENALTY=7
hit(disguise,5,roller)
hit(prop,5,roller,false)
roller.PHHunterHiding=true
hit(prop,5,roller)
roller.PHHunterHiding=nil
assert(roller.dice and not roller.clears,"only a billable hit should consume the effect")
hooks.EntityFireBullets(roller,{Num=8})
sameTick(prop,5,roller)
sameTick(prop,5,roller)
assert(roller.clears==1 and roller.writes==0,"all pellets on the waived target stay free")
roller.dice={penalty=2}
sameTick(prop,5,roller)
assert(roller.clears==1,"a duplicate pellet cannot spend another effect")
local another=entity("prop_physics")
sameTick(another,5,roller)
sameTick(another,5,roller)
assert(roller.hp==86 and roller.clears==2,"double only the first distinct penalty")
hit(prop,5,roller)
assert(roller.hp==79 and roller.clears==2)
roller.dice={speed=1.2}
hit(prop,5,roller)
assert(roller.hp==72 and roller.dice and roller.clears==2)
roller.hp,roller.dice=14,{penalty=2}
hit(prop,10,roller,true,true)
hit(prop,10,roller,true,true)
assert(roller.killed==1 and roller.clears==3,"doubled melee penalty kills once")
print("PASS Hunter hiding, exclusions, pellet grouping, melee, live penalty and lethal hit")
