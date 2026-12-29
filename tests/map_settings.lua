-- Lua 5.4. Load the actual server configuration in separate map sessions
-- sharing a simulated DATA folder. No server files are read or written.
local root = "addons/prophunt_original/"
local script = root .. "gamemodes/prop_hunt/gamemode/sv_config.lua"
local shared = "prop_hunt/settings.json"
local map = "prop_hunt/maps/ph_barn-2.json"
local backup = "prop_hunt/maps/backups/ph_barn-2.json"
local other = "prop_hunt/maps/cs_hall.json"
local function noop() end
local function copy(values)
    local result = {}
    for k,v in pairs(values) do result[k] = v end
    return result
end

-- Store only known JSON fixtures and snapshots. A repeated encoding of the
-- same settings must give the same bytes to test backup rotation.
local records = {["{}"] = {}}
local function encode(values)
    local fields = {}
    for k,v in pairs(values) do fields[#fields+1] = ('"%s":%s'):format(k,v) end
    table.sort(fields)
    local raw = #fields == 0 and "[]" or "{" .. table.concat(fields, ",") .. "}"
    records[raw] = copy(values)
    return raw
end
local function decode(raw)
    return records[raw] and copy(records[raw])
end
local function start(name, files)
    local gm = {RefreshPropHuntHelp = noop}
    local commands, hooks, logs, writes = {}, {}, {}, {}
    local env = setmetatable({
        SERVER=true, GM=gm, GAMEMODE=gm, commands=commands, logs=logs, writes=writes, reads={},
        game={GetMap=function() return name end},
        IsValid=function(pl) return pl ~= nil end,
        print=function(line) logs[#logs+1] = line end,
        table=setmetatable({Copy=copy}, {__index=table}),
        util={TableToJSON=encode, JSONToTable=decode},
        hook={Add=function(event,_,fn) hooks[event]=fn end},
        concommand={Add=function(key,fn) commands[key]=fn end},
        SetGlobalString=noop, SetGlobalInt=noop
    }, {__index=_G})
    local function read(path,area)
        assert(area=="DATA")
        env.reads[path] = true
        return files[path]
    end
    env.file = {
        Exists=function(path,area) return read(path,area) ~= nil end,
        Read=read,
        CreateDir=noop,
        Write=function(path,bytes)
            writes[#writes+1] = path
            if path == env.failWrite then return false end
            files[path] = bytes
            return true
        end
    }
    function env.include(path)
        return assert(loadfile(root .. "lua/" .. path, "t", env))()
    end
    local rules = env.include("prop_hunt/settings.lua")
    local base = rules.defaults()
    base.pause = 12 -- Existing map scripts supply defaults before server settings load.
    rules.activate(gm, base)
    assert(loadfile(script, "t", env))()
    function env.refresh()
        env.GM = {RefreshPropHuntHelp=noop}
        assert(loadfile(script, "t", env))()
        env.GAMEMODE, env.GM = env.GM, nil
        hooks.OnReloaded()
    end
    return env, gm.PHConfig
end

local common = encode({penalty=8, duration=180, hide=20, hunterHealth=130})
local plain, inherited = start("ph_barn-2", {[shared]=common})
assert(inherited.saveMap(0) and #plain.writes==0, "no overrides should leave a new map unprofiled")
plain.commands.ph_config_save(nil)
assert(plain.writes[#plain.writes]==shared, "unchanged map must still allow a shared profile save")
local original = encode({duration=90, penalty=0})
local files = {[shared]=common, [map]=original, [other]=encode({reward=30})}
local s, c = start("PH_Barn-2", files)
assert(s.ROUND_TIME==90 and s.HUNTER_FIRE_PENALTY==0 and s.HUNTER_BLINDLOCK_TIME==20)
assert(c.initial.pause==12 and c.initial.hunterHealth==130 and c.initial.reward==100)
local hall = start("cs_hall", files)
assert(hall.ROUND_TIME==180 and hall.HUNTER_FIRE_PENALTY==8 and hall.HUNTER_KILL_BONUS==30)
assert(not s.reads[other] and not hall.reads[map], "maps must load only their own overrides")
assert(#s.writes==0 and #hall.writes==0, "loading a profile must never save it")

local function change(values)
    local draft = copy(c.values)
    for k,v in pairs(values) do draft[k] = v end
    assert(c.apply(draft, c.version))
end
local old = c.version
change({duration=150, penalty=8, hunterGrenades=0, autoTaunt=0})
assert(s.ROUND_TIME==90 and s.HUNTER_SMG_GRENADES==1 and s.AUTO_TAUNT_DELAY==0)
local before = c.version
local logCount = #s.logs
for _,cmd in ipairs({"ph_config_save_map","ph_config_save","ph_config_show","ph_config_reload"}) do
    s.commands[cmd]({}, cmd, {})
end
assert(#s.logs==logCount and #s.writes==0 and c.version==before and c.values.duration==150)
assert(not c.saveMap(old) and #s.writes==0, "an outdated menu cannot save another admin's changes")
s.commands.ph_config_save(nil)
assert(#s.writes==0 and files[shared]==common, "shared save leaked map overrides")
s.commands.ph_config_show(nil)
assert(#s.logs>logCount)

-- A file changed by hand must be reloaded before a menu can overwrite it.
for _,key in ipairs({shared, map}) do
    local saved = files[key]
    files[key] = encode({penalty=9})
    assert(not c.saveMap(c.version) and #s.writes==0)
    files[key] = nil
    assert(not c.saveMap(c.version) and #s.writes==0)
    files[key] = saved
end

-- Save queued values, omit inherited settings and preserve explicit zeroes.
s.commands.ph_config_save_map(nil)
local expected = encode({duration=150, hunterGrenades=0, autoTaunt=0})
assert(files[map]==expected and files[backup]==original and files[shared]==common)
assert(s.ROUND_TIME==90 and s.HUNTER_SMG_GRENADES==1)
local ok, note = c.saveMap(c.version)
assert(ok and type(note)=="string" and files[backup]==original, "repeat save lost the previous profile")
local nextGame = start("ph_barn-2", files)
assert(nextGame.ROUND_TIME==150 and nextGame.HUNTER_SMG_GRENADES==0 and nextGame.AUTO_TAUNT_DELAY==0)

change({duration=180, hunterGrenades=1, autoTaunt=45})
s.failWrite = backup
assert(not c.saveMap(c.version) and files[map]==expected, "must protect the original when backup fails")
s.failWrite = nil
assert(c.saveMap(c.version) and files[map]=="{}" and files[backup]==expected)
assert(files[other]==encode({reward=30}) and files[shared]==common)

-- A Lua refresh keeps edits and pending values. Explicit reload re-reads both
-- layers and applies timing and loadouts only when the next round starts.
change({reward=22, duration=120})
before = c.version
files[shared] = encode({penalty=1, hide=25, duration=60, hunterHealth=90})
files[map] = encode({duration=40, reward=10})
s.refresh()
assert(s.GAMEMODE.PHConfig==c and c.version==before and c.values.duration==120)
assert(s.ROUND_TIME==90 and s.HUNTER_KILL_BONUS==22)
assert(not c.saveMap(c.version), "hot reload must not authorize overwriting hand edits")
s.commands.ph_config_reload(nil)
assert(c.version>before and c.initial.duration==40 and c.initial.hunterHealth==90)
assert(s.HUNTER_KILL_BONUS==10 and s.HUNTER_FIRE_PENALTY==1)
assert(s.ROUND_TIME==90 and s.HUNTER_START_HEALTH==130)
assert(not c.saveMap(before) and c.saveMap(c.version), "save requires the reloaded revision")

-- Reject the entire reload on an invalid layer, including a duration that
-- only conflicts with the hiding time inherited from the shared file.
before = c.version
files[shared] = encode({penalty=7, hide=28})
for _,bad in ipairs({"{broken", "[]", "{"..string.rep(" ",4095).."}",
        encode({unknown=1}), encode({penalty=51}), encode({duration=30})}) do
    files[map] = bad
    s.commands.ph_config_reload(nil)
    assert(not c.saveMap(c.version) and files[map]==bad, "failed reload allowed a save")
    assert(c.version==before and c.initial.duration==40 and c.values.hunterHealth==90)
    assert(s.HUNTER_FIRE_PENALTY==1 and s.ROUND_TIME==90 and c.values.duration==40)
    local fallback = start("ph_barn-2", files)
    assert(fallback.HUNTER_FIRE_PENALTY==7 and fallback.ROUND_TIME==300 and #fallback.logs>0)
end
files[shared], files[map] = "{bad", encode({penalty=3})
local fresh, config = start("ph_barn-2", files)
assert(fresh.HUNTER_FIRE_PENALTY==3 and fresh.ROUND_TIME==300)
assert(not config.saveMap(config.version) and #fresh.writes==0, "invalid shared layer allowed a save")
s.commands.ph_config_reload(nil)
assert(c.version==before and c.values.duration==40 and s.HUNTER_FIRE_PENALTY==1)
c.startRound(s.GAMEMODE)
assert(s.ROUND_TIME==40 and s.HUNTER_START_HEALTH==90 and s.HUNTER_BLINDLOCK_TIME==25)
files[shared], files[map] = common, nil
s.commands.ph_config_reload(nil)
assert(c.values.duration==180 and c.values.pause==12 and s.HUNTER_FIRE_PENALTY==8)
change({taunt=10})
assert(c.saveMap(c.version) and files[map]==encode({taunt=10}), "first save failed")

for _,unsafe in ipairs({"", "../settings", "ph_x/../../settings", "ph_x\\dir", "ph_bad;quit", string.rep("x",64)}) do
    local server, config = start(unsafe, {[shared]=common})
    assert(server.HUNTER_FIRE_PENALTY==8 and not config.saveMap(config.version))
    server.commands.ph_config_save_map(nil)
    assert(#server.writes==0, "an invalid map name reached disk")
    for path in pairs(server.reads) do assert(path==shared, "unexpected path " .. path) end
end
print("PASS map profile precedence, sparse saves, revisions, backups, reloads, round boundaries and path checks")
