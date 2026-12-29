-- Lua 5.4. Compare clients with different mounts, then exercise personal
-- trails through the real Source-logo resolver and wearable rendering hook.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P, S = 1, 2, 1002
local now, hooks, players, enabled, sprites = 0, {}, {}, {cosmetics=true, sprays=true}, {}
local viewer, mat, checks
local options = {cl_allowdownload=true, cl_playerspraydisable=false, r_spray_lifetime=2}
local function vector(x,y,z)
    return {x=x, y=y, z=z, DistToSqr=function(a,b) return (a.x-b.x)^2+(a.z-b.z)^2 end}
end
local env = setmetatable({
    CLIENT=true, TEAM_HUNTERS=H, TEAM_PROPS=P, OBS_MODE_IN_EYE=4, HUNTER_BLINDLOCK_TIME=10,
    Vector=vector, Angle=vector, Color=function(r,g,b,a) return {r=r,g=g,b=b,a=a} end,
    IsValid=function(p) return p ~= nil end, LocalPlayer=function() return viewer end,
    CurTime=function() return now end, GetGlobalBool=function(key) return key=="InRound" end,
    GetGlobalFloat=function() return 0 end, GetGlobalInt=function() return 0 end,
    GetConVar=function(name)
        local function value() return options[name] end
        return {GetBool=value,GetInt=value}
    end,
    math=setmetatable({Clamp=function(x,a,b) return math.max(a,math.min(x,b)) end}, {__index=math}),
    net={Receive=function() end}, hook={Add=function(event,_,fn) hooks[event]=fn end},
    player={Iterator=function() return ipairs(players) end},
    file={Exists=function(path,where)
        assert(where=="GAME")
        if path:match("^materials/temp/%x+%.vtf$") then return true end
        assert(path:match("^materials/effects/[%w_]+%.vmt$"))
        checks = checks + 1
        return path ~= "materials/effects/beam001_white.vmt"
    end},
    CreateMaterial=function(name,shader,params)
        assert(shader=="UnlitGeneric" and params["$ignorez"]=="0")
        return {name=params["$basetexture"], Width=function() return 128 end, Height=function() return 64 end,
            GetTexture=function(self) return self end, GetNumAnimationFrames=function() return 4 end,
            IsError=function() return false end, SetInt=function(self,_,frame) self.frame=frame end}
    end,
    render={
        SetMaterial=function(value) mat=value end,
        DrawSprite=function(pos,w,h,col)
            assert(w==h*2 and w>0 and w<=16 and col.a>0 and col.a<=220)
            assert(mat.frame==math.floor(now*10)%4 and #sprites<16)
            sprites[#sprites+1]={x=pos.x,name=mat.name,alpha=col.a}
        end
    }
}, {__index=_G})
local function load(name) assert(loadfile(root..name..".lua","t",env))() end
local function catalog(mounted)
    checks = 0
    env.GM = {FeatureEnabled=function(_,key) return enabled[key] end}
    env.GAMEMODE = env.GM
    env.IsMounted = function(game) assert(game=="tf") return mounted end
    load("sh_shop")
    assert(checks==(mounted and 9 or 0))
    return env.GM.PHShop
end
local basic, tf = catalog(false), catalog(true)
local paths = {}
for i,item in ipairs(tf.ordered) do
    assert(item.id==basic.ordered[i].id)
    if item.slot=="trail" and not item.personal then
        assert(item.material and not paths[item.material])
        paths[item.material] = true
        if item.tf2 then
            assert(basic.items[item.id].missing and item.missing==(item.id==32))
        else
            assert(not basic.items[item.id].missing)
        end
    end
end
for _,name in ipairs({"plasma","tube","electric","smoke","laser","physbeam","love","lol"}) do
    assert(paths["trails/"..name])
end
assert(#tf.categories[2].items==33 and tf.items[29].personal)
for id=85,99 do
    local item=basic.items[id]
    assert(item.slot=="trail" and not item.tf2 and not item.missing and paths[item.material])
    assert(item.width>=2 and item.width<=24 and #item.rgb==3)
end
local variant = {id=120, base=29, name="Extra", price=5}
env.util = {JSONToTable=function() return {variant} end}
assert(not tf.InstallCustom("[]"), "custom material cannot impersonate a player's spray")
variant.base = 30
assert(not tf.InstallCustom("[]"), "custom trail bases must work without TF2")
variant.base = 26
assert(tf.InstallCustom("[]") and tf.items[120].material=="trails/physbeam")
load("sh_sprays")
load("cl_spray_art")
load("cl_shop_wearables")
local function actor(side,id)
    local p={side=side,id=id,x=0,reads=0,trail=29}
    function p:IsPlayer() return true end
    function p:Alive() return true end
    function p:IsObserver() return self.side==S end
    function p:IsDormant() return false end
    function p:GetNoDraw() return false end
    function p:GetColor() return {a=255} end
    function p:GetObserverMode() return 0 end
    function p:Team() return self.side end
    function p:GetNWInt() assert(self.side~=P or self==viewer) return self.trail end
    function p:GetPos() return vector(self.x,0,0) end
    function p:GetPlayerInfo()
        self.reads=self.reads+1
        return {customfiles={self.id}}
    end
    players[#players+1]=p
    return p
end
local prop, other, hunter=actor(P,"11111111"), actor(P,"22222222"), actor(H,"33333333")
local function move(dx)
    sprites, now = {}, now+0.05
    for _,pl in ipairs(players) do pl.x=pl.x+dx end
    hooks.PostDrawTranslucentRenderables(false,false)
    return #sprites
end
viewer=prop
assert(move(0)==0 and move(8)==0 and move(8)==1 and sprites[1].x==0)
assert(move(16)==2 and sprites[1].name=="temp/11111111" and sprites[1].alpha<sprites[2].alpha)
assert(other.reads==0 and hunter.reads==0 and prop.reads==1)
for _=1,10 do move(0) end
assert(#sprites==0, "stationary spray must fade")
viewer=actor(S,"44444444")
now=11
assert(move(16)==0 and move(16)==1 and sprites[1].name=="temp/33333333")
assert(move(160)==0 and move(16)==1, "teleport must clear the trail")
options.cl_allowdownload=false
assert(move(16)==0)
options.cl_allowdownload=true
assert(move(16)==0 and move(16)==1)
options.cl_playerspraydisable=true
assert(move(16)==0)
options.cl_playerspraydisable=false
options.r_spray_lifetime=0
assert(move(16)==0)
options.r_spray_lifetime=2
enabled.sprays=false
assert(move(16)==0 and move(16)==0)
enabled.sprays=true
hunter.trail=32
assert(move(16)==0 and move(16)==0, "skip unmounted materials")
hunter.trail, hunter.id=29,"00000000"
now=14
assert(move(16)==0 and move(16)==0 and viewer.reads==0 and other.reads==0)
print("PASS stock and optional trails, mount-independent ownership, personal spray privacy, spacing and fade")
