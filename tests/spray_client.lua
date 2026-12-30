-- Lua 5.4. Exercise both sides of the catalog and the real client hooks.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local function load(name, env)
    return assert(loadfile(root..name..".lua", "t", setmetatable(env,{__index=_G})))()
end
local rgba = {}
local function color(r,g,b,a) return setmetatable({r=r,g=g,b=b,a=a or 255},rgba) end
local function isColor(c) return getmetatable(c)==rgba end
local function sameColor(a,b)
    return isColor(a) and isColor(b) and a.r==b.r and a.g==b.g and a.b==b.b and a.a==b.a
end
local dir,channel = "materials/prop_hunt/sprays/","PH_SprayCatalog"
local malformed = {"../x.png","/bad.png","foo/bar.png","a\\b.png","a.b.vmt","empty.",
    ".png","bad name.vmt","orphan.vtf","bad.png?x","bad.vmt.png",string.rep("z",61)..".png"}

-- The server sorts eligible assets, sends only names and adds the optional
-- matching VTF to the download list without consuming another catalog slot.
local files={"blue-wave.vmt","a_b.png","c.vmt"}
for _,name in ipairs(malformed) do files[#files+1]=name end
for i=80,1,-1 do files[#files+1]=("d%02d.png"):format(i) end
local resources,names,server,recipient={},{},{},{}
local mounted={["blue-wave.vtf"]=true,["extras/bird.png"]=true,
    ["extras/fish.vmt"]=true,["extras/fish.vtf"]=true}
local sv={
    GM=server,SERVER=true,Color=color,
    util={AddNetworkString=function(name) assert(name==channel) end},
    file={
        Find=function(pattern,where) assert(pattern==dir.."*" and where=="GAME") return files end,
        Exists=function(path,where)
            assert(where=="GAME" and path:sub(1,#dir)==dir)
            return mounted[path:sub(#dir+1)]
        end
    },
    resource={AddSingleFile=function(path)
        assert(not resources[path]) resources[path]=true
    end},
    net={
        Start=function(name) assert(name==channel) end,
        WriteUInt=function(n,bits) assert(bits==7 and n==64) end,
        WriteString=function(name) names[#names+1]=name end,
        Send=function(to) assert(to==recipient) end
    }
}
load("sh_sprays",sv)
server.PHSprays.SendCatalog(recipient)
local builtins=server.PHSprays.StockCount
assert(server.PHSprays.Personal==1)
assert(#server.PHSprays.Catalog==builtins+64 and #names==64 and names[1]=="a_b.png")
assert(names[2]=="blue-wave.vmt" and names[3]=="c.vmt" and names[64]=="d61.png")
for i,name in ipairs(names) do
    assert(resources[dir..name] and server.PHSprays.Catalog[builtins+i].key=="custom/"..name)
    resources[dir..name]=nil
end
assert(resources[dir.."blue-wave.vtf"])
resources[dir.."blue-wave.vtf"]=nil
assert(not next(resources))
local extra={"extras/bird.png","extras/fish.vmt"}
local bird,fish="custom/"..extra[1],"custom/"..extra[2]
local function invalid(s,files)
    local n=#s.Catalog
    local ok,reason=s.CheckExtra(files)
    assert(ok==false and type(reason)=="string" and #reason>0)
    assert(s.SetExtra(files)==false and #s.Catalog==n)
end
local badLists={false, "folder/test.png", {1}, {[2]=extra[1]}, {name=extra[1]},
    {extra[1],extra[1]}, {extra[1],"EXTRAS/BIRD.png"}}
for _, path in ipairs({"x.png","/x.png","../x.png","extras/a.b.png","extras/../bird.png",
    "bad dir/a.png","nested/dir/x.vmt","extra/absent.vtf","x/b.PNG","extras\\bird.png",
    "folder/x.png\0.vmt","folder/"..string.rep("x",54)..".png"}) do
    badLists[#badLists+1]={extra[1],path}
end
local svs=server.PHSprays
for _,list in ipairs(badLists) do invalid(svs,list) end
invalid(svs,{extra[1],"extras/missing.vmt"})
-- A saved pack can temporarily go missing. Keep the remaining files in
-- server order, but never relax the path checks or register a missing file.
local ok,_,available=svs.CheckExtra({extra[1],"extras/missing.vmt",extra[2]},true)
assert(ok and table.concat(available,",")==table.concat(extra,",") and not next(resources))
assert(not svs.CheckExtra({"../bad.png"},true))
assert(svs.CheckExtra(extra) and not next(resources) and #svs.Catalog==builtins+64)
assert(svs.SetExtra(extra) and svs.SetExtra(extra))
assert(resources[dir..extra[1]] and resources[dir..extra[2]] and resources[dir.."extras/fish.vtf"])
assert(#svs.Catalog==builtins+66 and svs.Catalog[builtins+65].key==bird)
assert(svs.Catalog[builtins+66].path=="prop_hunt/sprays/extras/fish")
local full={}
for i=1,65 do
    full[i]="extras/spray"..i..".png"
    mounted[full[i]]=true
end
invalid(svs,full)
full[65]=nil
assert(svs.SetExtra(full) and #svs.Catalog==builtins+128 and #svs.Catalog<256)
assert(svs.SetExtra(extra))

local vec={}
vec.__index=vec
local function V(x,y,z) return setmetatable({x=x,y=y,z=z},vec) end
function vec.__add(a,b) return V(a.x+b.x,a.y+b.y,a.z+b.z) end
function vec.__sub(a,b) return V(a.x-b.x,a.y-b.y,a.z-b.z) end
function vec.__mul(a,v) return V(a.x*v,a.y*v,a.z*v) end
function vec:Dot(v) return self.x*v.x+self.y*v.y+self.z*v.z end
function vec:Cross(v) return V(self.y*v.z-self.z*v.y,self.z*v.x-self.x*v.z,self.x*v.y-self.y*v.x) end
function vec:Normalize()
    local n=math.sqrt(self:Dot(self))
    self.x,self.y,self.z=self.x/n,self.y/n,self.z/n
end
function vec:DistToSqr(v) return (self-v):Dot(self-v) end
function vec:AngleEx(up) return {right=self,normal=up} end
local function angle(p,y,r)
    assert(p==0 and r==0)
    return {Forward=function() return V(math.cos(math.rad(y)),math.sin(math.rad(y)),0) end}
end

local gm,pl,hooks,commands,receivers={},{team=2},{},{},{}
function gm:FeatureEnabled(key) assert(key=="sprays") return not self.disabled end
local owner={ready=false}
function owner:IsPlayer() return true end
function pl:IsPlayer() return true end
function pl:Team() return self.team end
function pl:Alive() return not self.dead end
function pl:IsObserver() return self.observer end
local now,flags,cursor,pressed=110,{InRound=true},false,false
local eye=V(0,-70,60)
local opens,refreshes,ready=0,0,0
function gm:OpenSprays()
    opens=opens+1
    self.PHSprayMenu={
        RefreshCatalog=function() refreshes=refreshes+1 end,
        SprayStatus=function(self,a,msg) self.action,self.message=a,msg end,
        Close=function(self) self.removed=true end
    }
end
gm.PHKeys={Pressed=function(key) assert(key=="sprays") return pressed end}

local data,widths,out,sent
local function read() assert(#data>0, "read past the packet") return table.remove(data,1) end
local function event(name,bits,...)
    data,widths={...},bits
    receivers["PH_Spray"..name]()
    assert(#widths==0 and #data==0, "unread fields in "..name)
end
local function expect(name,id,tint,motion,key)
    assert(sent and sent.name=="PH_Spray"..name and sent[1]==id)
    if id then
        assert(#sent==(key and 4 or 3) and sent[4]==key and sameColor(sent[2],tint) and sent[3]==(motion or 2))
    else assert(#sent==0) end
    sent=nil
end
local net={
    Receive=function(name,fn) receivers[name]=fn end,
    ReadUInt=function(n) assert(n==table.remove(widths,1)) return read() end,
    ReadString=read,ReadFloat=read,ReadBool=read,ReadVector=read,ReadEntity=read,
    ReadColor=function(alpha)
        local c=read()
        assert(alpha==true and isColor(c))
        return color(c.r,c.g,c.b,c.a)
    end,
    Start=function(name) assert(not out and not sent) out={name=name} end,
    WriteUInt=function(value,bits)
        assert(#out==0 and bits==8 or #out==2 and bits==3 and value>=1 and value<=7)
        out[#out+1]=value
    end,
    WriteColor=function(c,alpha)
        assert(#out==1 and alpha==true and isColor(c))
        out[2]=color(c.r,c.g,c.b,c.a)
    end,
    WriteString=function(key) assert(#out==3) out[4]=key end,
    SendToServer=function() sent,out=out,nil end
}
local camera,art,draws=nil,nil,0
local env={
    SERVER=false,CLIENT=true,GM=gm,GAMEMODE=gm,HUNTER_BLINDLOCK_TIME=30,TEAM_PROPS=2,TEAM_HUNTERS=1,
    Color=color,IsColor=isColor,Vector=V,Angle=angle,net=net,
    LocalPlayer=function() return pl end,CurTime=function() return now end,EyePos=function() return eye end,
    IsValid=function(ent) return ent and not ent.removed end,
    GetGlobalBool=function(name) return flags[name] end,
    GetGlobalFloat=function(name) assert(name=="RoundStartTime") return 100 end,
    vgui={CursorVisible=function() return cursor end},
    hook={Add=function(name,_,fn) hooks[name]=fn end,
        Run=function(name) assert(name=="PHSprayCatalogReady") ready=ready+1 end},
    concommand={Add=function(name,fn) commands[name]=fn end},
    cam={
        Start3D2D=function(pos,ang,scale) assert(not camera and scale==38/256) camera={pos=pos,ang=ang} end,
        End3D2D=function() assert(camera) camera=nil end
    }
}
load("sh_sprays",env)
local s=gm.PHSprays
assert(#s.Catalog==builtins and s.StockCount==builtins and s.Personal==1 and s.Catalog[2].name=="Bullseye")
assert(s.Cooldown==20 and s.Range==192 and s.Size==38)
assert(s.DefaultMotion==2 and table.concat(s.Motions,",")=="Still,Pulse,Spin,Sway,Bounce,Slide,Orbit")
-- Verified against Garry's Mod's content_cstrike VPK. Preserve exact
-- filenames (including "kamikazi") and the slot IDs sent over the wire.
local stock={"bullseye","crosshairs","crybaby","elited","flashbanged","grenaded","headshot",
    "insights","kamikazi","kilroy","knifed","nobombs","nosmoking","nowar","touchdown"}
local paint={"eye","smile","noughtsncrosses"}
assert(s.Catalog[1].key=="personal")
for i,name in ipairs(stock) do
    local logo=s.Catalog[i+1]
    assert(logo.key=="spray_"..name and logo.path=="vgui/logos/"..logo.key and not logo.custom)
end
for i,name in ipairs(paint) do
    local decal=s.Catalog[#stock+1+i]
    assert(decal.key=="spray_paint_"..name and decal.path=="decals/"..name and not decal.custom)
    if name=="noughtsncrosses" then
        assert(decal.name=="Noughts and Crosses" and decal.shortName=="Tic-tac-toe")
    end
end
-- Pin the new slots after the logos and Paint decals. A saved design must
-- identify a single entry even when a server adds all 64 custom designs.
local native={
    "lag_sign","error_model","gmod_logo","tool_gun","heart_trail","wheel_arrows",
    "flattywood","gravity_gun","skull","progress_cog","loading_ring","mystery_avatar",
    "scorch","bird_droppings","extinguisher","alien_splatter","blood_spatter",
    "gnome","watermelon","traffic_cone","soda_can","wooden_crate","barrel","kitchen_stove","chair",
    "lambda_stencil","sprayed_lambda","skull_graffiti","teal_bubble_tag","red_bubble_tag","sky_blue_tag",
    "white_block_tag","layered_tag","masked_figure","coil","orange_tag","chalk_tag"
}
local first=#stock+#paint+2
assert(#native==37 and first+#native-1==builtins)
for i,id in ipairs(native) do
    local entry=s.Catalog[first+i-1]
    assert(entry.key=="spray_"..id and not entry.custom and not entry.stencilTint)
end
server.PHShop={categories={}}
load("sh_preferences",sv)
local keys,paths={},{}
for i,entry in ipairs(server.PHSprays.Catalog) do
    assert(server.PHPreferences.Valid("sprayDesign",entry.key) and not keys[entry.key])
    keys[entry.key]=true
    if i~=s.Personal then
        assert(entry.path and not paths[entry.path])
        paths[entry.path]=true
    end
end
assert(not paths["decals/break1"] and not paths["decals/concrete/shot1"] and not paths["decals/beersplash"])
-- Material decoding has its own suite. Simulate a player whose native spray
-- is still downloading and a server asset that never arrived on this client.
function s.Available(index,player)
    if index==s.Personal then return not player or player==pl or (not player.removed and player.ready) end
    return s.Catalog[index] ~= nil and s.Catalog[index].key~="custom/absent.png"
end
local phrases={}
dofile("tests/support/localization.lua")(env,phrases)
load("cl_sprays",env)
hooks.InitPostEntity()
expect("Sync")
s.Request()
assert(not sent)
-- Admin settings may arrive before automatic names or after them.
for _,list in ipairs(badLists) do invalid(s,list) end
assert(s.CheckExtra(extra) and s.SetExtra(extra))
s.SetDisabled({[fish]=true,["custom/blue-wave.vmt"]=true})
event("Catalog",{7},64,table.unpack(names))
for i,entry in ipairs(server.PHSprays.Catalog) do assert(s.Catalog[i].key==entry.key) end
assert(ready==1 and s.Catalog[builtins+66].disabled and s.Catalog[builtins+2].disabled)
assert(s.Catalog[builtins+65].name=="Bird" and s.Catalog[builtins+65].extra)
local cachedBird=s.Catalog[builtins+65]
event("Catalog",{7},0)
assert(#s.Catalog==builtins+2 and s.Catalog[builtins+1]==cachedBird and s.Catalog[builtins+2].disabled)
s.SetDisabled({})
assert(s.SetExtra({}) and #s.Catalog==builtins)

-- Both menu paths and the player's configured shortcut share the same window.
cursor,pressed=true,true
hooks.Think()
assert(opens==0)
cursor=false
hooks.Think()
assert(opens==1)
hooks.Think()
assert(gm.PHSprayMenu.removed)
pressed=false
hooks.Think()
commands.ph_sprays()
event("Open",{})
assert(opens==3)
local frame=gm.PHSprayMenu
local custom={"absent.png","blue-wave.vmt","a_b.png"}
local absent,wave,last=builtins+1,builtins+2,builtins+#custom
local function refresh() event("Catalog",{7},#custom,table.unpack(custom)) end
refresh()
assert(#s.Catalog==last and s.Catalog[wave].name=="Blue wave")
local cached=s.Catalog[wave]
refresh()
assert(cached==s.Catalog[wave],"resync lost the cached item")
event("Catalog",{7},65)
for _,bad in ipairs(malformed) do
    event("Catalog",{7},2,"first.png",bad)
    assert(#s.Catalog==last and s.Catalog[absent].key=="custom/absent.png")
end
assert(refreshes==2 and ready==4 and draws==0 and not art)

local tint=color(79,201,5,147)
local transparent=color(12,34,56,0)
s.Place(1,tint)
s.Remove()
local allowed,reason,kind=s.CanPlace()
assert(not sent and not allowed and reason:find("released") and not reason:find("%d") and not kind)
now=130
for _,field in ipairs({"dead","observer","PHOrbit","removed"}) do
    pl[field]=true
    assert(not s.CanPlace())
    pl[field]=nil
end
flags.InRound=false
assert(not s.CanPlace())
flags.InRound,flags.IsEndOfGame=true,true
assert(not s.CanPlace())
flags.IsEndOfGame=false
pl.team=1002
assert(not s.CanPlace())
pl.team=1
s.Place(absent,tint)
s.Place(last+1,tint)
s.Place(2,0)
s.Place(2,transparent)
s.Place(2,{r=0,g=0,b=0,a=255})
for _,bad in ipairs({0,-1,8,2.5,"2",false}) do s.Place(2,tint,bad) end
assert(not sent)
s.Place(wave,tint,1)
expect("Place",wave,tint,1)
event("Status",{2},true,150,1,"Placed")
assert(s.HasActive and s.NextTime==150 and frame.action==1 and frame.message=="Placed")
allowed,reason,kind=s.CanPlace()
assert(not allowed and kind=="cooldown" and reason=="Spray again in 20s.")
s.Place(3,tint)
assert(not sent)
s.Remove()
expect("Remove")
event("Status",{2},false,150,2,"Removed")
now=149.8
allowed,reason,kind=s.CanPlace()
assert(not s.HasActive and not allowed and frame.action==2 and kind=="cooldown" and reason=="Spray again in 1s.")
now,pl.team=150,2
assert(s.CanPlace())
s.Place(s.Personal,tint,7)
expect("Place",s.Personal,tint,7)
event("Status",{2},false,0,3,"No room")
assert(frame.action==3 and frame.message=="No room" and not s.CanPlace())
phrases["prophunt.picker.placed"]="Spray placé."
phrases["prophunt.picker.spray_cooldown"]="Dans {1} s."
event("Status",{2},true,0,1,"Spray placed.")
assert(frame.message=="Spray placé.")
event("Status",{2},false,0,3,"Spray again in 12s.")
assert(frame.message=="Dans 12 s.")
event("Status",{2},false,0,3,"Spray again in 12s. 100% {1}")
assert(frame.message=="Spray again in 12s. 100% {1}")
phrases["prophunt.picker.spray_cooldown"]=nil
now=now+0.31
assert(s.CanPlace())
s.Place(builtins,tint)
expect("Place",builtins,tint)

local origin,wall,floor=V(0,0,0),V(0,-1,0),V(0,0,1)
local diagonal=V(.6,-.8,0)
local function add(id,index,normal,shade,player,motion)
    local extra=player and {player,motion or 2} or {motion or 2}
    event("Add",{16,8,9,3},id,index,shade or tint,origin,normal.x,normal.y,normal.z,90,147,table.unpack(extra))
end
local shown
local function render(expected,...)
    draws,shown=0,{}
    hooks.PostDrawTranslucentRenderables(...)
    assert(not camera and draws==expected and not sent and not out)
end
function s.Draw(i,x,y,size,time,shade,player,motion)
    assert(camera and x==0 and y==0 and size==256 and time==now-147 and sameColor(shade,tint))
    if i==s.Personal then assert(player==owner) else assert(player==nil) end
    if not s.Available(i,player) then return end
    assert(camera.pos:DistToSqr(camera.ang.normal*0.18)<1e-8)
    if i==builtins then
        assert(camera.ang.normal:DistToSqr(diagonal)<1e-8)
        assert(camera.ang.right:DistToSqr(V(.8,.6,0))<1e-8)
    else
        assert(camera.ang.right:DistToSqr(V(1,0,0))<1e-8)
    end
    assert(s.Motions[motion])
    art,draws,shown[i]=i,draws+1,motion
end
local _,down=s.Axes(wall,140)
assert(down:DistToSqr(V(0,0,-1))<1e-8)
_,down=s.Axes(floor,90)
assert(down:DistToSqr(V(0,-1,0))<1e-8)
add(1,2,wall,nil,nil,1)
render(0,true,false,false)
render(0,false,true,false)
render(0,false,false,true)
flags.InRound=false
render(0)
flags.InRound=true
eye=V(0,10,0)
render(0)
eye=V(0,-3100,60)
render(0)
eye=V(0,-70,60)
render(1)
assert(art==2 and shown[2]==1)
add(2,4,floor,nil,nil,3)
render(2)
assert(shown[2]==1 and shown[4]==3)
event("Delete",{16},1)
render(1)
assert(art==4)
add(2,builtins,diagonal)
render(1)
assert(art==builtins and shown[builtins]==2)

-- A personal spray may arrive before the engine finishes downloading it.
-- Only personal packets carry an entity. Never substitute LocalPlayer's art.
add(2,s.Personal,wall,tint,owner,7)
render(0)
owner.ready=true
render(1)
assert(art==s.Personal and shown[art]==7)
owner.removed=true
add(2,s.Personal,wall,tint,owner)
owner.removed=false
render(0)
add(2,s.Personal,wall,tint,{IsPlayer=function() return false end})
render(0)
add(2,s.Personal,wall,transparent,owner)
render(0)
-- Replacements remove even a previously visible design if unusable.
for _,index in ipairs({absent,last+1,255}) do
    add(2,2,wall)
    add(2,index,wall)
    render(0)
end
add(2,2,wall,transparent)
render(0)
for _,bad in ipairs({0,8}) do
    add(2,2,wall,nil,nil,bad)
    add(3,s.Personal,wall,tint,owner,bad)
    render(0)
end
add(2,wave,wall,nil,nil,4)
render(1)
assert(art==wave and shown[art]==4)
now=now+0.4
render(1)
assert(shown[wave]==4)
add(2,last,wall,nil,nil,5)
render(1)
assert(art==last and shown[art]==5)
event("Catalog",{7},0)
render(0)
event("Status",{2},true,170,0,"")
event("Clear",{})
assert(not s.HasActive and s.NextTime==170)
refresh()
render(0)
add(3,2,wall,nil,nil,6)
event("Status",{2},true,170,0,"")
hooks.OnReloaded()
expect("Sync")
hooks.OnReloaded()
assert(not sent and s.HasActive)
render(1)
assert(shown[2]==6)
event("Clear",{})
assert(not s.HasActive)
render(0)
commands.ph_sprays()
local before=opens
add(3,2,wall)
event("Status",{2},true,170,0,"")
gm.disabled=true
hooks.PHFeatureChanged("sprays",false)
assert(gm.PHSprayMenu.removed and not s.HasActive and s.NextTime==170)
render(0)
now=200
commands.ph_sprays()
event("Open",{})
s.Request()
s.Place(2,tint)
assert(not sent and not s.CanPlace() and opens==before)
gm.disabled=false
hooks.PHFeatureChanged("sprays",true)
expect("Sync")
render(0)
-- An extra placement can arrive in the initial server sync before its
-- admin list. Once present it follows its key, not a reused index.
add(7,last+2,wall,nil,nil,3)
render(0)
assert(s.SetExtra(extra))
render(1)
assert(shown[last+2]==3)
assert(s.SetExtra({extra[2],extra[1]}))
render(1)
assert(shown[last+1]==3)
s.SetDisabled({[fish]=true})
render(0)
s.Place(last+1,tint)
assert(not sent)
s.Place(last+2,tint,3)
expect("Place",last+2,tint,3,bird)
s.SetDisabled({})
render(0)
print("PASS spray resources, shortcuts, RGBA and motion placement, cooldowns, personal owners, late downloads, render passes and cleanup")
