-- Lua 5.4. Check the optional ULX command against the real settings list.
local root = "addons/prophunt_original/"
local source = root.."gamemodes/prop_hunt/gamemode/sh_ulx_convars.lua"
local rules = dofile(root.."lua/prop_hunt/settings.lua")
local command = "ulx phcvar"
local seen = {}
for _, field in ipairs(rules.convars) do
    assert(field.convar:match("^ph_[a-z_]+$") and not seen[field.convar])
    seen[field.convar] = field
end
assert(#rules.fields==9 and #rules.features==12 and #rules.gpoints==4 and #rules.convars==25)

local function choices(name)
    assert(#name.completes==#rules.convars)
    for i, field in ipairs(rules.convars) do assert(name.completes[i]==field.convar) end
end

local function exercise(server)
    local hooks, replies, requests = {}, {}, {}
    local caller, console = {}, {}
    local args = {translatedCmds={}, CallingPlayerArg={}, StringArg={}, optional={}, restrictToCompletes={}, takeRestOfLine={}}
    local ulib = {
        cmds=args, ACCESS_SUPERADMIN="superadmin",
        tsay=function(who, text) replies[#replies+1]={who, true, text} end,
        tsayError=function(who, text) replies[#replies+1]={who, false, text} end
    }
    local ulx = {}
    function ulx.command(category, name, callback, alias)
        assert(category=="Prop Hunt" and name==command and alias==nil)
        assert(not args.translatedCmds[name], "duplicate ULX registration")
        local cmd = {fn=callback, category=category, args={{type=args.CallingPlayerArg}}}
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
    choices(cmd.args[2])
    hooks.Initialize()
    hooks.ULXLoaded()
    loadCommand()
    assert(cmd==args.translatedCmds[command] and cmd.access=="superadmin" and #cmd.description>0)
    local player, name, value = table.unpack(cmd.args)
    assert(#cmd.args==3 and player.type==args.CallingPlayerArg)
    assert(name.type==args.StringArg and name[1]==args.restrictToCompletes)
    assert(value.type==args.StringArg and value[1]==args.optional and value[2]==args.takeRestOfLine)
    assert(value.hint==(server and "value" or ""), "XGUI submits the hint as the initial value")
    choices(name)

    -- Simulate a live refresh from 5.11 with the original nine choices
    -- and a server-specific access setting. Ignore unrelated commands.
    local function refresh(category, argType)
        local old = {}
        for i, field in ipairs(rules.fields) do old[i]=field.convar end
        local option = {type=argType, completes=old, args.restrictToCompletes}
        local previous = {category=category, access="custom", args={player, option, value}, help=cmd.help}
        args.translatedCmds[command] = previous
        loadCommand()
        assert(args.translatedCmds[command]==previous and previous.access=="custom")
        assert(previous.args[1]==player and previous.args[3]==value)
        return previous.args[2]
    end
    choices(refresh("Prop Hunt", args.StringArg))
    assert(#refresh("Other", args.StringArg).completes==9)
    assert(#refresh("Prop Hunt", {}).completes==9)
    args.translatedCmds[command] = cmd

    cmd.fn(caller, "ph_hide_time", "30")
    if not server then assert(#replies==0) return end
    assert(#replies==1 and replies[1][1]==caller and not replies[1][2])
    env.GAMEMODE.PHConfig = {convar=function(key, raw)
        requests[#requests+1]={key,raw}
        if not seen[key] or (raw and raw~="" and not raw:match("^%d+$")) then return false,"Invalid" end
        if seen[key].toggle and raw and raw~="" and raw~="1" and raw~="0" then return false,"Invalid" end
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
    for _,field in ipairs(rules.features) do
        check(caller, field.convar, nil, true, "Current or queued")
        check(caller, field.convar, "0", true, "Disabled")
        check(console, field.convar, "1", true, "Current or queued")
        check(caller, field.convar, "2", false, "Invalid")
    end
    for _,field in ipairs(rules.gpoints) do
        check(caller, field.convar, nil, true, "Current or queued")
        check(caller, field.convar, "0", true, "Disabled")
        check(console, field.convar, "1000", true, "Current or queued")
        check(caller, field.convar, "-1", false, "Invalid")
    end
end

exercise(true)
exercise(false)
print("PASS ULX registration, 25 XGUI choices, live migration, permissions, validation and private replies")
