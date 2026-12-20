-- The built-in menu is independent of the LAN developer add-on and its grants.
local rules = include("prop_hunt/settings.lua")
local cooldown = {}

util.AddNetworkString("PH_SettingsOpen")
util.AddNetworkString("PH_SettingsApply")
util.AddNetworkString("PH_SettingsSaveMap")
util.AddNetworkString("PH_SettingsResult")

hook.Add("PlayerDisconnected", "PH_SettingsCleanup", function(pl)
    cooldown[pl] = nil
end)

local function accept(pl, action)
    if not IsValid(pl) or not pl:IsPlayer() or pl:IsBot() then return end
    if not pl:IsSuperAdmin() and not pl:IsListenServerHost() then return end
    local now = RealTime()
    cooldown[pl] = cooldown[pl] or {}
    if now < (cooldown[pl][action] or 0) then return end
    cooldown[pl][action] = now + 0.15

    local config = GAMEMODE.PHConfig
    if config and #rules.fields == 9 and rules.validate(config.values) then return config end
end

local function reply(pl, request, ok, message, config)
    net.Start("PH_SettingsResult")
    net.WriteUInt(request, 32)
    net.WriteBool(ok)
    net.WriteString(message)
    net.WriteUInt(config.version, 32)
    -- Include queued timing and loadout changes, even when an edit was rejected.
    for _, field in ipairs(rules.fields) do net.WriteUInt(config.values[field.key], 16) end
    net.Send(pl)
end

net.Receive("PH_SettingsOpen", function(bits, pl)
    if bits ~= 32 then return end
    local config = accept(pl, "open")
    if config then reply(pl, net.ReadUInt(32), true, "", config) end
end)

-- Only identify the reviewed revision. The server owns the map name and values.
net.Receive("PH_SettingsSaveMap", function(bits, pl)
    if bits ~= 64 then return end
    local config = accept(pl, "saveMap")
    if not config then return end
    local request, version = net.ReadUInt(32), net.ReadUInt(32)
    if not config.saveMap then
        reply(pl, request, false, "Map settings are updating. Try again shortly.", config)
        return
    end
    local ok, message = config.saveMap(version)
    if ok then
        print("[PH Config] User " .. pl:UserID() .. " saved map settings for " .. game.GetMap())
    end
    reply(pl, request, ok, message, config)
end)

net.Receive("PH_SettingsApply", function(bits, pl)
    if bits ~= 64 + 16 * #rules.fields then return end
    local config = accept(pl, "apply")
    if not config then return end
    local request, version = net.ReadUInt(32), net.ReadUInt(32)
    local draft, changed = {}, false
    for _, field in ipairs(rules.fields) do
        local key = field.key
        draft[key] = net.ReadUInt(16)
        if draft[key] ~= config.values[key] then changed = true end
    end
    if not changed and version == config.version then
        reply(pl, request, true, "No changes to apply.", config)
        return
    end
    -- The map's configuration checks the version and validates the entire draft.
    local ok, message = config.apply(draft, version)
    if ok then
        print("[PH Config] User " .. pl:UserID() .. " applied settings " .. config.version)
    end
    reply(pl, request, ok, message, config)
end)
