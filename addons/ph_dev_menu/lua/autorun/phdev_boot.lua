-- Only the LAN server can authorize an edit. Keep the protocol identical on both realms.
if SERVER then AddCSLuaFile("phdev/client.lua") end

PHDevMenu = PHDevMenu or {}
local D = PHDevMenu

D.fields = {
    { key = "penalty", label = "Wrong prop penalty", unit = "HP", min = 0, max = 50 },
    { key = "taunt", label = "Taunt cooldown", unit = "s", min = 1, max = 30 },
    { key = "duration", label = "Total round time", unit = "s", min = 30, max = 900 },
    { key = "hide", label = "Hiding time", unit = "s", min = 3, max = 120 },
    { key = "pause", label = "Between rounds", unit = "s", min = 3, max = 30 }
}

function D.valid(values)
    for _, f in ipairs(D.fields) do
        local n = values[f.key]
        if type(n) ~= "number" or n % 1 ~= 0 or n < f.min or n > f.max then return false end
    end
    return values.duration >= values.hide + 5
end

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
