-- Disposable dedicated server only. Restore both seeds before each run.
-- DATA prop_hunt_feature_test.txt        with-ulx or standalone (no newline)
-- DATA prop_hunt/settings.json           {"penalty":8,"sprays":0}
-- DATA prop_hunt/maps/gm_construct.json  {"sprays":1,"swap":0}
-- Start on gm_construct with sv_hibernate_think 1, mp_flashlight 1 and room for two bots.
if not SERVER or not game.IsDedicated() then return end

local mode = file.Read("prop_hunt_feature_test.txt", "DATA")
if mode ~= "with-ulx" and mode ~= "standalone" then return end
local withULX = mode == "with-ulx"
local profile = "prop_hunt/maps/gm_construct.json"
local features = include("prop_hunt/settings.lua").features

local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and GetHostName() == "PH-Features-Test"
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27189
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 0
end

local function check(ok, label)
    assert(ok, label)
    print("[PH512] PASS " .. label)
end

local function later(fn)
    timer.Simple(1, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PH512] FAIL " .. tostring(err)) end
    end)
end

local function verify(cfg)
    local raw = GetGlobalString("PHConfig.Features")
    assert(#raw <= 199, "feature snapshot exceeds the engine limit")
    local active = assert(util.JSONToTable(raw), "invalid feature snapshot")
    local legacy = util.JSONToTable(GetGlobalString("PHConfig.Active4"))
    for _, field in ipairs(features) do
        local key = field.key
        local value = cfg.values[key]
        assert(GetConVar(field.convar):GetString() == tostring(value), field.convar)
        assert((value == 1) == GAMEMODE:FeatureEnabled(key) and cfg.active[key] == value, key)
        assert(active[key] == value and legacy[key] == nil, "snapshot mismatch for " .. key)
    end
    check(#features == 16 and active.penalty == nil and legacy.penalty == 8,
        "all switches, active gameplay and both client snapshots agree")
end

local function command(ply, ...)
    local cmd, name, args = ULib.cmds.getCommandTableAndArgv("ulx", {"phcvar", ...}, true)
    assert(name == "ulx phcvar", "missing ULX command")
    ULib.cmds.execute(cmd, ply, name, args)
end

local function live(cfg, hunter, prop)
    local version = cfg.version
    if withULX then
        assert(ULib.ucl.authed[hunter:UniqueID()], "test bot not authenticated")
        command(hunter, "ph_auto_swap_enabled", "1")
        check(cfg.version == version, "ordinary user denied")
        hunter:SetUserGroup(ULib.ACCESS_SUPERADMIN, true)
        command(hunter, "ph_auto_swap_enabled", "1")
        hunter:SetUserGroup(ULib.ACCESS_ALL, true)
        command(hunter, "ph_auto_swap_enabled", "0")
        command(NULL, "ph_auto_swap_enabled")
        command(NULL, "ph_auto_swap_enabled", "0", "extra")
        check(cfg.version == version+1 and cfg.values.swap == 1, "superadmin edit, access removal and query")
    else
        GetConVar("ph_auto_swap_enabled"):SetString("1")
    end

    hunter:Flashlight(true)
    prop:Flashlight(true)
    check(hunter:FlashlightIsOn() and prop:FlashlightIsOn(), "both roles lit after release")
    prop.PHStuck, prop.PHSelectorOffer, prop.PHTauntOffer = {requested=true}, {}, {}
    for _, field in ipairs(features) do
        if withULX then command(NULL, field.convar, "0")
        else GetConVar(field.convar):SetString("0") end
        assert(not GAMEMODE:FeatureEnabled(field.key), field.convar)
    end
    check(cfg.version == version+1+#features, "each change applies exactly once")
    verify(cfg)
    check(not prop.PHStuck and not GAMEMODE:CheckUnstuck(prop, true), "pending and manual recovery stopped")
    check(not prop.PHSelectorOffer and not prop.PHTauntOffer and not GAMEMODE:CanUseSelector(prop),
        "old offers invalidated and selector blocked")
    check(not hunter:FlashlightIsOn() and prop:FlashlightIsOn()
        and not GAMEMODE:PlayerSwitchFlashlight(hunter, true), "only Hunter light disabled")

    for _, field in ipairs(features) do GetConVar(field.convar):SetString("1") end
    check(cfg.version == version+1+2*#features and GAMEMODE:PlayerSwitchFlashlight(hunter, true),
        "all switches restored through native ConVars")
    verify(cfg)
    local draft = table.Copy(cfg.initial)
    draft.tags, draft.deathEffects = 0, 0
    check(not cfg.apply(draft, version) and cfg.apply(draft, cfg.version), "stale edit rejected")
    assert(isolated())
    assert(cfg.saveMap(cfg.version))
    RunConsoleCommand("changelevel", "gm_flatgrass")
end

local function run()
    local cfg = GAMEMODE.PHConfig
    if withULX then check(ULib and ulx and ULib.cmds.translatedCmds["ulx phcvar"], "ULX registered")
    else check(not ULib and not ulx, "standalone installation") end
    verify(cfg)
    if game.GetMap() == "gm_flatgrass" then
        local saved = util.JSONToTable(file.Read(profile, "DATA"))
        check(saved.tags == 0 and saved.swap == 0 and saved.sprays == 1
            and saved.deathEffects == 0 and table.Count(saved) == 4,
            "only map overrides persisted")
        check(cfg.values.tags == 1 and cfg.values.swap == 1 and cfg.values.sprays == 0 and cfg.values.deathEffects == 1,
            "map change restores inherited values")
        print("[PH512] DONE " .. mode)
        return
    end
    assert(game.GetMap() == "gm_construct" and #player.GetAll() == 0, "start on empty gm_construct")
    check(cfg.values.sprays == 1 and cfg.values.swap == 0 and cfg.values.tags == 1, "map overrides loaded")
    assert(GetConVar("mp_flashlight"):GetBool(), "start the test server with +mp_flashlight 1")
    local version = cfg.version
    RunConsoleCommand("ph_free_camera_enabled", "2")
    if withULX then RunConsoleCommand("ulx", "phcvar", "ph_sprays_enabled", "0.5") end
    RunConsoleCommand("ph_hide_time", "3")
    later(function()
        check(cfg.version == version+1 and cfg.values.hide == 3, "nonbinary switch values rejected")
        verify(cfg)
        player.CreateNextBot("Feature A")
        player.CreateNextBot("Feature B")
        local deadline = CurTime()+45
        local function ready()
            local h, p = team.GetPlayers(TEAM_HUNTERS)[1], team.GetPlayers(TEAM_PROPS)[1]
            if GAMEMODE:InRound() and timer.Exists("RoundEndTimer") and IsValid(h) and IsValid(p)
                and h:IsBot() and p:IsBot() and h:Alive() and p:Alive() and not h.PHHunterHiding then
                return live(cfg, h, p)
            end
            assert(CurTime() < deadline, "timed out waiting for Hunter release")
            later(ready)
        end
        later(ready)
    end)
end

hook.Add("InitPostEntity", "PH512Test", function() later(run) end)
