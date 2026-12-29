-- Run with Lua 5.4. Load both sides of the real hull code and feed the
-- owner's prediction code the messages produced by a simulated server.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_hulls.lua"
local function noop() end
local vec = {}
vec.__index=vec
function vec:Sub(b) self.x,self.y,self.z=self.x-b.x,self.y-b.y,self.z-b.z end
local function Vector(x, y, z) return setmetatable({x=x, y=y, z=z}, vec) end
function vec.__eq(a,b) return a.x==b.x and a.y==b.y and a.z==b.z end
function vec.__add(a,b) return Vector(a.x+b.x, a.y+b.y, a.z+b.z) end
function vec.__sub(a,b) return Vector(a.x-b.x, a.y-b.y, a.z-b.z) end
function vec.__div(a,n) return Vector(a.x/n, a.y/n, a.z/n) end

local function player()
    local pl = {yaw=0,usesNewRotation=true}
    function pl:IsPlayer() return true end
    function pl:Alive() return true end
    function pl:HasGodMode() return false end
    function pl:IsObserver() return false end
    function pl:Team() return 2 end
    function pl:IsBot() return false end
    function pl:GetSolidFlags() return self.flags or 16 end
    function pl:AddSolidFlags(flags) self.flags=self:GetSolidFlags() | flags end
    function pl:GetManipulateBoneScale() return self.boneScale or Vector(1,1,1) end
    function pl:GetManipulateBonePosition() return self.bonePosition or Vector(0,0,0) end
    function pl:ManipulateBoneScale(_,v) self.boneScale=v end
    function pl:ManipulateBonePosition(_,v) self.bonePosition=v end
    function pl:GetPos() return Vector(10,20,30) end
    function pl:EyeAngles() return {y=self.yaw} end
    function pl:GetAngles() return {y=self.bodyYaw} end
    function pl:SetHull(low,high) self.low,self.high=low,high end
    function pl:SetHullDuck(low,high) self.duckLow,self.duckHigh=low,high end
    function pl:ResetHull() self.low,self.high,self.duckLow,self.duckHigh=nil,nil,nil,nil end
    function pl:SetHealth(n) self.hp=n end
    return pl
end
local server, client = player(), player()
local roster = {server}
local receivers, buffer, bits, ready = {}
local sends, traces, blocked = 0, 0, false
local net = {}
function net.Receive(name, fn) receivers[name]=fn end
function net.Start(name) assert(receivers[name]) buffer,bits={},0 end
function net.SendToServer() receivers.PH_HullCompact(bits,server) end
function net.WriteBool(b) buffer[1]=b bits=bits+1 end
function net.ReadBool() return table.remove(buffer,1) end
function net.WriteFloat(n) buffer[#buffer+1]=string.pack("f",n) bits=bits+32 end
function net.ReadFloat() return (string.unpack("f",table.remove(buffer,1))) end
function net.WriteUInt(n,b)
    assert(b==10 and n>0 and n<1024 and n%1==0)
    buffer[#buffer+1]=n
    bits=bits+b
end
function net.ReadUInt(b) assert(b==10) return table.remove(buffer,1) end
function net.Send(pl)
    assert(pl==server)
    sends=sends+1
    receivers.PH_PlayerHull(bits)
    assert(#buffer==0 and client.low==pl.low and client.high==pl.high)
    assert(client.duckLow==pl.low and client.duckHigh==pl.high)
    assert(client.PHHullHeight==pl.PHHullHeight)
end
local function trace(t)
    traces=traces+1
    assert(t.filter[1]==server and t.filter[2]==server.ph_prop)
    assert(t.start==server:GetPos() and t.endpos==t.start)
    return {StartSolid=blocked}
end
local function loadRealm(isClient)
    local env = setmetatable({
        GM={}, CLIENT=isClient, net=net, Vector=Vector, Angle=function(_,y) return {y=y} end,
        FindMetaTable=function(name)
            assert(name=="Entity")
            return {GetPos=function(p) return p:GetPos() end, GetAngles=function(p) return p:GetAngles() end}
        end,
        TEAM_PROPS=2, BANNED_PROP_MODELS={"models/banned.mdl"},
        USABLE_PROP_ENTITIES={"prop_physics","prop_physics_multiplayer"},
        table={HasValue=function(t,v) for _,x in ipairs(t) do if x==v then return true end end return false end},
        FSOLID_CUSTOMRAYTEST=1, FSOLID_CUSTOMBOXTEST=2, SOLID_VPHYSICS=6, bit={band=function(a,b) return a & b end},
        LocalPlayer=function() return client end, IsValid=function(p) return p~=nil end,
        math=setmetatable({Clamp=function(n,a,b) return math.min(b,math.max(a,n)) end},{__index=math}),
        player={Iterator=function() return ipairs(roster) end},
        hook={Add=function(event, name, fn) assert(event=="InitPostEntity") ready=fn end},
        util={AddNetworkString=noop,NetworkStringToID=function() return 1 end,
            IsValidModel=function(m) return m~="models/missing.mdl" end,
            TraceHull=trace,TraceLine=function(t)
            assert(t.filter(server.ph_prop) and not t.filter(server))
            return {Entity=server.ph_prop,HitPos=server:GetPos()+Vector(0,0,22)}
        end}
    }, {__index=_G})
    assert(loadfile(path,"t",env))()
    return env.GM, env.util
end
loadRealm(true)
local gm,util=loadRealm(false)
local prop={health=75,max_health=100,GetParent=noop,SetSkin=noop}
function prop:SetSolid(value) self.solid=value end
function prop:SetModel(model) self.model=model end
function prop:GetPos() return self.pos end
function prop:SetPos(pos) self.pos=pos end
function prop:SetAngles(ang) self.ang=ang end
function prop:GetAngles() return self.ang end
server.ph_prop=prop
function prop:GetOwner() return server end
local source={
    IsMarkedForDeletion=function() return false end,
    GetClass=function() return "prop_physics" end, GetNoDraw=function() return false end,
    IsSolid=function() return true end, GetModelScale=function() return 1 end,
    OBBMins=function() return Vector(-5,-12,-9) end,
    OBBMaxs=function() return Vector(15,28,21) end,
    GetModel=function() return "models/offset.mdl" end, GetSkin=function() return 0 end,
    GetPhysicsObject=function() return {GetVolume=function() return 25000 end} end
}

for _, override in ipairs({
    {GetModel=noop}, {GetModel=function() return "" end},
    {GetModel=function() return "models/error.mdl" end},
    {GetModel=function() return "models/missing.mdl" end},
    {GetModel=function() return "MODELS\\BANNED.MDL" end},
    {GetClass=function() return "prop_dynamic" end},
    {GetPhysicsObject=noop},
    {GetPhysicsObject=function() return {GetVolume=function() return 0/0 end} end},
    {OBBMaxs=source.OBBMins}
}) do
    assert(not gm:TryPropDisguise(server,setmetatable(override,{__index=source})))
    assert(not prop.model and sends==0 and traces==0 and prop.health==75)
end
blocked=true
assert(not gm:TryPropDisguise(server,source))
assert(not prop.model and prop.health==75 and sends==0 and not server.PHOwnerCollision)
blocked=false
assert(gm:TryPropDisguise(server,source))
assert(server.flags==19 and prop.solid==6 and server.bonePosition.z==21.75)
assert(not server.PHOwnerCollision.customBox and not server.PHOwnerCollision.customRay)
assert(server.PHOwnerCollision.scale==Vector(1,1,1))
assert(prop.pos==Vector(5,12,39) and server.hp==75)
assert(client.low==Vector(-10,-20,0) and client.high==Vector(10,20,30))
assert(bits==97, "legacy player still gets floats")
receivers.PH_HullCompact(1,server)
assert(not server.PHCompactHull)
ready()
assert(server.PHCompactHull)
gm:UpdatePropPose(server,prop,0)
assert(sends==1 and traces==2,"stationary disguise should not retrace or resend")
blocked=true
gm:UpdatePropPose(server,prop,90)
assert(sends==1 and prop.ang.y==0 and prop.pos==Vector(5,12,39),"blocked turn")
blocked=false
gm:UpdatePropPose(server,prop,90)
assert(sends==2 and prop.ang.y==90 and client.high==Vector(20,10,30))
assert(math.abs(prop.pos.x-18)<0.001 and math.abs(prop.pos.y-15)<0.001)
gm:UpdatePropPose(server,prop,45)
assert(client.high==Vector(21.25,21.25,30) and sends==3 and bits==31)
gm:UpdatePropPose(server,prop,45.01)
assert(sends==3,"small turns within rounding tolerance should not resend")
client.PHOrbit={p=10,y=80}
gm:ResetPropHull(server)
assert(sends==4 and bits==1 and not client.high and not client.PHHullHeight and not client.PHOrbit)
local other=player()
roster[2]=other
function other:Alive() return true end
function other:IsObserver() return self.observing end
function other:Crouching() return self.ducking end
function other:GetHull() return Vector(-16,-16,0),Vector(16,16,72) end
function other:GetHullDuck() return Vector(-16,-16,0),Vector(16,16,36) end
function other:GetPos() return server:GetPos()+self.delta end
other.delta=Vector(25,0,0)
assert(not gm:TryPropDisguise(server,source) and sends==4, "overlapping player")
other.delta=Vector(26,0,0)
assert(gm:TryPropDisguise(server,source), "touching faces")
other.delta=Vector(0,0,-40)
assert(not gm:TryPropDisguise(server,source), "standing player below")
other.ducking=true
assert(gm:TryPropDisguise(server,source), "room above crouched player")
other.delta=Vector(0,0,0)
other.observing=true
assert(gm:TryPropDisguise(server,source), "observer is not an obstacle")
server.yaw=90
gm:UpdatePropPose(server,prop,0)
blocked=true
gm:UpdatePropPose(server,prop,gm:GetPropYaw(server,prop))
assert(prop.PHShape.yaw==0,"view turn into wall should be blocked")
server.lockRotation=true
blocked=false
assert(gm:TryPropDisguise(server,source) and prop.PHShape.yaw==0,"copy retains last safe yaw")
server.lockRotation=false
assert(gm:TryPropDisguise(server,source) and prop.PHShape.yaw==90,"unlocked copy follows view")
server.usesNewRotation,server.bodyYaw=false,45
assert(gm:TryPropDisguise(server,source) and prop.PHShape.yaw==45,"disabled copy follows body")
server.usesNewRotation,server.yaw=true,0
-- Test both ends of the compact range and large custom models. The
-- simulated receiver checks every standing and crouching hull exactly.
local function dimensions(x,y,z,expected)
    assert(gm:ApplyDisguiseShape(server, source:GetModel(), 0, Vector(0,0,0), Vector(x,y,z), 25000))
    assert(client.high==Vector(x/2,y/2,z) and bits==expected)
end
dimensions(1,1,1,31)
dimensions(511.5,511.5,511.5,31)
dimensions(512,2,1,97)
dimensions(2,512,1,97)
dimensions(3,4,512,97)
assert(gm:TryPropDisguise(server,source))
local first=sends
for yaw=1,360 do
    gm:UpdatePropPose(server,prop,yaw)
    assert(bits==31)
end
print(("Full turn: %d updates, %d hull payload bits instead of %d"):format(sends-first,(sends-first)*31,(sends-first)*97))
print("PASS offset model, blocked turns, matching client/server hulls, resize messages and reset")

-- Exercise the actual damage handler between changes, including a lethal
-- one-point hit after a trip through a fractional-capacity disguise.
do
    local env = setmetatable({
        ENT={}, AddCSLuaFile=noop, include=noop, IsValid=function(v) return v~=nil end,
        GAMEMODE={InRound=function() return true end}, TEAM_PROPS=2, TEAM_HUNTERS=1
    }, {__index=_G})
    assert(loadfile("addons/prophunt_original/gamemodes/prop_hunt/entities/entities/ph_prop/init.lua","t",env))()
    prop.ApplyPropDamage=env.ENT.ApplyPropDamage
    local hunter = {}
    function hunter:IsPlayer() return true end
    function hunter:Team() return 1 end
    function hunter:Alive() return true end
    function hunter:IsObserver() return false end
    function hunter:GetActiveWeapon() return nil end
    function hunter:GetClass() return "player" end
    function server:KillSilent() self.killed=true end
    local function hit(n)
        env.ENT.OnTakeDamage(prop, {
            GetAttacker=function() return hunter end, GetInflictor=function() return hunter end,
            GetDamage=function() return n end
        })
    end
    local function change(volume)
        function source:GetPhysicsObject() return {GetVolume=function() return volume end} end
        assert(gm:TryPropDisguise(server,source))
    end
    hit(74)
    change(429)
    change(25000)
    assert(server.hp==1 and prop.health==1,"round trip must not award an extra HP")
    for hp=1,100 do
        prop.health,prop.max_health,prop.healthFraction=100,100,nil
        if hp<100 then hit(100-hp) end
        for i=1,10 do
            change(10)
            assert(prop.max_health==1 and server.hp==1 and prop.health==hp/100)
            change(429)
            assert(prop.max_health==1.716 and server.hp==math.ceil(hp*1.716/100))
            change(75000)
            assert(prop.max_health==200 and prop.health==2*hp and server.hp==2*hp)
            change(25000)
            assert(prop.health==hp and server.hp==hp)
        end
    end
    change(10)
    hit(0.625)
    change(75000)
    assert(prop.health==75 and server.hp==75,"fractional damage on a tiny disguise")
    hit(73)
    change(429)
    change(25000)
    hit(1)
    assert(server.killed,"one HP must be lethal after repeated changes")
    print("PASS disguise health limits, 4,000 changes, fractional damage and lethal rounding")
end

-- Render the real disguise with a stale network position. Only the active
-- owner should see the predicted position, and only while rendering.
vec.__index=vec
function vec:Rotate(angle)
    local a=math.rad(angle.y)
    self.x,self.y=self.x*math.cos(a)-self.y*math.sin(a),self.x*math.sin(a)+self.y*math.cos(a)
end
function client:Alive() return not self.dead end
function client:IsObserver() return self.observing end
function client:GetObserverMode() return self.mode or 0 end
function client:GetObserverTarget() return self.target end
function client:FlashlightIsOn() return self.light end
function client:EyePos() return Vector(10,20,94) end
function vec:DistToSqr(other)
    local d=self-other
    return d.x*d.x + d.y*d.y + d.z*d.z
end
local lightPos, blend = Vector(10.1,20,94), 0.8
client.PHHullHeight=97
local model = {owner=client, model="offset", network=Vector(99,99,99)}
local hooks,lookups,updates={},0,0
local remote={GetOwner=function() return server end}
local function disguises(class)
    assert(class=="ph_prop")
    lookups=lookups+1
    return {remote,model}
end
function model:GetOwner() return self.owner end
function model:GetModel() return self.model end
function model:OBBCenter() return Vector(5,8,6) end
function model:OBBMins() return Vector(-5,-12,-9) end
function model:GetAngles() return {y=90} end
function model:SetRenderOrigin(v) self.override=v end
function model:SetupBones() self.bones=self.override end
function model:UpdateShadow()
    updates=updates+1
    self.shadow=assert(self.override,"shadow refreshed at the network position")
end
function model:DrawModel(flags)
    self.drawn, self.flags, self.blend = self.override or self.network, flags, blend
end
local shadow, ssao = 0x40000000, 0x08000000
local inEye, chase, roaming = 4, 5, 6
local drawPath="addons/prophunt_original/gamemodes/prop_hunt/entities/entities/ph_prop/cl_init.lua"
assert(loadfile(drawPath,"t",{ENT=model,include=noop,LocalPlayer=function() return client end,
    TEAM_PROPS=2,ipairs=ipairs,hook={Add=function(event,_,fn) hooks[event]=fn end},ents={FindByClass=disguises},
    OBS_MODE_IN_EYE=inEye,OBS_MODE_CHASE=chase,OBS_MODE_ROAMING=roaming,
    STUDIO_SHADOWDEPTHTEXTURE=shadow,STUDIO_SSAODEPTHTEXTURE=ssao,
    bit={band=function(a,b) return a & b end},EyePos=function() return lightPos end,
    render={GetBlend=function() return blend end,SetBlend=function(b) blend=b end},
    IsValid=function(p) return p~=nil end,Angle=function(_,yaw) return {y=yaw} end}))()
model:Draw()
assert(math.abs(model.drawn.x-18)<0.001 and math.abs(model.drawn.y-15)<0.001 and model.drawn.z==39)
assert(model.bones==model.drawn and not model.override, "render origin leaked")

-- Source can build shadows before calling Draw. A culled disguise may never
-- receive a draw at all, and a light and the main view may draw it twice.
do
    local getPos,team=client.GetPos,client.Team
    local function frame(x,draw)
        function client:GetPos() return Vector(x,20,30) end
        local expected=Vector(x+8,15,39) -- bottom-center offset rotated 90 degrees
        model.drawn=nil
        hooks.PreRender()
        assert(model.override and model.override:DistToSqr(expected)<1e-8,"late or stale predicted pose")
        assert(model.bones==model.override and model.shadow==model.override,"shadow and bones disagree")
        if draw then
            model:Draw(shadow)
            assert(model.override and model.drawn==model.shadow,"depth pass discarded frame pose")
            model:Draw(1)
            assert(model.override and model.drawn==model.shadow,"visible pose disagrees with shadow")
        end
        hooks.PostRender()
        assert(not model.override and model.network==Vector(99,99,99),"frame pose leaked into gameplay")
    end
    frame(10,true)
    frame(38,true)
    frame(12,false)
    frame(12,true)
    assert(updates==3 and lookups==1,"stationary shadow refresh or repeated owner search")
    client.light,client.PHHullHeight=true,97
    hooks.PreRender()
    model.drawn=nil
    model:Draw(shadow)
    assert(not model.drawn and model.override,"flashlight pass lost the frame pose or blocked the light")
    model:Draw(1)
    assert(model.drawn==model.shadow and model.blend<0.4 and blend==0.8,"flashlight fade moved the disguise")
    hooks.PostRender()
    assert(not model.override)
    client.light,client.PHHullHeight=false,97
    hooks.PreRender()
    model.owner=server
    model:Draw(1)
    assert(not model.override and model.drawn==model.network,"ownership changed during render")
    hooks.PostRender()
    model.owner=client
    local function skipped()
        hooks.PreRender()
        assert(not model.override and updates==3,"inactive disguise received predicted shadow")
        hooks.PostRender()
    end
    client.GetPos=getPos
    client.dead=true
    skipped()
    client.dead,client.observing=false,true
    skipped()
    client.observing=false
    function client:Team() return 1 end
    skipped()
    assert(lookups==1,"searched for a disguise outside living Prop play")
    client.Team=team
    model.owner=server
    skipped()
    model.owner=client
    print("PASS predicted shadow through movement, reversal, multiple passes, culling and owner changes")
end

client.light,client.PHHullHeight=true,97
model.drawn, model.bones=nil,nil
model:Draw(shadow | 1)
assert(not model.drawn and not model.bones and not model.override, "disguise blocks the owner's flashlight")
model:Draw(1)
assert(model.drawn~=model.network and model.flags==1, "visible disguise missing with flashlight on")
assert(model.blend>0 and model.blend<0.4 and blend==0.8 and not model.override, "local fade leaked")
client.PHHullHeight=8
model:Draw(1)
assert(model.blend==blend, "tiny prop should remain visible")
client.PHHullHeight=nil
model:Draw(ssao | 1)
assert(model.flags==(ssao | 1) and model.blend==blend, "ambient occlusion pass changed")
lightPos=Vector(200,20,94)
model:Draw(shadow | 1)
assert(model.flags==(shadow | 1) and model.blend==blend, "shadow from an unrelated light lost")
lightPos=client:EyePos()
client.light=false
model:Draw(shadow)
assert(model.flags==shadow, "ordinary shadow missing while light is off")
model:Draw(1)
assert(model.blend==blend and blend==0.8, "disguise still faded with light off")
model.model="models/player/kleiner.mdl"
model:Draw()
assert(model.drawn==client:GetPos() and not model.override)
model.model="models/player/combine_soldier.mdl"
model:Draw()
assert(model.drawn==client:GetPos() and not model.override, "custom starting model offset")
client.light=true
model.drawn=nil
model:Draw(shadow)
assert(not model.drawn, "Kleiner blocks the owner's light")
client.dead=true
model:Draw(shadow)
assert(model.drawn==model.network and model.flags==shadow, "dead owner's view")
client.dead=false
client.observing=true
model.drawn=nil
model:Draw(shadow)
assert(model.drawn==model.network and model.flags==shadow, "observer view")
client.observing=false
model.owner=server
model.drawn=nil
model:Draw(shadow)
assert(model.drawn==model.network and model.flags==shadow, "remote disguise")
model:Draw(1)
assert(model.blend==0.8 and blend==0.8, "another player's disguise faded")
print("PASS predicted owner, rotated offset, flashlight, default disguise, observer and remote rendering")

-- Only the disguise around the currently followed player's eyes blocks the view.
client.observing,client.mode,client.target=true,inEye,server
model.model,model.drawn,model.bones="offset",nil,nil
model:Draw(1)
assert(not model.drawn and not model.bones and not model.override, "first-person target's disguise blocks the view")
model.owner=other
model:Draw(1)
assert(model.drawn==model.network and model.blend==blend, "first person hid another player's disguise")
model.owner,client.target,model.drawn=nil,nil,nil
model:Draw(1)
assert(model.drawn==model.network, "a missing observer target hid an unowned disguise")
model.owner,client.target=server,server
for _,mode in ipairs({chase,roaming}) do
    client.mode,model.drawn=mode,nil
    model:Draw(1)
    assert(model.drawn==model.network and model.blend==blend, "third-person observer lost the disguise")
end
client.observing,client.mode,client.target=false,nil,nil
print("PASS first-person spectator target, other disguises, missing target, chase and free roam")

-- A movement trace can see the floor but miss the Hunter entirely. Move
-- a 20 x 40 disguise past a 32 x 32 Hunter, with offsets relative to us.
do
    local target = {GetMaterial=noop, GetColor=noop, GetRenderMode=noop}
    function target:GetAngles() return {y=0} end
    function target:GetPos() return self.pos end
    function target:SetNotSolid(v) self.hidden=v end
    function server:SetPos(v) self.moved=v end
    server.SetLocalVelocity=noop
    prop.SetMaterial,prop.SetColor,prop.SetRenderMode=noop,noop,noop
    prop.health,prop.max_health,prop.healthFraction=75,100,nil
    util.IsInWorld=function() return true end
    function util.TraceHull(t)
        assert(t.filter[3]==target)
        if t.start.z>t.endpos.z then
            return {Hit=true,HitNormal=Vector(0,0,1),HitPos=target.pos}
        end
        return {}
    end
    local function replace(travel, at, clear, label)
        other.delta=at
        target.pos=server:GetPos()+travel
        server.moved,target.hidden=nil,nil
        local ok=gm:ApplyDisguiseShape(server,source:GetModel(),0,Vector(-10,-20,0),Vector(10,20,30),25000,target)
        assert(ok==clear,label)
        if clear then
            assert(target.hidden and server.moved==target.pos+Vector(0,0,0.1),label)
        else
            assert(not target.hidden and not server.moved,label)
        end
    end
    other.observing,other.ducking=false,false
    local straight, diagonal = Vector(100,0,0), Vector(100,100,0)
    replace(straight,Vector(50,35,0),false,"Hunter clips the path only")
    replace(straight,Vector(50,36,0),true,"parallel face contact")
    replace(straight,Vector(126,0,0),true,"touching at destination")
    replace(straight,Vector(125,0,0),false,"overlapping at destination")
    replace(Vector(-100,0,0),Vector(-50,0,0),false,"reverse direction")
    replace(diagonal,Vector(24,86,0),true,"diagonal corner contact")
    replace(diagonal,Vector(24,85,0),false,"diagonal corner overlap")
    replace(straight,Vector(50,0,-40),false,"standing Hunter below path")
    other.ducking=true
    replace(straight,Vector(50,0,-40),true,"crouching Hunter below path")
    other.observing=true
    replace(straight,Vector(50,0,0),true,"observer in path")
    print("PASS replacement path, face and corner contact, standing, crouching and observer bounds")
end
