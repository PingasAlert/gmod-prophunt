-- A compact identifier is all a client can submit. Only the server chooses
-- which local materials are available for this map.
local s = {Size=38, Range=192, Cooldown=20, Personal=1, Catalog={}}
GM.PHSprays = s
-- Stable three-bit IDs shared by the picker and placed sprays.
s.Motions = {"Still", "Pulse", "Spin", "Sway", "Bounce", "Slide", "Orbit"}
s.DefaultMotion = 2
s.Catalog[s.Personal] = {name="My GMod spray", key="personal"}
-- Stable slots across clients even if a player is missing mounted content.
local logos = {
    {"bullseye", "Bullseye"}, {"crosshairs", "Crosshairs"}, {"crybaby", "Crybaby"},
    {"elited", "Elited"}, {"flashbanged", "Flashbanged"}, {"grenaded", "Grenaded"},
    {"headshot", "Headshot"}, {"insights", "In Sight"}, {"kamikazi", "Kamikaze"},
    {"kilroy", "Kilroy"}, {"knifed", "Knifed"}, {"nobombs", "No Bombs"},
    {"nosmoking", "No Smoking"}, {"nowar", "No War"}, {"touchdown", "Touchdown"}
}
for _,logo in ipairs(logos) do
    local key = "spray_" .. logo[1]
    s.Catalog[#s.Catalog+1] = {name=logo[2], key=key, path="vgui/logos/" .. key}
end
s.StockCount = #s.Catalog

-- The same basis defines the footprint tested by the server and the artwork
-- drawn by the client. Floors face the placer. Wall art always faces up.
function s.Axes(normal, yaw)
    local right
    if normal.z > 0.7 then
        right = Angle(0, yaw, 0):Forward():Cross(normal)
    else
        right = Vector(-normal.y, normal.x, 0)
    end
    right:Normalize()
    return right, right:Cross(normal)
end

local builtins, limit = #s.Catalog, 64
local dir, channel = "prop_hunt/sprays/", "PH_SprayCatalog"
local function entryFor(name)
    if #name > 64 then return end
    local stem, ext = name:match("^([%w_%-]+)%.([%a]+)$")
    if not stem or (ext ~= "vmt" and ext ~= "png") then return end
    local label = stem:gsub("[_%-]+", " "):gsub("^%l", string.upper)
    local entry = {name=label, key="custom/" .. name, custom=true,
        path=dir .. (ext == "png" and name or stem)}
    return entry, ext
end

if SERVER then
    util.AddNetworkString(channel)
    local names = {}
    local files = file.Find("materials/" .. dir .. "*", "GAME") or {}
    table.sort(files)
    for _,name in ipairs(files) do
        if #names >= limit then break end
        local entry, ext = entryFor(name)
        if entry then
            s.Catalog[#s.Catalog+1] = entry
            names[#names+1] = name
            resource.AddSingleFile("materials/" .. dir .. name)
            if ext == "vmt" then
                local texture = "materials/" .. entry.path .. ".vtf"
                if file.Exists(texture, "GAME") then resource.AddSingleFile(texture) end
            end
        end
    end

    function s.SendCatalog(pl)
        net.Start(channel)
        net.WriteUInt(#names, 7)
        for _,name in ipairs(names) do net.WriteString(name) end
        net.Send(pl)
    end
else
    net.Receive(channel, function()
        local count = net.ReadUInt(7)
        if count > limit then return end
        local pending = {}
        for i = 1, count do
            pending[i] = entryFor(net.ReadString())
            if not pending[i] then return end
        end
        -- Publish complete lists only. Keep the same indices even when a
        -- client lacks a download, and preserve cached materials on resync.
        for i = 1, math.max(count, #s.Catalog - builtins) do
            local current = s.Catalog[builtins+i]
            if not current or not pending[i] or current.key ~= pending[i].key then
                s.Catalog[builtins+i] = pending[i]
            end
        end
        local frame = GAMEMODE.PHSprayMenu
        if IsValid(frame) then frame:RefreshCatalog() end
    end)
end
