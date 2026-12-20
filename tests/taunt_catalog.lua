-- Run from the repository root with Lua 5.4.
local module = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_taunt_catalog.lua"
local root = "sound/phe_taunts/"
local function uint16(n)
    return string.char(n % 256, math.floor(n / 256) % 256)
end
local function uint32(n)
    return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256)
end

local function page(flags, samples, data)
    return "OggS\0" .. string.char(flags) .. uint32(samples) .. uint32(0) .. "abcd"
        .. uint32(0) .. uint32(0) .. string.char(1, #data) .. data
end
local function header(rate)
    return page(2, 0, "\1vorbis" .. uint32(0) .. "\2" .. uint32(rate) .. string.rep("\0", 14))
end
local example = header(44100) .. page(4, 110250, "audio")

local function chunk(id, bytes)
    return id .. uint32(#bytes) .. bytes .. string.rep("\0", #bytes % 2)
end
local function pcm(rate, channels, bits)
    local frame = channels * bits / 8
    return uint16(1) .. uint16(channels) .. uint32(rate) .. uint32(rate * frame) .. uint16(frame) .. uint16(bits)
end
local function wav(chunks)
    return "RIFF" .. uint32(4 + #chunks) .. "WAVE" .. chunks
end
local mono = chunk("fmt ", pcm(11025, 1, 8))
local stereo = chunk("fmt ", pcm(44100, 2, 16))
local oneSecond = wav(mono .. chunk("data", string.rep("x", 11025)))

local function build(files, dirs, contents)
    local registered, closed, opened = {}, 0, 0
    local notices = {}
    local api = {}
    function api.Find(path, mount)
        assert(mount == "GAME" and path:sub(1, #root) == root and path:sub(-1) == "*")
        local folder = path:sub(#root + 1, -2)
        return files[folder], dirs[folder]
    end
    function api.Open(path, mode, mount)
        assert(mode == "rb" and mount == "GAME" and path:sub(1, #root) == root)
        local data = contents[path:sub(#root + 1)]
        if data == false then return end
        data = data or example
        local isWav = path:lower():sub(-4) == ".wav"
        -- A sparse fixture advertises the full file size but only supplies
        -- its headers. Any attempt to read sample bytes fails the test.
        local size = type(data) == "table" and data.size or #data
        if type(data) == "table" then data = data.header end
        opened = opened + 1
        local stream, pos, total = {}, 0, 0
        function stream:Size() return size end
        function stream:Seek(offset)
            assert(offset >= 0 and offset <= size, "out-of-file seek")
            pos = offset
        end
        function stream:Read(n)
            total = total + n
            local limit = isWav and (12 + 64 * 8 + 18) or (58 + 65307)
            assert(n > 0 and total <= limit and pos + n <= #data, "unbounded read")
            pos = pos + n
            return data:sub(pos - n + 1, pos)
        end
        function stream:Close() closed = closed + 1 end
        return stream
    end
    local env = setmetatable({file = api, print = function(message) notices[#notices + 1] = message end, resource = {
        AddFile = function(path) registered[#registered + 1] = path end
    }}, {__index = _G})
    local chunk = assert(loadfile(module, "t", env))
    if setfenv then setfenv(chunk, env) end
    local list = chunk()
    assert(closed == opened and opened >= #list and #registered == #list)
    local bytes = 0
    for i, item in ipairs(list) do
        assert(registered[i] == "sound/" .. item.path)
        bytes = bytes + #item.path + 4
    end
    assert(#list <= 512 and bytes <= 48 * 1024)
    return list, notices
end

assert(#build({}, {}, {}) == 0)
local partial = build({[""] = {"partial.ogg"}}, {}, {["partial.ogg"] = example:sub(1, -2)})
assert(partial[1].duration == 0)
local list = build({
    [""] = {"Zulu.ogg", "a.ogg", "A.ogg", "bad.txt", "gone.ogg", ".ogg", "..", "../file.ogg",
        "dir\\file.ogg", "dir/file.ogg", "file.ogg.wav", "bad\n.ogg", "a:bad.ogg", "C.OGG"},
    ["clips/more/"] = {"one.ogg"}
}, {
    [""] = {".", "..", "clips", "../wrong", "x/y", "x\\y"},
    ["clips/"] = {"more"}
}, {
    ["gone.ogg"] = false,
    ["C.OGG"] = header(48000) .. string.rep("x", 200000) .. page(5, 12000, "data"),
    ["clips/more/one.ogg"] = "truncated",
    ["Zulu.ogg"] = header(0) .. page(4, 900, "audio")
})
assert(#list == 4)
assert(list[1].path == "phe_taunts/A.ogg" and list[1].duration == 2.5)
assert(list[2].path == "phe_taunts/C.OGG" and list[2].duration == 0.25)
assert(list[3].path == "phe_taunts/clips/more/one.ogg" and list[3].duration == 0)
assert(list[4].path == "phe_taunts/Zulu.ogg" and list[4].duration == 0)

-- Sort both extensions together and preserve the original path for downloads.
local notices
list, notices = build({
    [""] = {"Zulu.ogg", "a.wav", "A.WAV", "untitled.mp3", ".wav", "../bad.wav"},
    ["clips/"] = {"b.ogg", "C.Wav", "D.wav"}
}, {[""] = {"clips"}}, {
    ["A.WAV"] = oneSecond,
    ["clips/C.Wav"] = wav(chunk("JUNK", "odd") .. stereo .. chunk("LIST", "info")
        .. chunk("data", string.rep("x", 44100)) .. chunk("LIST", "after")),
    ["clips/D.wav"] = wav(chunk("fmt ", pcm(22050, 1, 16) .. uint16(0)) .. chunk("data", string.rep("x", 22050)))
})
assert(#list == 5 and #notices == 0)
assert(list[1].path == "phe_taunts/A.WAV" and list[1].duration == 1)
assert(list[2].path == "phe_taunts/clips/b.ogg" and list[2].duration == 2.5)
assert(list[3].path == "phe_taunts/clips/C.Wav" and list[3].duration == 0.25)
assert(list[4].path == "phe_taunts/clips/D.wav" and list[4].duration == 0.5)
assert(list[5].path == "phe_taunts/Zulu.ogg")

local bytes = 44100 * 4 * 4000
local sparse = "RIFF" .. uint32(bytes + 36) .. "WAVE" .. stereo .. "data" .. uint32(bytes)
list = build({[""] = {"long.wav"}}, {}, {["long.wav"] = {header=sparse, size=#sparse + bytes}})
assert(#list == 1 and list[1].duration == 3600, "bounded duration without loading audio")

local audio = chunk("data", "1234")
local fmt = pcm(44100, 2, 16)
local junk = chunk("JUNK", "")
for i, bad in ipairs({
    false, "short", example, oneSecond:sub(1, -2), "RF64" .. oneSecond:sub(5),
    wav(mono .. "data" .. uint32(4294967295)), wav(stereo .. chunk("data", "")),
    wav(stereo .. chunk("data", "123")), wav(stereo .. audio .. "trailing"),
    wav(audio .. mono), wav(mono .. mono .. audio), wav(mono .. audio .. audio),
    wav(mono .. chunk("LIST", "this is metadata")), wav(chunk("fmt ", fmt:sub(1, 15)) .. audio),
    wav(chunk("fmt ", uint16(3) .. fmt:sub(3)) .. audio), -- floating point
    wav(chunk("fmt ", fmt .. uint16(1)) .. audio), wav(chunk("fmt ", pcm(0, 1, 8)) .. audio),
    wav(chunk("fmt ", pcm(48000, 1, 16)) .. audio), wav(chunk("fmt ", pcm(44100, 1, 24)) .. audio),
    wav(chunk("fmt ", pcm(44100, 3, 8)) .. audio),
    wav(chunk("fmt ", fmt:sub(1, 8) .. uint32(0) .. fmt:sub(13)) .. audio),
    wav(chunk("fmt ", fmt:sub(1, 12) .. uint16(2) .. fmt:sub(15)) .. audio),
    wav(mono .. string.rep(junk, 63) .. audio)
}) do
    list, notices = build({[""] = {"bad.wav", "valid.ogg"}}, {}, {["bad.wav"] = bad})
    assert(#list == 1 and list[1].path == "phe_taunts/valid.ogg", "accepted bad WAV " .. i)
    assert(#notices == 1 and notices[1]:find("phe_taunts/bad.wav", 1, true), "missing WAV diagnostic")
end
list = build({[""] = {"limit.wav"}}, {}, {["limit.wav"] = wav(mono .. string.rep(junk, 62) .. audio)})
assert(#list == 1, "64 chunks should be accepted")

local many = {}
for i = 600, 1, -1 do many[#many + 1] = ("%03d.ogg"):format(i) end
list = build({[""] = many}, {}, {})
assert(#list == 512 and list[512].path == "phe_taunts/512.ogg")
many[#many+1] = "000.wav"
list = build({[""] = many}, {}, {["000.wav"] = oneSecond})
assert(#list == 512 and list[1].duration == 1 and list[512].path == "phe_taunts/511.ogg")
for i, name in ipairs(many) do many[i] = string.rep("a", 160) .. name end
list = build({[""] = many}, {}, {[many[#many]] = oneSecond})
assert(#list == math.floor(48 * 1024 / (#list[1].path + 4)))
print("PASS taunt catalog, downloads, mixed Vorbis and PCM WAV, bounded reads, rejected clips and payload limits")
