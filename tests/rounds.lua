-- Run from the repository root with Lua 5.4. Use the real round callbacks
-- and control the clock so deaths, timeouts and old callbacks can overlap.
local modes = "addons/prophunt_original/gamemodes/"
local gm = {RoundBased=true, RoundLimit=4, RoundPreStartTime=0, RoundLength=120,
    RoundPostLength=3, PHConfig={startRound=function() end}}
local features = {swap=false} -- Fixed roles for this fixture. teams.lua covers role changes.
dofile("tests/support/notices.lua")(gm)
function gm:FeatureEnabled(key) return features[key] ~= false end
local H, P = 1, 2
local now, globals, timers, hooks = 0, {}, {}, {}
local scores, messages, roster = {}, {}, {}
local singlePlayer = false
local function noop() end
local function get(key, fallback)
    if globals[key] == nil then return fallback end
    return globals[key]
end
local function set(key, value) globals[key] = value end
local function near(a,b) return math.abs(a-b) < 0.0001 end
local function players(id)
    local list = {}
    for _, pl in ipairs(roster) do
        if pl:Team() == id then list[#list+1] = pl end
    end
    return list
end

local timer = {}
function timer.Create(name, delay, reps, fn)
    timers[name] = {at=now+delay, reps=reps, fn=fn}
end
function timer.Exists(name) return timers[name] ~= nil end
function timer.Remove(name) timers[name] = nil end
timer.Destroy = timer.Remove
function timer.TimeLeft(name) return timers[name] and timers[name].at - now end
function timer.Adjust(name, delay, reps, fn)
    if not timers[name] then return false end
    timer.Create(name, delay, reps, fn or timers[name].fn)
    -- Dedicated servers can successfully adjust without returning true.
end
local delayed = {}
function timer.Simple(delay, fn)
    delayed[#delayed+1] = {at=now+delay, fn=fn}
end
local function advance(seconds)
    local target = now + seconds
    while true do
        local index
        for i, task in ipairs(delayed) do
            if task.at <= target and (not index or task.at < delayed[index].at) then index = i end
        end
        if not index then break end
        local task = table.remove(delayed, index)
        now = task.at
        task.fn()
    end
    now = target
end
local function fire(name)
    local task = assert(timers[name], "missing timer "..name)
    assert(task.reps == 1 and task.at >= now)
    advance(task.at - now)
    assert(task == timers[name], "timer was replaced while waiting")
    timer.Remove(name)
    task.fn()
end

local hunterClass, delta
local env = setmetatable({
    GM=gm, GAMEMODE=gm, SERVER=true, TEAM_HUNTERS=H, TEAM_PROPS=P, HUNTER_BLINDLOCK_TIME=10,
    FindMetaTable=function() return {} end,
    TEAM_SPECTATOR=1002, TEAM_UNASSIGNED=1001, TEAM_CONNECTING=0,
    CurTime=function() return now end, timer=timer, engine={TickInterval=function() return 0.015 end},
    GetGlobalInt=get, GetGlobalBool=get, GetGlobalFloat=get, SetGlobalFloat=set,
    SetGlobalInt=set, SetGlobalBool=set, SetGlobalString=set, SetGlobalEntity=set,
    math=setmetatable({Clamp=function(x,a,b) return math.max(a,math.min(x,b)) end}, {__index=math}),
    isnumber=function(n) return type(n)=="number" end, IsValid=function(p) return p ~= nil end,
    hook={Add=function(event,key,fn)
        hooks[event]=hooks[event] or {}
        hooks[event][key]=fn
    end},
    team={GetPlayers=players, NumPlayers=function(id) return #players(id) end,
        GetName=function(id) return id==H and "Hunters" or "Props" end,
        AddScore=function(id,n) scores[id]=(scores[id] or 0)+n end},
    player={GetAll=function() return roster end},
    player_class={Register=function(name,cls) assert(name=="Hunter") hunterClass=cls end},
    net={Start=function(name) assert(name=="RoundAddedTime" or name=="PH_PlayerHull") end,
        WriteBool=noop, Send=noop, WriteFloat=function(n) delta=n end,
        Broadcast=function() messages[#messages+1]=delta end, Receive=noop},
    PHDevMenu={original=function() return true end}, GetConVar=function() return {GetBool=function() return true end} end,
    concommand={Add=noop}, util={AddNetworkString=noop},
    game={GetMap=function() return 'gm_construct' end, SinglePlayer=function() return singlePlayer end},
    AddCSLuaFile=noop, include=noop, file={Exists=function() return false end},
    UTIL_StripAllPlayers=noop, UTIL_FreezeAllPlayers=noop, UTIL_UnFreezeAllPlayers=noop
}, {__index=_G})

-- Translate the GLua operators used by the bundled sources for stock Lua.
local function loadGLua(path)
    local f = assert(io.open(path))
    local code = f:read("a")
    f:close()
    code = code:gsub("//","--"):gsub("!=","~="):gsub("!([%a_(])","not %1")
               :gsub("&&"," and "):gsub("||"," or ")
    assert(load(code, "@"..path, "t", env))()
end
loadGLua(modes.."fretta/gamemode/round_controller.lua")
loadGLua(modes.."prop_hunt/gamemode/sh_teams.lua")
loadGLua(modes.."prop_hunt/gamemode/sh_hulls.lua")
loadGLua(modes.."prop_hunt/gamemode/player_class/class_hunter.lua")
loadGLua(modes.."prop_hunt/gamemode/init.lua")
loadGLua(modes.."prop_hunt/gamemode/sh_dice.lua")
loadGLua(modes.."prop_hunt/gamemode/sv_accounts.lua")
loadGLua(modes.."prop_hunt/gamemode/sv_dice.lua")
loadGLua(modes.."prop_hunt/gamemode/sh_shop.lua")
loadGLua(modes.."prop_hunt/gamemode/sv_shop_rewards.lua")
loadGLua("addons/ph_dev_menu/lua/phdev/server.lua")

function gm:ResetSprays() self.spraysCleared = (self.spraysCleared or 0) + 1 end

function gm:AdjustGPoints(pl, amount)
    assert(not self:InRound() and self.PHRoundRoster, "credit before roster cleanup")
    pl.points = (pl.points or 0) + amount
end

local function actor(id)
    local pl = {alive=true, GetHands=noop, RemoveProp=noop, SetColor=noop,
        SetRenderMode=noop, ResetHull=noop, SetCollisionGroup=noop}
    function pl:SetNWFloat(key,value) self[key]=value end
    function pl:Team() return id end
    function pl:SetTeam(target) id = target end
    function pl:ChatPrint() end
    function pl:IsBot() return false end
    function pl:Alive() return self.alive end
    function pl:SetHealth(hp) self.hp=hp end
    function pl:StripWeapons() self.stripped = true end
    function pl:SetMaxHealth(hp) self.maxHP=hp end
    function pl:IsObserver() return self.observer == true end
    function pl:CanUseFlashlight() return self.allowLight ~= false end
    function pl:FlashlightIsOn() return self.light == true end
    function pl:Flashlight(on)
        if gm:PlayerSwitchFlashlight(self, on) then self.light = on end
    end
    function pl:Blind(b) self.blind=b end
    function pl:Freeze(b) self.locked=b end
    function pl:GodEnable() self.protected=true end
    function pl:GodDisable() self.protected=false end
    function pl:Lock() self.locked=true self.immobile=true end
    function pl:UnLock()
        if not self.immobile then return end
        self.locked=false self.protected=false self.immobile=false
    end
    function pl:CreateRagdoll() end
    return pl
end
local hunter, prop = actor(H), actor(P)
local unassigned, spectator, connecting = actor(1001), actor(env.TEAM_SPECTATOR), actor(env.TEAM_CONNECTING)
roster = {unassigned, spectator, connecting}
gm:OnRoundStart()
assert(unassigned.locked==false and spectator.locked==nil and connecting.locked==nil,
    "round start mirrors Fretta's freeze exclusions")
roster = {}
function env.UTIL_FreezeAllPlayers()
    for _, pl in ipairs(roster) do pl:Freeze(true) end
end

-- Map cleanup creates new entities but leaves Lua state and player inventory intact.
local cleanups = 0
local function pickup(fromMap, owner)
    return {CreatedByMap=function() return fromMap end, GetOwner=function() return owner end,
        Remove=function(self) self.removed=true end}
end
local owned, addon = pickup(true,hunter), pickup(false)
local item, drop
env.ents = {Create=noop, FindByClass=function(pattern)
    if pattern=="item_*" then return {item,addon} end
    assert(pattern=="weapon_*")
    return {drop,owned}
end}
local function recreateMap(event)
    item, drop = pickup(true), pickup(true)
    for _, fn in pairs(hooks[event]) do fn() end
    assert(item.removed and drop.removed and not owned.removed and not addon.removed)
end
recreateMap("InitPostEntity")
function env.game.CleanUpMap()
    cleanups=cleanups+1
    recreateMap("PostCleanupMap")
end

env.Color = noop
local releaseChecks=0
function gm:CheckHunterSpawn(pl)
    assert(pl==hunter and pl.locked and pl.blind and pl.PHHunterHiding and pl:Alive())
    releaseChecks=releaseChecks+1
end
function gm:SpawnPropHuntPlayers()
    assert(item.removed and drop.removed, "map reset before spawning")
    for _, pl in ipairs(roster) do
        pl.alive=true
        pl.ph_prop = pl:Team() == P and {} or nil
        pl.DeathTime, pl.NextSpawnTime, pl.last_door_time, pl.RespawnTime = now, now+2, now, now+10
        hooks.PlayerSpawn.PH_PlayerSpawn(pl)
        assert(not pl.DeathTime and not pl.NextSpawnTime and not pl.last_door_time and pl.RespawnTime==0)
    end
    hunterClass:OnSpawn(hunter)
end
function gm:GetTimeLimit() return -1 end
function gm:EndOfGame() self.IsEndOfGame=true end
local function die(silent)
    hunter.alive=false
    if not silent then
        hunterClass:OnDeath(hunter)
        hooks.PlayerDeath.PH_ShopRewards(hunter, hunter, hunter)
    end
    for _, fn in pairs(hooks.PostPlayerDeath) do fn(hunter) end
    assert(not hunter:FlashlightIsOn() and not gm:PlayerSwitchFlashlight(hunter,true), "dark after death")
    assert(not hunter.blind and not hunter.locked and not hunter.PHHunterHiding, "release before spectating")
end
local function start(number)
    fire("Fretta.NextRound")
    assert(gm:InRound() and globals.RoundNumber==number and hunter.blind)
    assert(hunter.locked and hunter.protected and not hunter.immobile, "freeze input before locking movement")
    local clears = gm.spraysCleared
    assert(not gm:PreRoundStart(number))
    assert(gm.spraysCleared == clears, "duplicate start cleared sprays")
    assert(cleanups==number, "one map cleanup per playable round")
    fire("Fretta.RoundStart")
    assert(not prop.locked and hunter.locked and hunter.PHHunterHiding, "only Props move at round start")
    assert(not gm:RoundStart() and near(timer.TimeLeft("RoundEndTimer"),120))
    advance(2)
    assert(hunter.locked and hunter.blind and hunter.immobile, "lock after spawn has settled")
end

gm:StartRoundBasedGame()
fire("Fretta.NextRound")
assert(not gm:InRound() and timer.TimeLeft("Fretta.NextRound")==1)
roster = {prop}
fire("Fretta.NextRound")
roster = {prop, unassigned, spectator}
for _=1,15 do
    fire("Fretta.NextRound")
    assert(globals.PH_WaitingForPlayers and not gm:InRound() and not gm.PHRoundRoster)
    assert(get("RoundNumber",0)==0 and not timers["Fretta.RoundStart"] and not timers.RoundEndTimer)
    assert(not scores[H] and not scores[P] and cleanups==0)
end
roster = {hunter,prop}
-- A beam left over from another role must not reveal the next hiding spot.
hunter.light, prop.light = true, true
start(1)
assert(globals.PH_WaitingForPlayers == false, "clear the notice when both teams start")
assert(hunter.hp==100 and hunter.maxHP==100, "Hunter health before settings refresh")
assert(not hunter:FlashlightIsOn() and not prop:FlashlightIsOn(), "spawn resets both lights")
assert(not gm:PlayerSwitchFlashlight(hunter,true) and gm:PlayerSwitchFlashlight(prop,true), "hiding")
for _, pl in ipairs({unassigned, spectator, connecting}) do
    assert(not gm:PlayerSwitchFlashlight(pl,true) and gm:PlayerSwitchFlashlight(pl,false))
end
prop:Flashlight(true)
prop.allowLight=false
prop:Flashlight(false)
assert(not prop:FlashlightIsOn() and not gm:PlayerSwitchFlashlight(prop,true), "permission allows off only")
prop.allowLight=true
prop:Flashlight(true)
hooks.OnPlayerChangedTeam.PH_FlashlightOff(prop)
assert(not prop:FlashlightIsOn(), "team change clears light")
prop.observer=true
assert(not gm:PlayerSwitchFlashlight(prop,true), "waiting on a playing team")
prop.observer=false
prop:Flashlight(true)
local oldTimeout = timers.RoundEndTimer.fn
die(false)
assert(prop:FlashlightIsOn(), "death only affects the dead player's light")
advance(0.2)
assert(not prop:FlashlightIsOn() and not gm:PlayerSwitchFlashlight(prop,true), "dark between rounds")
assert(not gm:InRound() and scores[P]==1 and not timers.RoundEndTimer and not timers.CheckRoundEnd)
assert(not gm:RoundEndWithResult(H,"duplicate") and globals.RoundResult==P and not scores[H])
assert(hunter.points==-6 and prop.points==5 and not gm.PHRoundRoster, "one death and one result per starter")
assert(near(timer.TimeLeft("Fretta.NextRound"),3))

env.HUNTER_START_HEALTH=1
start(2)
assert(hunter.hp==1 and hunter.maxHP==1, "minimum Hunter health")
oldTimeout()
assert(gm:InRound() and scores[P]==1, "old timeout ignored")
local spraysBeforeEnd = assert(gm.spraysCleared, "sprays not reset during round setup")
assert(gm:RoundEnd() and not hunter.blind and not hunter.locked, "living hunter released at early end")
assert(gm.spraysCleared == spraysBeforeEnd+1, "sprays not cleared at round end")
assert(hunter.points==-6 and prop.points==5, "no changes for aborted round")
hunterClass:OnSpawn(hunter)
assert(not hunter.locked and not hunter.PHHunterHiding, "a between-round spawn cannot inherit the last hiding period")
env.HUNTER_START_HEALTH=200
start(3)
assert(hunter.hp==200 and hunter.maxHP==200, "maximum Hunter health")
advance(4) -- Past round 2's original release, before round 3's release.
assert(hunter.blind and hunter.locked, "old release cannot affect the next round")
die(true)
advance(0.25)
assert(scores[P]==2)

env.HUNTER_START_HEALTH=75
start(4)
advance(6.5)
-- Spawn again with only 1.5 seconds left. The original delay skipped this case.
hunter.hp=24
hooks.PlayerSpawn.PH_PlayerSpawn(hunter)
hunterClass:OnSpawn(hunter)
assert(hunter.hp==75 and hunter.maxHP==75, "respawn uses this round's Hunter health")
assert(hunter.blind and hunter.locked and hunter.PHHunterHiding, "short remaining hide")
advance(1.5)
assert(not hunter.blind and not hunter.locked and not hunter.PHHunterHiding, "release on original deadline")
assert(releaseChecks==1, "only the current release checks spawn clearance")
hunter:Flashlight(true)
assert(hunter:FlashlightIsOn(), "released Hunter can turn on the flashlight")
prop:Flashlight(true)
features.flashlight=false
hooks.PHFeatureChanged.PH_FlashlightOff("flashlight", false)
assert(not hunter:FlashlightIsOn() and prop:FlashlightIsOn(), "disable only Hunter beams")
hunter:Flashlight(true)
assert(not hunter:FlashlightIsOn() and gm:PlayerSwitchFlashlight(prop,true))
features.flashlight=true
hooks.PHFeatureChanged.PH_FlashlightOff("flashlight", true)
assert(not hunter:FlashlightIsOn(), "re-enable leaves the beam off")
hunter:Flashlight(true)
assert(hunter:FlashlightIsOn(), "released Hunter can toggle after re-enable")
local clock, deadline = env.PHDevMenu.clock, globals.RoundEndTime
local adjust = timer.Adjust
timer.Adjust = function() return false end
assert(not clock(4,true) and globals.RoundEndTime==deadline and #messages==0, "reject failed adjustment")
timer.Adjust = adjust
assert(not clock(3,true), "ignore requests for a previous round")
assert(not gm:AddRoundTime(-120), "do not move the deadline into the past")
assert(not gm:AddRoundTime(math.huge), "reject non-finite input")
assert(clock(4,true) and near(globals.RoundEndTime,deadline+30) and near(timer.TimeLeft("RoundEndTimer"),140))
assert(clock(4,false) and near(globals.RoundEndTime,deadline) and near(timer.TimeLeft("RoundEndTimer"),110))
assert(#messages==2 and messages[1]==30 and messages[2]==-30)
advance(109.9)
die(false)
fire("RoundEndTimer")
advance(0.25)
assert(scores[P]==3 and globals.RoundResult==P, "timeout and delayed death score only once")
assert(hunter.points==-17 and prop.points==15, "timeout and delayed death settle once")
assert(not gm:AddRoundTime(30) and not clock(4,true))
fire("Fretta.NextRound")
assert(gm.IsEndOfGame and not gm:InRound() and not timers["Fretta.NextRound"])

-- Only a second team choice can end the multiplayer wait.
gm.IsEndOfGame, gm.RoundLimit = false, 6
roster = {hunter, spectator}
assert(not gm:CanStartRound(), "spectators do not count")
roster = {hunter, connecting}
assert(not gm:CanStartRound(), "wait for a connecting friend")
roster = {hunter, unassigned}
advance(30)
assert(not gm:CanStartRound(), "no timeout for team selection")
roster = {}
assert(not gm:CanStartRound(), "empty lobby")
roster = {hunter, unassigned}
assert(not gm:PreRoundStart(5) and not gm:InRound(), "wait for the second team")
roster = {hunter, prop}
features.swap = true
local attempts = 0
function gm:BecomeObserver(pl) pl.observer=true end
function gm:SpawnPropHuntPlayers()
    attempts = attempts + 1
    assert(hunter:Team()==P and prop:Team()==H, "only swap once across retries")
    if attempts == 1 then return false end -- no safe positions for this roster
    hunter.alive, hunter.observer = attempts ~= 2, attempts == 3
    hunter.ph_prop = attempts ~= 4 and {} or nil
    prop.alive, prop.observer = attempts ~= 5, false
    hunterClass:OnSpawn(prop)
end
for expected=1,5 do
    fire("Fretta.NextRound")
    assert(attempts==expected and not gm:InRound() and not gm.PHRoundRoster, "reject incomplete start")
    assert(not gm.PHStartingRound and not prop.locked and not prop.blind and not prop.protected, "no stale blindfold")
    assert((not prop.alive or prop.observer) and (not hunter.alive or hunter.observer), "wait as observers")
    assert(globals.RoundNumber==4 and globals.RoundResult==0 and globals.RoundEndTime==-1)
    assert(not timers["Fretta.RoundStart"] and not timers.RoundEndTimer and not timers.CheckRoundEnd)
    assert(scores[P]==3 and not scores[H] and hunter.points==-17 and prop.points==15)
end
fire("Fretta.NextRound")
fire("Fretta.RoundStart")
assert(globals.RoundNumber==5 and gm:InRound() and #gm.PHRoundRoster[P]==1 and #gm.PHRoundRoster[H]==1)
assert(prop.blind and prop.locked and not hunter.locked)
-- A player can become an observer without a death event. Allow the same
-- simultaneous-elimination window as the ordinary death callback.
hunter.observer = true
timers.CheckRoundEnd.fn()
assert(gm:InRound())
advance(0.21)
assert(not gm:InRound() and scores[H]==1 and scores[P]==3 and not prop.blind)
roster = {prop}
features.swap = false
function gm:SpawnPropHuntPlayers()
    prop.observer = false
    hunterClass:OnSpawn(prop)
end
prop.stripped = false
fire("Fretta.NextRound")
assert(globals.PH_WaitingForPlayers and not gm:InRound() and globals.RoundNumber==5)
assert(prop.stripped and prop:IsObserver() and prop:Team()==H, "survivor waits on the same team")
assert(globals.RoundResult==0 and not timers.RoundEndTimer and not gm:RecordPropHuntRoster())
singlePlayer = true
fire("Fretta.NextRound")
fire("Fretta.RoundStart")
timers.CheckRoundEnd.fn()
advance(0.21)
assert(gm:InRound() and #gm.PHRoundRoster[P]==0 and #gm.PHRoundRoster[H]==1, "solo Hunter practice")
gm:RoundTimerEnd()
assert(not gm:InRound() and scores[H]==1 and scores[P]==3, "solo practice stays unscored")

-- Walk + Use belongs to the replacement shortcut only while it is enabled.
local walker, copies = actor(P), 0
local source = {IsMarkedForDeletion=noop, GetClass=function() return "prop_physics" end,
    GetModel=function() return "can" end}
walker.ph_prop = {GetModel=function() return "crate" end}
function walker:IsOnGround() return true end
function walker:Crouching() return false end
function walker:KeyDown(key) return key == env.IN_WALK and self.walking end
env.IN_WALK = 16
env.table = setmetatable({HasValue=function(list, value)
    for _, entry in ipairs(list) do if entry == value then return true end end
    return false
end}, {__index=table})
function gm:TryPropDisguise(pl, ent)
    assert(pl == walker and ent == source)
    copies = copies + 1
    return true
end
walker.walking = true
assert(not gm:PlayerUse(walker, source) and copies == 0)
features.selector = false
assert(gm:PlayerUse(walker, source) and copies == 1, "walking can copy when selector is off")
features.selector = true
assert(not gm:PlayerUse(walker, source) and copies == 1, "replacement reserved after re-enable")
walker.walking = false
assert(gm:PlayerUse(walker, source) and copies == 2, "ordinary Use still copies")
print("PASS map and player resets, round transitions, failed starts, observers, solo practice, flashlight permissions, hunter cleanup, clock adjustments, stale callbacks and duplicate results")
