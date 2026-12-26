-- Disposable loopback dedicated server, sv_hibernate_think 1, four free slots.
-- Start empty on gm_construct with DATA prop_hunt_maps_test.txt exactly "run".
-- For a fresh rerun remove DATA prop_hunt/maps/gm_construct.json and
-- prop_hunt_maps_stage.json from the disposable copy before startup.
if not SERVER or not game.IsDedicated() then return end

local maps = {"gm_construct", "ph_gonko", "ph_gonkoback", "gm_flatgrass"}
local stage = "prop_hunt_maps_stage.json"
local profile = "prop_hunt/maps/gm_construct.json"
local map = game.GetMap()
local index, failures = 1, 0
local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and GetHostName() == "PH-Maps-Test"
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27189
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 0
        and file.Read("prop_hunt_maps_test.txt", "DATA") == "run"
end

local function check(ok, label)
    if not ok then failures = failures + 1 end
    print("[PH66] " .. (ok and "PASS " or "FAIL ") .. map .. " " .. label)
end

local function advance()
    if not isolated() then return end
    local nextMap = maps[index+1]
    if not nextMap then
        print("[PH66] DONE 4 maps, " .. failures .. " failures")
        return
    end
    local data = util.TableToJSON({index=index+1, failures=failures})
    file.Write(stage, data)
    if file.Read(stage, "DATA") ~= data then return check(false, "cannot save next stage") end
    print("[PH66] changelevel " .. nextMap)
    RunConsoleCommand("changelevel", nextMap)
end

local function later(delay, fn)
    timer.Simple(delay, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then
            check(false, tostring(err))
            advance()
        end
    end)
end

local function clear(pl)
    local pos = pl:GetPos()
    local low, high = pl:GetHull()
    -- Only world brushes count. Other bots can move across a start.
    local tr = util.TraceHull({start=pos, endpos=pos, mins=low, maxs=high, mask=MASK_PLAYERSOLID_BRUSHONLY})
    return util.IsInWorld(pos) and not tr.StartSolid and not tr.AllSolid
end

local function menus(gm, prop, hunter)
    for _, pl in ipairs({prop, hunter}) do
        gm:OpenTauntMenu(pl)
        local offer = pl.PHTauntOffer
        check(offer and offer.team == pl:Team() and offer.round == gm.PHRoundGeneration
            and #offer.catalog > 0, team.GetName(pl:Team()) .. " taunt choices")
    end
    local payload, reason = gm:PrepareSelector(prop)
    assert(payload, reason)
    local items = util.JSONToTable(util.Decompress(payload))
    check(#items > 0 and not gm:PrepareSelector(hunter), "selector offers " .. #items .. " items to Props only")
    for _, item in ipairs(items) do
        -- The pop can is below the selector's volume limit. A watermelon
        -- exercises resizing without bypassing the public selection rules.
        if item.model == "models/props_junk/watermelon01.mdl" then
            local ok, message = gm:ChooseSelectorProp(prop, item.id)
            local _, high = prop:GetHull()
            check(ok and prop.ph_prop:GetModel() == item.model and high.z < 72 and clear(prop),
                "small disguise and resized hull (" .. tostring(message) .. ")")
            return
        end
    end
    check(false, "missing watermelon in selector")
end

local function start()
    local gm = GAMEMODE
    local pool = gm.PHMapPool or {}
    check(#pool == 2 and pool[1] == maps[2] and pool[2] == maps[3]
        and GetGlobalBool("PH_MapVoteAvailable"), "only the two ph_ maps in rotation")
    check(not gm:InRound() and not gm:CanStartRound() and timer.Exists("Fretta.NextRound"),
        "empty server waiting for players")

    local cfg = gm.PHConfig
    local draft = table.Copy(cfg.values)
    if index == 1 then
        draft.shop = 0
        assert(cfg.apply(draft, cfg.version))
        assert(cfg.saveMap(cfg.version))
    end
    local saved = util.JSONToTable(file.Read(profile, "DATA") or "{}")
    check(saved.shop == 0 and table.Count(saved) == 1 and gm:FeatureEnabled("shop") == (index ~= 1)
        and GetConVar("ph_shop_enabled"):GetBool() == (index ~= 1), "shop override isolated to gm_construct")
    draft.hide, draft.pause = 3, 3
    assert(cfg.apply(draft, cfg.version))
    -- Keep idle NextBots standing for the same selector check on each map.
    hook.Add("StartCommand", "PH66Standing", function(pl, cmd)
        if pl:IsBot() then cmd:ClearButtons() cmd:ClearMovement() end
    end)
    for i=1,4 do assert(IsValid(player.CreateNextBot("MapTest" .. i)), "cannot create four bots") end

    local deadline, spawned = CurTime()+16, false
    local function poll()
        assert(CurTime() < deadline, spawned and "Hunter release timeout" or "round start timeout")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") then return later(0.1, poll) end
        local hunters, props = team.GetPlayers(TEAM_HUNTERS), team.GetPlayers(TEAM_PROPS)
        if not spawned then
            assert(#hunters == 2 and #props == 2, "unbalanced teams")
            check(cfg.active.hide == 3 and cfg.active.pause == 3, "two bots per team and short round settings")
            for _, pl in player.Iterator() do
                local low, high = pl:GetHull()
                local hunter = pl:Team() == TEAM_HUNTERS
                local ready = hunter and pl.PHHunterHiding and pl:IsFrozen() or gm:HasLiveDisguise(pl)
                check(pl:IsBot() and pl:Alive() and ready and low == Vector(-16,-16,0)
                    and high == Vector(16,16,72) and clear(pl), pl:Nick() .. " role and standing spawn hull")
            end
            spawned = true
        end
        for _, hunter in ipairs(hunters) do
            if hunter.PHHunterHiding then return later(0.1, poll) end
        end
        for _, hunter in ipairs(hunters) do
            check(hunter:Alive() and not hunter:IsFrozen() and clear(hunter)
                and hunter:HasWeapon("weapon_smg1"), hunter:Nick() .. " released with clear hull and SMG")
        end
        menus(gm, props[1], hunters[1])
        advance()
    end
    later(0.1, poll)
end

hook.Add("InitPostEntity", "PH66Maps", function()
    timer.Simple(3.4, function()
        if not isolated() then return end
        local state = util.JSONToTable(file.Read(stage, "DATA") or "{}")
        if state and state.index then index, failures = state.index, state.failures end
        if not state or maps[index] ~= map or #player.GetAll() ~= 0
            or (index == 1 and file.Exists(profile, "DATA")) then
            print("[PH66] FAIL unexpected stage or dirty test server on " .. map)
            return
        end
        later(0, start)
    end)
end)
