-- Lua 5.4. Exercise native changes and the ULX entry point with the actual
-- map configuration, without installing ULX or touching the server's files.
local root = "addons/prophunt_original/"
local mode = root .. "gamemodes/prop_hunt/gamemode/"
local names = {
    penalty="ph_hunter_penalty", taunt="ph_taunt_delay", duration="ph_round_time",
    hide="ph_hide_time", pause="ph_round_pause", reward="ph_hunter_kill_bonus",
    hunterHealth="ph_hunter_health", hunterGrenades="ph_hunter_grenades",
    autoTaunt="ph_auto_taunt_delay"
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
    [shared]=encode({duration=180, hide=25, penalty=12, hunterHealth=110}),
    [map]=encode({duration=90, penalty=0, hunterGrenades=2})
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
    print=noop, IsValid=function(p) return p~=nil end, SetGlobalString=noop
}, {__index=_G})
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
local config = loadMode()
local function mirrored()
    flush()
    for key,name in pairs(names) do
        assert(vars[name]:GetString() == tostring(config.values[key]), name.." out of sync")
        local handlers = assert(callbacks[name])
        local first = assert(next(handlers))
        assert(not next(handlers,first), name.." registered twice")
    end
end
assert(#rules.fields==9)
for _,field in ipairs(rules.fields) do assert(field.convar==names[field.key]) end
assert(config.version==0 and config.values.duration==90 and config.values.hide==25)
assert(config.values.penalty==0 and config.values.hunterHealth==110 and config.values.hunterGrenades==2)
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
local draft = copy(config.values)
draft.duration,draft.hide,draft.penalty = 60,20,7
assert(config.apply(draft,config.version))
mirrored()
assert(config.version==10 and env.HUNTER_FIRE_PENALTY==7 and env.ROUND_TIME==90)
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
files[map] = encode({duration=30,hide=26})
commands.ph_config_reload(nil)
mirrored()
assert(config.version==11 and config.values.duration==60)
files[map] = encode({duration=40,hide=35,penalty=2})
commands.ph_config_reload(nil)
mirrored()
assert(config.version==12 and config.values.duration==40 and env.ROUND_TIME==60)
assert(env.HUNTER_FIRE_PENALTY==2 and config.values.hunterHealth==110)
print("PASS server ConVars, command validation, menu sync, queued changes and profiles")
