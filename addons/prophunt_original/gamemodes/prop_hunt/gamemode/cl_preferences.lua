-- Keep the server profile in memory. Only a player's explicit edits change
-- archived client controls, so joining a server never rewrites another PC.
local prefs = GM.PHPreferences
local values, stars, pending, waiting = {}, {}, {}, {}
local ready, connected, scheduled = false, false, false
local archived = {
    hunterModel="ph_hunter_model", propUseHunter="ph_prop_use_hunter_model",
    sprayDesign="ph_spray_design", sprayColor="ph_spray_color", sprayMotion="ph_spray_motion"
}

function GM:GetMenuPreference(field, fallback)
    if values[field] ~= nil then return values[field] end
    return fallback
end

function GM:WhenMenuPreferencesReady(callback)
    if ready then return callback() end
    waiting[#waiting+1] = callback
end

local function finish()
    ready = true
    local callbacks = waiting
    waiting = {}
    for _, callback in ipairs(callbacks) do callback() end
end

local function unavailable()
    if ready and not connected then return end
    connected = false
    chat.AddText("Prop Hunt could not save menu preferences on this server. Changes will last for this session.")
    finish()
end

-- Combine drags and rapid menu actions into a small delta. In particular,
-- changing pitch does not upload the player's entire list of stars.
local function flush()
    if not connected or not next(pending) then return end
    local raw = util.TableToJSON(pending)
    if not raw or #raw > prefs.maxBytes then return unavailable() end
    net.Start("PH_MenuPrefsUpdate")
    net.WriteString(raw)
    net.SendToServer()
    pending = {}
end

-- A model choice can affect the very next spawn. Allow an immediate
-- update for each role, with repeated clicks batched like slider changes.
local nextRoleEdit = {hunterModel=0, propUseHunter=0}
local function schedule(field)
    if not connected or not next(pending) then return end
    if nextRoleEdit[field] and RealTime() >= nextRoleEdit[field] then
        nextRoleEdit[field] = RealTime()+0.5
        return flush()
    end
    if scheduled then return end
    scheduled = true
    timer.Simple(0.25, function()
        scheduled = false
        flush()
    end)
end

function GM:SetMenuPreference(field, value)
    if not prefs.Valid(field, value) or values[field] == value then return end
    values[field], pending[field] = value, value
    schedule(field)
end

function GM:SetTauntStar(filename, enabled)
    local name = filename:lower()
    if not prefs.ValidStar(name, enabled) or stars[name] == enabled then return end
    stars[name] = enabled
    pending.stars = pending.stars or {}
    pending.stars[name] = enabled
    schedule()
end

function GM:GetTauntStars(filenames, localStars)
    -- Import only matching entries when the server actually offers them.
    -- An explicit false in the profile wins over old stars on another PC.
    local result = {}
    for _, name in ipairs(filenames) do
        local key = name:lower()
        if stars[key] == nil and localStars[name] then self:SetTauntStar(name,true) end
        if stars[key] then result[name] = true end
    end
    return result
end

local function readLocal(field, name)
    local option = GetConVar(name)
    if not option then return end
    if field == "propUseHunter" then return option:GetBool() end
    local value = option:GetString()
    if field == "sprayDesign" and value == "" then return "personal" end
    return value
end

net.Receive("PH_MenuPrefsState", function()
    if ready then return end
    local saved = prefs.Decode(net.ReadString())
    if not saved then return unavailable() end
    for name, enabled in pairs(saved.stars or {}) do
        if stars[name] == nil then stars[name] = enabled end
    end
    saved.stars = nil
    for field, value in pairs(saved) do
        if pending[field] == nil then values[field] = value end
    end
    for field, name in pairs(archived) do
        if values[field] == nil then
            GAMEMODE:SetMenuPreference(field,readLocal(field,name))
        end
    end
    connected = true
    schedule()
    finish()
end)
net.Receive("PH_MenuPrefsUnavailable", unavailable)

-- Preserve console changes too. Do not send initial cvar callbacks from
-- a second computer before the server has supplied its saved choices.
for field, name in pairs(archived) do
    cvars.AddChangeCallback(name, function()
        if ready then GAMEMODE:SetMenuPreference(field,readLocal(field,name)) end
    end, "PH_MenuPreferences")
end

local function request()
    if ready then return end
    if util.NetworkStringToID("PH_MenuPrefsRequest") == 0 then return unavailable() end
    net.Start("PH_MenuPrefsRequest")
    net.SendToServer()
    timer.Simple(5, function()
        if not ready then unavailable() end
    end)
end
hook.Add("InitPostEntity", "PH_MenuPreferences", request)
hook.Add("OnReloaded", "PH_MenuPreferences", request)
