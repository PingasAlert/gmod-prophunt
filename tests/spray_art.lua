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

local widths={["gm_construct/flatsign"]=512,["decals/decalgraffiti054a"]=256}
local function mat(path)
    return {
        path=path,
        Width=function() return widths[path] or 128 end,
        Height=function() return 128 end,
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
    assert(params["$translucent"]=="1")
    if path:find("../data/",1,true) then assert(path..".vtf"=="../data/"..temp and files[temp]) end
    wrappers=wrappers+1
    return mat(path)
end
local draw,side,tint=nil,nil,{r=19,g=114,b=255,a=13}
local postrender, baking, blend, alpha
local x,y,angle
local extent,aspect=100,1
local function near(a,b) return math.abs(a-b)<0.00001 end

-- Measure the vertices sent to the engine, including their winding and UVs.
-- No corner may leave the square the server checked at placement.
local function quad(points)
    assert(not baking and not side and #points==4)
    local a,b,c,d=table.unpack(points)
    assert(a.u==0 and a.v==0 and b.u==1 and b.v==0 and c.u==1 and c.v==1 and d.u==0 and d.v==1)
    for _,p in ipairs(points) do
        assert(math.max(math.abs(p.x-52),math.abs(p.y+26))<=extent/2+0.00001)
    end
    local dx,dy=b.x-a.x,b.y-a.y
    assert(near(d.x-a.x,-dy/aspect) and near(d.y-a.y,dx/aspect))
    assert(near(c.x-d.x,dx) and near(c.y-d.y,dy))
    side=math.sqrt(dx*dx+dy*dy)
    assert(side>0)
    x,y=(a.x+c.x)/2-52,(a.y+c.y)/2+26
    angle=math.deg(math.atan(-dy,dx))
end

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
            assert(r==tint.r and g==tint.g and b==tint.b and a==tint.a)
        end,
        DrawTexturedRect=function(x,y,w,h)
            assert(baking and blend and alpha and x==0 and y==0 and w==128 and h==128)
        end,
        DrawPoly=quad
    }
},{__index=_G})
for _,name in ipairs({"sh_sprays","cl_spray_art"}) do assert(loadfile(root..name..".lua","t",env))() end
local s=gm.PHSprays
local function render(index,time,pl)
    draw,side=nil,nil
    s.Draw(index,52,-26,100,time,tint,pl)
    assert((draw==nil)==(side==nil))
    if side then assert(side>=90 and side<=100 and near(x,0) and near(y,0)) end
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
-- A disabled entry no longer draws, even with a cached stencil.
s.SetDisabled({spray_bullseye=true})
assert(not render(2,0) and s.Available(2))
s.SetDisabled({})
assert(render(2,0).path=="ph_stencil_spray_bullseye" and wrappers==2)
assert(not render(3,0) and not render(255,0))

-- A stencil would erase the pupils and smile. Both the first draw and the
-- following frame must modulate the original texture, even at partial alpha.
local originalTint=tint
for i,name in ipairs({"eye","smile","noughtsncrosses"}) do
    local index,path=16+i,"decals/"..name
    local entry=s.Catalog[index]
    assert(entry.key=="spray_paint_"..name and entry.path==path and not entry.custom)
    files["materials/"..path..".vtf"]=true
    tint={r=255,g=0,b=255,a=128}
    assert(render(index,0).path==path)
    postrender()
    assert(not entry.stencil and render(index,0.1).path==path)
    tint={r=255,g=255,b=255,a=255}
    assert(render(index,0.2).path==path)
    tint.a=0
    assert(not render(index,0.3))
end
tint=originalTint
assert(wrappers==5,"one material per Paint decal")

-- Stock PNGs and VTFs retain their original colors and aspect ratio.
-- Check both initial and cached draws, including all seven motions for wide art.
local pngs,vtfs=0,0
for index=s.StockCount-36,s.StockCount do
    local item=s.Catalog[index]
    local path=item.path
    if path:sub(-4)==".png" then
        pngs=pngs+1
    else
        files["materials/"..path..".vtf"]=true
        vtfs=vtfs+1
    end
    aspect=(widths[path] or 128)/128
    local original=assert(render(index,0),path)
    assert(original.path==path and side==100 and not item.custom)
    postrender()
    assert(not item.stencil and render(index,0.35)==original)
    if aspect~=1 then
        for motion in ipairs(s.Motions) do
            for tick=0,360 do
                side=nil
                s.Draw(index,52,-26,100,tick/60,tint,nil,motion)
                assert(side and side>=69.99)
            end
        end
    end
end
aspect=1
assert(pngs==11 and vtfs==26 and wrappers==5+vtfs)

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

local function sample(id,time,size)
    side,extent=nil,size or 100
    s.Draw(2,52,-26,extent,time,tint,nil,id)
    assert(side)
end
local ids={}
assert(#s.Motions==7 and s.Motions[s.DefaultMotion]=="Pulse")
for id,name in ipairs(s.Motions) do
    ids[name]=id
    local positions={}
    for tick=0,360 do
        sample(id,tick/60)
        if name=="Still" then assert(side==100 and x==0 and y==0 and angle==0)
        elseif name=="Pulse" then assert(near(x,0) and near(y,0) and angle==0 and side>=90)
        elseif name=="Spin" then
            assert(near(x,0) and near(y,0) and near(side,70))
            assert(near((angle-tick+180)%360-180,0))
        elseif name=="Sway" then assert(near(x,0) and near(y,0) and near(side,84) and math.abs(angle)<=10.00001)
        elseif name=="Bounce" then assert(near(x,0) and near(side,80) and angle==0)
        elseif name=="Slide" then assert(near(y,0) and near(side,80) and angle==0)
        elseif name=="Orbit" then assert(near(x*x+y*y,100) and near(side,80) and angle==0)
        else error(name) end
        positions[("%.2f/%.2f/%.2f/%.2f"):format(x,y,side,angle)]=true
    end
    local count=0
    for _ in pairs(positions) do count=count+1 end
    assert(name=="Still" and count==1 or name~="Still" and count>100,name)
end

-- At 144 Hz even the fastest part of a slide moves less than one pixel per
-- frame, both in a small menu preview and on the 256-unit world canvas.
for _,size in ipairs({80,256}) do
    sample(ids.Slide,0,size)
    local maxStep=size*0.2/144
    local minStep=maxStep*math.cos(2*16/144)
    for tick=1,16 do
        local previous=x
        sample(ids.Slide,tick/144,size)
        local step=x-previous
        assert(step>minStep and step<maxStep and near(y,0),"slide snapped to a pixel")
    end
end

-- Bounce must slow into each turnaround, including the end-to-start seam.
-- At 60 Hz the maximum allowed change in step is 0.2 px on a 100 px canvas.
-- A sharp reversal changes it by over 2 px. Scale the tolerance with dt².
local period=1/0.85
for _,fps in ipairs({60,144}) do
    for _,t in ipairs({period/2,period}) do
        sample(ids.Bounce,t-1/fps)
        local before=y
        sample(ids.Bounce,t)
        local peak=y
        sample(ids.Bounce,t+1/fps)
        assert(near(peak,t==period and 10 or -10))
        assert(math.abs(before-2*peak+y)<0.2*(60/fps)^2,"bounce reversed abruptly")
    end
end
shutdown()
assert(not files[temp] and deletes==2)
print("PASS spray privacy, Source cache, VTF cleanup, depth, frames, logo stencils, native PNG/VTF tint, aspect, quad bounds, subpixel motion and bounce easing")
