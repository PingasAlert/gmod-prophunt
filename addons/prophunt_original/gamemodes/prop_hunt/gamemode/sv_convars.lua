-- Native server ConVars and optional ULX commands share the same edits as
-- F1. Profiles own persistence. Engine archives must not override a new map.
local config = (GM or GAMEMODE).PHConfig
local fields = include("prop_hunt/settings.lua").convars
local byName, variables = {}, {}
local callback = "PHConfig.ConVars"

local function range(field)
    if field.toggle then return "0 = off, 1 = on" end
    return field.min .. "-" .. field.max .. (field.unit ~= "" and " " .. field.unit or "")
end

-- Mirror the reviewed values, including changes waiting for the next round.
-- SetString can call the change handler synchronously. Update the settings
-- first so that handler recognizes our own writes without a second apply.
local function mirror(field)
    local var = variables[field.key]
    local wanted = tostring(config.values[field.key])
    if var:GetString() ~= wanted then var:SetString(wanted) end
end

function config.syncConVars()
    for _, field in ipairs(fields) do mirror(field) end
end

local function apply(field, raw)
    if field.toggle and raw ~= "0" and raw ~= "1" then
        return false, field.convar .. " expects 0 (off) or 1 (on)."
    end
    if type(raw) ~= "string" or not raw:match("^%d+$") then
        return false, field.convar .. " expects an integer in " .. range(field) .. "."
    end
    local value = tonumber(raw)
    if value == config.values[field.key] then return true end
    local draft = table.Copy(config.values)
    draft[field.key] = value
    return config.apply(draft, config.version)
end

-- No caller-supplied string is passed to a console command or GetConVar.
function config.convar(name, raw)
    local field = byName[name]
    if not field then return false, "Choose a Prop Hunt server setting." end
    if raw ~= nil and raw ~= "" then
        local ok, reason = apply(field, raw)
        if not ok then return false, reason end
    end
    local value, active = config.values[field.key], config.active[field.key]
    local message = name .. " = " .. value .. " (" .. field.label .. ", " .. range(field) .. ")"
    if value ~= active then
        message = message .. ". Applies next round. Current round = " .. active
    end
    return true, message
end

local function changed(name, _, raw)
    local field = byName[name]
    if raw == tostring(config.values[field.key]) then return end
    local ok, reason = apply(field, raw)
    if not ok then print("[PH Config] " .. name .. " unchanged. " .. reason) end
    -- Restore a rejected edit and normalize equivalent input such as 005.
    mirror(field)
end

for _, field in ipairs(fields) do
    local name = field.convar
    byName[name] = field
    cvars.RemoveChangeCallback(name, callback)
    variables[field.key] = CreateConVar(name, tostring(field.default), 0,
        field.label .. " (" .. range(field) .. "). Use ph_config_show to compare active and next round values.")
    cvars.AddChangeCallback(name, changed, callback)
end
config.syncConVars()
