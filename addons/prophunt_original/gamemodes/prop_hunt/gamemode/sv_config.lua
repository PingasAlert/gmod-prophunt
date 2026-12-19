-- This state belongs to the current map, independent of the optional LAN menu.
local rules = include("prop_hunt/settings.lua")
local path = "prop_hunt/settings.json"
local function log(message) print("[PH Config] " .. message) end
local gm = GM or GAMEMODE
-- On a full Lua refresh GM is a new table. GAMEMODE still holds this map's settings.
local config = gm.PHConfig or (GAMEMODE and GAMEMODE.PHConfig) or {}
gm.PHConfig = config

local function readProfile()
    local values = table.Copy(config.base)
    if not file.Exists(path, "DATA") then return values end
    local raw = file.Read(path, "DATA")
    if not raw or #raw > 4096 or not raw:match("^%s*{") then
        return nil, "Expected a JSON object of at most 4096 bytes."
    end
    local overrides = util.JSONToTable(raw)
    if type(overrides) ~= "table" then return nil, "Invalid JSON." end
    for key, value in pairs(overrides) do values[key] = value end
    local valid, reason = rules.validate(values)
    if not valid then return nil, reason end
    return values
end

-- Publish one complete snapshot. A late joiner must see this round's hiding
-- period even when the next round already has different settings queued.
local function publish(mode)
    rules.activate(mode, config.active)
    SetGlobalString("PHConfig.Active", util.TableToJSON(config.active))
end

function config.startRound(mode)
    config.active = table.Copy(config.values)
    publish(mode)
end

function config.apply(values, version)
    if version ~= config.version then return false, "Settings changed. Review values." end
    local valid, reason = rules.validate(values)
    if not valid then return false, reason end
    config.values = table.Copy(values)
    config.version = config.version + 1
    local active = config.active
    active.penalty, active.taunt, active.pause = values.penalty, values.taunt, values.pause
    active.reward = values.reward
    publish(GAMEMODE)
    return true, "Saved for this map."
end

if not config.active then
    config.base = {
        penalty = HUNTER_FIRE_PENALTY, taunt = TAUNT_DELAY, duration = gm.RoundLength,
        hide = HUNTER_BLINDLOCK_TIME, pause = gm.RoundPostLength, reward = HUNTER_KILL_BONUS
    }
    local valid, reason = rules.validate(config.base)
    if not valid then
        log(reason .. " Using original defaults.")
        config.base = rules.defaults()
    end
    local loaded, err = readProfile()
    if not loaded then log(err .. " Ignoring " .. path) end
    config.initial = loaded or table.Copy(config.base)
    config.values, config.version = table.Copy(config.initial), 0
    config.startRound(gm)
    log(loaded and file.Exists(path, "DATA") and "Loaded " .. path or "Using map defaults.")
else
    -- Upgrade a running map without applying pending round times early.
    if config.active.reward == nil then
        local reward = HUNTER_KILL_BONUS or rules.defaults().reward
        for _, values in ipairs({config.base, config.initial, config.values, config.active}) do
            values.reward = reward
        end
        config.version = config.version + 1
    end
    publish(gm)
end

hook.Add("OnReloaded", "PHConfig.Restore", function()
    if GAMEMODE.PHConfig == config then publish(GAMEMODE) end
end)

concommand.Add("ph_config_show", function(ply)
    if IsValid(ply) then return end
    log("Active " .. util.TableToJSON(config.active))
    log("Next round " .. util.TableToJSON(config.values))
end)

concommand.Add("ph_config_reload", function(ply)
    if IsValid(ply) then return end
    local values, err = readProfile()
    if not values then log(err .. " No changes made.") return end
    config.initial = values
    config.apply(values, config.version)
    log("Reloaded. Round and hiding times apply next round.")
end)

concommand.Add("ph_config_save", function(ply)
    if IsValid(ply) then return end
    file.CreateDir("prop_hunt")
    local contents = util.TableToJSON(config.values, true)
    if file.Exists(path, "DATA") then
        local old = file.Read(path, "DATA")
        if not old then log("Could not read existing settings.") return end
        if old ~= contents then
            local backup = "prop_hunt/settings_previous.json"
            file.Write(backup, old)
            if file.Read(backup, "DATA") ~= old then log("Backup failed. Save cancelled.") return end
        end
    end
    file.Write(path, contents)
    if file.Read(path, "DATA") ~= contents then log("Save failed.") return end
    log("Saved " .. path .. " for future maps.")
end)
