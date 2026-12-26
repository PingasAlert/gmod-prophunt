-- XGUI reads command metadata on the client. ULib checks the command's
-- permission and dispatches the request on the server.
local command = "ulx phcvar"

local function run(caller, name, value)
    if not SERVER then return end
    local config = GAMEMODE and GAMEMODE.PHConfig
    if not config or not config.convar then
        ULib.tsayError(caller, "Prop Hunt settings are unavailable.")
        return
    end
    local ok, message = config.convar(name, value)
    if ok then ULib.tsay(caller, message) else ULib.tsayError(caller, message) end
end

local function register()
    local args = ULib and ULib.cmds
    if not ulx or not ulx.command or not args or not ULib.ACCESS_SUPERADMIN then return end
    if not args.StringArg or not args.optional or not args.restrictToCompletes or not args.takeRestOfLine then return end
    if not args.translatedCmds or args.translatedCmds[command] then return end

    local names = {}
    for i, field in ipairs(include("prop_hunt/settings.lua").fields) do
        names[i] = field.convar
    end
    local cmd = ulx.command("Prop Hunt", command, run)
    cmd:addParam{type=args.StringArg, hint="ConVar", completes=names, args.restrictToCompletes}
    -- XGUI uses the hint as actual input text. Start blank for queries.
    -- Keep the whole line so the validator catches trailing arguments.
    cmd:addParam{type=args.StringArg, hint=SERVER and "value" or "", args.optional, args.takeRestOfLine}
    cmd:defaultAccess(ULib.ACCESS_SUPERADMIN)
    cmd:help("Choose a Prop Hunt setting. Leave the value blank to read it or enter a whole number to change it for this map.")
end

hook.Add("Initialize", "PH_ULXConVars", register)
hook.Add("ULXLoaded", "PH_ULXConVars", register)
register()
