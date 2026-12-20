-- Disposable loopback server only. Start on gm_construct with these DATA files.
-- prop_hunt_map_test.txt              phase-5-3-qa
-- prop_hunt/settings.json             {"penalty":8,"duration":240}
-- prop_hunt/maps/gm_construct.json    {"penalty":13,"hide":15}
-- For another run, restore the seeds and remove prop_hunt_map_stage.json.
if not SERVER or not game.IsDedicated() then return end

local shared = "prop_hunt/settings.json"
local profile = "prop_hunt/maps/gm_construct.json"
local stage = "prop_hunt_map_stage.json"

local function isolated()
    -- Steam can report a public address for game.GetIPAddress() even on loopback.
    return engine.ActiveGamemode() == "prop_hunt" and GetHostName() == "PH-MapConfig-Test"
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27184
        and GetConVar("sv_lan"):GetBool()
        and #player.GetHumans() == 0 and file.Read("prop_hunt_map_test.txt", "DATA") == "phase-5-3-qa"
end

local function check(ok, label)
    assert(ok, label)
    print("[PH53] PASS " .. label)
end

local function snapshots(cfg, penalty, hide, health)
    local function matches(values)
        return values.penalty == penalty and values.duration == 240
            and values.hide == hide and values.hunterHealth == health
    end
    check(matches(cfg.initial) and matches(cfg.values) and matches(cfg.active),
        game.GetMap() .. " initial, queued and active settings")
    check(matches(util.JSONToTable(GetGlobalString("PHConfig.Active4")))
        and HUNTER_FIRE_PENALTY == penalty and HUNTER_BLINDLOCK_TIME == hide
        and HUNTER_START_HEALTH == health and GAMEMODE.RoundLength == 240,
        game.GetMap() .. " replicated settings and gameplay values")
end

local function change(map, original)
    assert(isolated(), "test server changed")
    local state = util.TableToJSON({map = map, original = original})
    file.Write(stage, state)
    assert(file.Read(stage, "DATA") == state, "could not record next stage")
    RunConsoleCommand("changelevel", map)
end

local function run()
    local cfg = GAMEMODE.PHConfig
    local original = assert(file.Read(shared, "DATA"), "missing shared seed")
    if file.Exists(stage, "DATA") then
        local state = util.JSONToTable(file.Read(stage, "DATA"))
        assert(game.GetMap() == state.map, "unexpected level transition")
        check(original == state.original, "shared profile unchanged across changelevel")
        if state.map == "gm_flatgrass" then
            snapshots(cfg, 8, 30, 100)
            check(not file.Exists("prop_hunt/maps/gm_flatgrass.json", "DATA"), "no override created on second map")
            change("gm_construct", original)
        else
            assert(state.map == "gm_construct", "unexpected final level")
            snapshots(cfg, 8, 19, 140)
            print("[PH53] DONE")
        end
        return
    end

    assert(game.GetMap() == "gm_construct", "start on gm_construct")
    snapshots(cfg, 13, 15, 100)
    local draft = table.Copy(cfg.values)
    draft.penalty, draft.hide, draft.hunterHealth = 8, 19, 140
    assert(cfg.apply(draft, cfg.version))
    check(cfg.active.penalty == 8 and cfg.active.hide == 15 and cfg.active.hunterHealth == 100
        and cfg.values.hide == 19 and cfg.values.hunterHealth == 140, "live penalty and queued timing and health")
    assert(cfg.saveMap(cfg.version))
    local saved = util.JSONToTable(file.Read(profile, "DATA"))
    check(table.Count(saved) == 2 and saved.hide == 19 and saved.hunterHealth == 140,
        "map save contains only differences from shared settings")
    check(file.Read(shared, "DATA") == original, "map save left shared profile untouched")
    draft.penalty, draft.hide = 32, 45
    assert(cfg.apply(draft, cfg.version))
    check(cfg.active.penalty == 32 and cfg.values.hide == 45, "temporary edit before changelevel")
    change("gm_flatgrass", original)
end

hook.Add("InitPostEntity", "PH53Test", function()
    timer.Simple(1, function()
        if not isolated() then return end
        local ok, err = pcall(run)
        if not ok then print("[PH53] FAIL " .. tostring(err)) end
    end)
end)
