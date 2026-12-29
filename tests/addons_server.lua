-- Phase 6.8. Disposable, empty loopback server only. See docs/phase6.md.
if not SERVER or not game.IsDedicated() then return end
local marker = "prop_hunt_addons_test.txt"
local mode = file.Read(marker, "DATA")
local profiles = {
    base = {},
    dev = {dev=true},
    ulib = {lib=true},
    ulx = {lib=true, ulx=true},
    owner = {lib=true, ulx=true, owner=true},
    content = {fixture=true, sounds=true},
    pack = {fixture=true, sounds=true, pack=true},
    full = {lib=true, ulx=true, dev=true, sounds=true}
}
local expected = profiles[mode]
if not expected then return end

local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and game.GetMap() == "gm_construct"
        and GetHostName() == "PH-Addons-Test" and GetConVar("ip"):GetString() == "127.0.0.1"
        and GetConVar("hostport"):GetInt() == 27190 and GetConVar("sv_lan"):GetBool()
        and #player.GetHumans() == 0 and file.Read(marker, "DATA") == mode
end

local function later(delay, fn)
    timer.Simple(delay, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PH68] FAIL " .. mode .. " " .. tostring(err)) end
    end)
end

local passed = 0
local function check(ok, label)
    assert(ok, label)
    passed = passed + 1
    print("[PH68] PASS " .. mode .. " " .. label)
end

local function settings(gm)
    local cfg = gm.PHConfig
    local rules = include("prop_hunt/settings.lua")
    local commands = concommand.GetTable()
    for _, field in ipairs(rules.convars) do
        assert(GetConVar(field.convar):GetInt() == cfg.values[field.key], field.convar)
    end
    check(#rules.convars == 29 and commands.ph_config_show and commands.ph_tauntmenu,
        "native settings and commands")
    check((ULib ~= nil) == (expected.lib == true) and (ulx ~= nil) == (expected.ulx == true),
        "expected admin modules")
    if expected.ulx then
        local registry = ULib.cmds.translatedCmds
        local names = registry["ulx phcvar"].args[2].completes
        for i, field in ipairs(rules.convars) do assert(names[i] == field.convar, field.convar) end
        check(#names == #rules.convars and registry["ulx tauntmenu"] and not ulx.uteamEnabled(),
            "both ULX commands, all settings and gamemode team control")
        if expected.owner then
            check(registry["ulx tauntmenu"].category == "PH68" and not ulx.tauntmenu,
                "existing ULX command retained")
        end
    end

    -- Both settings menus send the original nine fields. A partial edit
    -- must leave a feature switched off by the console untouched.
    GetConVar("ph_rtd_enabled"):SetString("0")
    local draft = {}
    for _, field in ipairs(rules.fields) do draft[field.key] = cfg.values[field.key] end
    draft.hide = 3
    local edit = cfg.apply
    if expected.dev then
        check(PHDevMenu and PHDevMenu.original() and PHDevMenu.stateFieldCount == #rules.fields
            and commands.phdev and util.NetworkStringToID("PHDev.Open4") > 0, "LAN developer menu loaded")
        edit = PHDevMenu.apply
    else
        check(not PHDevMenu and not commands.phdev and util.NetworkStringToID("PHDev.Open4") == 0,
            "developer menu absent")
    end
    local version = cfg.version
    check(edit(draft, version) and not edit(draft, version) and cfg.version == version+1
        and cfg.values.hide == 3 and not gm:FeatureEnabled("dice"), "partial edit and stale request")
end

local function content(gm)
    local models = {}
    for _, entry in ipairs(gm:GetHunterModels()) do models[entry.key] = entry.path end
    local sprays = gm.PHSprays
    local sounds = table.Count(gm.PHTauntFiles)
    local lastStock = sprays.Catalog[sprays.StockCount]
    check(models.combine and not models.ph68_can and lastStock and not lastStock.custom, "stock models and sprays")
    if expected.fixture then
        local extra = sprays.Catalog[sprays.StockCount + 1]
        check(models.ph68_combine == models.combine and player_manager.AllValidModels().ph68_can
            and extra and extra.key == "custom/ph68.vmt",
            "mounted model accepted, non-player rig filtered and spray listed")
    else
        check(not models.ph68_combine and #sprays.Catalog == sprays.StockCount, "no extra content")
    end
    local starter = 0
    for name in pairs(gm.PHTauntFiles) do
        if name:find(" | ", 1, true) then starter = starter + 1 end
    end
    check(starter == 32 and (sounds > starter) == (expected.sounds == true),
        starter .. " starter taunts and " .. (sounds-starter) .. " custom")
    if expected.pack then
        check(sounds == 33 and gm.PHTauntFiles["qa/click.wav"] and not gm.PHTauntFiles["qa/skip.wav"],
            "only the selected custom clip is offered")
        check(#gm.PHShop.ordered == 159 and gm.PHShop.badges[100].name == "Scout",
            "five server cosmetics alongside the starter shop")
        local dice = gm.PHDice
        check(#dice.effects == 42 and #dice.choices(TEAM_HUNTERS, 5) == 30
            and #dice.choices(TEAM_PROPS, 5) == 30, "custom rolls respect both role pools")
    end
    return sounds
end

local function admin(caller, target)
    local function open()
        local cmd, name, args = ULib.cmds.getCommandTableAndArgv("ulx", {"tauntmenu", target:Nick()}, true)
        assert(name == "ulx tauntmenu", "missing ULX route")
        ULib.cmds.execute(cmd, caller, name, args)
    end
    open()
    check(not target.PHTauntOffer and not ULib.ucl.query(caller, "ulx tauntmenu"), "ordinary caller denied")
    caller:SetUserGroup(ULib.ACCESS_ADMIN, true)
    open()
    caller:SetUserGroup(ULib.ACCESS_ALL, true)
    check(target.PHTauntOffer and not caller.PHTauntOffer and not ULib.ucl.query(caller, "ulx tauntmenu"),
        "admin opens target menu and loses access on demotion")
end

local function start()
    assert(#player.GetAll() == 0, "start with no players")
    local gm = GAMEMODE
    settings(gm)
    local sounds = content(gm)
    for i=1,2 do assert(IsValid(player.CreateNextBot("AddonTest" .. i)), "two free slots required") end
    local deadline = CurTime() + 20
    local function poll()
        assert(CurTime() < deadline, "round start or Hunter release timeout")
        local hunter, prop = team.GetPlayers(TEAM_HUNTERS)[1], team.GetPlayers(TEAM_PROPS)[1]
        if not gm:InRound() or not IsValid(hunter) or not IsValid(prop) or hunter.PHHunterHiding then
            return later(0.2, poll)
        end
        check(hunter:IsBot() and prop:IsBot() and hunter:Alive() and not hunter:IsFrozen()
            and hunter:HasWeapon("weapon_smg1") and gm:HasLiveDisguise(prop), "both roles playable after release")
        if expected.dev then check(not PHDevMenu.allowed(prop), "bot denied developer access") end
        if expected.ulx and not expected.owner then admin(hunter, prop) else gm:OpenTauntMenu(prop) end
        check(hook.Run("PlayerSay", hunter, "!tauntmenu", false) == "", "public chat shortcut")
        for _, pl in ipairs({hunter, prop}) do
            local offer = pl.PHTauntOffer
            check(offer and offer.team == pl:Team() and #offer.catalog == sounds,
                team.GetName(pl:Team()) .. " taunt list")
        end
        check(gm:PrepareSelector(prop) and not gm:PrepareSelector(hunter), "Prop-only selector")
        print("[PH68] DONE " .. mode .. " " .. passed .. " checks")
    end
    later(0.2, poll)
end

hook.Add("InitPostEntity", "PH68Addons", function() later(3, start) end)
