-- Exercise the cosmetic's real render and cleanup hooks without a live game.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_shop_fall.lua"
local vec = {}
vec.__index = vec
local function vector(x,y,z) return setmetatable({x=x,y=y,z=z},vec) end
function vec.__add(a,b) return vector(a.x+b.x,a.y+b.y,a.z+b.z) end
function vec.__sub(a,b) return vector(a.x-b.x,a.y-b.y,a.z-b.z) end
function vec.__mul(v,n) return vector(v.x*n,v.y*n,v.z*n) end
function vec.__unm(v) return v * -1 end
function vec:DistToSqr(v) return (self.x-v.x)^2+(self.y-v.y)^2+(self.z-v.z)^2 end
function vec:Rotate(a)
    assert(a.p==0)
    local r,y=math.rad(a.r),math.rad(a.y)
    local side=self.y*math.cos(r)-self.z*math.sin(r)
    self.z=self.z*math.cos(r)+self.y*math.sin(r)
    self.x,self.y=self.x*math.cos(y)-side*math.sin(y),self.x*math.sin(y)+side*math.cos(y)
end
local function angle(p,y,r) return {p=p,y=y,r=r} end
local function near(a,x,y,z) assert(a:DistToSqr(vector(x,y,z))<0.0001) end
local gm,hooks,models,boxes={},{},{},{}
local now,eye,draws=0,vector(0,0,0),0
local red,green,blue=0.3,0.6,0.9
function gm:FeatureEnabled(feature) assert(feature=="cosmetics") return not self.off end
local env=setmetatable({
    GM=gm, GAMEMODE=gm, Vector=vector, Angle=angle, RENDERGROUP_OPAQUE=3,
    Color=function(r,g,b) return {r=r,g=g,b=b} end,
    math=setmetatable({Rand=function(a,b) return (a+b)/2 end},{__index=math}),
    hook={Add=function(name,_,fn) hooks[name]=fn end},
    EyePos=function() return eye end, CurTime=function() return now end,
    IsValid=function(ent) return ent and not ent.removed end,
    file={Exists=function(model,where) assert(where=="GAME") return model~="missing" end},
    util={GetModelInfo=function(model) return model~="invalid" end},
    render={
        GetColorModulation=function() return red,green,blue end,
        SetColorModulation=function(r,g,b) red,green,blue=r,g,b end,
        SetColorMaterial=function() end,
        DrawBox=function(pos,ang,low,high,color)
            assert(low.x==-high.x and high.x==high.z and high.x>0)
            boxes[#boxes+1]={pos=pos,angles=ang,alpha=color.a,red=color.r}
        end
    }
},{__index=_G})
function env.ClientsideModel(path,group)
    assert(group==3)
    if path=="failed" then return end
    local m={path=path,groups={}}
    function m:SetNoDraw(hidden) self.hidden=hidden end
    function m:DrawShadow(shadow) self.shadow=shadow end
    function m:SetSkin(skin) self.skin=skin end
    function m:SetBodygroup(index,value) self.groups[index]=value end
    function m:GetModelBounds() return vector(0,-4,-10),vector(10,8,30) end
    function m:LookupBone() return nil end
    function m:LookupSequence(name) assert(name=="idle_all_01") return 13 end
    function m:ResetSequence(id) self.id=id end
    function m:SetAngles(a) self.ang=a end
    function m:SetPos(v) self.pos=v end
    function m:SetupBones() self.ready=true end
    function m:DrawModel()
        assert(self.hidden and not self.shadow and self.ready and not self.removed)
        assert(red>green and red>blue)
        self.ready=false
        draws=draws+1
    end
    function m:Remove() assert(not self.removed) self.removed=true end
    models[#models+1]=m
    return m
end
local function load() assert(loadfile(path,"t",env))() end
load()
local draw=hooks.PostDrawTranslucentRenderables
local origin=vector(50,40,16)
local prop={model="prop",skin=2,groups={1,4},pos=vector(50,40,10),angles=angle(0,0,0)}
gm:StartShopFall(origin,prop,{42,51,60})
local m=models[1]
assert(m.path=="prop" and m.skin==2 and m.groups[0]==1 and m.groups[1]==4 and not m.id)
draw(true)
draw(false,true)
draw(false,false,true)
eye=vector(5000,0,0)
draw()
assert(draws==0)
eye=origin
draw()
near(m.pos,50,40,10)
assert(draws==1 and red==0.3 and green==0.6 and blue==0.9)
now=0.25
draw()
assert(m.ang.r>0 and m.ang.r<45)
now=0.54
draw()
assert(m.ang.r==90 and #boxes==0)
near(m.pos,50,26,4)
near(prop.pos,50,40,10)
assert(prop.angles.r==0)
now=0.59
hooks.Think()
draw()
assert(m.removed and #boxes==15 and boxes[3].red==42)
near(boxes[1].pos,55,16,6)
now=1
draw()
assert(boxes[16].pos.z>6 and boxes[16].alpha<boxes[1].alpha)
now=2.1
hooks.Think()
draw()
assert(#boxes==30)

local hunter={hunter=true,model="hunter",skin=1,groups={},pos=vector(100,25,6),angles=angle(0,90,0)}
gm:StartShopFall(origin,hunter)
now=now+0.55
draw()
assert(models[2].id==13 and models[2].ang.r==90 and models[2].ang.y==90)
near(models[2].pos,108,25,14)
hooks.PHFeatureChanged("shop",false)
assert(not models[2].removed)
gm.off=true
hooks.PHFeatureChanged("cosmetics",false)
gm:StartShopFall(origin,prop)
assert(models[2].removed and #models==2)
gm.off=false

-- Missing snapshots, absent Workshop assets and exhausted model slots
-- give a burst at the captured death site without an error model.
gm:StartShopFall(origin,nil)
for _,name in ipairs({"missing","invalid","failed"}) do gm:StartShopFall(origin,{model=name}) end
boxes={}
draw()
assert(#boxes==60 and #models==2)
near(boxes[1].pos,50,40,16)
hooks.PreCleanupMap()
for i=1,20 do gm:StartShopFall(origin,hunter) end
assert(#models==18)
now=now+3
hooks.Think()
for _,model in ipairs(models) do assert(model.removed) end
for _,event in ipairs({"OnReloaded","PreCleanupMap","ShutDown"}) do
    gm:StartShopFall(origin,prop)
    hooks[event]()
    assert(models[#models].removed)
end
gm:StartShopFall(origin,hunter)
load()
assert(models[#models].removed)
print("PASS Block Fall model snapshots, rotation, tint, block flight, fallback, limits and cleanup")
