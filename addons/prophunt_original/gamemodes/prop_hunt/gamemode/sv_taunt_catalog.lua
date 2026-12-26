-- Build the server's taunt list once, when the gamemode loads.
local MAX_ITEMS, MAX_BYTES = 512, 48 * 1024
local MAX_PAGE = 27 + 255 + 255 * 255 -- Ogg header, lacing table and payload
local MAX_WAV_CHUNKS = 64
local MAX_MP3_FRAMES = 16000 -- 64,000 bytes of frame headers, over six minutes at 44.1 kHz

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

-- ID3v2 stores its payload length as four seven-bit digits. Seek past artwork
-- and other tags without loading them. Only v2.4 can have a matching footer.
local function mp3Start(stream, size)
    if size < 10 then return nil, "incomplete MP3 header" end
    local head = stream:Read(10)
    if not head or #head ~= 10 then return nil, "unreadable MP3 header" end
    if head:sub(1, 3) ~= "ID3" then return 0 end
    local version, revision, flags = head:byte(4, 6)
    if version < 2 or version > 4 or revision == 255 or flags % (2 ^ (8 - version)) ~= 0 then
        return nil, "invalid ID3v2 header"
    end
    local length = 0
    for i = 7, 10 do
        local digit = head:byte(i)
        if digit >= 128 then return nil, "invalid ID3v2 size" end
        length = length * 128 + digit
    end
    local offset = 10 + length
    if offset > size then return nil, "truncated ID3v2 tag" end
    if version == 4 and flags % 32 >= 16 then
        if offset + 10 > size then return nil, "truncated ID3v2 footer" end
        stream:Seek(offset)
        if stream:Read(10) ~= "3DI" .. head:sub(4) then return nil, "invalid ID3v2 footer" end
        offset = offset + 10
    end
    return offset
end

local MPEG1_KBPS = {32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320}
local MPEG2_KBPS = {8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160}
-- Second header byte with the CRC bit removed, for Layer III at rate index 0.
local MP3_RATES = {[0xFA] = 44100, [0xF2] = 22050, [0xE2] = 11025}

-- The first frame can carry a seek table instead of audio. Do not trust
-- its advertised frame count, since a partial download can still contain it.
local function mp3InfoFrame(stream, offset, length, mpeg1, mono)
    local side = mpeg1 and (mono and 17 or 32) or (mono and 9 or 17)
    stream:Seek(offset + 4 + side)
    local marker = stream:Read(4)
    if marker == "Xing" or marker == "Info" then return true end
    if side == 32 then return marker == "VBRI" end
    if length < 40 then return false end
    stream:Seek(offset + 36)
    return stream:Read(4) == "VBRI"
end

-- SoundDuration only supports constant bitrate MP3. Walk the exact frame
-- boundaries so bitrate changes and padding don't affect auto-taunt timing.
local function mp3Duration(stream)
    local size = stream:Size()
    local offset, reason = mp3Start(stream, size)
    if not offset then return nil, reason end
    local frames, rate, samples, metadata = 0, nil, nil, 0
    while offset < size do
        if offset + 4 > size then return nil, "incomplete MP3 frame header" end
        stream:Seek(offset)
        local header = stream:Read(4)
        if not header or #header ~= 4 then return nil, "unreadable MP3 frame header" end
        if size - offset == 128 and header:sub(1, 3) == "TAG" then break end -- ID3v1
        if frames >= MAX_MP3_FRAMES then return nil, "too many MP3 frames" end
        local sync, version, format, mode = header:byte(1, 4)
        local frequency = MP3_RATES[version - version % 2]
        if sync ~= 255 or not frequency or mode % 4 == 2 then return nil, "invalid MPEG Layer III frame" end
        if format % 16 >= 4 or (rate and frequency ~= rate) then
            return nil, "use a fixed sample rate of 11025, 22050 or 44100 Hz"
        end
        rate = frequency
        local mpeg1 = rate == 44100
        samples = mpeg1 and 1152 or 576
        local kbps = (mpeg1 and MPEG1_KBPS or MPEG2_KBPS)[math.floor(format / 16)]
        if not kbps then return nil, "invalid or free-format MP3 bitrate" end
        local padding = math.floor(format / 2) % 2
        local length = math.floor(samples * 125 * kbps / rate) + padding
        if offset + length > size then return nil, "truncated MP3 frame" end
        if frames == 0 and mp3InfoFrame(stream, offset, length, mpeg1, mode >= 192) then metadata = 1 end
        frames = frames + 1
        offset = offset + length
    end
    if frames <= metadata then return nil, "missing MP3 audio frames" end
    return (frames - metadata) * samples / rate
end

local durations = {[".ogg"] = vorbisDuration, [".wav"] = wavDuration, [".mp3"] = mp3Duration}

local function safeName(name)
    return name ~= "" and name:sub(1, 1) ~= "." and not name:find("..", 1, true)
        and not name:find('[%c/\\:*?"<>|]')
end

local pack = include("sv_taunt_pack.lua")
local catalog, seen, bytes = {}, {}, 0

local function register(path, key, menuName, stock)
    local cost = #(menuName or path) + 4 -- path terminator, duration and one spare byte
    if #catalog >= MAX_ITEMS or bytes + cost > MAX_BYTES then return end
    local ext = path:sub(-4):lower()
    local stream = file.Open("sound/" .. path, "rb", "GAME")
    if not stream then
        if ext ~= ".ogg" then print("[Prop Hunt] Could not open taunt " .. path) end
        return
    end
    local seconds, reason = durations[ext](stream)
    stream:Close()
    if not seconds then
        print("[Prop Hunt] Skipped taunt " .. path .. " (" .. reason .. ")")
        return
    end
    if not stock then resource.AddFile("sound/" .. path) end
    catalog[#catalog + 1] = {path=path, duration=seconds, menuName=menuName, key=key}
    bytes = bytes + cost
end

-- A pipe cannot occur in a custom filename, so existing stars and access
-- settings can never collide with the two starter groups.
local function starter(group, clips)
    for _, clip in ipairs(clips) do
        local title, path = clip[1], clip[2]
        local name = group .. " | " .. title .. ".wav"
        register(path, name:lower(), name, path:sub(1,7) ~= "taunts/")
    end
end

local function collect(root, folder)
    local prefix = root .. folder
    local files, dirs = file.Find("sound/" .. prefix .. "*", "GAME")
    local names = {}
    for _, name in ipairs(files or {}) do
        local ext = name:lower():sub(-4)
        if safeName(name) and durations[ext] then names[#names + 1] = name end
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
        local relative = folder .. name
        local key = relative:lower()
        if #root + #relative <= 255 and not seen[key] then
            if name:sub(-1) == "/" then
                collect(root, relative)
            elseif not pack.custom or pack.custom[key] then
                seen[key] = true
                register(root .. relative, key)
            end
        end
    end
end

starter("Classic", pack.classic)
starter("GMod", pack.gmod)
if not pack.custom or next(pack.custom) then
    collect("prop_hunt/taunts/", "")
    collect("phe_taunts/", "")
end
return catalog
