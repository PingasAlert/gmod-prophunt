-- Lua 5.4. Exercise the server module with a wall, a floor and interrupted traces.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local vec = {}
vec.__index = vec
local function V(x,y,z) return setmetatable({x=x,y=y,z=z},vec) end
function vec.__add(a,b) return V(a.x+b.x,a.y+b.y,a.z+b.z) end
function vec.__sub(a,b) return V(a.x-b.x,a.y-b.y,a.z-b.z) end
function vec.__mul(a,b) return V(a.x*b,a.y*b,a.z*b) end
function vec:Dot(v) return self.x*v.x+self.y*v.y+self.z*v.z end
function vec:DistToSqr(v) return (self-v):Dot(self-v) end

local color={}
local function Color(r,g,b,a) return setmetatable({r=r,g=g,b=b,a=a},color) end
local function isColor(c) return getmetatable(c)==color end
function color.__eq(a,b) return a.r==b.r and a.g==b.g and a.b==b.b and a.a==b.a end
local white, faint, custom = Color(255,255,255,255),Color(0,127,255,1),Color(31,9,200,188)
local H,P,now,start = 1,2,100,100
local gm = {active=true}
dofile("tests/support/notices.lua")(gm)
local files = {}
for i=1,14 do files[i]="art"..i..".png" end
assert(loadfile(root.."sh_sprays.lua","t",setmetatable({
    SERVER=true, GM=gm, util={AddNetworkString=function() end},
    file={Find=function() return files end, Exists=function() return true end},
    resource={AddSingleFile=function() end}
},{__index=_G})))()
local s=gm.PHSprays
assert(#s.Catalog==70)
function gm:FeatureEnabled(key) assert(key=="sprays") return not self.disabled end
function gm:InRound() return self.active end
local function player(id,side)
    local pl = {id=id,side=side,ph_prop=side==P and {} or nil}
    function pl:IsPlayer() return true end
    function pl:IsBot() return self.bot or false end
    function pl:IsAdmin() return self.admin end
    function pl:IsListenServerHost() return self.host end
    function pl:Alive() return not self.dead end
    function pl:IsObserver() return self.observer end
    function pl:Team() return self.side end
    function pl:UserID() return self.id end
    function pl:SteamID64() return self.steam or (self.lan and "0" or "7656119800000000"..self.id) end
    function pl:ChatPrint(text) self.chat=text end
    function pl:EyePos() return V(0,0,64) end
    function pl:EyeAngles()
        return {y=self.floor and -89.6 or 0,Forward=function() return self.floor and V(0,0,-1) or V(1,0,0) end}
    end
    return pl
end

local calls, fault, checked = 0, nil, {}
local wall, floor = V(-1,0,0), V(0,0,1)
function s.Axes(normal,yaw)
    if normal==wall then assert(yaw==0) return V(0,1,0),V(0,0,-1) end
    assert(normal==floor and yaw==270)
    return V(-1,0,0), V(0,1,0)
end
local function trace(t)
    calls=calls+1
    local pl=t.filter[1]
    assert(t.filter[2]==pl.ph_prop and t.mask==123)
    local normal=pl.floor and floor or wall
    local origin=pl.floor and V(0,0,0) or V(130,0,64)
    local pos=origin
    if t.start:DistToSqr(pl:EyePos())==0 then
        assert(t.endpos:DistToSqr(t.start + pl:EyeAngles():Forward()*192)==0)
        checked={}
    else
        pos=(t.start+t.endpos)*0.5
        assert((t.start-pos):Dot(normal)>0 and (t.endpos-pos):Dot(normal)<0)
        local right,down=s.Axes(normal,pl.floor and 270 or 0)
        local u,v=(pos-origin):Dot(right),(pos-origin):Dot(down)
        assert(math.abs(u)<=19 and math.abs(v)<=19 and (pos-origin):Dot(normal)==0)
        if (math.abs(u)==19 or u==0) and (math.abs(v)==19 or v==0) then
            checked[("%d/%d"):format(u,v)]=true
        end
    end
    local result={Hit=true,HitWorld=true,HitNormal=normal,HitPos=pos}
    if fault then fault(result,calls) end
    return result
end
local function supported()
    for _,u in ipairs({-19,0,19}) do
        for _,v in ipairs({-19,0,19}) do
            if u~=0 or v~=0 then assert(checked[u.."/"..v],"missing support trace") end
        end
    end
end

local hooks, registered, receive, queue = {},{},{},{}
local msg, input
local function write(value) msg[#msg+1]=value end
local function finish(pl)
    msg.to=pl
    queue[#queue+1]=msg
    msg=nil
end
local function pop(name,pl)
    local m=assert(table.remove(queue,1),"missing "..name)
    assert(m.name=="PH_Spray"..name and m.to==pl, m.name.." instead of "..name)
    return m
end
local function empty() assert(#queue==0 and not msg,"unexpected packet") end
function s.SendCatalog(pl) pl.catalog=(pl.catalog or 0)+1 end
function string.Trim(text) return text:match("^%s*(.-)%s*$") end
local env=setmetatable({
    SERVER=true,GM=gm,GAMEMODE=gm,HUNTER_BLINDLOCK_TIME=30,MASK_SOLID=123,
    Color=Color,IsColor=isColor,
    CurTime=function() return now end,
    GetGlobalFloat=function(k) assert(k=="RoundStartTime") return start end,
    IsValid=function(pl) return pl and not pl.left end,
    hook={
        Add=function(event,key,fn) hooks[event]=fn end,
        Run=function(event,pl) assert(event=="PlayerSpray") return pl.veto end
    },
    util={TraceLine=trace,AddNetworkString=function(name) registered[name]=true end},
    net={
        Receive=function(name,fn) assert(registered[name]) receive[name]=fn end,
        ReadUInt=function(n)
            assert(n==8 and not input.indexRead or n==3 and input.tintRead)
            input.indexRead=true
            return assert(input[n])
        end,
        ReadColor=function(alpha)
            assert(input.indexRead and alpha==true and isColor(input.tint))
            input.tintRead=true
            return input.tint
        end,
        ReadString=function() assert(input.tintRead) return assert(input.key) end,
        Start=function(name) assert(registered[name] and not msg) msg={name=name} end,
        WriteUInt=function(v,n)
            assert(v>=0 and v<2^n and v%1==0)
            local bits=msg.name=="PH_SprayStatus" and 2 or ({16,8,[8]=9,[10]=3,[11]=3})[#msg+1]
            assert(n==bits,"unexpected bit width") write(v)
        end,
        WriteColor=function(c,alpha) assert(isColor(c) and alpha==true and #msg==2) write(c) end,
        WriteEntity=function(pl) assert(msg[2]==s.Personal and #msg==9 and pl:IsPlayer()) write(pl) end,
        WriteVector=write,WriteFloat=write,WriteBool=write,WriteString=write,
        Send=finish,Broadcast=function() finish(nil) end
    }
},{__index=_G})
assert(loadfile(root.."sv_accounts.lua","t",env))()
assert(loadfile(root.."sv_sprays.lua","t",env))()
env.TEAM_HUNTERS,env.TEAM_PROPS=H,P
local function place(pl,index,tint,bits,motion,key)
    input={[8]=index,tint=tint,key=key}
    if bits~=40 then input[3]=motion or s.DefaultMotion end
    receive.PH_SprayPlace(bits or 43,pl)
    input=nil
end
local function status(pl,action,has,deadline)
    local m=pop("Status",pl)
    assert(#m==4 and m[1]==has and m[3]==action and type(m[4])=="string")
    if action==3 then assert(#m[4]>0) end
    if deadline then assert(m[2]==deadline) end
    empty()
end
local function mark(index,tint,normal,time,recipient,owner,motion)
    local m=pop("Add",recipient)
    assert(#m==(index==s.Personal and 11 or 10) and m[#m]==(motion or s.DefaultMotion))
    if index==s.Personal then assert(m[10]==owner) end
    assert(m[2]==index and m[3]==tint and m[9]==time)
    assert(m[5]==normal.x and m[6]==normal.y and m[7]==normal.z)
    assert(m[4]:DistToSqr(normal==wall and V(130,0,64) or V(0,0,0))==0)
    assert(m[8]==(normal==wall and 0 or 270))
    return m[1]
end

local p,h,viewer,bot = player(1,P),player(2,H),player(3,1002),player(4,H)
h.floor,bot.bot=true,true
local say, sync, remove = hooks.PlayerSay, receive.PH_SpraySync, receive.PH_SprayRemove
assert(say(p,"!mspray someone")==nil and say(p,"!mspray")=="")
pop("Open",p)
assert(say(p,"!mspray")=="")
now=101
assert(say(p,"  !MOVINGSPRAY ")=="")
pop("Open",p)
place(nil,1,white)
place(bot,1,white)
place(p,1,white,12)
place(p,1,white,39)
place(p,1,white,41)
place(p,1,white,42)
place(p,1,white,44)
remove(1,p)
sync(8,p)
empty()
place(p,0,white)
status(p,3,false)
place(p,1,white)
empty()
now=102
place(h,70,Color(255,255,255,0))
status(h,3,false)
local function reject(pl,index,tint,motion)
    assert(not gm:PlaceSpray(pl,index or 1,tint or white,motion))
    status(pl,3,false)
end
reject(p)
reject(h)
now=129
place(p,2,white,43,0)
status(p,3,false)
now=130
for _,bad in ipairs({0,-1,8,2.5,"2",false}) do reject(h,1,white,bad) end
reject(h,71)
reject(h,1,4) -- legacy tint index
reject(h,1,{r=0,g=1,b=2,a=255})
for _,bad in ipairs({Color(-1,1,2,3),Color(0,256,2,3),Color(1,2,0.5,4),
    Color(1,2,3,0),Color(1,2,3,1.5),Color(1,2,3,256),Color(1,2,3,nil)}) do
    reject(h,1,bad)
end
gm.active=false
reject(p)
gm.active,gm.IsEndOfGame=true,true
reject(h)
gm.IsEndOfGame=false
reject(viewer)
for _,field in ipairs({"dead","observer","PHHunterHiding","PHOrbit","veto"}) do
    p[field]=true
    reject(p)
    p[field]=nil
end
assert(calls==0)

-- Reject doors, ordinary props, hidden faces, ceiling and broken edges.
for _,bad in ipairs({{Hit=false},{HitWorld=false},{HitSky=true},{HitNoDraw=true},
    {StartSolid=true},{AllSolid=true},{HitBox=1},{HitNormal=V(0,0,-1)}}) do
    fault=function(tr) for k,v in pairs(bad) do tr[k]=v end end
    reject(h)
end
for _,bad in ipairs({"hole","door","tilt","step"}) do
    calls=0
    fault=function(tr,n)
        if n~=9 then return end
        if bad=="hole" then tr.Hit=false
        elseif bad=="door" then tr.HitWorld=false
        elseif bad=="tilt" then tr.HitNormal=floor
        else tr.HitPos=tr.HitPos+wall*0.5 end
    end
    reject(p)
    assert(calls==9)
end
fault=nil
local submitted=Color(0,127,255,1)
place(p,s.Personal,submitted,43,7)
submitted.a=0 -- changing a reusable color must not change the stored spray
supported()
local pid=mark(s.Personal,faint,wall,130,nil,p,7)
status(p,1,true,150)
place(h,2,custom,43,1)
supported()
local hid=mark(2,custom,floor,130,nil,nil,1)
assert(hid~=pid)
status(h,1,true,150)
local previous=calls
now=131
place(p,1,white)
status(p,3,true,150)
assert(calls==previous)
p.dead,p.side=true,1002
if hooks.PostPlayerDeath then hooks.PostPlayerDeath(p) end
if hooks.OnPlayerChangedTeam then hooks.OnPlayerChangedTeam(p) end
assert(say(viewer,"!clearmsprays")=="")
assert(viewer.chat:find("admin"))
remove(0,viewer)
status(viewer,3,false)

-- Late viewers see both marks even after a death or team change.
local function syncBoth(pl)
    sync(0,pl)
    pop("Clear",pl)
    for _=1,2 do
        if queue[1][1]==pid then assert(mark(s.Personal,faint,wall,130,pl,p,7)==pid)
        else assert(mark(2,custom,floor,130,pl,nil,1)==hid) end
    end
    status(pl,0,pl==p)
end
syncBoth(viewer)
sync(0,viewer)
assert(viewer.catalog==1)
empty()
p.dead,p.side=false,P
now=150
place(p,2,white,43,0)
status(p,3,true,150)
syncBoth(p)
now=150.5
fault=function(tr) tr.HitSky=true end
place(p,2,white)
status(p,3,true)
syncBoth(viewer)
fault=nil
now=151
place(p,70,custom,43,4)
assert(mark(70,custom,wall,151,nil,nil,4)==pid)
status(p,1,true,171)
p.dead=true
remove(0,p)
assert(pop("Delete")[1]==pid)
status(p,2,false,171)
remove(0,p)
empty()
p.dead=false
now=152
hooks.PlayerDisconnected(p)
p=player(1,P)
place(p,1,white)
status(p,3,false,171)
hooks.PlayerDisconnected(h)
assert(pop("Delete")[1]==hid)
empty()

-- Admin clear, round cleanup and reload leave the account cooldown intact.
local a,b=player(5,P),player(6,P)
a.lan,b.lan=true,true
for _,pl in ipairs({a,b}) do
    place(pl,1,white)
    mark(1,white,wall,152,nil,pl)
    status(pl,1,true,172)
end
viewer.admin=true
assert(say(viewer,"!clearmsprays")=="")
pop("Clear")
now=153
place(a,1,white)
status(a,3,false,172)
now=172
assert(gm:PlaceSpray(bot,2,white))
mark(2,white,wall,172)
gm:ResetSprays()
pop("Clear")
assert(not gm:PlaceSpray(bot,2,white))
empty()
place(a,1,white,40) -- legacy packet, no motion field
mark(1,white,wall,172,nil,a)
status(a,1,true,192)
hooks.PreCleanupMap()
pop("Clear")
place(b,1,white)
mark(1,white,wall,172,nil,b)
status(b,1,true,192)
hooks.OnReloaded()
pop("Clear")
now=173
sync(0,a)
pop("Clear",a)
status(a,0,false,192)
now=192
place(a,2,white)
mark(2,white,wall,192)
status(a,1,true,212)
gm.disabled=true
hooks.PHFeatureChanged("sprays",false)
pop("Clear")
local before=calls
now=193
assert(say(b,"!mspray")=="" and b.chat:find("disabled"))
sync(0,b)
remove(0,a)
empty()
place(b,2,white)
status(b,3,false)
assert(calls==before,"disabled spray reached placement traces")
gm.disabled=false
hooks.PHFeatureChanged("sprays",true)
sync(0,a)
pop("Clear",a)
status(a,0,false,212)
now=194
place(b,2,white)
mark(2,white,wall,194)
status(b,1,true,214)
b.lan=false
hooks.PlayerAuthed(b)
hooks.PlayerDisconnected(b)
pop("Delete")
local reconnect=player(6,P)
place(reconnect,2,white)
status(reconnect,3,false,214)

local x,y=player(7,P),player(8,H)
for _,pl in ipairs({x,y}) do
    pl.steam="00000000000000000"
    place(pl,2,white)
    mark(2,white,wall,194)
    status(pl,1,true,214)
end
now=195
x.steam=""
place(x,2,white)
status(x,3,true,214)
now=196
x.steam=nil
place(x,2,white)
status(x,3,true,214)
hooks.PlayerAuthed(x)
assert(gm.PHSprayCooldowns[x:SteamID64()]==214,"lazy transfer is not repeated on authentication")
y.steam=nil
gm.PHSprayCooldowns[y:SteamID64()]=216
hooks.PlayerAuthed(y)
place(y,2,white)
status(y,3,true,216)
-- Disabling a design only clears marks made with that design. The owner
-- learns that it is gone but keeps the full cooldown, even on re-enable.
gm:ResetSprays()
pop("Clear")
now=230
place(x,1,white)
local personal=mark(1,white,wall,now,nil,x)
status(x,1,true,250)
place(y,70,custom)
local other=mark(70,custom,wall,now)
status(y,1,true,250)
s.SetDisabled({personal=true})
assert(pop("Delete")[1]==personal)
status(x,0,false,250)
now=231
before=calls
place(p,1,white)
status(p,3,false)
assert(calls==before)
sync(0,viewer)
pop("Clear",viewer)
assert(mark(70,custom,wall,230,viewer)==other)
status(viewer,0,false)
s.SetDisabled({})
place(x,1,white)
status(x,3,false,250)
-- Extra designs require both the index and its matching, bounded key.
assert(s.SetExtra({"extras/bird.png","extras/fish.png"}))
local key="custom/extras/fish.png"
local bits=43+(#key+1)*8
now=232
place(p,72,white)
status(p,3,false)
now=233
place(p,71,white,bits,3,key)
status(p,3,false)
now=234
place(p,72,white,bits+8,3,key)
status(p,3,false)
assert(calls==before)
now=235
place(p,72,white,bits,3,key)
local id=mark(72,white,wall,now,nil,nil,3)
status(p,1,true,255)
assert(s.SetExtra({"extras/fish.png"}))
empty()
sync(0,viewer)
pop("Clear",viewer)
for _=1,2 do
    if queue[1][1]==id then assert(mark(71,white,wall,235,viewer,nil,3)==id)
    else assert(mark(70,custom,wall,230,viewer)==other) end
end
status(viewer,0,false)
s.SetDisabled({[key]=true})
assert(pop("Delete")[1]==id)
status(p,0,false,255)
now=256
place(p,71,white,bits,3,key)
status(p,3,false)
assert(s.SetExtra({}))
empty()
print("PASS moving sprays, motion and legacy defaults, RGBA, personal owner privacy, placement, cooldowns, late sync and cleanup")
