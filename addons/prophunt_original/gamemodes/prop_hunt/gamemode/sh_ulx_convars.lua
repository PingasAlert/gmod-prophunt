-- XGUI reads command metadata on the client. ULib checks the command's
-- permission and dispatches the request on the server.
local command = "ulx phcvar"
local help = "Leave blank to read a setting or enter a whole number. Feature switches use 0 for off and 1 for on."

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
    if not args.translatedCmds then return end

    local names = {}
    for i, field in ipairs(include("prop_hunt/settings.lua").convars) do
        names[i] = field.convar
    end
    -- A Lua refresh can leave the old list in ULib. Preserve permissions
    -- and the inserted calling-player argument when updating it in place.
    local existing = args.translatedCmds[command]
    if existing then
        local option = existing.args and existing.args[2]
        if existing.category == "Prop Hunt" and option and option.type == args.StringArg then
            option.completes = names
            existing:help(help)
        end
        return
    end
    local cmd = ulx.command("Prop Hunt", command, run)
    cmd:addParam{type=args.StringArg, hint="ConVar", completes=names, args.restrictToCompletes}
    -- XGUI uses the hint as actual input text. Start blank for queries.
    -- Keep the whole line so the validator catches trailing arguments.
    cmd:addParam{type=args.StringArg, hint=SERVER and "value" or "", args.optional, args.takeRestOfLine}
    cmd:defaultAccess(ULib.ACCESS_SUPERADMIN)
    cmd:help(help)
end

hook.Add("Initialize", "PH_ULXConVars", register)
hook.Add("ULXLoaded", "PH_ULXConVars", register)
register()
