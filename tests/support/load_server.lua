-- Disposable loopback server only. Run once per bot count, see docs/phase7.md.
if not SERVER or not game.IsDedicated() or game.GetMap() ~= "gm_flatgrass" then return end
local count = tonumber(file.Read("prop_hunt_load_test.txt", "DATA") or "")
if count ~= 4 and count ~= 16 and count ~= 32 then return end

local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and GetHostName() == "PH-Load-Test"
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27192
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 0
end

local function run(fn)
    if not isolated() then return end
    local ok, err = pcall(fn)
    if not ok then
        timer.Remove("PH75")
        print("[PH75] FAIL " .. tostring(err))
    end
end

-- The same 303 rows as selector_listen.lua, rebuilt for each private offer.
local function catalog()
    local items = {}
    local drum, melon = "models/props_c17/oildrum001.mdl", "models/props_junk/watermelon01.mdl"
    local function add(name, material, hp, model)
        items[#items+1] = {name=name, material=material, health=hp, model=model, weight="1 kg", lore="Test"}
    end
    add("Map Prop: Apple", "Metal", 30, drum)
    add("Prop: APPLE", "Wood", 10, melon)
    add("Berry", "Metal", 20, drum)
    for i=300,1,-1 do
        add(("Crate %03d"):format(i), "Wood", 15,
            i == 219 and "models/props_junk/popcan01a.mdl" or i % 2 == 0 and drum or melon)
    end
    return items
end

-- Measure serialized payloads before net.Send. Bots have no client transport.
-- Restore the original functions before returning control to the next tick.
local function menus(reopen)
    local gm, players, props = GAMEMODE, player.GetAll(), team.GetPlayers(TEAM_PROPS)
    assert(#players == count and #props == count/2 and gm:InRound(), "roster changed")
    local open = assert(net.Receivers.ph_selectorrequest)
    local taunt = reopen and "PH_TauntReuse" or "PH_TauntList"
    local reuse = reopen and gm.OpenSelector ~= nil
    local selector = reuse and "PH_SelectorReuse" or "PH_SelectorOpen"
    local sent, bits = {}, {}
    local start, send, build = net.Start, net.Send, gm.BuildSelectorCatalog
    local name, header
    net.Start = function(message, ...)
        local result = start(message, ...)
        name, header = message, select(2, net.BytesWritten())
        return result
    end
    net.Send = function(pl)
        local payload = select(2, net.BytesWritten()) - header
        assert(pl:IsBot() and payload > 0, "invalid message")
        sent[name] = (sent[name] or 0) + 1
        bits[name] = (bits[name] or 0) + payload
        return send(pl)
    end
    gm.BuildSelectorCatalog = catalog
    local ok, elapsed = pcall(function()
        for _, pl in ipairs(players) do
            local token = reopen and pl.PHTauntOffer.token or nil
            gm:OpenTauntMenu(pl, token)
            assert(pl.PHTauntOffer.token ~= token, "stale taunt token")
        end
        local before = SysTime()
        for _, pl in ipairs(props) do
            if gm.OpenSelector then
                gm:OpenSelector(pl, reuse and pl.PHLastSelectorID or nil)
            else
                open(0, pl) -- Phase 7.4 supports only full requests.
            end
        end
        return (SysTime() - before) * 1000
    end)
    net.Start, net.Send, gm.BuildSelectorCatalog = start, send, build
    assert(ok, elapsed)
    assert(sent[taunt] == count and (not reopen or bits[taunt] == count * 48), "taunt messages")
    assert(sent[selector] == #props and (not reuse or bits[selector] == #props * 24), "selector messages")
    for _, pl in ipairs(props) do
        local choices = pl.PHSelectorOffer.choices
        assert(table.Count(choices) == 303 and choices[pl.PHLastSelectorID], "missing choices")
        assert(not choices[pl.PH75LastID], "reused selector ID")
        pl.PH75LastID = pl.PHLastSelectorID
    end
    print(("[PH75] %s %s sends=%d bits=%d %s sends=%d bits=%d batch=%.3f ms"):format(
        reopen and "reopen" or "first", taunt, sent[taunt], bits[taunt],
        selector, sent[selector], bits[selector], elapsed))
end

local function measure()
    -- Count class reads on a separate untimed pass. Do not instrument native NW calls.
    local meta = FindMetaTable("Player")
    local get, reads = meta.GetPlayerClassName, 0
    meta.GetPlayerClassName = function(pl)
        reads = reads + 1
        return get(pl)
    end
    local ok, err = pcall(GAMEMODE.Think, GAMEMODE)
    meta.GetPlayerClassName = get
    assert(ok, err)
    -- Use a real inherited class and undo the test callback before timing.
    local class = player_class.Get("Prop")
    local previous, calls = class.Think, 0
    class.Think = function() calls = calls + 1 end
    ok, err = pcall(GAMEMODE.Think, GAMEMODE)
    class.Think = previous
    assert(ok, err)
    local expected = player_class.HasThink and count/2 or count
    assert(calls == expected, "unexpected Prop callback count " .. calls)
    print(("[PH75] PASS %d custom calls for %d Props"):format(calls, count/2))
    local batch, samples = 0, {}
    timer.Create("PH75", 0.05, 55, function()
        run(function()
            assert(GAMEMODE:InRound() and player.GetCount() == count, "round changed")
            local before = SysTime()
            for _=1,100 do GAMEMODE:Think() end
            local us = (SysTime() - before) * 10000
            batch = batch + 1
            if batch > 5 then samples[#samples+1] = us end
            if batch ~= 55 then return end
            table.sort(samples)
            print(("[PH75] Think bots=%d classReads=%d median=%.3f us p95=%.3f us"):format(
                count, reads, samples[25], samples[48]))
            menus(false)
            timer.Simple(0.8, function()
                run(function()
                    menus(true)
                    print("[PH75] DONE")
                end)
            end)
        end)
    end)
end

hook.Add("InitPostEntity", "PH75", function()
    if not isolated() or game.MaxPlayers() < count or player.GetCount() ~= 0 then return end
    timer.Simple(1, function()
        run(function()
            assert(player.GetCount() == 0, "expected empty server")
            for i=1,count do assert(IsValid(player.CreateNextBot("Load" .. i)), "bot creation failed") end
        end)
    end)
    local deadline = CurTime() + 39
    timer.Create("PH75", 0.5, 80, function()
        run(function()
            assert(CurTime() < deadline, "timed out waiting for balanced live teams")
            if not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") then return end
            if team.NumPlayers(TEAM_HUNTERS) ~= count/2 or team.NumPlayers(TEAM_PROPS) ~= count/2 then return end
            for _, pl in player.Iterator() do
                if not pl:Alive() or pl:Team() == TEAM_PROPS and not IsValid(pl.ph_prop) then return end
            end
            timer.Remove("PH75")
            timer.Simple(0.1, function() run(measure) end)
        end)
    end)
end)
