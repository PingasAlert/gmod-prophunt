-- Exercise the production draw hooks without a renderer or a live server.
-- Pass --benchmark to report operation counts for comparison with older builds.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P, S, eye = 1, 2, 1002, 4
local gm, hooks, players, models = {}, {}, {}, {}
function gm:FeatureEnabled(name)
    assert(name=="cosmetics" or name=="trails" or name=="hats")
    return not self.disabled
end
local now, round, active, ended, result = 1, 1, true, false, 0
local viewer, beam, material, draws = nil, nil, nil, 0
local networkReads = 0
local vec = {}
local function vector(x,y,z) return setmetatable({x=x, y=y, z=z}, vec) end
vec.__index = vec
function vec.__add(a,b) return vector(a.x+b.x, a.y+b.y, a.z+b.z) end
function vec:Set(v) self.x,self.y,self.z=v.x,v.y,v.z end
function vec:DistToSqr(b) return (self.x-b.x)^2 + (self.y-b.y)^2 + (self.z-b.z)^2 end

local env = setmetatable({
    GM=gm, GAMEMODE=gm, TEAM_HUNTERS=H, TEAM_PROPS=P, TEAM_SPECTATOR=S, OBS_MODE_IN_EYE=eye,
    STUDIO_SHADOWDEPTHTEXTURE=1, STUDIO_SSAODEPTHTEXTURE=2, RENDERGROUP_OPAQUE=0,
    bit={band=function(a,b) return a & b end}, HUNTER_BLINDLOCK_TIME=10,
    math=setmetatable({Clamp=function(x,a,b) return math.max(a,math.min(x,b)) end}, {__index=math}),
    player={Iterator=function() return ipairs(players) end}, LocalPlayer=function() return viewer end,
    IsValid=function(ent) return ent and not ent.removed end, CurTime=function() return now end,
    GetGlobalBool=function(name) if name=="InRound" then return active end return ended end,
    GetGlobalInt=function(name) if name=="RoundNumber" then return round end return result end,
    GetGlobalFloat=function(name) assert(name=="RoundStartTime") return 0 end,
    hook={Add=function(event, _, fn) hooks[event]=fn end}, Vector=vector, Angle=vector,
    Color=function(r,g,b,a) return {r=r,g=g,b=b,a=a} end,
    Material=function(name) return {name=name, IsError=function() return false end} end,
    render={
        SetMaterial=function(mat) material=mat.name end,
        StartBeam=function(n) assert(not beam and n>=2 and n<=16) beam={n=n} end,
        AddBeam=function(pos,w,uv,col) beam[#beam+1]={pos=pos,w=w,a=col.a} end,
        EndBeam=function() assert(#beam==beam.n) end
    }
}, {__index=_G})
function env.ClientsideModel(name, group)
    assert(group==env.RENDERGROUP_OPAQUE)
    local m = {name=name}
    function m:SetNoDraw(b) self.hidden=b end
    function m:DrawShadow(b) self.shadow=b end
    function m:SetModelScale(s) self.scale=s end
    function m:GetModelBounds() return vector(-10,-12,-16),vector(10,12,16) end
    function m:SetPos(v) self.pos=vector(v.x,v.y,v.z) end
    function m:SetAngles(v) self.angles={x=v.x, y=v.y, r=v.r} end
    function m:SetupBones() self.ready=true end
    function m:DrawModel()
        assert(self.hidden and self.shadow==false and self.ready and not self.removed)
        self.ready, draws = false, draws+1
    end
    function m:Remove() assert(not self.removed) self.removed=true end
    models[#models+1]=m
    return m
end
local function actor(side)
    local pl = {side=side, trail=7, hat=14, x=0, mode=0, alpha=side==P and 0 or 255}
    function pl:Alive() return not self.dead end
    function pl:Team() return self.side end
    function pl:IsObserver() return self.mode~=0 end
    function pl:IsDormant() return self.dormant end
    function pl:GetNoDraw() return self.hidden end
    function pl:GetColor() return {a=self.alpha} end
    function pl:ShouldDrawLocalPlayer() return self.thirdPerson end
    function pl:GetObserverMode() return self.mode end
    function pl:GetObserverTarget() return self.target end
    function pl:GetNWInt(name)
        networkReads=networkReads+1
        assert(self.side~=P or self==viewer, "sampled someone else's Prop")
        if name=="PH_ShopTrail" then return self.trail end
        assert(name=="PH_ShopHat" and self.side==H)
        return self.hat
    end
    function pl:GetPos() return vector(self.x,0,10) end
    function pl:GetAngles() return vector(37,self.yaw or 85,0) end
    function pl:LookupBone(name) assert(name=="ValveBiped.Bip01_Head1") return 4 end
    function pl:GetBoneMatrix(id)
        assert(id==4)
        if not self.noBone then return {GetTranslation=function() return vector(self.x,0,62) end} end
    end
    return pl
end
assert(loadfile(path.."sh_shop.lua", "t", env))()
dofile("tests/support/localization.lua")(env)
local loadHooks = assert(loadfile(path.."cl_shop_wearables.lua", "t", env))
loadHooks()
local prop, other, hunter = actor(P), actor(P), actor(H)
viewer, players = prop, {prop,other,hunter}
local function move(pl, dx, dt)
    pl.x, now, beam = pl.x+(dx or 5), now+(dt or 0.05), nil
    hooks.PostDrawTranslucentRenderables(false,false)
    return beam
end
local function hat(pl, flags)
    local before = draws
    hooks.PostPlayerDraw(pl, flags)
    return draws > before
end

-- A Prop sees only their own predicted motion during hiding and play.
prop.PHHullHeight = 10
assert(not move(prop) and move(prop))
assert(material=="trails/smoke" and beam[2].pos.x==prop.x and beam[2].pos.z==14)
assert(beam[1].w<beam[2].w and beam[1].a<beam[2].a)
assert(not hat(prop) and not hat(hunter))
for i=1,60 do
    assert(move(prop,2,0.01))
    assert(beam[#beam].pos.x==prop.x, "high frame rate left the tip behind")
end
for i=1,10 do move(prop,0) end
assert(not beam, "stationary trail did not fade")
for _,item in ipairs(gm.PHShop.categories[2].items) do
    if item.id~=7 and not item.personal and not item.tf2 then
        prop.trail=item.id
        assert(not move(prop) and move(prop) and material==item.material and beam[#beam].w==item.width)
    end
end
gm.PHShop.disabled[prop.trail]=true
assert(not move(prop) and not move(prop))
gm.PHShop.disabled[prop.trail]=nil
assert(not move(prop) and move(prop))
assert(not move(prop,150) and move(prop))
assert(not move(prop,1,0.5) and move(prop))
round=round+1
assert(not move(prop) and move(prop))
hooks.EntityRemoved(prop)
assert(not move(prop) and move(prop))
prop.dead=true
assert(not move(prop))
prop.dead=false
assert(not move(prop))
beam=nil
hooks.PostDrawTranslucentRenderables(true,false)
hooks.PostDrawTranslucentRenderables(false,true)
assert(not beam)
viewer=actor(S)
viewer.mode, viewer.target=5, prop
now=12
assert(not move(prop) and not move(prop) and not hat(prop))
assert(move(hunter) and material=="trails/smoke")
viewer.mode, viewer.target=eye, hunter
assert(not move(hunter) and not hat(hunter))
viewer=hunter
assert(not move(hunter) and not hat(hunter))

-- Reuse one model per accessory, rotate with yaw only and hide in depth passes.
viewer=prop
prop.trail=0
assert(not hat(hunter,1) and not hat(hunter,2))
assert(hat(hunter,0) and hat(hunter) and #models==1)
local cone=gm.PHShop.items[14]
assert(models[1].pos.z==62+cone.height and models[1].scale==cone.scale)
assert(models[1].angles.x==0 and models[1].angles.y==85 and models[1].name==cone.model)
for _, key in ipairs({"dead","dormant","hidden"}) do
    hunter[key]=true
    assert(not hat(hunter) and not move(hunter))
    hunter[key]=false
    assert(not move(hunter) and move(hunter))
end
hunter.noBone=true
assert(not hat(hunter))
hunter.noBone, hunter.mode=false, eye
assert(not hat(hunter) and not move(hunter))
hunter.mode, hunter.alpha=0, 0
assert(not hat(hunter) and not move(hunter))
hunter.alpha, hunter.side=255,P
assert(not hat(hunter) and not move(hunter))
hunter.side, hunter.hat, hunter.trail=H,7,14
assert(not hat(hunter) and not move(hunter))
for id=15,16 do hunter.hat=id assert(hat(hunter)) end
assert(#models==3)
active=false
assert(not hat(hunter) and not move(hunter))
active, ended=true,true
assert(not hat(hunter))
ended, result=false,P
assert(not hat(hunter))
result=0
hooks.PreCleanupMap()
for _, m in ipairs(models) do assert(m.removed) end
assert(hat(hunter))
loadHooks()
assert(models[4].removed and hat(hunter))
hooks.OnReloaded()
assert(models[5].removed and hat(hunter))
gm.disabled=true
hooks.PHFeatureChanged("cosmetics",false)
assert(models[6].removed)
hunter.trail=7
assert(not hat(hunter) and not move(hunter) and not move(hunter))
gm.disabled=false
hooks.PHFeatureChanged("cosmetics",true)
assert(hat(hunter) and not move(hunter) and move(hunter))
hooks.PHFeatureChanged("shop",false)
assert(hat(hunter) and not models[7].removed)
hooks.ShutDown()
assert(models[7].removed)

-- Two seconds at 120 FPS. One moving Prop and 15 unequipped players.
viewer,players,now=actor(P),{},9
players[1]=viewer
local scans,colors,lookups=0,0,0
for i=2,16 do
    local pl=actor(i<=8 and P or H)
    pl.hat,pl.trail=0,0
    function pl:GetColor() lookups=lookups+1 return {a=self.alpha} end
    players[i]=pl
end
env.player.Iterator=function() scans=scans+1 return ipairs(players) end
local makeColor=env.Color
env.Color=function(...) colors=colors+1 return makeColor(...) end
for i=1,240 do
    move(viewer,2,1/120)
    if now<10 then assert(scans==0, "scanned other players during hiding") end
    if i>1 then
        assert(beam and beam[#beam].pos.x==viewer.x and beam[#beam].a==220)
        for _,vertex in ipairs(beam) do
            assert(math.abs(vertex.w*220/16-vertex.a)<1e-5, "trail fade changed")
        end
    end
    for j=9,16 do assert(not hat(players[j])) end
end
assert(scans>0 and colors==1 and lookups==0, "unexpected work for unassigned cosmetics")

-- Identical released rounds, first without equipment, then with a local
-- trail and eight Hunters sharing a hat. Count work separately from draws.
do
    local items, makeVector, makeAngle, add = gm.PHShop.items, env.Vector, env.Angle, vec.__add
    local reads, teams, vectors, angles
    gm.PHShop.items=setmetatable({}, {__index=function(_,id) reads=reads+1 return items[id] end})
    env.Vector=function(...) vectors=vectors+1 return makeVector(...) end
    vec.__add=function(...) vectors=vectors+1 return add(...) end
    env.Angle=function(...) angles=angles+1 return makeAngle(...) end
    for _,pl in ipairs(players) do
        function pl:Team() teams=teams+1 return self.side end
    end
    for _,equipped in ipairs({false,true}) do
        reads,teams,vectors,angles,networkReads=0,0,0,0,0
        viewer.trail=equipped and 7 or 0
        for j=9,16 do players[j].hat=equipped and 14 or 0 end
        for i=1,240 do
            move(viewer,2,1/120)
            assert((beam~=nil)==(equipped and i>1))
            if beam then assert(beam[#beam].pos.x==viewer.x and beam[#beam].pos.z==34) end
            for j=9,16 do
                players[j].x,players[j].yaw=j+i,j-i
                assert(hat(players[j])==equipped)
                if equipped then
                    local model=models[#models]
                    assert(model.pos.x==j+i and model.pos.z==62+cone.height and model.angles.y==j-i)
                end
            end
        end
        assert(networkReads==240*17, "missed a gear update or read a remote Prop's cosmetics")
        if arg and arg[1]=="--benchmark" then
            print(("Wearables (%s)  catalog reads %d  team calls %d  extra vectors %d  extra angles %d")
                :format(equipped and "equipped" or "unequipped",reads,teams,vectors,angles))
        else
            assert(reads==(equipped and 240*9 or 0) and teams==240*24)
            assert(vectors==0 and angles==0, "temporary transforms allocated while drawing")
        end
    end
    gm.PHShop.items,env.Vector,env.Angle,vec.__add=items,makeVector,makeAngle,add
    hooks.PreCleanupMap()
end

-- A static rig and a private hat share the world placement logic. Calling
-- the shop should never call any mutator on the local player or world hat.
local open, hint, chosen = false, nil, "police"
local combine, police = "models/player/combine_soldier.mdl", "models/player/police.mdl"
local panel = {}
env.vgui={Create=function(kind) assert(kind=="DModelPanel") return panel end}
env.RealTime=function() return now end
env.file={Exists=function(p) return p==combine or p==police end}
env.util={GetModelInfo=function() return {} end}
env.GetConVar=function(key)
    assert(key=="ph_hunter_model")
    return {GetString=function() return "" end}
end
env.player_manager={AllValidModels=function() return {police=police} end}
function gm:GetMenuPreference(name) assert(name=="hunterModel") return chosen end
function gm:FeatureEnabled(name)
    assert(name=="models" or name=="cosmetics" or name=="trails" or name=="hats")
    return not self.disabled
end
function panel:SetMouseInputEnabled(b) assert(not b) end
function panel:SetKeyboardInputEnabled(b) assert(not b) end
function panel:SetFOV(n) assert(n>0) end
function panel:SetLookAt(v) self.focus=v end
function panel:SetCamPos(v) self.camera=v end
function panel:SetEntity(rig) self.rig=rig end
function panel:GetEntity() return self.rig end
function panel:SetModel(path)
    local rig = actor(H)
    rig.path, rig.groups = path, {}
    function rig:LookupSequence(name) assert(name=="idle_all_01") return 12 end
    function rig:ResetSequence(n) self.idle=n end
    function rig:SetSkin(value) self.skin=value end
    function rig:GetNumBodyGroups() return 2 end
    function rig:SetBodygroup(i,v) self.groups[i]=v end
    function rig:SetupBones() assert(self.idle==12) end
    function rig:Remove() assert(not self.removed) self.removed=true end
    self:SetEntity(rig)
end
function panel:OnRemove() if env.IsValid(self.rig) then self.rig:Remove() end end
function hunter:GetModel() return combine end
function hunter:GetSkin() return 2 end
function hunter:GetBodygroup(i) return i+2 end
function hunter:GetPlayerColor() return vector(0.2,0.6,1) end
local preview = gm:CreateShopWearablePreview({},function() return open end,function(msg) hint=msg end)
local function tick() now=now+0.3 preview:Think() end
viewer=hunter
preview:SetItem(cone)
tick()
assert(not preview:PreDrawModel() and not preview.rig, "loaded the preview behind another tab")
open=true
tick()
local rig, hat1 = preview.rig, preview.hat
assert(rig~=hunter and rig.path==combine and rig.skin==2 and rig.groups[0]==2 and rig.groups[1]==3)
assert(rig:GetPlayerColor().x==0.2)
assert(hint=="" and preview.focus.z>=62 and preview.camera.x>0 and preview:PreDrawModel())
preview:PostDrawModel(rig)
preview:PostDrawModel(rig)
assert(preview.head.z==62, "repeated draws changed the preview's head position")
assert(hat1.pos.z==62+cone.height and hat1.scale==cone.scale and hat1.angles.y==85)
open=false
assert(not preview:PreDrawModel(),"preview drew during a tab transition")
open=true
preview:SetItem(gm.PHShop.items[15])
tick()
assert(hat1.removed and preview.rig==rig and preview.hat.name==gm.PHShop.items[15].model)
viewer=prop
tick()
assert(rig.removed and preview.rig.path==police and not preview.rig.skin and hint=="")
gm.PHModelCatalog={{key="police",path="models/missing.mdl"}}
tick()
assert(not preview.rig and hint=="Preview unavailable")
chosen=""
tick()
assert(preview.rig.path==combine and hint=="Classic Hunter")
local fallback, hat2 = preview.rig, preview.hat
preview:SetItem({slot="hat", missing=true})
assert(fallback.removed and hat2.removed and not preview:PreDrawModel() and hint=="Preview unavailable")

-- Switching from the upside-down bucket or the propeller must not rotate
-- the next prop. Check the independent world and preview models together.
local seen, count = {}, 0
for _,item in ipairs(gm.PHShop.ordered) do
    if item.slot=="hat" then
        assert(not seen[item.model] and not gm.PHShop.CustomSlot(item.id))
        seen[item.model], count = true, count+1
        hunter.hat=item.id
        assert(hat(hunter))
        local world=models[#models]
        preview:SetItem(item)
        tick()
        assert(preview:PreDrawModel() and preview.hat~=world)
        preview:PostDrawModel(preview.rig)
        for _,model in ipairs({world,preview.hat}) do
            assert(model.name==item.model and model.scale==item.scale and model.pos.z==62+item.height)
            assert(model.angles.y==85+(item.yaw or 0) and model.angles.r==(item.roll or 0))
        end
    end
end
assert(count==47 and gm.PHShop.items[49].roll==180 and gm.PHShop.items[52].yaw==90)
gm.PHShop.disabled[hunter.hat]=true
assert(not hat(hunter))
gm.PHShop.disabled[hunter.hat]=nil
assert(hat(hunter))
hooks.PreCleanupMap()
assert(not preview.hat.removed)

env.util.JSONToTable=function()
    return {
        {id=160,base=49,name="Tiny Bucket",price=10,scale=0.5},
        {id=161,base=49,name="Upright",price=10,model=cone.model}
    }
end
assert(gm.PHShop.InstallCustom("[]"))
assert(gm.PHShop.items[160].roll==180 and not gm.PHShop.items[161].roll)
preview:SetItem(cone)
tick()
local final, hat3 = preview.rig, preview.hat
preview:OnRemove()
assert(final.removed and hat3.removed, "shop preview leaked a client model")
print("PASS private Prop trails, Hunter visibility, beam taper and resets, head accessories, player previews and cleanup")
