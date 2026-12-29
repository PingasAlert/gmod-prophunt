-- Shared by the gamemode and the optional LAN menu. Order is the wire format.
local rules = {}
rules.fields = {
    { key = "penalty", convar = "ph_hunter_penalty", label = "Wrong prop penalty", unit = "HP", min = 0, max = 50, default = 5 },
    { key = "taunt", convar = "ph_taunt_delay", label = "Taunt cooldown", unit = "s", min = 1, max = 30, default = 2 },
    { key = "duration", convar = "ph_round_time", label = "Total round time", unit = "s", min = 30, max = 900, default = 300 },
    { key = "hide", convar = "ph_hide_time", label = "Hiding time", unit = "s", min = 3, max = 120, default = 30 },
    { key = "pause", convar = "ph_round_pause", label = "Between rounds", unit = "s", min = 3, max = 30, default = 8 },
    { key = "reward", convar = "ph_hunter_kill_bonus", label = "Hunter kill bonus", unit = "HP", min = 0, max = 100, default = 100 },
    { key = "hunterHealth", convar = "ph_hunter_health", label = "Hunter health", unit = "HP", min = 1, max = 200, default = 100 },
    { key = "hunterGrenades", convar = "ph_hunter_grenades", label = "SMG grenades", unit = "", min = 0, max = 3, default = 1 },
    { key = "autoTaunt", convar = "ph_auto_taunt_delay", label = "Auto-taunt interval", unit = "s", min = 0, max = 600, default = 45 }
}

-- Keep the nine-field F1 and developer-menu protocol stable. The server
-- console, ULX and map profiles also manage feature switches and GPoints.
rules.features = {
    {key="selector", convar="ph_selector_enabled", label="Prop Selector"},
    {key="shop", convar="ph_shop_enabled", label="Points Shop"},
    {key="dice", convar="ph_rtd_enabled", label="Roll the Dice"},
    {key="sprays", convar="ph_sprays_enabled", label="Moving Sprays"},
    {key="taunts", convar="ph_taunts_enabled", label="Custom Taunts"},
    {key="tags", convar="ph_chat_tags_enabled", label="Chat Tags"},
    {key="models", convar="ph_player_models_enabled", label="Player Model Selection"},
    {key="cosmetics", convar="ph_cosmetics_enabled", label="Cosmetic Effects"},
    {key="orbit", convar="ph_free_camera_enabled", label="Free Camera"},
    {key="unstuck", convar="ph_unstuck_enabled", label="Unstuck"},
    {key="swap", convar="ph_auto_swap_enabled", label="Automatic Team Swapping"},
    {key="flashlight", convar="ph_hunter_flashlight_enabled", label="Hunter Flashlight"},
    -- Keep category preferences when the shop or cosmetic effects are off.
    {key="badges", convar="ph_badges_enabled", label="Scoreboard Badges"},
    {key="trails", convar="ph_trails_enabled", label="Trails"},
    {key="deathEffects", convar="ph_death_effects_enabled", label="Death Effects"},
    {key="hats", convar="ph_hats_enabled", label="Hunter Accessories"}
}

-- Store magnitudes only. The result or event determines the sign.
rules.gpoints = {
    {key="pointsKill", convar="ph_gpoints_kill", label="Gain per kill", default=1},
    {key="pointsDeath", convar="ph_gpoints_death", label="Loss per death", default=1},
    {key="pointsWin", convar="ph_gpoints_win", label="Gain per win", default=5},
    {key="pointsLoss", convar="ph_gpoints_loss", label="Loss per defeat", default=5}
}

local defaults = {}
rules.convars = {}
for _, f in ipairs(rules.fields) do rules.convars[#rules.convars+1] = f end
for _, f in ipairs(rules.features) do
    f.min, f.max, f.default, f.unit, f.toggle = 0, 1, 1, "", true
    rules.convars[#rules.convars+1] = f
end
for _, f in ipairs(rules.gpoints) do
    f.min, f.max, f.unit, f.optional = 0, 1000, "GPoints, 0 disables", true
    rules.convars[#rules.convars+1] = f
end
for _, f in ipairs(rules.convars) do defaults[f.key] = f.default end

function rules.validate(values)
    if type(values) ~= "table" then return false, "Expected a settings object." end
    for key in pairs(values) do
        if defaults[key] == nil then return false, "Unknown setting: " .. tostring(key) end
    end
    for _, f in ipairs(rules.convars) do
        local n = values[f.key]
        if f.toggle then
            if n ~= nil and n ~= 0 and n ~= 1 then return false, f.label .. " must be 0 or 1." end
        elseif n ~= nil or not f.optional then
            if type(n) ~= "number" or n % 1 ~= 0 or n < f.min or n > f.max then
                return false, f.key .. " must be an integer from " .. f.min .. " to " .. f.max .. "."
            end
        end
    end
    if values.duration < values.hide + 5 then return false, "Leave 5 seconds to hunt after hiding." end
    return true
end

function rules.defaults()
    return table.Copy(defaults)
end

function rules.activate(gm, v)
    HUNTER_FIRE_PENALTY, TAUNT_DELAY = v.penalty, v.taunt
    AUTO_TAUNT_DELAY = v.autoTaunt or defaults.autoTaunt
    HUNTER_KILL_BONUS = v.reward or defaults.reward
    HUNTER_START_HEALTH = v.hunterHealth or defaults.hunterHealth
    HUNTER_SMG_GRENADES = v.hunterGrenades or defaults.hunterGrenades
    ROUND_TIME, HUNTER_BLINDLOCK_TIME, ROUND_POST_TIME = v.duration, v.hide, v.pause
    gm.RoundLength, gm.RoundPostLength = v.duration, v.pause
    -- Install the whole snapshot before notifying any consumer. A profile
    -- can change several related features at once.
    local before, current = gm.PHFeatures or {}, {}
    for _, f in ipairs(rules.features) do current[f.key] = v[f.key] ~= 0 end
    gm.PHFeatures = current
    gm:RefreshPropHuntHelp()
    if gm == GAMEMODE then
        for _, f in ipairs(rules.features) do
            if (before[f.key] ~= false) ~= current[f.key] then
                hook.Run("PHFeatureChanged", f.key, current[f.key])
            end
        end
    end
end

-- Only decode snapshots when they change, including the first one on join.
function rules.bindClient()
    local last, lastFeatures
    local function sync()
        local raw = GetGlobalString("PHConfig.Active4", "")
        local switches = GetGlobalString("PHConfig.Features", "")
        local manualOnly = raw == ""
        if manualOnly then raw = GetGlobalString("PHConfig.Active3", "") end
        local legacy = raw == ""
        if legacy then raw = GetGlobalString("PHConfig.Active", "") end
        if raw == "" or (raw == last and switches == lastFeatures) or not GAMEMODE then return end
        last, lastFeatures = raw, switches
        local active = util.JSONToTable(raw)
        if type(active) ~= "table" then return end
        if switches ~= "" then
            local features = util.JSONToTable(switches)
            if type(features) ~= "table" then return end
            for _, field in ipairs(rules.features) do active[field.key] = features[field.key] end
        end
        -- A refreshing client can still be connected to a server without automatic taunts.
        if manualOnly then active.autoTaunt = 0 end
        if legacy then
            if active.reward == nil then active.reward = defaults.reward end
            active.hunterHealth, active.hunterGrenades = defaults.hunterHealth, defaults.hunterGrenades
        end
        if rules.validate(active) then rules.activate(GAMEMODE, active) end
    end
    hook.Add("Think", "PHConfig.Active", sync)
    hook.Add("OnReloaded", "PHConfig.Restore", function()
        last = nil
        sync()
    end)
end

return rules
