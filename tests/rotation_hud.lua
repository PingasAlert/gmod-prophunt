-- Run with Lua 5.4. Feed server HUD updates directly into the client receiver.
local dir = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local pl = {team=2, alive=true, usesNewRotation=true, lockRotation=false}
function pl:Team() return self.team end
function pl:Alive() return self.alive end
function pl:Health() return self.hp or 100 end
function pl:IsObserver() return self.observer end
function pl:IsBot() return self.bot end

local channel, receive, buffer, paints, box, tint
local w,h,visible = 1920,1080,true
local net = {}
function net.Receive(name,fn) channel,receive=name,fn end
function net.Start(name) assert(name==channel) buffer={} end
function net.WriteBool(v) assert(type(v)=="boolean") buffer[#buffer+1]=v end
function net.ReadBool() return table.remove(buffer,1) end
function net.Send(owner) assert(owner==pl) receive() assert(#buffer==0) end
local function noop() end
local env = setmetatable({
    GM={}, TEAM_PROPS=2, AddCSLuaFile=noop, GetConVar=function() return {} end,
    FindMetaTable=function() return {} end,
    LocalPlayer=function() return pl end, IsValid=function(p) return p==pl end,
    Color=function(r,g,b,a) return {r,g,b,a} end, net=net, util={AddNetworkString=noop},
    ScrW=function() return w end, ScrH=function() return h end,
    math=setmetatable({Round=function(n) return math.floor(n+0.5) end},{__index=math}),
    hook={
        Add=function(event,_,fn) if event=="HUDPaint" then paints=fn end end,
        Run=function(event,name) assert(event=="HUDShouldDraw" and name=="CHudHealth") return visible end
    },
    draw={NoTexture=noop, RoundedBox=function(_,x,y,width,height,bg)
        assert(table.concat(bg,",")=="0,0,0,90","stock health background")
        box={x,y,width,height}
    end},
    surface={SetDrawColor=function(c) tint=c end, DrawPoly=function(points)
        for _,p in ipairs(points) do
            assert(p.x>=box[1] and p.x<=box[1]+box[3] and p.y>=box[2] and p.y<=box[2]+box[4])
        end
    end}
},{__index=_G})
assert(loadfile(dir.."rotation_lock.lua","t",env))()
assert(loadfile(dir.."cl_prop_health.lua","t",env))()
local function paint()
    box,tint=nil,nil
    paints()
    return box
end
assert(not paint())
env.GM:SyncRotationHUD(pl)
assert(paint() and box[1]==270 and box[2]==972)
local off=tint
pl.lockRotation=true
paint()
assert(tint==off,"wait for server confirmation")
env.GM:SyncRotationHUD(pl)
assert(paint() and tint~=off and pl.PHRotationLocked)
assert(table.concat(tint,",")=="255,220,0,220","stock health foreground")
assert(table.concat(off,",",1,3)=="189,196,199","gray unlocked icon")
pl.hp=20
assert(paint() and table.concat(tint,",")=="255,220,0,220","20 HP is still amber")
pl.hp=19
assert(paint() and table.concat(tint,",")=="180,0,0,230","low health foreground")
pl.lockRotation=false
env.GM:SyncRotationHUD(pl)
assert(paint() and tint==off,"unlocked stays gray even at low health")
pl.hp=100
assert(paint() and tint==off)
w,h=1280,720
assert(paint() and box[1]==180 and box[3]==54)
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(size)
    local x,y,width,height=table.unpack(paint())
    assert(x>=0 and y>=0 and x+width<=w and y+height<=h and width==height)
    assert(x+width<=w/2-190 or y+height<h-80,"rotation lock covers the info bar")
end
assert(paint() and box[2]+box[4]<432,"avoid center bar")
visible=false
assert(not paint())
visible,pl.observer=true,true
assert(not paint())
pl.observer,pl.alive=false,false
assert(not paint())
pl.alive,pl.team=true,1
assert(not paint())
pl.team,pl.usesNewRotation,pl.lockRotation=2,false,false
env.GM:SyncRotationHUD(pl)
assert(not paint() and not pl.PHRotationLocked)
print("PASS owner rotation HUD, toggle, resize, scoreboard, team, observer, death and support disabled")
