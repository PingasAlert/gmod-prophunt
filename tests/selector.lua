-- Empty, disposable gm_flatgrass server only. See docs/disguises.md.
if not SERVER or not game.IsDedicated() then return end

local function check(ok, label)
    print("[PH2] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function inspect(gm, pl, hunter)
    local function menu()
        local payload, reason = gm:PrepareSelector(pl)
        assert(payload, reason)
        local items = util.JSONToTable(util.Decompress(payload))
        local models = {}
        for _, item in ipairs(items) do
            assert(item.name and item.health and item.id and item.model and not models[item.model] and not item.source)
            models[item.model] = item.id
        end
        return models, #items, #payload
    end
    local barrel = "models/props_c17/oildrum001.mdl"
    local couch = "models/props_c17/furniturecouch001a.mdl"
    local models, count, bytes = menu()
    print("[PH2] models", count, "bytes", bytes)
    check(count > 10 and bytes < 60000 and models[barrel] and models[couch], "catalog and wire format")
    check(not gm:PrepareSelector(hunter) and not gm:ChooseSelectorProp(hunter, models[barrel]), "Hunter rejected")
    check(not gm:ChooseSelectorProp(pl,0), "unknown ID")
    local old = models[barrel]
    models = menu()
    check(not gm:ChooseSelectorProp(pl,old), "stale ID")
    table.insert(BANNED_PROP_MODELS, barrel:upper())
    check(not gm:ChooseSelectorProp(pl, models[barrel]) and not menu()[barrel], "ban enforced on selection and reopen")
    table.remove(BANNED_PROP_MODELS)
    local prop = pl.ph_prop
    prop:TakeDamage(20,hunter,hunter)
    for i=1,5 do
        local model = i%2 == 1 and barrel or couch
        models = menu()
        local ok, msg = gm:ChooseSelectorProp(pl, models[model])
        check(ok and prop:GetModel():lower() == model and gm:SelectorUsesLeft(pl) == 5-i
            and math.abs(prop.health/prop.max_health-0.8) < 0.001, "choice " .. i .. " " .. tostring(msg))
        check(not gm:ChooseSelectorProp(pl,models[model]), "no replay")
    end
    check(not gm:ChooseSelectorProp(pl, menu()[couch]) and gm:SelectorUsesLeft(pl)==0, "sixth change blocked")
    pl:KillSilent()
    check(not gm:PrepareSelector(pl), "dead player rejected")
end

hook.Add("InitPostEntity", "PHSelectorTest", function()
    if GetHostName() ~= "PH-Selector-Test" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm = GAMEMODE
    gm.PHConfig.values.hide = 3
    gm.PHConfig.values.pause = 3
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("PropA")
        player.CreateNextBot("PropB")
    end)
    local seen = 0
    timer.Create("PHSelectorReady", 0.25, 240, function()
        if #player.GetHumans() > 0 then timer.Remove("PHSelectorReady") return end
        local round = GetGlobalInt("RoundNumber")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") or round == seen then return end
        seen = round
        timer.Simple(3.5, function()
            if #player.GetHumans() > 0 then return end
            local p, h = team.GetPlayers(TEAM_PROPS)[1], team.GetPlayers(TEAM_HUNTERS)[1]
            assert(IsValid(p) and IsValid(h) and p:IsBot() and h:IsBot() and IsValid(p.ph_prop))
            p:RemoveFlags(FL_DUCKING)
            if round == 1 then
                inspect(gm, p, h)
            else
                timer.Remove("PHSelectorReady")
                check(gm:SelectorUsesLeft(h) == 5 and gm:SelectorUsesLeft(p) == 5, "new round restores uses")
                print("[PH2] DONE")
            end
        end)
    end)
end)
