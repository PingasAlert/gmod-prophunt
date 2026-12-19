-- Empty disposable LAN server with default settings. Never save the test profile.
if not SERVER or not game.IsDedicated() then return end

local rounds = {
    {hp=100, grenades=1},
    {hp=1,   grenades=0},
    {hp=200, grenades=3},
    {hp=60,  grenades=2}
}

local function check(ok, label)
    print("[PH36] " .. (ok and "PASS " or "FAIL ") .. label)
end

local function matches(values, expected)
    return values.hunterHealth == expected.hp and values.hunterGrenades == expected.grenades
end

local function active(cfg, expected)
    local published = util.JSONToTable(GetGlobalString("PHConfig.Active3"))
    return matches(cfg.active, expected) and matches(published, expected)
        and HUNTER_START_HEALTH == expected.hp and HUNTER_SMG_GRENADES == expected.grenades
end

local function inspect(cfg, round, previous)
    local h, p = team.GetPlayers(TEAM_HUNTERS)[1], team.GetPlayers(TEAM_PROPS)[1]
    assert(IsValid(h) and IsValid(p) and h:IsBot() and p:IsBot() and h:Alive() and p:Alive())
    assert(IsValid(p.ph_prop) and not h.PHHunterHiding and not h:IsFrozen())
    local current, queued = rounds[round], rounds[round+1] or rounds[1]
    print("[PH36] Round " .. round)
    if previous then check(p == previous, "previous Hunter now plays Prop") end
    check(active(cfg, current), "active settings, globals and replicated values agree")
    check(h:Health() == current.hp and h:GetMaxHealth() == current.hp, "Hunter health and maximum " .. current.hp)
    check(h:HasWeapon("weapon_smg1") and h:GetAmmoCount("SMG1_Grenade") == current.grenades
        and #ents.FindByClass("item_ar2_grenade") == 0, "Hunter grenade count " .. current.grenades)
    check(p:Health() == 100 and p:GetMaxHealth() == 100 and p.ph_prop.health == 100
        and p.ph_prop.max_health == 100 and p:GetAmmoCount("SMG1_Grenade") == 0, "Prop starts at 100 HP without grenades")

    -- Give Apply a wounded Hunter with spent ammo. Neither value should refill.
    local wounded = math.max(1, current.hp - 5)
    h:SetHealth(wounded)
    h:SetAmmo(0, "SMG1_Grenade")
    local draft = table.Copy(cfg.values)
    draft.hunterHealth, draft.hunterGrenades = queued.hp, queued.grenades
    assert(cfg.apply(draft, cfg.version))
    check(matches(cfg.values, queued) and active(cfg, current), "Apply queues both values until the next round")
    check(h:Health() == wounded and h:GetMaxHealth() == current.hp and h:GetAmmoCount("SMG1_Grenade") == 0,
        "no mid-round change to health or ammunition")

    h:Spawn()
    check(h:Alive() and not h.PHHunterHiding and h:Health() == current.hp and h:GetMaxHealth() == current.hp
        and h:GetAmmoCount("SMG1_Grenade") == current.grenades, "respawn uses the active loadout")

    -- At the one-HP minimum, confirm a reward never cuts existing bonus health.
    local over = current.hp == 1
    h:SetHealth(over and 11 or wounded)
    p.ph_prop:TakeDamage(500, h, h)
    check(not p:Alive() and h:Health() == (over and 11 or current.hp),
        over and "elimination preserves overhealth" or "healing stops at the active Hunter maximum")
    return h
end

hook.Add("InitPostEntity", "PH36Test", function()
    if GetHostName() ~= "PH-Balance-Test" or game.GetMap() ~= "gm_flatgrass" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    local gm, cfg = GAMEMODE, GAMEMODE.PHConfig
    local draft = table.Copy(cfg.values)
    draft.hide, draft.pause, draft.reward = 3, 3, 17
    assert(cfg.apply(draft, cfg.version))
    timer.Simple(1, function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("BalanceA")
        player.CreateNextBot("BalanceB")
    end)
    local seen, previous = 0
    timer.Create("PH36Ready", 0.1, 400, function()
        if #player.GetHumans() > 0 then timer.Remove("PH36Ready") return end
        local round = GetGlobalInt("RoundNumber")
        if not gm:InRound() or not timer.Exists("RoundEndTimer") or seen == round then return end
        if CurTime() - GetGlobalFloat("RoundStartTime") < 3.3 then return end
        assert(round == seen + 1)
        seen = round
        previous = inspect(cfg, round, previous)
        if round == #rounds then
            timer.Remove("PH36Ready")
            print("[PH36] DONE")
        end
    end)
end)
