-- Lua 5.4. Exercise native changes and the ULX entry point with the actual
-- map configuration, without installing ULX or touching the server's files.
local root = "addons/prophunt_original/"
local mode = root .. "gamemodes/prop_hunt/gamemode/"
local names = {
    penalty="ph_hunter_penalty", taunt="ph_taunt_delay", duration="ph_round_time",
    hide="ph_hide_time", pause="ph_round_pause", reward="ph_hunter_kill_bonus",
    hunterHealth="ph_hunter_health", hunterGrenades="ph_hunter_grenades",
    autoTaunt="ph_auto_taunt_delay",
    selector="ph_selector_enabled", shop="ph_shop_enabled", dice="ph_rtd_enabled",
    sprays="ph_sprays_enabled", taunts="ph_taunts_enabled", tags="ph_chat_tags_enabled",
    models="ph_player_models_enabled", cosmetics="ph_cosmetics_enabled", orbit="ph_free_camera_enabled",
    unstuck="ph_unstuck_enabled", swap="ph_auto_swap_enabled", flashlight="ph_hunter_flashlight_enabled",
    badges="ph_badges_enabled", trails="ph_trails_enabled", deathEffects="ph_death_effects_enabled",
    hats="ph_hats_enabled",
    pointsKill="ph_gpoints_kill", pointsDeath="ph_gpoints_death", pointsWin="ph_gpoints_win",
    pointsLoss="ph_gpoints_loss"
}
local function noop() end
local function copy(t)
    local out = {}
    for k,v in pairs(t) do out[k] = v end
    return out
end

local shared, map = "prop_hunt/settings.json", "prop_hunt/maps/gm_construct.json"
local records, writes = {}, 0
local function encode(t)
    local raw = '{"record":' .. (#records+1) .. '}'
    records[#records+1] = copy(t)
    return raw
end
local function decode(raw)
    local t = records[tonumber(raw:match("%d+"))]
    if t then return copy(t) end
end
local files = {
    [shared]=encode({duration=180, hide=25, penalty=12, hunterHealth=110, shop=0, dice=0, badges=0, hats=0}),
    [map]=encode({duration=90, penalty=0, hunterGrenades=2, shop=1, taunts=0, hats=1, trails=0, deathEffects=0})
}
local vars, callbacks, commands, reload, pending = {}, {}, {}, {}, {}
local function create(name, default, flags)
    assert(flags == 0, "ConVars must not override map profiles through an archive")
    if vars[name] then return vars[name] end
    local value = tostring(default)
    local var = {}
    function var:GetString() return value end
    function var:SetString(raw)
        if value == raw then return end
        local old = value
        value = raw
        for _,fn in pairs(callbacks[name] or {}) do fn(name,old,value) end
    end
    vars[name] = var
    return var
end
local function flush()
    local count = 0
    while #pending > 0 do
        count = count+1
        assert(count < 50, "ConVar callback loop")
        table.remove(pending,1)()
    end
end
local env = setmetatable({
    SERVER=true, FCVAR_NONE=0, CreateConVar=create, GetConVar=function(name) return vars[name] end,
    cvars={
        AddChangeCallback=function(name,fn,id)
            callbacks[name] = callbacks[name] or {}
            callbacks[name][id] = fn
        end,
        RemoveChangeCallback=function(name,id)
            if callbacks[name] then callbacks[name][id] = nil end
        end
    },
    timer={Simple=function(delay,fn) assert(delay==0) pending[#pending+1]=fn end},
    game={GetMap=function() return "gm_construct" end},
    concommand={Add=function(name,fn) commands[name]=fn end},
    hook={Add=function(event,id,fn) if event=="OnReloaded" then reload[id]=fn end end},
    file={
        Exists=function(path) return files[path]~=nil end, Read=function(path) return files[path] end,
        CreateDir=noop, Write=function(path,raw) writes=writes+1 files[path]=raw end
    },
    table=setmetatable({Copy=copy},{__index=table}),
    util={TableToJSON=encode, JSONToTable=decode},
    print=noop, IsValid=function(p) return p~=nil end
}, {__index=_G})
local snapshots, events = {}, {}
function env.SetGlobalString(name, raw) snapshots[name]=decode(raw) end
function env.SetGlobalInt(name, value) snapshots[name]=value end
function env.hook.Run(event, key, enabled)
    assert(event=="PHFeatureChanged" and type(enabled)=="boolean")
    local states = copy(env.GAMEMODE.PHFeatures)
    assert(states[key]==enabled)
    events[#events+1] = {key=key, enabled=enabled, states=states}
end
function env.include(path) return assert(loadfile(root.."lua/"..path,"t",env))() end
local rules = env.include("prop_hunt/settings.lua")
local function loadMode()
    env.GM = {RefreshPropHuntHelp=noop}
    rules.activate(env.GM,rules.defaults())
    assert(loadfile(mode.."sv_config.lua","t",env))()
    assert(loadfile(mode.."sv_convars.lua","t",env))()
    env.GAMEMODE,env.GM = env.GM,nil
    flush()
    return env.GAMEMODE.PHConfig
end

-- The engine may already have a value from the previous map.
create(names.duration,"420",0)
create(names.selector,"0",0)
local config = loadMode()
local function mirrored()
    flush()
    for key,name in pairs(names) do
        assert(vars[name]:GetString() == tostring(config.values[key]), name.." out of sync")
        local handlers = assert(callbacks[name])
        local first = assert(next(handlers))
        assert(not next(handlers,first), name.." registered twice")
    end
    for _,field in ipairs(rules.features) do
        local key = field.key
        local value = config.values[key]
        assert(config.active[key]==value and env.GAMEMODE.PHFeatures[key]==(value==1))
        assert(snapshots["PHConfig.Features"][key]==value)
        for _,suffix in ipairs({"4","3",""}) do
            assert(snapshots["PHConfig.Active"..suffix][key]==nil, "toggle leaked into an older protocol")
        end
    end
    for _,field in ipairs(rules.gpoints) do
        assert(snapshots[field.convar]==config.active[field.key], "published a queued GPoints rate")
        for _,suffix in ipairs({"Active4","Active3","Active","Features"}) do
            assert(snapshots["PHConfig."..suffix][field.key]==nil, "rate leaked into an older protocol")
        end
    end
end
assert(#rules.fields==9 and #rules.features==16 and #rules.gpoints==4 and #rules.convars==29)
for _,field in ipairs(rules.convars) do assert(field.convar==names[field.key]) end
-- Our JSON stand-in stores references. Check the size of the compact feature
-- object separately since the engine truncates global strings over 199 bytes.
local encoded = {}
for _,f in ipairs(rules.features) do
    assert(f.toggle and f.min==0 and f.max==1 and f.default==1)
    encoded[#encoded+1] = string.format('%q:%d',f.key,f.default)
end
assert(#table.concat(encoded,",")+2 <= 199, "feature snapshot exceeds the engine limit")
assert(config.version==0 and config.values.duration==90 and config.values.hide==25)
assert(config.values.penalty==0 and config.values.hunterHealth==110 and config.values.hunterGrenades==2)
assert(config.values.shop==1 and config.values.dice==0 and config.values.taunts==0 and config.values.selector==1)
mirrored()

local function command(name,raw,expected)
    local ok,note = config.convar(name,raw)
    assert(ok==expected and type(note)=="string" and note~="", name.." missing command result")
    mirrored()
    return note
end
local function edit(key,raw)
    vars[names[key]]:SetString(raw)
    mirrored()
end
local before = copy(config.values)
assert(command(names.duration,nil,true):find("90",1,true))
assert(command(names.hide,"",true):find("25",1,true))
command(names.hunterHealth,"110",true)
edit("hunterHealth","00110")
assert(command(names.penalty,"000",true):find(names.penalty.." = 0 ",1,true))
command("sv_lan","0",false)
command("ph_rotation_support","0",false)
command("ph_config_save",nil,false)
for _,bad in ipairs({"1 2","1 extra","0x10","2e0","3.0"}) do
    command(names.taunt,bad,false)
    edit("taunt",bad)
end
for _,field in ipairs(rules.fields) do
    for _,bad in ipairs({tostring(field.min-1),tostring(field.max+1),"1.5","abc"}) do
        command(field.convar,bad,false)
        edit(field.key,bad)
    end
end
edit("penalty","")
edit("hide","86")
command(names.hide,"86",false)
assert(config.version==0 and env.HUNTER_BLINDLOCK_TIME==25)
for k,v in pairs(before) do assert(config.values[k]==v and config.active[k]==v) end

-- All nine edits are versioned once. Timing and loadouts remain queued.
edit("hide","85")
command(names.duration,"89",false)
edit("duration","89")
assert(config.version==1 and config.values.duration==90)
local queued = command(names.duration,"120",true)
assert(queued:find(names.duration.." = 120 ",1,true))
assert(queued:find("next round",1,true) and queued:find("Current round = 90",1,true))
assert(command(names.duration,nil,true)==queued and command(names.duration,"",true)==queued)
edit("duration","0120")
edit("hunterHealth","200")
command(names.hunterGrenades,"0",true)
edit("reward","0")
command(names.penalty,"50",true)
edit("taunt","30")
command(names.autoTaunt,"0",true)
edit("pause","3")
assert(config.version==9 and not config.apply(before,0) and not config.saveMap(0))
assert(env.ROUND_TIME==90 and env.HUNTER_BLINDLOCK_TIME==25)
assert(env.HUNTER_START_HEALTH==110 and env.HUNTER_SMG_GRENADES==2)
assert(env.HUNTER_FIRE_PENALTY==50 and env.HUNTER_KILL_BONUS==0)
assert(env.TAUNT_DELAY==30 and env.AUTO_TAUNT_DELAY==0 and env.ROUND_POST_TIME==3)
assert(config.values.duration==120 and config.values.hide==85)
assert(config.values.hunterHealth==200 and config.values.hunterGrenades==0)

-- A menu update and a Lua refresh must preserve queued values without
-- treating each mirrored field as another admin edit.
local draft = {}
for _,field in ipairs(rules.fields) do draft[field.key]=config.values[field.key] end
draft.duration,draft.hide,draft.penalty = 60,20,7
assert(config.apply(draft,config.version))
mirrored()
assert(config.version==10 and env.HUNTER_FIRE_PENALTY==7 and env.ROUND_TIME==90)
assert(config.values.shop==1 and config.values.dice==0 and config.values.taunts==0, "F1 reset a switch")
assert(config.values.badges==0 and config.values.hats==1 and config.values.trails==0 and config.values.deathEffects==0)
assert(loadMode()==config)
for _,fn in pairs(reload) do fn() end
mirrored()
assert(config.version==10 and config.values.duration==60 and env.ROUND_TIME==90)
-- A deferred rollback of a bad value must not undo a newer edit.
vars[names.taunt]:SetString("99")
edit("taunt","4")
assert(config.version==11 and env.TAUNT_DELAY==4)
config.startRound(env.GAMEMODE)
mirrored()
assert(env.ROUND_TIME==60 and env.HUNTER_BLINDLOCK_TIME==20)
assert(env.HUNTER_START_HEALTH==200 and env.HUNTER_SMG_GRENADES==0)
local active = command(names.duration,nil,true)
assert(active:find(names.duration.." = 60 ",1,true) and not active:find("next round",1,true))

-- Persistence remains explicit. A failed profile reload cannot leak
-- rejected values into ConVars or invalidate an open admin draft.
assert(writes==0 and config.saveMap(config.version))
local saved = decode(files[map])
assert(saved.duration==60 and saved.penalty==7 and saved.hunterGrenades==0)
assert(saved.shop==1 and saved.taunts==0 and saved.dice==nil and saved.selector==nil)
assert(saved.hats==1 and saved.badges==nil and saved.trails==0 and saved.deathEffects==0)
files[map] = encode({duration=30,hide=26})
commands.ph_config_reload(nil)
mirrored()
assert(config.version==11 and config.values.duration==60)
files[map] = encode({duration=40,hide=35,penalty=2})
commands.ph_config_reload(nil)
mirrored()
assert(config.version==12 and config.values.duration==40 and env.ROUND_TIME==60)
assert(env.HUNTER_FIRE_PENALTY==2 and config.values.hunterHealth==110)
assert(config.values.shop==0 and config.values.dice==0 and config.values.taunts==1)
assert(config.values.hats==0 and config.values.badges==0 and config.values.trails==1 and config.values.deathEffects==1)

-- Every switch is strict and applies immediately, including during a round
-- with pending timing edits. Each real change invalidates older menu drafts.
local savedWrites = writes
for _,field in ipairs(rules.features) do
    local key,name = field.key,field.convar
    local old,version,count = config.values[key],config.version,#events
    local readback = command(name,nil,true)
    assert(readback:find(name.." = "..old,1,true) and readback==command(name,"",true))
    for _,bad in ipairs({"2","-1","on","false","0.0","01","1 extra"}) do
        command(name,bad,false)
        edit(key,bad)
    end
    edit(key,"")
    assert(config.version==version and #events==count)
    local value = 1-old
    local note = command(name,tostring(value),true)
    assert(note:find(name.." = "..value,1,true) and not note:find("next round",1,true))
    assert(not config.apply(draft,version) and not config.saveMap(version))
    assert(config.version==version+1 and #events==count+1 and events[#events].key==key)
    assert(events[#events].enabled==(value==1))
    assert(command(name,tostring(value),true)==note and config.version==version+1)
    edit(key,tostring(old))
    assert(config.version==version+2 and #events==count+2 and events[#events].enabled==(old==1))
    assert(config.values[key]==old and config.values.duration==40 and env.ROUND_TIME==60)
end
assert(writes==savedWrites)

-- Invalid profile switches reject the entire reload. Subscribers see the
-- complete replacement state from the very first event on a valid reload.
local version,count = config.version,#events
for _,bad in ipairs({2,0.5,"1",false}) do
    files[map] = encode({shop=1, tags=bad, penalty=9})
    commands.ph_config_reload(nil)
    mirrored()
    assert(config.version==version and config.values.shop==0 and env.HUNTER_FIRE_PENALTY==2)
end
files[map] = encode({shop=1, dice=1, tags=0})
commands.ph_config_reload(nil)
mirrored()
assert(config.version==version+1 and #events==count+3)
local first = events[count+1].states
assert(first.shop and first.dice and first.tags==false)

-- These rates are magnitudes. ULX and direct console edits share limits.
-- Neither a nine-field F1 edit nor a Lua refresh should activate them.
local rates = {pointsKill=1, pointsDeath=1, pointsWin=5, pointsLoss=5}
for _,field in ipairs(rules.gpoints) do
    local key, name = field.key, field.convar
    assert(config.active[key]==rates[key] and config.values[key]==rates[key])
    local old = config.version
    for _,bad in ipairs({"-1","1.5","1001","false","1 extra"}) do
        command(name,bad,false)
        edit(key,bad)
    end
    assert(config.version==old)
    assert(command(name,"0",true):find("next round",1,true))
    edit(key,"1000")
    assert(config.values[key]==1000 and config.active[key]==rates[key] and config.version==old+2)
end
draft = {}
for _,field in ipairs(rules.fields) do draft[field.key]=config.values[field.key] end
assert(config.apply(draft,config.version) and loadMode()==config)
mirrored()
for key, old in pairs(rates) do assert(config.values[key]==1000 and config.active[key]==old) end
config.startRound(env.GAMEMODE)
mirrored()
for key in pairs(rates) do assert(config.active[key]==1000) end

-- Shared rates, map-specific overrides, and an explicit zero survive round
-- transitions and profile saves. Bad profiles cannot apply even one field.
files[shared] = encode({pointsWin=15, pointsLoss=7})
files[map] = encode({pointsWin=0, pointsKill=10})
commands.ph_config_reload(nil)
assert(config.values.pointsWin==0 and config.values.pointsLoss==7 and config.values.pointsKill==10)
assert(config.active.pointsWin==1000 and config.values.pointsDeath==1)
edit("pointsDeath","0")
assert(config.saveMap(config.version))
local saved = decode(files[map])
assert(saved.pointsWin==0 and saved.pointsLoss==nil and saved.pointsKill==10 and saved.pointsDeath==0)
config.startRound(env.GAMEMODE)
mirrored()
assert(config.active.pointsDeath==0 and config.active.pointsWin==0)
for _,bad in ipairs({-1,0.5,1001,"5",false}) do
    local old = config.version
    files[map] = encode({pointsLoss=0, pointsWin=bad})
    commands.ph_config_reload(nil)
    assert(config.version==old and config.values.pointsLoss==7)
end
-- Upgrade pre-economy snapshots in place, preserving already queued settings.
local old = config.version
for _,layer in ipairs({config.values,config.active,config.initial,config.base,config.profiles.inherited}) do
    layer.pointsKill=nil
end
assert(loadMode()==config and config.version==old+1)
mirrored()
assert(config.values.pointsKill==1 and config.active.pointsKill==1 and config.profiles.inherited.pointsKill==1)
print("PASS 29 server ConVars, switch validation, F1 edits, GPoints rates, queued changes, feature events and profiles")
