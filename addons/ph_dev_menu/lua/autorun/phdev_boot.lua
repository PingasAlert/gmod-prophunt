-- The menu is optional. The configuration belongs to the bundled gamemode.
if not file.Exists("prop_hunt/settings.lua", "LUA") then return end
if SERVER then
    AddCSLuaFile("prop_hunt/settings.lua")
    AddCSLuaFile("phdev/client.lua")
end

PHDevMenu = PHDevMenu or {}
local D = PHDevMenu

-- Discard the open draft if the settings layout changes during a Lua refresh.
if CLIENT and IsValid(D.frame) then
    D.frame:Remove()
    D.model = nil
end

local rules = include("prop_hunt/settings.lua")
D.fields, D.valid = rules.fields, rules.validate
-- Keep this count with the boot file so a layout upgrade reloads the
-- shared field list and closes any draft made with the old message format.
D.stateFieldCount = 9

function D.write(values)
    for _, f in ipairs(D.fields) do net.WriteUInt(values[f.key], 16) end
end

function D.read()
    local values = {}
    for _, f in ipairs(D.fields) do values[f.key] = net.ReadUInt(16) end
    return values
end

function D.original()
    return engine.ActiveGamemode() == "prop_hunt" and GAMEMODE
        and GAMEMODE.Name == "Prop Hunt (Hide'n'Seek)"
end

include(SERVER and "phdev/server.lua" or "phdev/client.lua")
