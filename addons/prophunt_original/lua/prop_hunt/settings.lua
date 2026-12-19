-- Shared by the gamemode and the optional LAN menu. Order is the wire format.
local rules = {}
rules.fields = {
    { key = "penalty", label = "Wrong prop penalty", unit = "HP", min = 0, max = 50, default = 5 },
    { key = "taunt", label = "Taunt cooldown", unit = "s", min = 1, max = 30, default = 2 },
    { key = "duration", label = "Total round time", unit = "s", min = 30, max = 900, default = 300 },
    { key = "hide", label = "Hiding time", unit = "s", min = 3, max = 120, default = 30 },
    { key = "pause", label = "Between rounds", unit = "s", min = 3, max = 30, default = 8 },
    { key = "reward", label = "Hunter kill bonus", unit = "HP", min = 0, max = 100, default = 100 }
}

local defaults = {}
for _, f in ipairs(rules.fields) do defaults[f.key] = f.default end

function rules.validate(values)
    if type(values) ~= "table" then return false, "Expected a settings object." end
    for key in pairs(values) do
        if defaults[key] == nil then return false, "Unknown setting: " .. tostring(key) end
    end
    for _, f in ipairs(rules.fields) do
        local n = values[f.key]
        if type(n) ~= "number" or n % 1 ~= 0 or n < f.min or n > f.max then
            return false, f.key .. " must be an integer from " .. f.min .. " to " .. f.max .. "."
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
    HUNTER_KILL_BONUS = v.reward or defaults.reward
    ROUND_TIME, HUNTER_BLINDLOCK_TIME, ROUND_POST_TIME = v.duration, v.hide, v.pause
    gm.RoundLength, gm.RoundPostLength = v.duration, v.pause
    gm:RefreshPropHuntHelp()
end

-- Only decode snapshots when they change, including the first one on join.
function rules.bindClient()
    local last
    local function sync()
        local raw = GetGlobalString("PHConfig.Active", "")
        if raw == "" or raw == last or not GAMEMODE then return end
        last = raw
        local active = util.JSONToTable(raw)
        -- A client can refresh before the server publishes its first six-field snapshot.
        if type(active) == "table" and active.reward == nil then active.reward = defaults.reward end
        if rules.validate(active) then rules.activate(GAMEMODE, active) end
    end
    hook.Add("Think", "PHConfig.Active", sync)
    hook.Add("OnReloaded", "PHConfig.Restore", function()
        last = nil
        sync()
    end)
end

return rules
