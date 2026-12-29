-- Lua 5.4. Exercise the real silent disguise damage path and both ends of the effect packet.
local root = "addons/prophunt_original/gamemodes/prop_hunt/"
local function noop() end
local vec = {}
local function vector(x,y,z) return setmetatable({x=x,y=y,z=z},{__index=vec,__add=vec.add,__mul=vec.mul}) end
function vec.add(a,b) return vector(a.x+b.x,a.y+b.y,a.z+b.z) end
function vec.mul(a,n) return vector(a.x*n,a.y*n,a.z*n) end
function vec:Length() return math.sqrt(self.x^2+self.y^2+self.z^2) end
function vec:GetNormalized() return self * (1/math.max(1,self:Length())) end
function vec:DistToSqr(v) return (self.x-v.x)^2+(self.y-v.y)^2+(self.z-v.z)^2 end
local function contains(list,pl)
    for _,p in ipairs(list) do if pl==p then return true end end
end

local gm = {PHRoundGeneration=1,active=true}
function gm:FeatureEnabled(name)
    if name=="shop" then return not self.closed end
    if name=="deathEffects" then return not self.noEffects end
    assert(name=="cosmetics")
    return not self.disabled
end
function gm:InRound() return self.active end
function gm:AnnounceHazardDeath(_,cause) assert(cause=="trigger_hurt") end
local hooks,queue,sent,packet = {},{},{},nil
local env = setmetatable({
    GM=gm,GAMEMODE=gm,ENT={},TEAM_HUNTERS=1,TEAM_PROPS=2,Vector=vector,
    AddCSLuaFile=noop,include=noop,IsValid=function(p) return p and not p.removed end,
    table=setmetatable({HasValue=contains},{__index=table}),
    hook={Add=function(event,_,fn) hooks[event]=fn end},
    timer={Simple=function(delay,fn) assert(delay==0) queue[#queue+1]=fn end},
    util={AddNetworkString=function(name) assert(name=="PH_ShopDeath") end},
    net={
        Start=function(name) assert(name=="PH_ShopDeath") packet={} end,
        WriteUInt=function(id,bits) assert(bits==8) packet[1]=id end,
        WriteVector=function(v) packet[#packet+1]=v end,
        SendPVS=function(v) assert(#packet==3 and packet[2]==v) sent[#sent+1]=packet end
    }
},{__index=_G})
local function load(path) assert(loadfile(root..path,"t",env))() end
load("gamemode/sh_shop.lua")
load("gamemode/sv_shop_death.lua")
load("entities/entities/ph_prop/init.lua")
local function spawn(side,id)
    local p={side=side,PHShopDeath=id,deaths=4,pos=vector(5,8,10)}
    function p:Team() return self.side end
    function p:Alive() return not self.dead end
    function p:Deaths() return self.deaths end
    function p:AddDeaths(n) self.deaths=self.deaths+n end
    function p:GetPos() return self.pos end
    function p:GetVelocity() return vector(1000,0,0) end
    function p:KillSilent() self.dead=true hooks.PostPlayerDeath(self) end
    function p:Kill() self:AddDeaths(1) self:KillSilent() end
    gm.PHRoundRoster={[1]={},[2]={}}
    if side==1 or side==2 then gm.PHRoundRoster[side]={p} end
    hooks.PlayerSpawn(p)
    return p
end
local function flush(expected)
    for _,fn in ipairs(queue) do fn() end
    queue={}
    assert(#sent==expected,"incorrect number of death effects")
end

local hunter=spawn(1,11)
hunter:Kill()
hooks.PostPlayerDeath(hunter)
hunter.pos=vector(200,200,200) -- spectator camera moved
flush(1)
assert(sent[1][1]==11 and sent[1][2].x==5 and sent[1][2].z==42 and sent[1][3].x==40)
local prop=spawn(2,12)
local disguise={health=1,GetOwner=function() return prop end}
local hazard={GetClass=function() return "trigger_hurt" end}
env.ENT.ApplyPropDamage(disguise,{GetDamage=function() return 2 end,GetAttacker=function() return hazard end})
gm.active,gm.PHRoundRoster=false,nil -- final kill already settled
flush(2)
assert(prop.dead and sent[2][1]==12 and sent[2][2].z==26)
spawn(1,13):Kill() -- break
gm.active=true
spawn(1,0):Kill()
spawn(1,8):Kill() -- a trail is not a death effect
spawn(1002,13):Kill()
spawn(2,13):KillSilent() -- no recorded death
local late=spawn(2,13)
gm.PHRoundRoster[2]={}
late:Kill()
local switched=spawn(1,13)
switched:Kill()
switched.side=1002
local respawn=spawn(1,13)
respawn:Kill()
hooks.PlayerSpawn(respawn)
local living=spawn(2,13)
living:Kill()
living.dead=false
local gone=spawn(1,13)
gone:Kill()
gone.removed=true
flush(2)
spawn(1,13):Kill()
gm.PHRoundGeneration=2
flush(2)
spawn(1,13):Kill()
flush(3)
spawn(1,13):Kill()
gm.disabled=true
flush(3) -- a queued effect must not escape a live switch
spawn(1,13):Kill()
gm.disabled=false
flush(3)
spawn(1,213):Kill()
gm.PHShop.disabled[213]=true
flush(3)
spawn(1,213):Kill()
gm.PHShop.disabled[213]=nil
flush(3)
spawn(2,200):Kill()
gm.noEffects=true
flush(3)
gm.noEffects=false
spawn(2,213):Kill()
flush(4)
local heart=table.remove(sent)
assert(heart[1]==213 and heart[2].z==26)

-- Record actual particle settings. Missing or exhausted emitters are harmless.
local now,emitters,receive,unavailable=0,{}
local capacity=24
env.CurTime=function() return now end
env.EyePos=function() return vector(0,0,0) end
env.Angle,env.AngleRand=noop,noop
env.Color=function(r,g,b) return {r=r,g=g,b=b} end
local fraction=0.5
env.math=setmetatable({Rand=function(a,b) return a+(b-a)*fraction end},{__index=math})
env.net={
    Receive=function(name,fn) assert(name=="PH_ShopDeath") receive=fn end,
    ReadUInt=function(bits) assert(bits==8) return table.remove(packet,1) end,
    ReadVector=function() return table.remove(packet,1) end
}
env.ParticleEmitter=function(_,threeD)
    if unavailable then return end
    local emitter={threeD=threeD}
    emitters[#emitters+1]=emitter
    function emitter:Add(material,pos)
        if #self==capacity then return end
        local p={material=material,pos=pos}
        for method in ("StartSize EndSize StartLength EndLength StartAlpha EndAlpha DieTime Color Gravity Velocity Collide Angles AngleVelocity Roll RollDelta"):gmatch("%S+") do
            p["Set"..method]=function(self,v) self[method]=v end
        end
        self[#self+1]=p
        return p
    end
    function emitter:Finish() self.done=true end
    return emitter
end
load("gamemode/cl_shop_death.lua")
for _,message in ipairs(sent) do
    packet=message
    receive()
    local e=emitters[#emitters]
    assert(e.done and #e>0 and #e<=25)
    for _,p in ipairs(e) do
        assert(p.DieTime>=1.5 and p.DieTime<=2.75 and p.EndAlpha==0 and p.Collide==false)
    end
end
local confetti,sparks,bubbles=emitters[1],emitters[2][1],emitters[3][1]
assert(confetti.threeD and confetti[1].material=="particles/balloon_bit" and confetti[1].Color~=confetti[3].Color)
assert(sparks.material=="effects/spark" and sparks.StartLength>0 and sparks.Gravity.z<0)
assert(bubbles.material=="effects/bubble" and bubbles.Gravity.z>0 and bubbles.EndSize>bubbles.StartSize)
local function play(id,x)
    packet={id,vector(x,0,0),vector(0,0,0)}
    receive()
end
play(5,0)
play(11,2049)
gm.disabled=true
play(11,0)
gm.disabled=false
unavailable=true
play(13,0)
assert(#emitters==3)
unavailable,now=false,1
for i=1,25 do play(12,20) end
assert(#emitters==19)
env.util.JSONToTable=function()
    return {
        {base=11,id=143,price=40,name="Blue confetti",rgb={90,195,255}},
        {base=22,id=144,price=60,name="Mint blocks",rgb={80,220,145}},
        {base=23,id=145,price=35,name="Toot"},
        {base=213,id=146,price=55,name="Green Heart",rgb={64,240,158}}
    }
end
assert(gm.PHShop.InstallCustom("[test]"))
now=2
play(143,0)
assert(#emitters==20 and emitters[20].threeD and emitters[20][1].Color==90)

-- A longer lifetime alone does not make the effect visible if the particles
-- drop through the floor. Check a falling Prop and a sprinting player at
-- both ends of each effect's random range, including a custom recolor.
now=3
local lifetimes={[11]={2.25,2.75},[12]={1.5,1.9},[13]={2,2.5},[143]={2.25,2.75}}
for id,times in pairs(lifetimes) do
    for i,duration in ipairs(times) do
        fraction=i-1
        for _,drift in ipairs({vector(0,0,-40),vector(40,0,0)}) do
            local origin=vector(0,0,16)
            packet={id,origin,drift}
            local before=#emitters
            receive()
            assert(#emitters==before+1 and emitters[#emitters].done)
            for _,p in ipairs(emitters[#emitters]) do
                assert(math.abs(p.DieTime-duration)<0.001)
                local t=0.7*duration
                local pos=p.pos + p.Velocity*t + p.Gravity*(t*t/2)
                assert(pos.z>0 and pos:DistToSqr(origin)<144^2)
            end
        end
    end
end
-- The special effects share the same visibility, distance and burst limits.
local generated, private, world, falls = 0,0,0,0
env.RealTime=env.CurTime
env.surface={PlaySound=function(id)
    assert(id=="ph_shop_last_fart_v1")
    private=private+1
end}
env.sound={
    Generate=function(id,rate,duration,sample)
        generated=generated+1
        assert(id=="ph_shop_last_fart_v1" and rate==11025 and duration==0.6)
        local power=0
        for i=0,rate*duration-1 do
            local v=sample(i)
            assert(math.abs(v)<1)
            power=power+v*v
        end
        assert(power>10)
    end,
    Play=function(id,pos,level,pitch,volume)
        assert(id=="ph_shop_last_fart_v1" and pos.x==45 and level==68 and pitch==100 and volume==0.75)
        world=world+1
    end
}
now=5
gm.closed=true
gm:PreviewShopSound()
gm.closed,gm.disabled=false,true
gm:PreviewShopSound()
play(23,45)
gm.disabled=false
play(23,2049)
assert(generated==0 and private==0 and world==0)
gm:PreviewShopSound()
gm:PreviewShopSound()
assert(generated==1 and private==1 and world==0)
play(23,45)
play(23,45)
now=6
play(145,45)
assert(generated==1 and world==2 and private==1)

local function pop() return table.remove(packet,1) end
env.net.ReadBool,env.net.ReadString,env.net.ReadAngle=pop,pop,pop
env.net.ReadUInt=function(bits) assert(bits==8 or bits==5) return pop() end
function gm:StartShopFall(origin,snapshot,rgb)
    falls=falls+1
    assert(origin.x==65 and #packet==0)
    if falls==1 then
        assert(not snapshot and not rgb)
    else
        assert(not snapshot.hunter and snapshot.model=="models/test.mdl")
        assert(snapshot.pos.z==22 and snapshot.angles.y==90 and snapshot.skin==3)
        assert(#snapshot.groups==2 and snapshot.groups[2]==7 and rgb[2]==220)
    end
end
local site=vector(65,0,0)
play(22,2049)
packet={22,site,site,false}
receive()
packet={144,site,site,true,false,"models/test.mdl",vector(0,0,22),{y=90},3,2,0,7}
receive()
assert(falls==2 and generated==1 and world==2)

-- Every new effect must work at both random extremes. Use a viewer
-- directly above the site as well as one looking across the map.
now=7
gm.noEffects=true
local before=#emitters
gm:PreviewShopSound()
play(200,10)
gm.noEffects=false
gm.PHShop.disabled[23],gm.PHShop.disabled[200]=true,true
gm:PreviewShopSound()
play(200,10)
assert(private==1 and #emitters==before)
gm.PHShop.disabled[23],gm.PHShop.disabled[200]=nil,nil
capacity=25
packet=heart
receive()
assert(#heart==0 and #emitters[before+1]==24)
local signatures={}
for _,pct in ipairs({0,1}) do
    now,fraction=now+1,pct
    for id=200,213 do
        local site=vector(112*pct,0,16)
        local drift=pct==0 and vector(0,0,-40) or vector(40,0,0)
        packet={id,site,drift}
        before=#emitters
        receive()
        local e=emitters[before+1]
        assert(e and e.done and not e.threeD and #e>=3 and #e<=25)
        for _,p in ipairs(e) do
            assert(p.StartSize>0 and p.EndSize>=0 and p.DieTime>=1.5 and p.DieTime<=2.75)
            assert(p.StartAlpha==255 and p.EndAlpha==0 and p.Collide==false)
            local t=0.7*p.DieTime
            local pos=p.pos + p.Velocity*t + p.Gravity*(t*t/2)
            assert(pos.z>0 and pos:DistToSqr(site)<144^2, "stray particle for "..id)
        end
        if pct==0 then
            -- Ignore color and size. Each effect has a distinct material
            -- or flight path even when a pack applies the same recolor.
            local p=e[1]
            local key=table.concat({p.material,p.pos.x,p.pos.z,p.Velocity.x,p.Velocity.z},",")
            assert(not signatures[key], "duplicate particle behavior for "..id)
            signatures[key]=true
        end
    end
end
play(146,10)
assert(#emitters[#emitters]==24)
for _,p in ipairs(emitters[#emitters]) do assert(p.Color==64) end
assert(generated==1 and world==2 and falls==2)
print("PASS death effects, silent kills, snapshot decoding, private preview, spatial audio and bounded particles")
