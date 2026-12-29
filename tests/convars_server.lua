-- Disposable loopback server only. See README, "Server ConVars and ULX".
-- Start on gm_construct with the two test profiles. Ends on gm_flatgrass.
if not SERVER or not game.IsDedicated() then return end

local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and GetHostName() == "PH-ConVars-Test"
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27189
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 0
end

local function check(ok, label)
    assert(ok, label)
    print("[PH511] PASS " .. label)
end

local function later(fn)
    timer.Simple(1, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PH511] FAIL " .. tostring(err)) end
    end)
end

local function mirrored(cfg)
    local rules = include("prop_hunt/settings.lua")
    for _, field in ipairs(rules.convars) do
        local var = assert(GetConVar(field.convar), field.convar)
        assert(var:GetString() == tostring(cfg.values[field.key]), field.convar .. " out of sync")
    end
    for _, field in ipairs(rules.gpoints) do
        assert(GetGlobalInt(field.convar, -1) == cfg.active[field.key], field.convar .. " HUD out of sync")
    end
    check(#rules.convars == 25, "all server ConVars and active GPoints rates match the configuration")
end

local function command(ply, ...)
    local cmd, name, args = ULib.cmds.getCommandTableAndArgv("ulx", {"phcvar", ...}, true)
    assert(name == "ulx phcvar", "missing routed command")
    ULib.cmds.execute(cmd, ply, name, args)
end

local function permissions(cfg, bot)
    assert(IsValid(bot) and bot:IsBot() and ULib.ucl.authed[bot:UniqueID()], "no test bot")
    local version = cfg.version
    command(bot, "ph_hunter_penalty", "30")
    command(bot, "ph_gpoints_win", "42")
    check(not ULib.ucl.query(bot, "ulx phcvar") and cfg.version == version,
        "ordinary player cannot change a setting")
    -- Only the isolated NextBot changes group. No user record is written.
    bot:SetUserGroup(ULib.ACCESS_SUPERADMIN, true)
    command(bot, "ph_hunter_penalty", "19")
    bot:SetUserGroup(ULib.ACCESS_ALL, true)
    check(cfg.version == version+1 and HUNTER_FIRE_PENALTY == 19,
        "superadmin edit takes effect once")
    command(bot, "ph_hunter_penalty", "25")
    check(cfg.version == version+1, "permission checked again after group change")
    command(NULL, "ph_hunter_health")
    command(NULL, "ph_hide_time", "35", "extra")
    command(NULL, "ph_taunt_delay", "0")
    local gravity = GetConVar("sv_gravity"):GetString()
    command(NULL, "sv_gravity", "700")
    check(cfg.version == version+1 and gravity == GetConVar("sv_gravity"):GetString(),
        "queries, trailing words, bad ranges and unrelated ConVars cannot edit settings")
    bot:SetUserGroup(ULib.ACCESS_SUPERADMIN, true)
    command(bot, "ph_gpoints_kill", "3")
    command(bot, "ph_gpoints_death", "2")
    command(bot, "ph_gpoints_win", "8")
    command(bot, "ph_gpoints_loss", "4")
    bot:SetUserGroup(ULib.ACCESS_ALL, true)
    check(cfg.version == version+5 and cfg.values.pointsKill == 3 and cfg.values.pointsDeath == 2
        and cfg.values.pointsWin == 8 and cfg.values.pointsLoss == 4
        and cfg.active.pointsKill == 1 and cfg.active.pointsDeath == 1
        and cfg.active.pointsWin == 5 and cfg.active.pointsLoss == 5,
        "superadmin can queue all four GPoints rates through ULX")
end

local function run()
    local mode = file.Read("prop_hunt_convar_test.txt", "DATA")
    if mode ~= "with-ulx" and mode ~= "standalone" then return end
    local withULX = mode == "with-ulx"
    if withULX then
        check(ULib and ulx and ULib.cmds.translatedCmds["ulx phcvar"], "ULX command registered")
    else
        check(not ULib and not ulx, "no ULX or ULib installed")
    end
    local cfg = GAMEMODE.PHConfig
    mirrored(cfg)
    if game.GetMap() == "gm_flatgrass" then
        check(cfg.active.penalty == 8 and cfg.active.duration == 150 and cfg.active.hide == 15
            and cfg.active.hunterHealth == 100, "map change restores inherited settings")
        print("[PH511] DONE " .. mode)
        return
    end
    assert(game.GetMap() == "gm_construct", "start on gm_construct")
    check(cfg.active.penalty == 13 and cfg.active.duration == 90 and cfg.active.hide == 20,
        "map profile wins at startup")
    local bot = withULX and player.CreateNextBot("Config Test")
    local version = cfg.version
    RunConsoleCommand("ph_hunter_penalty", "12")
    RunConsoleCommand("ph_hide_time", "86")
    RunConsoleCommand("ph_hunter_grenades", "1.5")
    RunConsoleCommand("ph_auto_taunt_delay", "0")
    RunConsoleCommand("ph_gpoints_loss", "0")
    RunConsoleCommand("ph_gpoints_death", "-1")
    if withULX then
        RunConsoleCommand("ulx", "phcvar", "ph_hunter_health", "155")
        RunConsoleCommand("ulx", "phcvar", "ph_gpoints_win", "15")
    else
        RunConsoleCommand("ph_hunter_health", "155")
        RunConsoleCommand("ph_gpoints_win", "15")
    end
    later(function()
        check(cfg.version == version+5 and HUNTER_FIRE_PENALTY == 12 and AUTO_TAUNT_DELAY == 0,
            "live settings apply once and allow zero")
        check(cfg.values.hide == 20 and cfg.values.hunterGrenades == 1 and cfg.values.pointsDeath == 1,
            "invalid timing, fractional input and negative rate rolled back")
        check(cfg.values.hunterHealth == 155 and HUNTER_START_HEALTH == 100
            and cfg.values.pointsWin == 15 and cfg.values.pointsLoss == 0
            and cfg.active.pointsWin == 5 and cfg.active.pointsLoss == 5
            and util.JSONToTable(GetGlobalString("PHConfig.Active4")).hunterHealth == 100,
            "queued loadout leaves the current round unchanged")
        mirrored(cfg)
        if withULX then permissions(cfg, bot) end
        local draft = table.Copy(cfg.values)
        draft.duration, draft.hide, draft.taunt = 60, 25, 5
        check(not cfg.apply(draft, version) and cfg.apply(draft, cfg.version), "stale menu draft rejected")
        mirrored(cfg)
        cfg.startRound(GAMEMODE)
        check(HUNTER_START_HEALTH == 155 and ROUND_TIME == 60 and HUNTER_BLINDLOCK_TIME == 25
            and TAUNT_DELAY == 5 and GetGlobalInt("ph_gpoints_win") == (withULX and 8 or 15)
            and GetGlobalInt("ph_gpoints_loss", -1) == (withULX and 4 or 0)
            and GetGlobalInt("ph_gpoints_kill") == (withULX and 3 or 1)
            and GetGlobalInt("ph_gpoints_death") == (withULX and 2 or 1),
            "round boundary activates reviewed settings")
        assert(isolated())
        RunConsoleCommand("changelevel", "gm_flatgrass")
    end)
end

hook.Add("InitPostEntity", "PH511Test", function() later(run) end)
