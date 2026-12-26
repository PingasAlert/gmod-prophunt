-- Lua 5.4. Check the optional ULX command against the real settings list.
local root = "addons/prophunt_original/"
local source = root.."gamemodes/prop_hunt/gamemode/sh_ulx_convars.lua"
local rules = dofile(root.."lua/prop_hunt/settings.lua")
local command = "ulx phcvar"
local seen = {}
for _, field in ipairs(rules.fields) do
    assert(field.convar:match("^ph_[a-z_]+$") and not seen[field.convar])
    seen[field.convar] = true
end
assert(#rules.fields == 9 and seen.ph_hide_time and seen.ph_round_time)

local function exercise(server)
    local hooks, replies, requests = {}, {}, {}
    local caller, console = {}, {}
    local args = {translatedCmds={}, StringArg={}, optional={}, restrictToCompletes={}, takeRestOfLine={}}
    local ulib = {
        cmds=args, ACCESS_SUPERADMIN="superadmin",
        tsay=function(who, text) replies[#replies+1]={who, true, text} end,
        tsayError=function(who, text) replies[#replies+1]={who, false, text} end
    }
    local ulx = {}
    function ulx.command(category, name, callback, alias)
        assert(category=="Prop Hunt" and name==command and alias==nil)
        assert(not args.translatedCmds[name], "duplicate ULX registration")
        local cmd = {fn=callback, args={}}
        function cmd:addParam(info) self.args[#self.args+1]=info end
        function cmd:defaultAccess(group) self.access=group end
        function cmd:help(text) self.description=text end
        args.translatedCmds[name] = cmd
        return cmd
    end
    local env = setmetatable({
        SERVER=server, CLIENT=not server, GAMEMODE={},
        hook={Add=function(event, _, fn) hooks[event]=fn end},
        include=function(path) assert(path=="prop_hunt/settings.lua") return rules end
    }, {__index=_G})
    local function loadCommand() assert(loadfile(source, "t", env))() end
    loadCommand() -- No ULX or ULib.
    env.ULib = ulib
    hooks.Initialize() -- ULib alone.
    assert(not args.translatedCmds[command])
    env.ulx = ulx
    if server then hooks.ULXLoaded() else loadCommand() end
    local cmd = assert(args.translatedCmds[command])
    hooks.Initialize()
    hooks.ULXLoaded()
    loadCommand()
    assert(cmd==args.translatedCmds[command] and cmd.access=="superadmin" and #cmd.description>0)
    local name, value = table.unpack(cmd.args)
    assert(#cmd.args==2 and name.type==args.StringArg and name[1]==args.restrictToCompletes)
    assert(value.type==args.StringArg and value[1]==args.optional and value[2]==args.takeRestOfLine)
    assert(value.hint==(server and "value" or ""), "XGUI submits the hint as the initial value")
    assert(#name.completes==#rules.fields)
    for i, field in ipairs(rules.fields) do assert(name.completes[i]==field.convar) end

    cmd.fn(caller, "ph_hide_time", "30")
    if not server then assert(#replies==0) return end
    assert(#replies==1 and replies[1][1]==caller and not replies[1][2])
    env.GAMEMODE.PHConfig = {convar=function(key, raw)
        requests[#requests+1]={key,raw}
        if not seen[key] or (raw and raw~="" and not raw:match("^%d+$")) then return false,"Invalid" end
        return true,raw=="0" and "Disabled" or "Current or queued"
    end}
    local function check(who, key, raw, ok, expected)
        local count = #requests
        cmd.fn(who, key, raw)
        local request, reply = requests[count+1], replies[count+2]
        assert(#requests==count+1 and request[1]==key and request[2]==raw)
        assert(#replies==count+2 and reply[1]==who and reply[2]==ok and reply[3]==expected)
    end
    check(caller, "ph_hide_time", nil, true, "Current or queued")
    check(console, "ph_round_time", "", true, "Current or queued")
    check(caller, "ph_hide_time", "18", true, "Current or queued")
    check(caller, rules.fields[1].convar, "0", true, "Disabled")
    check(caller, "ph_hide_time", "18 extra", false, "Invalid")
    check(caller, "ph_hide_time", "18; other", false, "Invalid")
    check(caller, "sv_gravity", "400", false, "Invalid")
end

exercise(true)
exercise(false)
print("PASS optional ULX registration, XGUI choices, permission, setting validation and private replies")
