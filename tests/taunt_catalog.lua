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

-- Layer III fixtures use known frame lengths, including a padded 192 kbps frame.
local function frame(version, format, mode, length)
    return string.char(255, version, format, mode) .. string.rep("\0", length - 4)
end
local cbr = frame(0xFB, 0x90, 0, 417)
local padded = frame(0xFA, 0xB2, 64, 627)
local low = frame(0xF3, 0x10, 192, 26)
local lowest = frame(0xE3, 0x20, 0, 104)
local function marker(audio, offset, text)
    return audio:sub(1, offset) .. text .. audio:sub(offset + #text + 1)
end

local function build(files, dirs, contents, pack)
    local registered, closed, opened = {}, 0, 0
    local notices = {}
    local api = {}
    function api.Find(path, mount)
        if path == "sound/prop_hunt/taunts/*" then return pack and pack.extras or {}, {} end
        assert(mount == "GAME" and path:sub(1, #root) == root and path:sub(-1) == "*")
        local folder = path:sub(#root + 1, -2)
        return files[folder], dirs[folder]
    end
    function api.Open(path, mode, mount)
        assert(mode == "rb" and mount == "GAME" and (pack or path:sub(1, #root) == root))
        local data = pack and oneSecond or contents[path:sub(#root + 1)]
        if data == false then return end
        data = data or example
        local ext = path:sub(-4):lower()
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
            local limit = ext == ".wav" and (12 + 64 * 8 + 18)
                or ext == ".mp3" and (16000 * 4 + 32) or (58 + 65307)
            if ext == ".mp3" then assert(n <= 10, "MP3 scan read audio payload") end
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
    function env.include(name)
        assert(name == "sv_taunt_pack.lua")
        if not pack then return {classic={}, gmod={}} end
        function api.Exists(path, mount)
            assert(path == "prop_hunt/taunt_pack.json" and mount == "DATA")
            return pack.config ~= nil
        end
        function api.Read() return "{}" end
        env.util = {JSONToTable=function() return pack.config end}
        return assert(loadfile(module:gsub("sv_taunt_catalog.lua$", name), "t", env))()
    end
    local chunk = assert(loadfile(module, "t", env))
    if setfenv then setfenv(chunk, env) end
    local list = chunk()
    assert(closed == opened and opened >= #list)
    local bytes, downloads, keys = 0, 0, {}
    for _, item in ipairs(list) do
        assert(not keys[item.key])
        keys[item.key] = true
        if not item.menuName or item.path:match("^taunts/") then
            downloads = downloads + 1
            assert(registered[downloads] == "sound/" .. item.path)
        end
        bytes = bytes + #(item.menuName or item.path) + 4
    end
    assert(#registered == downloads and #list <= 512 and bytes <= 48 * 1024)
    return list, notices, downloads
end

-- An unmodified server needs no custom files. Mounted game voices stay local.
local defaults, _, downloads = build({}, {}, {}, {})
assert(#defaults == 32 and downloads == 13)
assert(defaults[1].key == "classic | boom headshot.wav" and defaults[17].key == "gmod | a little help.wav")
local loose = {[""]={"old.wav","same.wav","skip.wav"}}
local extra = {"SAME.wav","new.wav","Classic | Woohoo.wav"}
local both = build(loose, {}, {}, {extras=extra})
assert(#both == 36 and both[34].path == "prop_hunt/taunts/SAME.wav" and both[34].key == "same.wav")
local selected = build(loose, {}, {}, {extras=extra, config={classic=false, custom={"OLD.WAV","New.wav"}}})
assert(#selected == 18 and selected[17].key == "new.wav" and selected[18].key == "old.wav")
assert(#build(loose, {}, {}, {extras=extra, config={gmod=false, custom={}}}) == 16)
assert(#build(loose, {}, {}, {extras=extra, config={classic=false}}) == 16)
assert(#build(loose, {}, {}, {config={classic=false, gmod=false, custom={}}}) == 0)
for _, config in ipairs({false, {gmod=0}, {typo=true}, {custom="all"}, {custom={"../bad.wav"}},
        {custom={["file.wav"]=true}}, {custom={"old.wav", false}}, {custom={"old.wav",nil,"skip.wav"}}}) do
    local fallback, log = build(loose, {}, {}, {config=config})
    assert(#fallback == 32 and #log == 1 and log[1]:find("Invalid", 1, true))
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

-- Sort all extensions together and preserve the original path for downloads.
local notices
list, notices = build({
    [""] = {"Zulu.ogg", "a.wav", "A.WAV", "untitled.txt", ".wav", "../bad.wav"},
    ["clips/"] = {"b.ogg", "C.Wav", "D.wav", "b.Mp3", "b.mp3", "../bad.mp3"}
}, {[""] = {"clips"}}, {
    ["A.WAV"] = oneSecond,
    ["clips/b.Mp3"] = cbr:rep(100),
    ["clips/C.Wav"] = wav(chunk("JUNK", "odd") .. stereo .. chunk("LIST", "info")
        .. chunk("data", string.rep("x", 44100)) .. chunk("LIST", "after")),
    ["clips/D.wav"] = wav(chunk("fmt ", pcm(22050, 1, 16) .. uint16(0)) .. chunk("data", string.rep("x", 22050)))
})
assert(#list == 6 and #notices == 0)
assert(list[1].path == "phe_taunts/A.WAV" and list[1].duration == 1)
assert(list[2].path == "phe_taunts/clips/b.Mp3" and list[2].duration == 100 * 1152 / 44100)
assert(list[3].path == "phe_taunts/clips/b.ogg" and list[3].duration == 2.5)
assert(list[4].path == "phe_taunts/clips/C.Wav" and list[4].duration == 0.25)
assert(list[5].path == "phe_taunts/clips/D.wav" and list[5].duration == 0.5)
assert(list[6].path == "phe_taunts/Zulu.ogg")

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

local id3v1 = "TAG" .. string.rep("\0", 125)
local id3v2 = "ID3\3\0\0\0\4\0\0" .. string.rep("a", 65536)
local footer = "\4\0\16\0\0\0\3"
local tagged = "ID3" .. footer .. "abc3DI" .. footer
local xing = marker(cbr, 36, "Xing\0\0\0\1\0\0\0\99") -- misleading frame count
for _, clip in ipairs({
    {id3v2 .. cbr .. padded .. cbr .. id3v1, 3 * 1152 / 44100},
    {xing .. padded .. cbr, 2 * 1152 / 44100},
    {tagged .. marker(low, 13, "Info") .. low .. low, 2 * 576 / 22050},
    {marker(lowest, 36, "VBRI") .. lowest, 576 / 11025},
    {lowest .. lowest, 2 * 576 / 11025},
    {low:rep(16000) .. id3v1, 16000 * 576 / 22050}
}) do
    list, notices = build({[""] = {"good.mp3"}}, {}, {["good.mp3"] = clip[1]})
    assert(#notices == 0 and #list == 1 and list[1].duration == clip[2], "wrong MP3 duration")
end

for i, bad in ipairs({
    false, "short", example, oneSecond, id3v1, id3v2, xing, xing .. cbr:sub(1, -2),
    "ID3\3\0\0\0\0\0\128" .. cbr, "ID3\3\0\0\0\1\0\0" .. cbr, "ID3" .. footer .. "abc" .. cbr,
    frame(0xFD, 0x90, 0, 417), frame(0xEB, 0x90, 0, 417), -- wrong layer, reserved version
    frame(0xFB, 0x94, 0, 384), frame(0xFB, 0x98, 0, 576), -- 48 and 32 kHz
    frame(0xFB, 0, 0, 417), frame(0xFB, 0xF0, 0, 417), -- free and reserved rates
    cbr .. low, cbr .. "junk" .. cbr, cbr .. "x", cbr:sub(1, -2), low:rep(16001)
}) do
    list, notices = build({[""] = {"bad.mp3", "valid.ogg"}}, {}, {["bad.mp3"] = bad})
    assert(#list == 1 and list[1].path == "phe_taunts/valid.ogg", "accepted bad MP3 " .. i)
    assert(#notices == 1 and notices[1]:find("phe_taunts/bad.mp3", 1, true), "missing MP3 diagnostic")
end

local many = {}
for i = 600, 1, -1 do many[#many + 1] = ("%03d.ogg"):format(i) end
local packed = {}
for i = 1, 600 do packed[i] = ("%03d.wav"):format(i) end
local bounded = build({}, {}, {}, {extras=packed})
assert(#bounded == 512 and bounded[512].key == "480.wav")
list = build({[""] = many}, {}, {})
assert(#list == 512 and list[512].path == "phe_taunts/512.ogg")
many[#many+1] = "000.wav"
list = build({[""] = many}, {}, {["000.wav"] = oneSecond})
assert(#list == 512 and list[1].duration == 1 and list[512].path == "phe_taunts/511.ogg")
for i, name in ipairs(many) do many[i] = string.rep("a", 160) .. name end
list = build({[""] = many}, {}, {[many[#many]] = oneSecond})
assert(#list == math.floor(48 * 1024 / (#list[1].path + 4)))
print("PASS taunt catalog, downloads, mixed Vorbis, PCM WAV and MP3, bounded reads, rejected clips and payload limits")
