-- Run with Lua 5.4 from the repository root. Model a flat floor and a few blocked starts.
local H, P = 1, 2
local ct, t, shared = "info_player_counterterrorist", "info_player_terrorist", "info_player_deathmatch"
local gm, markers, roster, blocked = {}, {}, {}, {}
local vec = {}
local function vector(x,y,z) return setmetatable({x=x, y=y, z=z}, vec) end
function vec.__add(a,b) return vector(a.x+b.x,a.y+b.y,a.z+b.z) end
function vec.__sub(a,b) return vector(a.x-b.x,a.y-b.y,a.z-b.z) end
function vec.__mul(a,n) return vector(a.x*n,a.y*n,a.z*n) end

local function marker(class,x)
    local point = {pos=vector(x,0,0)}
    function point:GetClass() return class end
    function point:GetPos() return self.pos end
    function point:IsInWorld() return x >= 0 end
    markers[#markers+1] = point
    return point
end

local spawnHook, wall, noFloor, edge, steep, ceiling
local function trace(q)
    assert(q.mins.x == -16 and q.maxs.z == 72)
    if q.mask == 2 then return {Hit=wall} end
    if q.endpos.z < q.start.z then
        return {Hit=not noFloor and q.endpos.z<=0, StartSolid=ceiling and q.start.z>ceiling,
            HitNormal=vector(0,0,steep and 0.4 or 1), HitPos=vector(q.start.x,q.start.y,0)}
    end
    return {StartSolid=blocked[q.start.x] or q.start.z <= 0}
end
local env = setmetatable({
    GM=gm, TEAM_HUNTERS=H, TEAM_PROPS=P, Vector=vector,
    MASK_PLAYERSOLID=1, MASK_PLAYERSOLID_BRUSHONLY=2, COLLISION_GROUP_PLAYER_MOVEMENT=8,
    IsValid=function(e) return e and not e.removed end,
    util={TraceHull=trace, TraceLine=function(q)
        return {Hit=not edge and q.endpos.z<=0, HitNormal=vector(0,0,1)}
    end, IsInWorld=function() return true end},
    vector_origin=vector(0,0,0),
    scripted_ents={GetMember=function() return {ct,t,shared,"info_player_coop"} end},
    team={GetSpawnPoint=function(id) return {id == H and ct or t, shared} end},
    ents={Iterator=function() return ipairs(markers) end},
    player={GetAll=function() return roster end},
    hook={
        Add=function(event,_,fn) assert(event=="PlayerSpawn") spawnHook=fn end,
        Run=function(event,_,point,force)
            assert(event=="IsSpawnpointSuitable" and force==false, "never clear a marker by force")
            return not point.occupied
        end
    }
}, {__index=_G})
assert(loadfile("addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_spawns.lua","t",env))()

local function add(id)
    local ply = {team=id, spawns=0}
    function ply:Team() return self.team end
    function ply:CanRespawn() return not self.wait end
    function ply:SetPos(pos) self.pos=pos end
    function ply:GetPos() return self.pos end
    function ply:Alive() return true end
    function ply:IsObserver() return false end
    function ply:Crouching() return false end
    function ply:GetHull() return vector(-48,-48,0),vector(48,48,80) end
    function ply:SetLocalVelocity(v) self.velocity=v end
    function ply:UserID() return 1 end
    function ply:Spawn()
        self.spawns = self.spawns + 1
        self.point = assert(gm:PlayerSelectSpawn(self))
        self.pos = self.point:GetPos() + vector(0,0,1)
        spawnHook(self)
        assert(not self.PHSpawnPosition)
    end
    roster[#roster+1] = ply
    return ply
end

local hunter, prop, waiting, spec, unassigned = add(H), add(P), add(H), add(1002), add(1001)
waiting.wait = true
local common, blue, red = marker(shared,100), marker(ct,200), marker(t,300)
marker(ct,-10)
marker(ct,400).removed=true
marker(ct,500).occupied=true
marker(ct,600)
blocked[600]=true
assert(not gm:PlayerSelectSpawn(hunter,true))
gm:SpawnPropHuntPlayers()
assert(hunter.point==blue and prop.point==red)
assert(spec.spawns==0 and unassigned.spawns==0 and waiting.spawns==0)
blue.removed=true
assert(gm:PlayerSelectSpawn(hunter)==common)
markers={}
local only=marker(t,700)
assert(gm:PlayerSelectSpawn(hunter)==only, "one-sided maps still work")

markers, roster = {}, {}
marker("info_player_start",100)
marker("info_player_start",100) -- distinct entities, same physical spot
for i=1,8 do add(i%2+1) end
gm:SpawnPropHuntPlayers()
for i,a in ipairs(roster) do
    assert(a.pos.z==1)
    for j=1,i-1 do
        local b=roster[j]
        assert(math.abs(a.pos.x-b.pos.x)>=32 or math.abs(a.pos.y-b.pos.y)>=32, "players overlap")
    end
end
blocked[100]=true
wall=true
assert(not gm:PlayerSelectSpawn(hunter), "do not relocate through walls")
wall, noFloor=false, true
assert(not gm:PlayerSelectSpawn(hunter), "do not relocate over an edge")
markers={}
assert(not gm:PlayerSelectSpawn(hunter), "no starts on this map")
noFloor=false
local fresh=marker("info_player_coop",150)
hunter.team, prop.team = P,H
roster={hunter,prop}
local replacement=marker(ct,800)
gm:SpawnPropHuntPlayers()
assert(hunter.point==fresh and prop.point==replacement, "rebuild after map cleanup and side swaps")
markers, roster = {}, {}
local h = add(H)
local pad = marker(ct,1100)
pad.pos.z=40
h:Spawn()
assert(h.pos.z==1 and h.PHHunterStart==h.pos and h.velocity==env.vector_origin, "use the grounded origin")
pad.pos.z=80
assert(not gm:PlayerSelectSpawn(h), "no floor within the allowed drop")
pad.pos.z=0
edge=true
assert(not gm:PlayerSelectSpawn(h), "no center support")
edge,steep=false,true
assert(not gm:PlayerSelectSpawn(h), "no walkable ground")
steep=false
h:Spawn()
h.PHHunterHiding=true
local saved=h.pos
h.pos=vector(1100,0,90)
ceiling=70
gm:CheckHunterSpawn(h)
assert(h.pos.x==1100 and h.pos.z==1 and not h.PHHunterStart, "restore the checked pad after ceiling displacement")
local valid = h.pos
gm:CheckHunterSpawn(h)
assert(h.pos==valid, "do not move an unobstructed Hunter")
h.PHHunterStart=saved
h.pos=vector(1100,0,90)
blocked[1100]=true
marker(ct,1300)
gm:CheckHunterSpawn(h)
assert(h.pos.x==1300 and h.pos.z==1, "use another marker if the original became obstructed")
blocked[1100]=nil
local hiding=add(P)
hiding.pos=vector(1050,0,1)
h.PHHunterStart=saved
h.pos=vector(1100,0,90)
gm:CheckHunterSpawn(h)
assert(h.pos.x==1300 and h.pos.z==1, "avoid the full width of a Prop hiding near the original marker")
h.PHHunterStart=saved
h.pos=saved
gm:CheckHunterSpawn(h)
assert(h.pos.x==1300 and h.pos.z==1, "a grounded Hunter must also clear a wide Prop missed by the movement trace")
hiding.pos=vector(1036,0,1)
h.pos=saved
gm:CheckHunterSpawn(h)
assert(h.pos==saved, "touching hulls do not overlap")
h.pos=vector(1300,0,90)
h.PHHunterHiding=nil
gm:CheckHunterSpawn(h)
assert(h.pos.z==90, "no relocation while hunting")
print("PASS team spawns, observers, map cleanup, blocked markers and eight players sharing one start")
