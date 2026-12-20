-- Lua 5.4. Drive the client renderer with in-memory Source files and materials.
local root="addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local now,gm,files,reads,writes,deletes=0,{},{},0,0,0
local cvars={cl_playerspraydisable=false,r_spray_lifetime=2,cl_allowdownload=true,
    cl_logofile="materials\\vgui\\logos\\local logo.vtf"}
local function owner(id)
    return {id=id,IsPlayer=function(self) return not self.npc end,
        GetPlayerInfo=function(self) return {customfiles={self.id}} end}
end
local me,remote=owner("01020304"),owner("87A9CBED")
local dat="download/user_custom/87/87a9cbed.dat"
local temp="prop_hunt/sprays/87a9cbed_42500.vtf"
local valid="VTF\0"..string.rep("v",100)
local size,failWrite,badTexture
local fs={
    Exists=function(path,where) assert(where==(path==temp and "DATA" or "GAME")) return files[path]~=nil end,
    Size=function(path,where)
        assert(where=="GAME" and path:match("^download/user_custom/%x%x/%x+%.dat$"))
        return size or (files[path] and #files[path]) or -1
    end,
    Read=function(path,where) assert(where=="GAME" and path==dat) reads=reads+1 return files[path] end,
    CreateDir=function(dir) assert(dir=="prop_hunt/sprays") end,
    Write=function(path,data)
        assert(path==temp and data==valid and not files[temp])
        if failWrite then return false end
        files[path],writes=data,writes+1
        return true
    end,
    Delete=function(path) assert(path==temp and files[path]==valid) files[path],deletes=nil,deletes+1 end
}

local function mat(path)
    return {
        path=path,
        IsError=function() return path=="error" end,
        GetShader=function() return path=="lit" and "VertexLitGeneric" or "UnlitGeneric" end,
        GetInt=function(_,key) assert(key=="$flags") return path=="ignorez" and 32770 or 2 end,
        GetTexture=function(_,key)
            assert(key=="$basetexture")
            if path=="empty" then return end
            return {IsError=function() return path=="broken" or badTexture end,
                GetNumAnimationFrames=function() return 4 end}
        end,
        SetInt=function(self,key,n) assert(key=="$frame") self.frame=n end
    }
end
local wrappers,shutdown=0
local function wrap(name,shader,params)
    local path=params["$basetexture"]
    assert(name:match("^ph_spray_") and shader=="UnlitGeneric")
    assert(params["$ignorez"]=="0" and params["$vertexcolor"]=="1" and params["$vertexalpha"]=="1")
    if path:find("../data/",1,true) then assert(path..".vtf"=="../data/"..temp and files[temp]) end
    wrappers=wrappers+1
    return mat(path)
end
local draw,side,tint=nil,nil,{r=19,g=114,b=255,a=13}
local postrender, baking, blend, alpha
local env=setmetatable({
    GM=gm,CLIENT=true,net={Receive=function() end},file=fs,CreateMaterial=wrap,
    hook={Add=function(event,_,fn)
        if event=="ShutDown" then shutdown=fn else assert(event=="PostRender") postrender=fn end
    end},
    GetRenderTarget=function(key,w,h)
        assert(w==128 and h==128)
        return {GetName=function() return key end}
    end,
    render={
        PushRenderTarget=function() assert(not baking) baking=true end,
        Clear=function(r,g,b,a,depth,stencil) assert(baking and r==255 and g==255 and b==255 and a==0 and depth and stencil) end,
        OverrideAlphaWriteEnable=function(on) alpha=on end,
        OverrideBlend=function(on) blend=on end,
        PopRenderTarget=function() assert(baking and not blend and not alpha) baking=false end
    },
    cam={Start2D=function() end,End2D=function() end},
    IsValid=function(p) return p and not p.gone end,LocalPlayer=function() return me end,
    SysTime=function() return 42.5 end,CurTime=function() return now end,
    Material=function(path,opts) assert(opts=="smooth") return mat(path) end,
    GetConVar=function(key)
        local function read() return cvars[key] end
        return {GetBool=read,GetInt=read,GetString=read}
    end,
    -- A fixed checksum exercises the complement and byte order used in Source filenames.
    util={CRC=function(data) return tostring(data==valid and 0x12345678 or 42) end},
    bit={band=function(a,b) return a & b end,bnot=function(n) return ~n & 0xffffffff end,
        bswap=function(n) return (string.unpack("<I4",string.pack(">I4",n))) end,
        tohex=function(n) return ("%08x"):format(n) end},
    surface={
        SetMaterial=function(m) draw=assert(m) end,
        SetDrawColor=function(r,g,b,a)
            if baking then assert(r+g+b+a==1020) return end
            assert(r==19 and g==114 and b==255 and a==13)
        end,
        DrawTexturedRect=function(x,y,w,h)
            if baking then assert(blend and alpha and w==128 and h==128) return end
            assert(w==h and w>=90 and w<=100)
            assert(math.abs(x+w/2-52)<1e-6 and math.abs(y+h/2+26)<1e-6)
            side=w
        end
    }
},{__index=_G})
for _,name in ipairs({"sh_sprays","cl_spray_art"}) do assert(loadfile(root..name..".lua","t",env))() end
local s=gm.PHSprays
local function render(index,time,pl)
    draw,side=nil,nil
    s.Draw(index,52,-26,100,time,tint,pl)
    assert((draw==nil)==(side==nil))
    return draw
end

-- Stock materials must be wrapped even when their VMTs would render through walls.
files["materials/"..s.Catalog[2].path..".vtf"]=true
assert(render(2,0).path==s.Catalog[2].path and side==100)
assert(render(2,0.65).frame==2 and side<100 and wrappers==1)
postrender()
assert(render(2,0).path=="ph_stencil_spray_bullseye")
postrender()
assert(wrappers==2 and not baking)
assert(not render(3,0) and not render(255,0))
for _,path in ipairs({"error","lit","ignorez","empty","broken","valid"}) do
    local i=#s.Catalog+1
    s.Catalog[i]={custom=true,path=path}
    if path=="valid" then
        assert(render(i,0.35).path==path and not draw.frame)
    else assert(not render(i,0)) end
end
tint.a=0
assert(not render(2,0))
tint.a=13

-- A local preference can never supply another player's logo.
assert(render(1,0).path=="vgui/logos/local logo")
assert(not render(1,0,remote))
me.id,cvars.cl_logofile,now="23456789","materials/vgui/logos/../other.vtf",1
assert(not render(1,0))
for _,id in ipairs({"","00000000","../a.vtf","123456789","1234abcd.vtf",42}) do
    assert(not s.Available(1,owner(id)))
end
local function attempt(data,n)
    now,files[dat],size=now+1,data,n
    return render(1,0.55,remote)
end
assert(not attempt(valid,63) and not attempt(valid,524289) and reads==0)
assert(not attempt(valid,105) and not attempt("bad!"..valid) and not attempt(valid.."x"))
assert(writes==0 and reads==3)
files[dat]=valid
assert(not render(1,0,remote) and reads==3,"missing spray retried on every frame")
files[temp]="existing"
assert(not attempt(valid) and files[temp]=="existing" and writes==0 and deletes==0)
files[temp],failWrite=nil,true
assert(not attempt(valid))
failWrite,badTexture=false,true
assert(not attempt(valid) and not files[temp] and deletes==1)
badTexture=false
assert(attempt(valid).frame==1 and writes==2 and deletes==1 and files[temp])
assert(render(1,0,owner(remote.id)).frame==0 and writes==2 and files[temp])
now=now+2
assert(render(1,0,remote).frame==0 and writes==2)

-- Recheck privacy flags even for a cached texture. A new checksum invalidates it.
for key,value in pairs({cl_playerspraydisable=true,r_spray_lifetime=0,cl_allowdownload=false}) do
    local old=cvars[key]
    cvars[key]=value
    assert(not render(1,0,remote))
    cvars[key]=old
end
remote.gone=true
assert(not s.Available(1,remote))
remote.gone,remote.npc=false,true
assert(not s.Available(1,remote))
remote.npc,remote.id,now=false,"1234ABCD",now+1
files["materials/temp/1234abcd.vtf"]=true
assert(render(1,0,remote).path=="temp/1234abcd" and writes==2)
cvars.cl_allowdownload=false
files["materials/temp/23456789.vtf"]=true
assert(render(1,0).path=="temp/23456789")

-- Sample a full revolution. A rotated corner must never reach a surface
-- outside the square verified by the placement traces.
local x,y,width,angle
function env.surface.DrawTexturedRectRotated(cx,cy,w,h,rotation)
    assert(w==h and w>0)
    x,y,width,angle=cx-52,cy+26,w,rotation
    local a=math.rad(rotation)
    local half=w/2*(math.abs(math.sin(a))+math.abs(math.cos(a)))
    assert(math.max(math.abs(x),math.abs(y))+half<=50.00001)
end
function env.surface.DrawTexturedRect(left,top,w,h)
    env.surface.DrawTexturedRectRotated(left+w/2,top+h/2,w,h,0)
end
local function near(a,b) return math.abs(a-b)<0.00001 end
assert(#s.Motions==7 and s.Motions[s.DefaultMotion]=="Pulse")
for id,name in ipairs(s.Motions) do
    local positions={}
    for tick=0,360 do
        width=nil
        s.Draw(2,52,-26,100,tick/60,tint,nil,id)
        assert(width)
        if name=="Still" then assert(width==100 and x==0 and y==0 and angle==0)
        elseif name=="Pulse" then assert(near(x,0) and near(y,0) and angle==0 and width>=90)
        elseif name=="Spin" then assert(x==0 and y==0 and near(angle,tick%360))
        elseif name=="Sway" then assert(x==0 and y==0 and math.abs(angle)<=10)
        elseif name=="Bounce" then assert(near(x,0) and angle==0)
        elseif name=="Slide" then assert(near(y,0) and angle==0)
        elseif name=="Orbit" then assert(near(x*x+y*y,100) and angle==0)
        else error(name) end
        positions[("%.2f/%.2f/%.2f/%.2f"):format(x,y,width,angle)]=true
    end
    local count=0
    for _ in pairs(positions) do count=count+1 end
    assert(name=="Still" and count==1 or name~="Still" and count>100,name)
end
shutdown()
assert(not files[temp] and deletes==2)
print("PASS personal spray privacy, Source cache checks, temporary VTF cleanup, depth, frame and tint playback")
