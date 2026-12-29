-- This state belongs to the current map, independent of the optional LAN menu.
local rules = include("prop_hunt/settings.lua")
local path = "prop_hunt/settings.json"
-- Only the server's current level can select a profile, never a menu request.
local name = game.GetMap():lower()
local mapPath = #name <= 63 and name:match("^[%w_%-]+$") and ("prop_hunt/maps/" .. name .. ".json")
local function log(message) print("[PH Config] " .. message) end
local gm = GM or GAMEMODE
-- On a full Lua refresh GM is a new table. GAMEMODE still holds this map's settings.
local config = gm.PHConfig or (GAMEMODE and GAMEMODE.PHConfig) or {}
gm.PHConfig = config

local function readProfile(filename, base)
    if not filename or not file.Exists(filename, "DATA") then return table.Copy(base) end
    local raw = file.Read(filename, "DATA")
    if not raw or #raw > 4096 or not raw:match("^%s*{") then
        return nil, "Expected a JSON object of at most 4096 bytes."
    end
    local overrides = util.JSONToTable(raw)
    if type(overrides) ~= "table" then return nil, "Invalid JSON." end
    local values = table.Copy(base)
    for key, value in pairs(overrides) do values[key] = value end
    local valid, reason = rules.validate(values)
    if not valid then return nil, reason end
    return values, nil, raw
end

-- At startup keep each valid layer. A manual reload must accept both together.
local function loadProfiles(startup)
    local inherited, sharedError, sharedRaw = readProfile(path, config.base)
    if sharedError then
        log(path .. " ignored. " .. sharedError)
        if not startup then return end
        inherited = table.Copy(config.base)
    end
    local values, mapError, mapRaw = readProfile(mapPath, inherited)
    if mapError then
        log(mapPath .. " ignored. " .. mapError)
        if not startup then return end
        values = table.Copy(inherited)
    end
    config.profiles = {
        inherited = inherited, sharedRaw = sharedRaw, mapRaw = mapRaw,
        invalid = sharedError or mapError
    }
    if sharedRaw then log("Loaded " .. path) end
    if mapRaw then log("Loaded " .. mapPath) end
    if not sharedRaw and not mapRaw then log("Using map defaults.") end
    return values
end

-- Older clients reject extra keys. Keep their snapshots free of new fields.
local function publish(mode)
    rules.activate(mode, config.active)
    local legacy = table.Copy(config.active)
    -- A combined JSON snapshot exceeds the engine's 199-byte string limit.
    local features = {}
    for _, field in ipairs(rules.features) do
        features[field.key], legacy[field.key] = legacy[field.key], nil
    end
    for _, field in ipairs(rules.gpoints) do
        SetGlobalInt(field.convar, config.active[field.key])
        legacy[field.key] = nil
    end
    SetGlobalString("PHConfig.Features", util.TableToJSON(features))
    if legacy.autoTaunt ~= nil then
        SetGlobalString("PHConfig.Active4", util.TableToJSON(legacy))
        legacy.autoTaunt = nil
    end
    if legacy.hunterHealth and legacy.hunterGrenades then
        SetGlobalString("PHConfig.Active3", util.TableToJSON(legacy))
        legacy.hunterHealth, legacy.hunterGrenades = nil, nil
    end
    SetGlobalString("PHConfig.Active", util.TableToJSON(legacy))
    if config.syncConVars then config.syncConVars() end
end

function config.startRound(mode)
    config.active = table.Copy(config.values)
    publish(mode)
end

function config.apply(values, version)
    if version ~= config.version then return false, "Settings changed. Review values." end
    local valid, reason = rules.validate(values)
    if not valid then return false, reason end
    -- F1 and the LAN developer menu only submit numeric gameplay settings.
    -- Preserve switches and queued GPoints omitted by either menu.
    local previous = config.values
    config.values = table.Copy(values)
    config.version = config.version + 1
    local active = config.active
    -- Round times and Hunter loadouts stay fixed through mid-round respawns.
    active.penalty, active.taunt, active.pause = values.penalty, values.taunt, values.pause
    active.reward, active.autoTaunt = values.reward, values.autoTaunt
    -- Keep one rate for everyone in a round, from first kill through payout.
    for _, field in ipairs(rules.gpoints) do
        local key = field.key
        config.values[key] = values[key] or previous[key]
    end
    for _, field in ipairs(rules.features) do
        local key = field.key
        config.values[key] = values[key] or previous[key]
        active[key] = config.values[key]
    end
    publish(GAMEMODE or gm)
    return true, "Applied until the map changes."
end

if not config.active then
    config.base = {
        penalty = HUNTER_FIRE_PENALTY, taunt = TAUNT_DELAY, duration = gm.RoundLength,
        hide = HUNTER_BLINDLOCK_TIME, pause = gm.RoundPostLength, reward = HUNTER_KILL_BONUS,
        hunterHealth = HUNTER_START_HEALTH, hunterGrenades = HUNTER_SMG_GRENADES,
        autoTaunt = AUTO_TAUNT_DELAY
    }
    local valid, reason = rules.validate(config.base)
    if not valid then
        log(reason .. " Using original defaults.")
        config.base = rules.defaults()
    end
    for _, field in ipairs(rules.features) do config.base[field.key] = field.default end
    for _, field in ipairs(rules.gpoints) do config.base[field.key] = field.default end
    if SWAP_TEAMS_EVERY_ROUND == 0 then config.base.swap = 0 end
    config.initial = loadProfiles(true)
    config.values, config.version = table.Copy(config.initial), 0
    config.startRound(gm)
else
    -- Upgrade each snapshot independently. A draft from before the upgrade
    -- must not overwrite new fields or apply queued settings prematurely.
    local upgraded = false
    for key, default in pairs(rules.defaults()) do
        if key == "swap" and SWAP_TEAMS_EVERY_ROUND == 0 then default = 0 end
        for _, values in ipairs({config.base, config.initial, config.values, config.active,
            config.profiles and config.profiles.inherited}) do
            if values[key] == nil then
                values[key] = default
                upgraded = true
            end
        end
    end
    if upgraded then config.version = config.version + 1 end
    publish(gm)
end

hook.Add("OnReloaded", "PHConfig.Restore", function()
    if GAMEMODE.PHConfig == config then publish(GAMEMODE) end
end)

concommand.Add("ph_config_show", function(ply)
    if IsValid(ply) then return end
    local profiles = config.profiles
    log("Shared settings " .. (profiles and profiles.sharedRaw and path or "(defaults)"))
    log("Map settings " .. (mapPath or "(unsupported map name)") ..
        (profiles and profiles.mapRaw and " (loaded)" or " (inherited)"))
    log("Active " .. util.TableToJSON(config.active))
    log("Next round " .. util.TableToJSON(config.values))
end)

concommand.Add("ph_config_reload", function(ply)
    if IsValid(ply) then return end
    local values = loadProfiles(false)
    if not values then log("No changes made.") return end
    config.initial = values
    config.apply(values, config.version)
    log("Reloaded. Round time, hiding time, Hunter loadouts and GPoints rates apply next round.")
end)

local function writeProfile(filename, backup, contents)
    if file.Exists(filename, "DATA") then
        local old = file.Read(filename, "DATA")
        if not old then return false, "Could not read existing settings." end
        if old == contents then return true end
        file.Write(backup, old)
        if file.Read(backup, "DATA") ~= old then return false, "Backup failed. Save cancelled." end
    end
    file.Write(filename, contents)
    if file.Read(filename, "DATA") ~= contents then return false, "Save failed." end
    return true
end

local function unchanged(filename, raw)
    if not file.Exists(filename, "DATA") then return raw == nil end
    return raw ~= nil and file.Read(filename, "DATA") == raw
end

function config.saveMap(version)
    if version ~= config.version then return false, "Settings changed. Review values." end
    if not mapPath then return false, "Cannot save settings for this map name." end
    local profiles = config.profiles
    -- Don't overwrite a hand-edited file or pin out-of-date shared values.
    if not profiles or profiles.invalid or not unchanged(path, profiles.sharedRaw)
        or not unchanged(mapPath, profiles.mapRaw) then
        return false, "Check the profiles and run ph_config_reload in the server console."
    end
    local overrides = {}
    for key, value in pairs(config.values) do
        if profiles.inherited[key] ~= value then overrides[key] = value end
    end
    -- An unchanged first save shouldn't create an empty profile and block a shared save.
    if not next(overrides) and not profiles.mapRaw then
        return true, "This map already uses the inherited settings."
    end
    -- An empty Lua table can encode as a JSON array. Profiles must be objects.
    local contents = next(overrides) and util.TableToJSON(overrides, true) or "{}"
    file.CreateDir("prop_hunt/maps/backups")
    local ok, err = writeProfile(mapPath, "prop_hunt/maps/backups/" .. name .. ".json", contents)
    if not ok then return false, err end
    profiles.mapRaw = contents
    return true, "Saved for future games on " .. name .. "."
end

concommand.Add("ph_config_save_map", function(ply)
    if IsValid(ply) then return end
    local _, message = config.saveMap(config.version)
    log(message)
end)

concommand.Add("ph_config_save", function(ply)
    if IsValid(ply) then return end
    if (config.profiles and config.profiles.mapRaw) or (mapPath and file.Exists(mapPath, "DATA")) then
        log("Map profile present. Use ph_config_save_map or edit " .. path .. " directly.")
        return
    end
    file.CreateDir("prop_hunt")
    local contents = util.TableToJSON(config.values, true)
    local ok, err = writeProfile(path, "prop_hunt/settings_previous.json", contents)
    if not ok then log(err) return end
    config.profiles = { inherited = table.Copy(config.values), sharedRaw = contents }
    log("Saved " .. path .. " for future maps.")
end)
