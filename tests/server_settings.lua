-- Lua 5.4. Exercise the net handlers against the real map configuration.
local root = "addons/prophunt_original/"
local gm, now, logs = {}, 1, {}
local channels, receivers, events, commands = {}, {}, {}, {}
local sender, input, output, sent, read
local function copy(t)
    local result = {}
    for k,v in pairs(t) do result[k] = v end
    return result
end
local function noop() end
local env = setmetatable({
    SERVER=true, GM=gm, GAMEMODE=gm, RealTime=function() return now end,
    game={GetMap=function() return "gm_construct" end},
    print=function(text) logs[#logs+1]=text end,
    IsValid=function(p) return p and not p.invalid end,
    table=setmetatable({Copy=copy}, {__index=table}),
    file={Exists=function() return false end}, -- no disk writes available
    SetGlobalString=noop, SetGlobalInt=noop,
    util={TableToJSON=function() return "{}" end, AddNetworkString=function(name) channels[name]=true end},
    hook={Add=function(event,_,fn) events[event]=fn end},
    concommand={Add=function(name,fn) commands[name]=fn end}
}, {__index=_G})
env.net = {
    Receive=function(name,fn) receivers[name]=fn end,
    ReadUInt=function(bits)
        read=read+1
        assert(bits==(read<=2 and 32 or 16), "request field width")
        return assert(input[read], "read past request")
    end,
    Start=function(name) assert(name=="PH_SettingsResult" and not output) output={} end,
    WriteUInt=function(n,bits)
        assert(bits==(#output<4 and 32 or 16) and n>=0 and n<2^bits, "reply field width")
        output[#output+1]=n
    end,
    WriteBool=function(ok) assert(#output==1 and type(ok)=="boolean") output[2]=ok end,
    WriteString=function(note) assert(#output==2 and type(note)=="string") output[3]=note end,
    Send=function(to) assert(to==sender and not sent, "reply must be private") sent=true end
}
function env.include(name) return assert(loadfile(root.."lua/"..name,"t",env))() end
gm.RefreshPropHuntHelp=noop
local rules=env.include("prop_hunt/settings.lua")
rules.activate(gm,rules.defaults())
for _,file in ipairs({"sv_config.lua","sv_server_settings.lua"}) do
    assert(loadfile(root.."gamemodes/prop_hunt/gamemode/"..file,"t",env))()
end
assert(channels.PH_SettingsOpen and channels.PH_SettingsApply and channels.PH_SettingsSaveMap and channels.PH_SettingsResult)
local config=gm.PHConfig
logs={}

local function actor(id,role)
    return {role=role, UserID=function() return id end,
        IsPlayer=function(self) return self.role~="entity" end,
        IsBot=function(self) return self.role=="bot" end,
        IsAdmin=function() return true end,
        IsSuperAdmin=function(self) return self.role~="admin" and self.role~="host" end,
        IsListenServerHost=function(self) return self.role=="host" end}
end
local owner, host, admin = actor(40,"superadmin"), actor(41,"host"), actor(42,"admin")
local initial={5,2,300,30,8,100,100,1,45}
local edited={17,4,180,12,5,20,155,3,0}
local token=0xf0123400
local function request(pl,version,values,bits)
    token=token+1
    sender,input,output,sent,read=pl,{token},nil,false,0
    if values then
        input[2]=version
        for _,value in ipairs(values) do input[#input+1]=value end
        receivers.PH_SettingsApply(bits or 208,pl)
    elseif version~=nil then
        input[2]=version
        receivers.PH_SettingsSaveMap(bits or 64,pl)
    else
        receivers.PH_SettingsOpen(bits or 32,pl)
    end
    if not output then assert(read==0,"read a rejected packet") return false end
    assert(sent and read==#input and #output==13 and output[1]==token)
    return true
end
local function result(ok,version,values)
    assert(output[2]==ok and output[4]==version and config.version==version)
    if not ok then assert(output[3]~="","missing rejection reason") end
    for i,value in ipairs(values) do assert(output[i+4]==value,"incorrect reply field "..i) end
end

local invalid=actor(45,"superadmin")
invalid.invalid=true
env.PHDevMenu={grants={[admin]=true}}
for _,pl in ipairs({admin,actor(43,"bot"),actor(44,"entity"),invalid}) do
    assert(not request(pl) and not request(pl,0,edited) and not request(pl,0),"unauthorized access")
end
env.PHDevMenu=nil
for _,bits in ipairs({0,31,33,64}) do assert(not request(owner,nil,nil,bits)) end
for _,bits in ipairs({0,32,63,65,208}) do assert(not request(owner,0,nil,bits)) end
for _,bits in ipairs({0,176,192,207,209,224}) do assert(not request(owner,0,edited,bits)) end
assert(request(owner)) result(true,0,initial)
assert(not request(owner),"repeated open")
assert(request(host)) result(true,0,initial)
host.role="admin"
assert(not request(host,0,edited) and not request(host,0),"role revoked after opening")
host.role="host"
assert(request(owner,0,initial)) result(true,0,initial)
assert(not request(owner,0,edited),"repeated apply")
assert(#logs==0)
events.PlayerDisconnected(owner)
assert(request(owner) and request(owner,0,edited),"disconnect left stale cooldowns")
result(true,1,edited)
assert(#logs==1 and logs[1]:find("User 40") and logs[1]:find("settings 1"))
assert(env.HUNTER_FIRE_PENALTY==17 and env.TAUNT_DELAY==4 and env.HUNTER_KILL_BONUS==20)
assert(env.AUTO_TAUNT_DELAY==0 and gm.RoundPostLength==5)
assert(gm.RoundLength==300 and env.HUNTER_BLINDLOCK_TIME==30)
assert(env.HUNTER_START_HEALTH==100 and env.HUNTER_SMG_GRENADES==1)
assert(request(host,0,initial)) result(false,1,edited)
now=now+1
assert(request(host,0,edited)) result(false,1,edited) -- stale even when identical
assert(request(host)) result(true,1,edited)
for _,change in ipairs({{1,65535},{3,16},{4,121},{7,0},{8,4},{9,601}}) do
    now=now+1
    local bad=copy(edited)
    bad[2]=6
    bad[change[1]]=change[2]
    assert(request(host,1,bad)) result(false,1,edited)
    assert(env.TAUNT_DELAY==4 and config.active.taunt==4,"partial apply")
end
assert(#logs==1,"failed or stale edit was logged as applied")
config.startRound(gm)
assert(gm.RoundLength==180 and env.HUNTER_BLINDLOCK_TIME==12)
assert(env.HUNTER_START_HEALTH==155 and env.HUNTER_SMG_GRENADES==3)
now=now+1
assert(request(host,1,initial)) result(true,2,initial)
assert(logs[2]:find("User 41"))
commands.ph_config_reload(nil)
assert(request(owner,2,edited)) result(false,3,initial)
assert(request(owner,2)) result(false,3,initial)
assert(not request(owner,3),"repeated save")
config.startRound(gm)

-- Only an explicit Save for map may write to disk. Exercise the real save
-- with an in-memory file and track the values passed to the JSON encoder.
local path,files,records,serial="prop_hunt/maps/gm_construct.json",{},{},0
env.file.CreateDir=noop
function env.file.Exists(name) return files[name]~=nil end
function env.file.Read(name) return files[name] end
function env.file.Write(name,raw)
    assert(name==path,"map save wrote outside the current map profile")
    files[name]=raw
    return true
end
function env.util.TableToJSON(t)
    serial=serial+1
    local key="{"..serial.."}"
    records[key]=copy(t)
    return key
end
function env.util.JSONToTable(key) return records[key] and copy(records[key]) end
now=now+1
assert(request(owner,3,edited)) result(true,4,edited)
assert(request(host,3)) result(false,4,edited)
assert(not files[path],"temporary apply or stale save wrote a profile")
assert(request(owner,4)) result(true,4,edited)
assert(not request(owner,4),"duplicate save")
local saved=assert(records[files[path]],"map settings not written")
assert(saved.hunterHealth==155 and saved.duration==180 and saved.autoTaunt==0)
assert(config.active.hunterHealth==100 and gm.RoundLength==300,"save started queued changes early")
assert(logs[#logs]:find("User 40") and logs[#logs]:find("gm_construct"))
now=now+1
files[path]="{manual edit}"
assert(request(host,4)) result(false,4,edited)
assert(files[path]=="{manual edit}" and output[3]:find("ph_config_reload",1,true))
print("PASS settings access, private replies, throttling, stale edits, map persistence and round timing")
