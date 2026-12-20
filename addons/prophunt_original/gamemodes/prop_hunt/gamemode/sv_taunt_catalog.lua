-- Build the server's taunt list once, when the gamemode loads.
local MAX_ITEMS, MAX_BYTES = 512, 48 * 1024
local MAX_PAGE = 27 + 255 + 255 * 255 -- Ogg header, lacing table and payload

local function uint32(data, offset)
    local a, b, c, d = data:byte(offset, offset + 3)
    return a + b * 256 + c * 65536 + d * 16777216
end

-- The custom ULX menu reads the Vorbis sample rate and final granule.
-- Read just the identification page and the last possible page of audio.
local function duration(stream)
    local size = stream:Size()
    if size < 58 + 27 then return 0 end
    local head = stream:Read(58)
    if not head or #head < 58 or head:sub(1, 6) ~= "OggS\0\2"
        or head:sub(27, 35) ~= "\1\30\1vorbis" then return 0 end
    local rate = uint32(head, 41)
    if rate == 0 then return 0 end

    local length = math.min(size - 58, MAX_PAGE)
    stream:Seek(size - length)
    local tail = stream:Read(length)
    local page = tail and tail:match("^.*()OggS")
    if not page or page + 26 > #tail then return 0 end
    local flags = tail:byte(page + 5)
    if (flags ~= 4 and flags ~= 5) or tail:sub(page + 14, page + 17) ~= head:sub(15, 18) then return 0 end
    -- A partial download can still contain the final page header.
    local segments = tail:byte(page + 26)
    local last = page + 26 + segments
    if last > #tail then return 0 end
    for i = 1, segments do last = last + tail:byte(page + 26 + i) end
    if last ~= #tail then return 0 end
    local low, high = uint32(tail, page + 6), uint32(tail, page + 10)
    if high == 4294967295 then return 0 end
    return math.min(3600, (low + high * 4294967296) / rate)
end

local function safeName(name)
    return name ~= "" and name:sub(1, 1) ~= "." and not name:find("..", 1, true)
        and not name:find('[%c/\\:*?"<>|]')
end

local catalog, seen, bytes = {}, {}, 0

local function register(path)
    local cost = #path + 4 -- path terminator, duration and one spare byte
    if bytes + cost > MAX_BYTES then return end
    local stream = file.Open("sound/" .. path, "rb", "GAME")
    if not stream then return end
    local seconds = duration(stream)
    stream:Close()
    resource.AddFile("sound/" .. path)
    catalog[#catalog + 1] = {path = path, duration = seconds}
    bytes = bytes + cost
end

local function collect(folder)
    local files, dirs = file.Find("sound/" .. folder .. "*", "GAME")
    local names = {}
    for _, name in ipairs(files or {}) do
        if safeName(name) and name:lower():sub(-4) == ".ogg" then names[#names + 1] = name end
    end
    for _, dir in ipairs(dirs or {}) do
        if safeName(dir) then names[#names + 1] = dir .. "/" end
    end
    -- Sort folders alongside files so nested names keep their alphabetical position.
    table.sort(names, function(a, b)
        if a:lower() == b:lower() then return a < b end
        return a:lower() < b:lower()
    end)
    for _, name in ipairs(names) do
        if #catalog >= MAX_ITEMS or bytes >= MAX_BYTES then return end
        local path = folder .. name
        if #path <= 255 and not seen[path:lower()] then
            seen[path:lower()] = true
            if name:sub(-1) == "/" then collect(path) else register(path) end
        end
    end
end

collect("phe_taunts/")
return catalog
