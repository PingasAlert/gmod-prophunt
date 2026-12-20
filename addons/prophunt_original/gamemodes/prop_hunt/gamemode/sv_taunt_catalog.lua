-- Build the server's taunt list once, when the gamemode loads.
local MAX_ITEMS, MAX_BYTES = 512, 48 * 1024
local MAX_PAGE = 27 + 255 + 255 * 255 -- Ogg header, lacing table and payload
local MAX_WAV_CHUNKS = 64

local function uint16(data, offset)
    local a, b = data:byte(offset, offset + 1)
    return a + b * 256
end

local function uint32(data, offset)
    local a, b, c, d = data:byte(offset, offset + 3)
    return a + b * 256 + c * 65536 + d * 16777216
end

-- The custom ULX menu reads the Vorbis sample rate and final granule.
-- Read just the identification page and the last possible page of audio.
local function vorbisDuration(stream)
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

-- Source PCM uses a fixed number of bytes per sample frame. Read only the
-- RIFF header, chunk headers and format fields, even for a very long clip.
local function wavDuration(stream)
    local size = stream:Size()
    if size < 44 then return nil, "incomplete WAV header" end
    local head = stream:Read(12)
    if not head or #head ~= 12 or head:sub(1, 4) ~= "RIFF" or head:sub(9) ~= "WAVE"
        or uint32(head, 5) + 8 ~= size then return nil, "invalid RIFF/WAVE header or file size" end

    local offset, frameBytes, bytesPerSecond, seconds = 12
    for _ = 1, MAX_WAV_CHUNKS do
        if offset + 8 > size then return nil, "incomplete WAV chunk header" end
        stream:Seek(offset)
        local chunk = stream:Read(8)
        if not chunk or #chunk ~= 8 then return nil, "unreadable WAV chunk header" end
        local id, length = chunk:sub(1, 4), uint32(chunk, 5)
        -- RIFF pads odd chunks to the next even offset. Padding is not audio.
        offset = offset + 8 + length + length % 2
        if offset > size then return nil, "truncated WAV chunk" end

        if id == "fmt " then
            if frameBytes or (length ~= 16 and length ~= 18) then return nil, "invalid PCM format chunk" end
            local fmt = stream:Read(length)
            if not fmt or #fmt ~= length then return nil, "unreadable PCM format" end
            local channels, rate, bits = uint16(fmt, 3), uint32(fmt, 5), uint16(fmt, 15)
            if uint16(fmt, 1) ~= 1 or (length == 18 and uint16(fmt, 17) ~= 0)
                or (channels ~= 1 and channels ~= 2) or (bits ~= 8 and bits ~= 16) then
                return nil, "use 8-bit or 16-bit mono or stereo PCM"
            end
            if rate ~= 11025 and rate ~= 22050 and rate ~= 44100 then
                return nil, "use a sample rate of 11025, 22050 or 44100 Hz"
            end
            frameBytes = channels * bits / 8
            bytesPerSecond = rate * frameBytes
            if uint16(fmt, 13) ~= frameBytes or uint32(fmt, 9) ~= bytesPerSecond then
                return nil, "inconsistent PCM block size or byte rate"
            end
        elseif id == "data" then
            if not frameBytes or seconds then return nil, "expected one PCM format followed by one data chunk" end
            if length == 0 or length % frameBytes ~= 0 then return nil, "empty or incomplete PCM frames" end
            seconds = math.min(3600, length / bytesPerSecond)
        end
        if offset == size then
            if not seconds then return nil, "missing PCM audio data" end
            return seconds
        end
    end
    return nil, "too many WAV chunks"
end

local function safeName(name)
    return name ~= "" and name:sub(1, 1) ~= "." and not name:find("..", 1, true)
        and not name:find('[%c/\\:*?"<>|]')
end

local catalog, seen, bytes = {}, {}, 0

local function register(path)
    local cost = #path + 4 -- path terminator, duration and one spare byte
    if bytes + cost > MAX_BYTES then return end
    local wav = path:lower():sub(-4) == ".wav"
    local stream = file.Open("sound/" .. path, "rb", "GAME")
    if not stream then
        if wav then print("[Prop Hunt] Could not open taunt " .. path) end
        return
    end
    local duration = wav and wavDuration or vorbisDuration
    local seconds, reason = duration(stream)
    stream:Close()
    if not seconds then
        print("[Prop Hunt] Skipped taunt " .. path .. " (" .. reason .. ")")
        return
    end
    resource.AddFile("sound/" .. path)
    catalog[#catalog + 1] = {path = path, duration = seconds}
    bytes = bytes + cost
end

local function collect(folder)
    local files, dirs = file.Find("sound/" .. folder .. "*", "GAME")
    local names = {}
    for _, name in ipairs(files or {}) do
        local ext = name:lower():sub(-4)
        if safeName(name) and (ext == ".ogg" or ext == ".wav") then names[#names + 1] = name end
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
