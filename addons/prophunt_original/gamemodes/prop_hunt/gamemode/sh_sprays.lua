-- The server chooses all materials. A client can only identify a design
-- already registered in this map's catalog.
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
    s.Catalog[#s.Catalog+1] = {name=logo[2], key=key, path="vgui/logos/" .. key, stencilTint=true}
end
-- Append Sandbox Paint decals without renumbering the multiplayer logos.
local decals = {
    {"eye", "Eye"}, {"smile", "Smile"}, {"noughtsncrosses", "Noughts and Crosses", "Tic-tac-toe"}
}
for _,decal in ipairs(decals) do
    s.Catalog[#s.Catalog+1] = {
        name=decal[2], shortName=decal[3], key="spray_paint_" .. decal[1], path="decals/" .. decal[1]
    }
end

-- These materials ship with the game. Keep the saved key independent of
-- the display name and the order independent of each client's installed files.
local function native(id, name, path, shortName)
    s.Catalog[#s.Catalog+1] = {key="spray_" .. id, name=name, path=path, shortName=shortName}
end

-- Garry's Mod graphics
native("lag_sign", "Lag sign", "phoenix_storms/lag_sign")
native("error_model", "ERROR model", "vgui/spawnmenu/broken", "ERROR")
native("gmod_logo", "GMod logo", "gui/gmod_logo")
native("tool_gun", "Tool Gun", "spawnicons/models/weapons/w_toolgun.png")
native("heart_trail", "Heart trail", "trails/love")
native("wheel_arrows", "Wheel arrows", "effects/wheel_ring", "Arrows")
native("flattywood", "Flattywood", "gm_construct/flatsign")
native("gravity_gun", "Gravity Gun", "spawnicons/models/weapons/w_physics.png")
native("skull", "Skull", "hud/killicons/default")
native("progress_cog", "Progress cog", "gui/progress_cog.png", "Cog")
native("loading_ring", "Loading ring", "vgui/loading-rotate", "Ring")
native("mystery_avatar", "Mystery avatar", "vgui/avatar_default", "Avatar")

-- Impact marks and splatters
native("scorch", "Scorch", "decals/scorch1")
native("bird_droppings", "Bird droppings", "decals/decal_birdpoop003", "Droppings")
native("extinguisher", "Extinguisher", "decals/extinguish1", "Foam")
native("alien_splatter", "Alien splatter", "decals/alienflesh/shot1", "Alien")
native("blood_spatter", "Blood spatter", "decals/blood2", "Blood")

-- Prop spawn icons
native("gnome", "Gnome", "spawnicons/models/props_junk/gnome.png")
native("watermelon", "Watermelon", "spawnicons/models/props_junk/watermelon01.png")
native("traffic_cone", "Traffic cone", "spawnicons/models/props_junk/trafficcone001a.png")
native("soda_can", "Soda can", "spawnicons/models/props_junk/popcan01a.png")
native("wooden_crate", "Wooden crate", "spawnicons/models/props_junk/wood_crate001a.png", "Crate")
native("barrel", "Barrel", "spawnicons/models/props_c17/oildrum001.png")
native("kitchen_stove", "Kitchen stove", "spawnicons/models/props_wasteland/kitchen_stove002a.png", "Stove")
native("chair", "Chair", "spawnicons/models/props_c17/chair02a.png")

-- Graffiti
native("lambda_stencil", "Lambda stencil", "decals/lambdaspray_2a", "Stencil")
native("sprayed_lambda", "Sprayed lambda", "decals/lambdaspray_1a", "Lambda")
native("skull_graffiti", "Skull graffiti", "decals/decalgraffiti054a", "Skull tag")
native("teal_bubble_tag", "Teal bubble tag", "decals/decalgraffiti050a", "Teal tag")
native("red_bubble_tag", "Red bubble tag", "decals/decalgraffiti023a", "Red tag")
native("sky_blue_tag", "Sky blue tag", "decals/decalgraffiti044a", "Blue tag")
native("white_block_tag", "White block tag", "decals/decalgraffiti047a", "White tag")
native("layered_tag", "Layered tag", "decals/decalgraffiti005a")
native("masked_figure", "Masked figure", "decals/decalgraffiti038a", "Mask")
native("coil", "Coil", "decals/decalgraffiti022a")
native("orange_tag", "Orange tag", "decals/decalgraffiti025a")
native("chalk_tag", "Chalk tag", "decals/decalgraffiti032a")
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

-- Up to 64 automatic files and 64 administrator choices fit after the
-- stock designs in the original eight-bit placement index.
local builtins, limit = #s.Catalog, 64
s.MaxIndex = builtins + 2*limit
local dir, channel = "prop_hunt/sprays/", "PH_SprayCatalog"
local automatic, extras, disabled = {}, {}, {}
local function entryFor(name, extra)
    if type(name) ~= "string" or #name > 64 then return end
    local pattern = extra and "^[%w_%-]+/([%w_%-]+)%.([%a]+)$" or "^([%w_%-]+)%.([%a]+)$"
    local stem, ext = name:match(pattern)
    if not stem or (ext ~= "vmt" and ext ~= "png") then return end
    local label = stem:gsub("[_%-]+", " "):gsub("^%l", string.upper)
    if label == " " then label = stem end
    return {name=label, key="custom/" .. name, custom=true, extra=extra,
        path=dir .. (ext == "png" and name or name:sub(1,-5))}
end

local registered = {}
local function register(name)
    local path = "materials/" .. dir .. name
    if registered[path] then return end
    registered[path] = true
    resource.AddSingleFile(path)
    if name:sub(-4) == ".vmt" then
        local texture = path:sub(1,-5) .. ".vtf"
        if file.Exists(texture, "GAME") then resource.AddSingleFile(texture) end
    end
end

-- Keep the full catalog for the admin editor and saved preferences. Hiding
-- an entry never shifts a placement index or drops its cached material.
local function refresh()
    local indices = {}
    for i, entry in ipairs(s.Catalog) do
        entry.disabled = disabled[entry.key] == true
        if not entry.disabled then indices[entry.key] = i end
    end
    if s.CatalogChanged then s.CatalogChanged(indices) end
    if CLIENT and GAMEMODE and IsValid(GAMEMODE.PHSprayMenu) then
        GAMEMODE.PHSprayMenu:RefreshCatalog()
    end
end

local function rebuild()
    local old = {}
    for i = #s.Catalog, builtins+1, -1 do
        old[s.Catalog[i].key] = s.Catalog[i]
        s.Catalog[i] = nil
    end
    for _, group in ipairs({automatic, extras}) do
        for _, entry in ipairs(group) do
            s.Catalog[#s.Catalog+1] = old[entry.key] or entry
        end
    end
    refresh()
end

function s.SetDisabled(keys)
    disabled = {}
    for key, value in pairs(keys) do
        if value == true then disabled[key] = true end
    end
    refresh()
end

-- Validate the whole list before touching either the download list or the
-- live catalog. Missing client downloads do not change any indices.
local function parseExtra(files, allowMissing)
    if type(files) ~= "table" or #files > limit then return nil, "Use a list of up to 64 extra sprays." end
    for i in pairs(files) do
        if type(i) ~= "number" or i < 1 or i > #files or i % 1 ~= 0 then
            return nil, "Expected an ordered list of spray filenames."
        end
    end
    local pending, seen, available = {}, {}, {}
    for i = 1, #files do
        local name = files[i]
        local entry = entryFor(name, true)
        if not entry then return nil, "Use folder/name.png or folder/name.vmt, up to 64 characters." end
        local key = name:lower()
        if seen[key] then return nil, "Duplicate spray file " .. name end
        if SERVER and not file.Exists("materials/" .. dir .. name, "GAME") then
            if not allowMissing then return nil, "Missing materials/" .. dir .. name end
        else
            pending[#pending+1] = entry
            available[#available+1] = name
        end
        seen[key] = true
    end
    return pending, nil, available
end

function s.CheckExtra(files, allowMissing)
    local pending, reason, available = parseExtra(files, allowMissing)
    return pending ~= nil, reason, available
end

function s.SetExtra(files)
    local pending, reason = parseExtra(files)
    if not pending then return false, reason end
    if SERVER then
        for _, name in ipairs(files) do register(name) end
    end
    extras = pending
    -- A joining client can get the admin settings before the automatic
    -- names. Wait for the correct offset before making extras selectable.
    if SERVER or s.CatalogReady then rebuild() end
    return true
end

if SERVER then
    util.AddNetworkString(channel)
    local names = {}
    local files = file.Find("materials/" .. dir .. "*", "GAME") or {}
    table.sort(files)
    for _,name in ipairs(files) do
        if #names >= limit then break end
        local entry = entryFor(name)
        if entry then
            automatic[#automatic+1] = entry
            names[#names+1] = name
            register(name)
        end
    end
    rebuild()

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
        automatic, s.CatalogReady = pending, true
        rebuild()
        if hook and hook.Run then hook.Run("PHSprayCatalogReady") end
    end)
end
